// discgolf-spawner: spawns real game objects for the disc golf Luau script.
//
// GTA VI 1.0.2.1 (game_scarlett_master.exe), VISE 0.5.0 (plugin ABI 1.5).
//
// Why a plugin: the object create native returns an async task pointer that must be
// pinned with a game function until the object exists, or the script heap scan later
// touches freed memory (the crash seen when calling CREATE_OBJECT from Luau).
// Luau cannot call game functions, so this plugin does spawn + pin + poll + unpin and
// talks to the Luau script over the VISE event bus (vise.events.emit / vise.events.on).
//
// Events the plugin listens for (JSON payloads from vise.events.emit):
//   discgolf:obj_hello   {}                                   -> replies discgolf:obj_hello_reply
//   discgolf:obj_spawn   { id, model, x, y, z, heading, pitch, roll, z_is_top, ground, freeze, dynamic }
//                         model is a "0x..." 64-bit code; heading, pitch and roll in radians
//                         (roll = pi turns it upside down); z_is_top = true puts the object's
//                         highest point at z, using the model's size, instead of its origin;
//                         z_is_bottom = true does the same for its lowest point (after pitch and roll)
//                         scale (optional, default 1) resizes it, see _SET_OBJECT_SCALE below
//   discgolf:model_check { name, model }                     -> logs whether that model exists, and its size
//   discgolf:obj_delete  { id }
//   discgolf:piece_grab  { id, from, x, y, z, ground, heading, scale, remove, break } -> takes a piece that broke
//                         off our object "from", moves its bottom to x, y, z, resizes and freezes it, and
//                         hides ("hide"), hides then removes ("hide_then_delete") or leaves ("keep") the object it came off;
//                         break = true first asks the game to break every part off "from"
//   discgolf:who         { handle }                          -> logs what F5 hit: ours or not, attached or not
//   obj_spawn also takes keep_whole (default true): false lets breakable pieces come off,
//   and fit_long (metres): sets the scale so the longer of width and depth comes out that long
//   discgolf:obj_clear   {}
//   discgolf:give_item   { item }                            -> gives the player that item (a weapon key such as
//                         "0x48281305", the Wheee Disc) the way vise-menu's Acquire / Equip Weapon does, then
//                         puts it in his hand; answers discgolf:give_result
// Events the plugin sends back:
//   discgolf:obj_hello_reply { version }
//   discgolf:obj_result  { id, ok, kept, reason, handle, x, y, z, heading }
//                         handle = 32 hex characters, the 16 handle bytes in memory order
//   discgolf:obj_deleted { id }
//   discgolf:give_result { item, ok, had, reason }      had = he already owned it, so nothing was given
//
// Credit (MIT License, Copyright (c) 2026 letilav0, see third_party/vise/LICENSE-VISE.txt):
// the image check, memory helpers, script task token scan, task pin/unpin and task polling
// below are ported from VISE plugins/vise-menu/src/scarlett_runtime.cpp and
// plugins/vise-menu/src/carry_spawner_logic.hpp, which in turn credit ACDevkit/Kerosene
// and ACDevkit/ViceHook (MIT). Native hashes and cell layouts are from
// plugins/vise-menu/src/natives.hpp and docs/natives-verified-1.0.2.1.md.

#ifndef WIN32_LEAN_AND_MEAN
#define WIN32_LEAN_AND_MEAN
#endif
#ifndef NOMINMAX
#define NOMINMAX
#endif
#include <Windows.h>
#if defined(_MSC_VER)
#include <intrin.h>
#endif

#include <vise.hpp>

#include <algorithm>
#include <array>
#include <atomic>
#include <cmath>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <deque>
#include <limits>
#include <map>
#include <mutex>
#include <string>
#include <string_view>
#include <vector>

namespace {

constexpr const char* kVersion = "0.5.0";

// ---------------------------------------------------------------------------
// Game image identity and RVAs (scarlett_runtime.cpp lines 35-37, 56-57)
// ---------------------------------------------------------------------------
constexpr DWORD kScarlettImageSize = 0x0B06D000u;
constexpr DWORD kScarlettTimestamp = 0x6AF783D4u;
constexpr uintptr_t kRvaTaskPin   = 0x0381A110u; // strong-handle pin helper (holder[4], task*)
constexpr uintptr_t kRvaTaskUnpin = 0x0205D410u; // strong-handle unpin helper (holder[4], nullptr)

// Script task type hash for objects (scarlett_runtime.hpp: kObjectTaskTypeHash)
constexpr uint64_t kObjectTaskTypeHash = 0x5A67CA801EB43EC7ULL;
// The give-item task uses the vehicle task type's token (scarlett_runtime.hpp line 501, used by
// submit_give_item_task_impl in scarlett_runtime.cpp line 3553).
constexpr uint64_t kVehicleTaskTypeHash = 0xB160382E3F59FF92ULL;
// Cell 7 of GIVE_ITEM_TO_PED_ASYNC: GiveItemFit::SwapRemove (scarlett_runtime.hpp line 545), the one
// vise-menu's Acquire / Equip Weapon uses (trainer.cpp lines 4655 and 5018): if that carry slot is full,
// the weapon in it is removed (not dropped on the ground) to make room.
constexpr uint64_t kGiveFitSwapRemove = 1ULL | (2ULL << 32u);

// ---------------------------------------------------------------------------
// Native hashes (plugins/vise-menu/src/natives.hpp; cell counts in comments there)
// ---------------------------------------------------------------------------
namespace hash {
// (u64 model64, Vec3, b net, b host, u64 pad0, b dyn, b forceObj, u32 flags, u64 cb0, i32 resId0) -> u64 task (11 cells)
// vise-menu calls this CREATE_OBJECT_NO_OFFSET; docs/natives-verified-1.0.2.1.md line 172 names the
// same hash OBJECT::CREATE_OBJECT. Either way it is the hash and layout vise-menu's working spawner uses.
constexpr uint64_t CREATE_OBJECT_11            = 0xB5D931480F975EE7ULL;
constexpr uint64_t REQUEST_MODEL               = 0x9DB903CF05D701C5ULL; // (u64) -> void
constexpr uint64_t HAS_MODEL_LOADED            = 0x622A2E49ED7C4747ULL; // (u64) -> b
constexpr uint64_t SET_MODEL_AS_NO_LONGER_NEEDED = 0xD742B065B5269106ULL; // (u64) -> void
constexpr uint64_t REQUEST_COLLISION_AT_COORD  = 0x9D5FCC36F5C8DF0EULL; // (Vec3) -> void
constexpr uint64_t DOES_ENTITY_EXIST           = 0xD1F0E9882BD42914ULL; // (Entity) -> b
constexpr uint64_t SET_ENTITY_AS_MISSION_ENTITY = 0xF7D1A79123E63D77ULL; // (Entity, b, b) -> void
constexpr uint64_t SET_ENTITY_HEADING          = 0xBA3B9AE430D463F9ULL; // (Entity, f32 radians) -> void
constexpr uint64_t GET_ENTITY_HEADING          = 0x91D0AAF83DCF226AULL; // (Entity) -> f32
constexpr uint64_t GET_ENTITY_COORDS           = 0x6C660BB25792A0F9ULL; // (Entity, b) -> Vec3
constexpr uint64_t PLACE_OBJECT_ON_GROUND_PROPERLY = 0x11DF055CA757AF15ULL; // (Object, b, b) -> b
constexpr uint64_t FREEZE_ENTITY_POSITION      = 0x294E68AB82610485ULL; // (Entity, b) -> void
constexpr uint64_t SET_ENTITY_COLLISION        = 0xF6BAC47309907DF6ULL; // (Entity, b, b, b) -> void
constexpr uint64_t DELETE_OBJECT               = 0x78DD3D9C6CE6EBD9ULL; // (AlignedHandle*) -> void, zeroes 16 bytes
constexpr uint64_t DELETE_ENTITY_DEFERRED      = 0x18DF83E9A16B15F6ULL; // (Entity) -> void
// Rotation: docs/natives-verified-1.0.2.1.md lines 105 and 125; vise-menu natives.hpp lines 99-100.
// docs/re-deep/vehicles-driving-traffic-1.0.2.1.md lines 36-37: order 2, (x = pitch, y = roll, z = heading), radians.
constexpr uint64_t SET_ENTITY_ROTATION         = 0x0121BBE16337CEB2ULL; // (Entity, Vec3, i32, b) -> void
constexpr uint64_t GET_ENTITY_ROTATION         = 0x3CD34B701F635079ULL; // (Entity, i32) -> Vec3
// vise-menu natives.hpp line 409; docs/re-shards/sweep-misc-remaining-1.0.2.1.md line 117 (PASS).
// vise-menu declares it but never calls it, so this is its first use that we know of.
constexpr uint64_t GET_MODEL_DIMENSIONS        = 0x2FAB58182347222AULL; // (u64 model, AlignedVec3* min, AlignedVec3* max)
// docs/natives-verified-1.0.2.1.md line 198; vise-menu calls it before spawning (trainer.cpp line 16011).
constexpr uint64_t IS_MODEL_VALID              = 0xF848F103C6D37271ULL; // (u64 model) -> b
// docs/re-shards/sweep-veh-obj-systems-1.0.2.1.md line 771: arguments checked in the game code, but the
// NAME (what it does) is only a medium-confidence guess, and VISE never calls it. This is the test.
constexpr uint64_t SET_OBJECT_SCALE_GUESS      = 0xCC3E4B57B7CE42ABULL; // (Object, f32) -> void
// Keep multi-piece props in one piece. Mike's basket test (vise.log 2026-12-13) showed the wire bin of
// 0x90985F3AA7604586 lying on the ground beside the resized wooden bin, which looks like a breakable piece
// coming off. Both marked "corroborated": docs/re-shards/streaming-physics-ai-1.0.2.1.md lines 363-364,
// and docs/re-shards/sweep-veh-obj-systems-1.0.2.1.md line 637.
constexpr uint64_t SET_DISABLE_BREAKING        = 0x9DF182A4A313E57BULL; // (Entity, b) -> void
constexpr uint64_t SET_DISABLE_FRAG_DAMAGE     = 0xDE3E9304FE45C512ULL; // (Entity, b) -> void
constexpr uint64_t FIX_OBJECT_FRAGMENT         = 0xB83742EA063E97ECULL; // (Object) -> void
// Break every breakable part off an object, for the wire bin test. docs/re-shards/ped-camera-world-1.0.2.1.md
// line 399 ("rage.tools hash-proven", h -> void). What it does to 0x90985F3AA7604586 is not known.
constexpr uint64_t BREAK_ALL_OBJECT_FRAGMENT_BONES = 0xBE5AA4907B9D41DCULL; // (Object) -> void
// Finding and moving a piece that broke off (the wire bin of 0x90985F3AA7604586):
// vise-menu natives.hpp lines 266 and 272 (6 cells, unread padding cell after the model) and its use in
// trainer.cpp around line 16155; docs/natives-verified-1.0.2.1.md line 178.
constexpr uint64_t GET_CLOSEST_OBJECT_OF_TYPE  = 0xB6C9BC961EBC05DDULL; // (Vec3, f32 radius, u64 model, u64 pad0, b mission) -> Object
// docs/natives-verified-1.0.2.1.md line 118; vise-menu natives.hpp line 95, used in trainer.cpp line 780.
constexpr uint64_t SET_ENTITY_COORDS_NO_OFFSET = 0x53E25C7ADC65CCAEULL; // (Entity, Vec3, b, b, b, f32) -> void
// docs/natives-verified-1.0.2.1.md line 104; vise-menu natives.hpp line 128.
constexpr uint64_t GET_ENTITY_MODEL            = 0x6DEF2C9A2589560CULL; // (Entity) -> u64
// docs/re-shards/streaming-physics-ai-1.0.2.1.md lines 666 and 669 ("corroborated").
constexpr uint64_t GET_ENTITY_ATTACHED_TO      = 0x75A99B7EA928EC77ULL; // (Entity) -> Entity
constexpr uint64_t IS_ENTITY_ATTACHED          = 0x40A63F48119529C5ULL; // (Entity) -> b
// docs/natives-verified-1.0.2.1.md line 127: GTA VI takes 2 arguments here (no third).
constexpr uint64_t SET_ENTITY_VISIBLE          = 0x37B27ED0E86B4B03ULL; // (Entity, b) -> void
// Giving the player a weapon (the Wheee Disc). All hashes and argument lists are vise-menu's, VISE 0.5.0:
// plugins/vise-menu/src/natives.hpp lines 19, 193 and 375-386, used in trainer.cpp around lines 4700-4790.
constexpr uint64_t PLAYER_PED_ID               = 0x6471F11FF69D8A77ULL; // () -> Ped
constexpr uint64_t GIVE_ITEM_TO_PED_ASYNC      = 0xF6B90B9A3B4F8493ULL; // 10 cells, see submit_give_item -> u64 task
constexpr uint64_t HAS_PED_GOT_WEAPON          = 0x770BD74372134FD0ULL; // (Ped, u32, i32, b) -> b
constexpr uint64_t IS_PED_CARRYING_WEAPON      = 0x2BD74AAD0D65E791ULL; // (Ped, u32) -> b
constexpr uint64_t SET_CURRENT_PED_WEAPON      = 0xAB6883F352096D4DULL; // (Ped, u32, b, i32, b, b, i32) -> void
constexpr uint64_t GET_PED_AMMO_TYPE_FROM_WEAPON = 0xCD94608B80152C74ULL; // (Ped, u32) -> u32
constexpr uint64_t GET_MAX_AMMO                = 0x85DF36CC23E9EDD3ULL; // (Ped, i32* out, u32) -> b
constexpr uint64_t SET_PED_AMMO_BY_TYPE        = 0xEE189281A02E1E0FULL; // (Ped, u32 ammo, i32 amount, u32 0) -> void
constexpr uint64_t REFILL_CURRENT_WEAPON_AMMO  = 0x543FAA0BF5D54848ULL; // (Ped) -> b
} // namespace hash

// Out-pointers for vector natives must be 16-byte aligned (vise-menu natives.hpp lines 747-756).
struct alignas(16) AlignedVec3 {
    float x = 0.0f;
    float y = 0.0f;
    float z = 0.0f;
    float w = 0.0f;
};

// DELETE_OBJECT writes 16 bytes through the pointer with vmovups (natives.hpp line 267).
struct alignas(16) AlignedHandle {
    uint64_t lo = 0u;
    uint64_t hi = 0u;
};

// ---------------------------------------------------------------------------
// Host
// ---------------------------------------------------------------------------
const vise_host_api_v1* g_host_api = nullptr;
vise_handle_t g_tick{};
vise_handle_t g_sub_hello{};
vise_handle_t g_sub_spawn{};
vise_handle_t g_sub_delete{};
vise_handle_t g_sub_clear{};
vise_handle_t g_sub_check{};
vise_handle_t g_sub_grab{};
vise_handle_t g_sub_who{};
vise_handle_t g_sub_give{};

vise::Host host() noexcept { return vise::Host(g_host_api); }

void log_line(vise_log_level_t level, const std::string& text) noexcept {
    try {
        host().log(level, "Disc golf: [spawner] " + text);
    } catch (...) {
    }
}

void emit(std::string_view name, const std::string& json) noexcept {
    (void)host().emit_event(name, json, VISE_EVENT_EMIT_NONE);
}

bool call_native(uint64_t h, vise::NativeCall& nc) noexcept {
    return host().invoke_native(h, nc) == VISE_OK;
}

// ---------------------------------------------------------------------------
// Memory helpers (scarlett_runtime.cpp lines 112-243)
// ---------------------------------------------------------------------------
constexpr uintptr_t kMaxUserAddress = 0x00007FFFFFFEFFFFull;
constexpr DWORD kReadProtectMask =
    PAGE_READONLY | PAGE_READWRITE | PAGE_WRITECOPY |
    PAGE_EXECUTE_READ | PAGE_EXECUTE_READWRITE | PAGE_EXECUTE_WRITECOPY;

bool is_canonical_user_ptr(uintptr_t addr) noexcept {
    return addr >= 0x10000u && addr <= kMaxUserAddress;
}

bool is_readable_region(uintptr_t addr, size_t bytes) noexcept {
    if (!is_canonical_user_ptr(addr) || bytes == 0u) {
        return false;
    }
    if (addr > std::numeric_limits<uintptr_t>::max() - bytes ||
        (addr + bytes) > (kMaxUserAddress + 1u)) {
        return false;
    }
    MEMORY_BASIC_INFORMATION mbi{};
    if (!VirtualQuery(reinterpret_cast<const void*>(addr), &mbi, sizeof(mbi))) {
        return false;
    }
    if (mbi.State != MEM_COMMIT) {
        return false;
    }
    if ((mbi.Protect & (PAGE_GUARD | PAGE_NOACCESS)) != 0u ||
        (mbi.Protect & kReadProtectMask) == 0u) {
        return false;
    }
    const uintptr_t region_end = reinterpret_cast<uintptr_t>(mbi.BaseAddress) + mbi.RegionSize;
    return (addr + bytes) <= region_end;
}

struct ReadableRegionCache {
    uintptr_t base = 0u;
    uintptr_t end = 0u;
};

bool is_readable_region_cached(uintptr_t addr, size_t bytes, ReadableRegionCache& cache) noexcept {
    if (!is_canonical_user_ptr(addr) || bytes == 0u ||
        addr > std::numeric_limits<uintptr_t>::max() - bytes ||
        (addr + bytes) > (kMaxUserAddress + 1u)) {
        return false;
    }
    if (addr >= cache.base && (addr + bytes) <= cache.end) {
        return true;
    }
    MEMORY_BASIC_INFORMATION mbi{};
    if (!VirtualQuery(reinterpret_cast<const void*>(addr), &mbi, sizeof(mbi))) {
        return false;
    }
    if (mbi.State != MEM_COMMIT ||
        (mbi.Protect & (PAGE_GUARD | PAGE_NOACCESS)) != 0u ||
        (mbi.Protect & kReadProtectMask) == 0u) {
        return false;
    }
    const uintptr_t region_base = reinterpret_cast<uintptr_t>(mbi.BaseAddress);
    const uintptr_t region_end = region_base + mbi.RegionSize;
    if ((addr + bytes) > region_end) {
        return false;
    }
    cache.base = region_base;
    cache.end = region_end;
    return true;
}

bool safe_read_bytes_cached(uintptr_t addr, void* dst, size_t len, ReadableRegionCache& cache) noexcept {
    if (!is_readable_region_cached(addr, len, cache)) {
        return false;
    }
#if defined(_MSC_VER)
    __try {
        std::memcpy(dst, reinterpret_cast<const void*>(addr), len);
        return true;
    } __except (EXCEPTION_EXECUTE_HANDLER) {
        cache.base = 0u;
        cache.end = 0u;
        return false;
    }
#else
    std::memcpy(dst, reinterpret_cast<const void*>(addr), len);
    return true;
#endif
}

bool safe_read_bytes(uintptr_t addr, void* dst, size_t len) noexcept {
    if (!is_readable_region(addr, len)) {
        return false;
    }
#if defined(_MSC_VER)
    __try {
        std::memcpy(dst, reinterpret_cast<const void*>(addr), len);
        return true;
    } __except (EXCEPTION_EXECUTE_HANDLER) {
        return false;
    }
#else
    std::memcpy(dst, reinterpret_cast<const void*>(addr), len);
    return true;
#endif
}

template <typename T>
bool safe_read(uintptr_t addr, T& out) noexcept {
    return safe_read_bytes(addr, &out, sizeof(T));
}

// ---------------------------------------------------------------------------
// Game image base (scarlett_runtime.cpp lines 249-263 and 1139-1166)
// ---------------------------------------------------------------------------
std::atomic<uintptr_t> g_cached_base{0};
std::atomic<int32_t> g_cached_tls_slot{-1};

bool check_pe_matches_scarlett(uintptr_t base) noexcept {
    IMAGE_DOS_HEADER dos{};
    if (!safe_read(base, dos) || dos.e_magic != IMAGE_DOS_SIGNATURE ||
        dos.e_lfanew < 0 || dos.e_lfanew > 0x1000) {
        return false;
    }
    IMAGE_NT_HEADERS64 nt{};
    if (!safe_read(base + static_cast<uintptr_t>(dos.e_lfanew), nt)) {
        return false;
    }
    return nt.Signature == IMAGE_NT_SIGNATURE &&
           nt.OptionalHeader.Magic == IMAGE_NT_OPTIONAL_HDR64_MAGIC &&
           nt.OptionalHeader.SizeOfImage == kScarlettImageSize &&
           nt.FileHeader.TimeDateStamp == kScarlettTimestamp;
}

uintptr_t game_image_base() noexcept {
    const uintptr_t cached = g_cached_base.load(std::memory_order_acquire);
    if (cached != 0u && check_pe_matches_scarlett(cached)) {
        return cached;
    }
    uintptr_t cursor = 0x10000u;
    MEMORY_BASIC_INFORMATION mbi{};
    while (VirtualQuery(reinterpret_cast<const void*>(cursor), &mbi, sizeof(mbi)) != 0u) {
        const uintptr_t base = reinterpret_cast<uintptr_t>(mbi.BaseAddress);
        const uintptr_t next = base + mbi.RegionSize;
        if (mbi.State == MEM_COMMIT &&
            mbi.AllocationBase == mbi.BaseAddress &&
            (mbi.Protect & (PAGE_GUARD | PAGE_NOACCESS)) == 0u &&
            mbi.RegionSize >= sizeof(IMAGE_DOS_HEADER)) {
            if (check_pe_matches_scarlett(base)) {
                g_cached_base.store(base, std::memory_order_release);
                return base;
            }
        }
        if (next <= cursor) {
            break;
        }
        cursor = next;
    }
    return 0u;
}

// scarlett_runtime.cpp lines 1168-1182
bool is_exec_rva(uintptr_t rva) noexcept {
    const uintptr_t base = game_image_base();
    if (base == 0u || rva >= kScarlettImageSize) {
        return false;
    }
    MEMORY_BASIC_INFORMATION mbi{};
    if (!VirtualQuery(reinterpret_cast<const void*>(base + rva), &mbi, sizeof(mbi))) {
        return false;
    }
    constexpr DWORD kExecMask =
        PAGE_EXECUTE | PAGE_EXECUTE_READ | PAGE_EXECUTE_READWRITE | PAGE_EXECUTE_WRITECOPY;
    return mbi.State == MEM_COMMIT &&
           (mbi.Protect & (PAGE_GUARD | PAGE_NOACCESS)) == 0u &&
           (mbi.Protect & kExecMask) != 0u;
}

// ---------------------------------------------------------------------------
// TLS script program lookup and task pin/unpin (scarlett_runtime.cpp lines 902-1051)
// ---------------------------------------------------------------------------
uintptr_t read_tls_block(int32_t slot) noexcept {
    if (slot < 0 || slot >= 128) {
        return 0u;
    }
#if defined(_MSC_VER) && defined(_M_X64)
    const uintptr_t tls_array = static_cast<uintptr_t>(__readgsqword(0x58));
    if (tls_array < 0x10000u) {
        return 0u;
    }
    uintptr_t blk = 0u;
    if (!safe_read(tls_array + static_cast<uintptr_t>(slot) * sizeof(uintptr_t), blk) || blk < 0x10000u) {
        return 0u;
    }
    return blk;
#else
    return 0u;
#endif
}

uintptr_t seh_call_program_getter(uintptr_t fn_addr, uintptr_t ctx) noexcept {
#if defined(_MSC_VER)
    __try {
#endif
        const auto fn = reinterpret_cast<uintptr_t (*)(uintptr_t)>(fn_addr);
        return fn(ctx);
#if defined(_MSC_VER)
    } __except (EXCEPTION_EXECUTE_HANDLER) {
        return 0u;
    }
#endif
}

bool seh_pin_task(uintptr_t base, uint64_t holder[4], uintptr_t task) noexcept {
    std::memset(holder, 0, sizeof(uint64_t) * 4u);
#if defined(_MSC_VER)
    __try {
#endif
        const auto pin_fn = reinterpret_cast<void (*)(void*, void*)>(base + kRvaTaskPin);
        pin_fn(holder, reinterpret_cast<void*>(task));
        return true;
#if defined(_MSC_VER)
    } __except (EXCEPTION_EXECUTE_HANDLER) {
        std::memset(holder, 0, sizeof(uint64_t) * 4u);
        return false;
    }
#endif
}

bool seh_unpin_task(uintptr_t base, uint64_t holder[4]) noexcept {
#if defined(_MSC_VER)
    __try {
#endif
        const auto unpin_fn = reinterpret_cast<void (*)(void*, void*)>(base + kRvaTaskUnpin);
        unpin_fn(holder, nullptr);
        return true;
#if defined(_MSC_VER)
    } __except (EXCEPTION_EXECUTE_HANDLER) {
        return false;
    }
#endif
}

uintptr_t program_via_tls_slot(uintptr_t base, int32_t slot) noexcept {
    const uintptr_t blk = read_tls_block(slot);
    if (blk == 0u) {
        return 0u;
    }
    uintptr_t ctx = 0u;
    if (!safe_read(blk + 0x1478u, ctx) || ctx < 0x10000u) {
        return 0u;
    }
    uintptr_t frame_base = 0u;
    uintptr_t cur_frame = 0u;
    if (!safe_read(ctx + 0x40u, frame_base) || !safe_read(ctx + 0x48u, cur_frame) ||
        frame_base < 0x10000u || cur_frame < frame_base) {
        return 0u;
    }
    uintptr_t vtbl = 0u;
    if (!safe_read(ctx, vtbl) || vtbl < base || vtbl >= base + kScarlettImageSize) {
        return 0u;
    }
    uintptr_t fn4 = 0u;
    if (!safe_read(vtbl + 0x20u, fn4) || fn4 < base || fn4 >= base + kScarlettImageSize) {
        return 0u;
    }
    if (!is_exec_rva(fn4 - base)) {
        return 0u;
    }
    const uintptr_t prog = seh_call_program_getter(fn4, ctx);
    if (prog < 0x10000u) {
        return 0u;
    }
    uint32_t count = 0u;
    uintptr_t tab = 0u;
    if (!safe_read(prog + 0x144u, count) || count == 0u || count > 64u ||
        !safe_read(prog + 0x148u, tab) || tab < 0x10000u ||
        !is_readable_region(tab, 24u)) {
        return 0u;
    }
    return prog;
}

uintptr_t find_current_script_program(uintptr_t base, int32_t& out_slot) noexcept {
    out_slot = -1;
    const int32_t cached = g_cached_tls_slot.load(std::memory_order_acquire);
    if (cached >= 0 && cached < 128) {
        if (const uintptr_t prog = program_via_tls_slot(base, cached); prog != 0u) {
            out_slot = cached;
            return prog;
        }
    }
    for (int32_t k = 0; k < 128; ++k) {
        if (const uintptr_t prog = program_via_tls_slot(base, k); prog != 0u) {
            g_cached_tls_slot.store(k, std::memory_order_release);
            out_slot = k;
            return prog;
        }
    }
    return 0u;
}

uintptr_t resolve_strong_handle(int32_t preferred_slot, uint32_t handle) noexcept {
    if (handle == 0u) {
        return 0u;
    }
    int32_t slot = preferred_slot;
    if (slot < 0 || slot >= 128) {
        slot = g_cached_tls_slot.load(std::memory_order_acquire);
    }
    const uintptr_t blk = read_tls_block(slot);
    if (blk == 0u) {
        return 0u;
    }
    uintptr_t heap = 0u;
    if (!safe_read(blk + 0x1470u, heap) || heap < 0x10000u) {
        return 0u;
    }
    uintptr_t slots = 0u;
    uint32_t stride = 0u;
    if (!safe_read(heap + 0x1610u, slots) || slots < 0x10000u ||
        !safe_read(heap + 0x161Cu, stride) || stride < sizeof(uint64_t) || stride > 0x1000u) {
        return 0u;
    }
    const uintptr_t entry_addr =
        slots + static_cast<uintptr_t>((handle >> 4u) & 0xFFFFFFu) * static_cast<uintptr_t>(stride);
    uint64_t tagged_ptr = 0u;
    if (!safe_read(entry_addr, tagged_ptr)) {
        return 0u;
    }
    return static_cast<uintptr_t>(tagged_ptr & 0x00FFFFFFFFFFFFFFULL);
}

// ---------------------------------------------------------------------------
// Script task token scan (scarlett_runtime.cpp lines 3166-3300,
// carry_spawner_logic.hpp lines 85-138)
// ---------------------------------------------------------------------------
constexpr uint32_t kScriptTokenScanBatchesPerCall = 24u;

struct TokenCacheEntry {
    uintptr_t prog = 0u;
    uintptr_t tab = 0u;
    uint32_t range_count = 0u;
    uint64_t hash = 0u;
    uint32_t token = 0u;
};

class ScriptTaskTokenCache {
public:
    uint32_t lookup(uintptr_t prog, uintptr_t tab, uint32_t range_count, uint64_t type_hash) const noexcept {
        if (prog == 0u || tab == 0u || range_count == 0u || type_hash == 0u) {
            return 0u;
        }
        for (const auto& c : entries_) {
            if (c.prog == prog && c.tab == tab && c.range_count == range_count &&
                c.hash == type_hash && c.token != 0u) {
                return c.token;
            }
        }
        return 0u;
    }
    void insert(uintptr_t prog, uintptr_t tab, uint32_t range_count, uint64_t type_hash, uint32_t token) noexcept {
        if (prog == 0u || tab == 0u || range_count == 0u || type_hash == 0u || token == 0u) {
            return;
        }
        for (auto& c : entries_) {
            if (c.prog == prog && c.hash == type_hash) {
                c = TokenCacheEntry{prog, tab, range_count, type_hash, token};
                return;
            }
        }
        entries_[next_slot_] = TokenCacheEntry{prog, tab, range_count, type_hash, token};
        next_slot_ = (next_slot_ + 1u) % entries_.size();
    }

private:
    std::array<TokenCacheEntry, 16> entries_{};
    size_t next_slot_ = 0u;
};

uint32_t find_script_task_token_diag(uintptr_t base, uint64_t type_hash, int32_t& out_slot,
                                     uintptr_t& out_prog, uint32_t& out_ranges) noexcept {
    out_slot = -1;
    out_prog = 0u;
    out_ranges = 0u;
    if (base == 0u || type_hash == 0u) {
        return 0u;
    }
    const uintptr_t prog = find_current_script_program(base, out_slot);
    out_prog = prog;
    if (prog == 0u) {
        return 0u;
    }
    uintptr_t tab = 0u;
    uint32_t count = 0u;
    if (!safe_read(prog + 0x148u, tab) || tab < 0x10000u ||
        !safe_read(prog + 0x144u, count) || count == 0u || count > 64u) {
        return 0u;
    }
    out_ranges = count;

    static ScriptTaskTokenCache s_cache{};
    if (const uint32_t cached = s_cache.lookup(prog, tab, count, type_hash); cached != 0u) {
        return cached;
    }

    ReadableRegionCache region_cache{};

    struct AbsentScan {
        uintptr_t prog = 0u;
        uintptr_t tab = 0u;
        uint32_t count = 0u;
        uint64_t hash = 0u;
        bool valid = false;
    };
    // Our tick runs inside whichever game script is current, and that changes from tick to tick
    // (Mike's log, 2026-12-13: three different programs in one spawn). So remember every program
    // already scanned without the object task type, not just the last one.
    static std::array<AbsentScan, 32> s_absent{};
    static size_t s_absent_next = 0u;
    for (const auto& a : s_absent) {
        if (a.valid && a.prog == prog && a.tab == tab && a.count == count && a.hash == type_hash) {
            return 0u;
        }
    }

    struct ScanCursor {
        bool active = false;
        uintptr_t prog = 0u;
        uintptr_t tab = 0u;
        uint32_t count = 0u;
        uint64_t hash = 0u;
        uint32_t range_index = 0u;
        uint32_t next_token = 0u;
        bool token_valid = false;
    };
    // One scan position per program, so switching programs between ticks doesn't restart a
    // half-done scan (it used to, which can keep a big program from ever being finished).
    static std::array<ScanCursor, 8> s_cursors{};
    static size_t s_cursor_next = 0u;
    ScanCursor* cur = nullptr;
    for (auto& c : s_cursors) {
        if (c.active && c.prog == prog && c.tab == tab && c.count == count && c.hash == type_hash) {
            cur = &c;
            break;
        }
    }
    if (cur == nullptr) {
        cur = &s_cursors[s_cursor_next];
        s_cursor_next = (s_cursor_next + 1u) % s_cursors.size();
        *cur = {};
        cur->active = true;
        cur->prog = prog;
        cur->tab = tab;
        cur->count = count;
        cur->hash = type_hash;
    }
    ScanCursor& s_cursor = *cur;

    constexpr uint32_t kRecStride = 136u;
    constexpr uint32_t kBatchCount = 64u;
    static std::array<uint8_t, kBatchCount * kRecStride> buf{};
    uint32_t batches = 0u;
    const uint32_t range_limit = std::min<uint32_t>(count, 64u);

    for (uint32_t i = s_cursor.range_index; i < range_limit; ++i) {
        struct TypeRangeEntry {
            uintptr_t mod;
            uint64_t reserved;
            uint32_t base_token;
            uint32_t end_token;
        };
        static_assert(sizeof(TypeRangeEntry) == 24u);

        TypeRangeEntry e{};
        if (!safe_read_bytes_cached(tab + static_cast<uintptr_t>(i) * sizeof(TypeRangeEntry),
                                    &e, sizeof(e), region_cache) ||
            e.mod < 0x10000u || e.end_token <= e.base_token ||
            (e.end_token - e.base_token) > 200000u) {
            s_cursor.token_valid = false;
            continue;
        }
        uintptr_t recs = 0u;
        if (!safe_read_bytes_cached(e.mod + 0x30u, &recs, sizeof(recs), region_cache) ||
            recs < 0x10000u) {
            s_cursor.token_valid = false;
            continue;
        }
        uint32_t first = e.base_token;
        if (s_cursor.token_valid && s_cursor.range_index == i &&
            s_cursor.next_token >= e.base_token && s_cursor.next_token < e.end_token) {
            first = s_cursor.next_token;
        }
        for (; first < e.end_token; first += kBatchCount) {
            if (batches >= kScriptTokenScanBatchesPerCall) {
                s_cursor.range_index = i;
                s_cursor.next_token = first;
                s_cursor.token_valid = true;
                return 0u;
            }
            ++batches;
            const uint32_t n = std::min<uint32_t>(kBatchCount, e.end_token - first);
            const uintptr_t blk =
                recs + static_cast<uintptr_t>(first - e.base_token) * static_cast<uintptr_t>(kRecStride);
            if (!safe_read_bytes_cached(blk, buf.data(), static_cast<size_t>(n) * kRecStride, region_cache)) {
                break;
            }
            for (uint32_t t = 0u; t < n; ++t) {
                uint64_t h = 0u;
                std::memcpy(&h, buf.data() + static_cast<size_t>(t) * kRecStride + 0x10u, sizeof(h));
                if (h == type_hash) {
                    const uint32_t found = first + t;
                    s_cache.insert(prog, tab, count, type_hash, found);
                    s_cursor = {};
                    return found;
                }
            }
        }
        s_cursor.token_valid = false;
        s_cursor.range_index = i + 1u;
    }
    s_cursor = {};
    s_absent[s_absent_next] = AbsentScan{prog, tab, count, type_hash, true};
    s_absent_next = (s_absent_next + 1u) % s_absent.size();
    return 0u;
}

// ---------------------------------------------------------------------------
// Async object task (scarlett_runtime.cpp submit_object_create_task 3444-3518,
// poll_async_entity_task 3612-3675)
// ---------------------------------------------------------------------------
struct AsyncTask {
    bool active = false;
    uint64_t holder[4]{};
    uint32_t strong_handle = 0u;
    int32_t tls_slot = -1;
    int32_t frames_polled = 0;
    int32_t max_frames = 300;
};

std::string hex64(uint64_t v) {
    char b[24]{};
    std::snprintf(b, sizeof(b), "0x%016llX", static_cast<unsigned long long>(v));
    return b;
}

// Returns true when the task was submitted and pinned. reason says why not otherwise;
// a reason starting with "no_tls_prog" or "no_task_token" is worth retrying next tick
// (scarlett_runtime.cpp is_transient_task_token_reason, lines 3356-3363).
bool submit_object_create(uint64_t model64, vise::Vec3 pos, bool dynamic, AsyncTask& out, std::string& reason) {
    out = {};
    reason.clear();
    const uintptr_t base = game_image_base();
    if (base == 0u) {
        reason = "no_img_base (not game_scarlett_master.exe 1.0.2.1?)";
        return false;
    }
    if (!is_exec_rva(kRvaTaskPin) || !is_exec_rva(kRvaTaskUnpin)) {
        reason = "pin_rva_not_exec";
        return false;
    }
    int32_t slot = -1;
    uintptr_t prog = 0u;
    uint32_t ranges = 0u;
    const uint32_t token = find_script_task_token_diag(base, kObjectTaskTypeHash, slot, prog, ranges);
    if (token == 0u) {
        if (prog == 0u) {
            reason = "no_tls_prog";
        } else {
            char b[96]{};
            std::snprintf(b, sizeof(b), "no_task_token(slot=%d,prog=0x%llX,ranges=%u)",
                          static_cast<int>(slot), static_cast<unsigned long long>(prog),
                          static_cast<unsigned>(ranges));
            reason = b;
        }
        return false;
    }

    // {model64, pos_lo, pos_hi, 0 (bNet), 1 (bHost), 0 (unread), dynamic, force_object, flags, 0, obj_token}
    vise::NativeCall nc{};
    nc.push_u64(model64);
    nc.push_vec3(pos);
    nc.push_u64(0u);
    nc.push_u64(1u);
    nc.push_u64(0u);
    nc.push_u64(dynamic ? 1u : 0u);
    nc.push_u64(0u); // force_object = false (as vise-menu's Object Spawner, trainer.cpp ~16098)
    nc.push_u64(0u); // flags = 0 (as vise-menu)
    nc.push_u64(0u);
    nc.push_u64(static_cast<uint64_t>(token));
    if (!call_native(hash::CREATE_OBJECT_11, nc)) {
        reason = "native_call_failed";
        return false;
    }
    const uintptr_t task = static_cast<uintptr_t>(nc.return_u64());
    if (task < 0x10000u || !is_readable_region(task, 0x40u)) {
        reason = "bad_task_ptr(" + hex64(task) + ")";
        return false;
    }
    if (!seh_pin_task(base, out.holder, task)) {
        reason = "pin_failed";
        return false;
    }
    const uint32_t strong = static_cast<uint32_t>(out.holder[0]);
    if (strong == 0u) {
        // vise-menu returns here without unpinning too (scarlett_runtime.cpp lines 3508-3512).
        out = {};
        reason = "zero_strong_handle";
        return false;
    }
    out.active = true;
    out.strong_handle = strong;
    out.tls_slot = (slot >= 0) ? slot : g_cached_tls_slot.load(std::memory_order_acquire);
    out.frames_polled = 0;
    out.max_frames = 300;
    return true;
}

// 0 = still running, 1 = done (handle set), -1 = refused / failed / timed out.
int poll_object_task(AsyncTask& task, vise::NativeHandle& out_handle, std::string& reason) {
    out_handle = {};
    if (!task.active) {
        reason = "task_not_active";
        return -1;
    }
    const uintptr_t base = game_image_base();
    if (base == 0u || !is_exec_rva(kRvaTaskUnpin)) {
        task.active = false;
        reason = "no_img_base";
        return -1;
    }
    const uintptr_t at = resolve_strong_handle(task.tls_slot, task.strong_handle);
    uint64_t q[8]{};
    if (at >= 0x10000u && safe_read_bytes(at, q, sizeof(q))) {
        const uint32_t status = static_cast<uint32_t>((q[2] >> 16u) & 0xFFu);
        if (status >= 5u) {
            const uint64_t err = q[4];
            const vise::NativeHandle spawned{q[5], q[6]};
            (void)seh_unpin_task(base, task.holder);
            task.active = false;
            if (status != 5u || err != 0u) {
                char b[64]{};
                std::snprintf(b, sizeof(b), "refused(status=%u,err=0x%llX)", status,
                              static_cast<unsigned long long>(err));
                reason = b;
                return -1;
            }
            out_handle = spawned;
            if (!out_handle.valid()) {
                reason = "done_but_empty_handle";
                return -1;
            }
            return 1;
        }
    }
    ++task.frames_polled;
    if (task.frames_polled >= task.max_frames) {
        // Never unpin a still-running task (releasing an in-flight task corrupts the script heap).
        task.active = false;
        reason = "timeout_after_300_ticks (task left pinned on purpose)";
        return -1;
    }
    return 0;
}

// ---------------------------------------------------------------------------
// Typed native helpers
// ---------------------------------------------------------------------------
bool entity_exists(vise::NativeHandle h) {
    if (!h.valid()) return false;
    vise::NativeCall nc{};
    nc.push_handle(h);
    return call_native(hash::DOES_ENTITY_EXIST, nc) && nc.return_bool();
}

void request_model(uint64_t model) {
    vise::NativeCall nc{};
    nc.push_u64(model);
    (void)call_native(hash::REQUEST_MODEL, nc);
}

bool has_model_loaded(uint64_t model) {
    vise::NativeCall nc{};
    nc.push_u64(model);
    return call_native(hash::HAS_MODEL_LOADED, nc) && nc.return_bool();
}

void release_model(uint64_t model) {
    vise::NativeCall nc{};
    nc.push_u64(model);
    (void)call_native(hash::SET_MODEL_AS_NO_LONGER_NEEDED, nc);
}

void request_collision(vise::Vec3 p) {
    vise::NativeCall nc{};
    nc.push_vec3(p);
    (void)call_native(hash::REQUEST_COLLISION_AT_COORD, nc);
}

void set_mission(vise::NativeHandle h) {
    vise::NativeCall nc{};
    nc.push_handle(h);
    nc.push_bool(true);
    nc.push_bool(true);
    (void)call_native(hash::SET_ENTITY_AS_MISSION_ENTITY, nc);
}

void set_heading(vise::NativeHandle h, float rad) {
    vise::NativeCall nc{};
    nc.push_handle(h);
    nc.push_f32(rad);
    (void)call_native(hash::SET_ENTITY_HEADING, nc);
}

float get_heading(vise::NativeHandle h) {
    vise::NativeCall nc{};
    nc.push_handle(h);
    if (!call_native(hash::GET_ENTITY_HEADING, nc)) return std::nanf("");
    return nc.return_f32();
}

vise::Vec3 get_coords(vise::NativeHandle h) {
    vise::NativeCall nc{};
    nc.push_handle(h);
    nc.push_bool(false);
    if (!call_native(hash::GET_ENTITY_COORDS, nc)) return {std::nanf(""), std::nanf(""), std::nanf("")};
    return nc.return_vec3();
}

bool place_on_ground(vise::NativeHandle h) {
    vise::NativeCall nc{};
    nc.push_handle(h);
    nc.push_bool(true);  // same arguments as vise-menu's spawner (trainer.cpp advance_object_spawn)
    nc.push_bool(false);
    return call_native(hash::PLACE_OBJECT_ON_GROUND_PROPERLY, nc) && nc.return_bool();
}

// Same call vise-menu makes when it rotates a spawned object (trainer.cpp around line 16346).
void set_rotation(vise::NativeHandle h, vise::Vec3 rot) {
    vise::NativeCall nc{};
    nc.push_handle(h);
    nc.push_vec3(rot);
    nc.push_i32(2);
    nc.push_bool(true);
    (void)call_native(hash::SET_ENTITY_ROTATION, nc);
}

vise::Vec3 get_rotation(vise::NativeHandle h) {
    vise::NativeCall nc{};
    nc.push_handle(h);
    nc.push_i32(2);
    if (!call_native(hash::GET_ENTITY_ROTATION, nc)) return {std::nanf(""), std::nanf(""), std::nanf("")};
    return nc.return_vec3();
}

// Box around the model, relative to its origin. False if the call failed or gave nothing usable.
bool model_dimensions(uint64_t model, vise::Vec3& mn, vise::Vec3& mx) {
    AlignedVec3 a{}, b{};
    vise::NativeCall nc{};
    nc.push_u64(model);
    nc.push_u64(static_cast<uint64_t>(reinterpret_cast<uintptr_t>(&a)));
    nc.push_u64(static_cast<uint64_t>(reinterpret_cast<uintptr_t>(&b)));
    if (!call_native(hash::GET_MODEL_DIMENSIONS, nc)) return false;
    mn = {a.x, a.y, a.z};
    mx = {b.x, b.y, b.z};
    const bool finite = std::isfinite(a.x) && std::isfinite(a.y) && std::isfinite(a.z) && std::isfinite(b.x) &&
                        std::isfinite(b.y) && std::isfinite(b.z);
    return finite && (b.x > a.x || b.y > a.y || b.z > a.z);
}

bool model_valid(uint64_t model) {
    vise::NativeCall nc{};
    nc.push_u64(model);
    return call_native(hash::IS_MODEL_VALID, nc) && nc.return_bool();
}

void set_scale(vise::NativeHandle h, float scale) {
    vise::NativeCall nc{};
    nc.push_handle(h);
    nc.push_f32(scale);
    (void)call_native(hash::SET_OBJECT_SCALE_GUESS, nc);
}

// Ask the game to keep the object in one piece: no breaking, no fragment damage, and rejoin any piece
// that already came off. Whether this holds a piece on through a resize is not known yet.
void keep_whole(vise::NativeHandle h) {
    {
        vise::NativeCall nc{};
        nc.push_handle(h);
        nc.push_bool(true);
        (void)call_native(hash::SET_DISABLE_BREAKING, nc);
    }
    {
        vise::NativeCall nc{};
        nc.push_handle(h);
        nc.push_bool(true);
        (void)call_native(hash::SET_DISABLE_FRAG_DAMAGE, nc);
    }
    {
        vise::NativeCall nc{};
        nc.push_handle(h);
        (void)call_native(hash::FIX_OBJECT_FRAGMENT, nc);
    }
}

void hide(vise::NativeHandle h) {
    {
        vise::NativeCall nc{};
        nc.push_handle(h);
        nc.push_bool(false);
        (void)call_native(hash::SET_ENTITY_VISIBLE, nc);
    }
    {
        vise::NativeCall nc{};
        nc.push_handle(h);
        nc.push_bool(false);
        nc.push_bool(false);
        nc.push_bool(false);
        (void)call_native(hash::SET_ENTITY_COLLISION, nc);
    }
}

vise::NativeHandle closest_object(vise::Vec3 at, float radius, uint64_t model, bool mission) {
    vise::NativeCall nc{};
    nc.push_vec3(at);
    nc.push_f32(radius);
    nc.push_u64(model);
    nc.push_u64(0u); // unread padding cell (vise-menu natives.hpp line 266)
    nc.push_bool(mission);
    if (!call_native(hash::GET_CLOSEST_OBJECT_OF_TYPE, nc)) return {};
    return nc.return_handle();
}

void set_coords(vise::NativeHandle h, vise::Vec3 p) {
    vise::NativeCall nc{};
    nc.push_handle(h);
    nc.push_vec3(p);
    nc.push_bool(false); // same arguments as vise-menu (trainer.cpp line 780)
    nc.push_bool(false);
    nc.push_bool(false);
    nc.push_f32(0.0f);
    (void)call_native(hash::SET_ENTITY_COORDS_NO_OFFSET, nc);
}

uint64_t entity_model(vise::NativeHandle h) {
    vise::NativeCall nc{};
    nc.push_handle(h);
    if (!call_native(hash::GET_ENTITY_MODEL, nc)) return 0u;
    return nc.return_u64();
}

bool is_attached(vise::NativeHandle h) {
    vise::NativeCall nc{};
    nc.push_handle(h);
    return call_native(hash::IS_ENTITY_ATTACHED, nc) && nc.return_bool();
}

vise::NativeHandle attached_to(vise::NativeHandle h) {
    vise::NativeCall nc{};
    nc.push_handle(h);
    if (!call_native(hash::GET_ENTITY_ATTACHED_TO, nc)) return {};
    return nc.return_handle();
}

void freeze(vise::NativeHandle h, bool on) {
    vise::NativeCall nc{};
    nc.push_handle(h);
    nc.push_bool(on);
    (void)call_native(hash::FREEZE_ENTITY_POSITION, nc);
}

void collision_on(vise::NativeHandle h) {
    vise::NativeCall nc{};
    nc.push_handle(h);
    nc.push_bool(true);
    nc.push_bool(true);
    nc.push_bool(false);
    (void)call_native(hash::SET_ENTITY_COLLISION, nc);
}

// Same steps as vise-menu (trainer.cpp around 16411 and 16430): claim it as a mission entity again,
// DELETE_OBJECT, then DELETE_ENTITY_DEFERRED if it still exists. The deferred one removes the object
// later, not on the spot (docs/re-deep/ped-spawning-population-1.0.2.1.md line 121), so whether it
// is really gone is checked again a second later (see g_pending_gone).
// Returns whether the object was already gone right after DELETE_OBJECT.
bool delete_object(vise::NativeHandle h) {
    if (!h.valid()) return true;
    set_mission(h);
    AlignedHandle aligned{h.lo, h.hi};
    vise::NativeCall nc{};
    nc.push_u64(static_cast<uint64_t>(reinterpret_cast<uintptr_t>(&aligned)));
    (void)call_native(hash::DELETE_OBJECT, nc);
    if (!entity_exists(h)) return true;
    vise::NativeCall nc2{};
    nc2.push_handle(h);
    (void)call_native(hash::DELETE_ENTITY_DEFERRED, nc2);
    return false;
}

// ---------------------------------------------------------------------------
// Tiny flat-JSON reader for the payloads our own Luau script sends
// ---------------------------------------------------------------------------
struct JsonValue {
    enum Kind { Missing, String, Number, Bool, Null } kind = Missing;
    std::string str;
    double num = 0.0;
    bool b = false;
};

void skip_ws(std::string_view s, size_t& i) {
    while (i < s.size() && (s[i] == ' ' || s[i] == '\t' || s[i] == '\n' || s[i] == '\r')) ++i;
}

bool read_string(std::string_view s, size_t& i, std::string& out) {
    if (i >= s.size() || s[i] != '"') return false;
    ++i;
    out.clear();
    while (i < s.size() && s[i] != '"') {
        if (s[i] == '\\' && i + 1 < s.size()) {
            ++i;
            const char c = s[i];
            if (c == 'n') out.push_back('\n');
            else if (c == 't') out.push_back('\t');
            else if (c == 'u') { out.push_back('?'); i += 4; } // not needed for our payloads
            else out.push_back(c);
            ++i;
        } else {
            out.push_back(s[i++]);
        }
    }
    if (i >= s.size()) return false;
    ++i;
    return true;
}

// Returns the value for key at the top level of a flat object.
JsonValue json_get(std::string_view s, std::string_view key) {
    JsonValue v;
    size_t i = 0;
    skip_ws(s, i);
    if (i >= s.size() || s[i] != '{') return v;
    ++i;
    std::string k;
    while (i < s.size()) {
        skip_ws(s, i);
        if (i < s.size() && s[i] == '}') break;
        if (!read_string(s, i, k)) return JsonValue{};
        skip_ws(s, i);
        if (i >= s.size() || s[i] != ':') return JsonValue{};
        ++i;
        skip_ws(s, i);
        JsonValue cur;
        if (i < s.size() && s[i] == '"') {
            cur.kind = JsonValue::String;
            if (!read_string(s, i, cur.str)) return JsonValue{};
        } else if (s.substr(i, 4) == "true") {
            cur.kind = JsonValue::Bool; cur.b = true; i += 4;
        } else if (s.substr(i, 5) == "false") {
            cur.kind = JsonValue::Bool; cur.b = false; i += 5;
        } else if (s.substr(i, 4) == "null") {
            cur.kind = JsonValue::Null; i += 4;
        } else {
            const std::string rest(s.substr(i, std::min<size_t>(64, s.size() - i)));
            char* end = nullptr;
            cur.num = std::strtod(rest.c_str(), &end);
            if (end == rest.c_str()) return JsonValue{}; // nested objects/arrays are not expected
            cur.kind = JsonValue::Number;
            i += static_cast<size_t>(end - rest.c_str());
        }
        if (k == key) return cur;
        skip_ws(s, i);
        if (i < s.size() && s[i] == ',') ++i;
    }
    return v;
}

std::string json_escape(const std::string& in) {
    std::string out;
    for (char c : in) {
        if (c == '"' || c == '\\') { out.push_back('\\'); out.push_back(c); }
        else if (static_cast<unsigned char>(c) < 0x20) out.push_back(' ');
        else out.push_back(c);
    }
    return out;
}

std::string handle_hex(vise::NativeHandle h) {
    unsigned char bytes[16]{};
    std::memcpy(bytes, &h.lo, 8);
    std::memcpy(bytes + 8, &h.hi, 8);
    std::string out;
    char b[3]{};
    for (unsigned char c : bytes) {
        std::snprintf(b, sizeof(b), "%02X", c);
        out += b;
    }
    return out;
}

bool parse_model(const std::string& text, uint64_t& out) {
    out = 0u;
    if (text.size() < 3 || text[0] != '0' || (text[1] != 'x' && text[1] != 'X')) return false;
    char* end = nullptr;
    const unsigned long long v = std::strtoull(text.c_str() + 2, &end, 16);
    if (end == nullptr || *end != '\0' || v == 0ull) return false;
    out = static_cast<uint64_t>(v);
    return true;
}

// ---------------------------------------------------------------------------
// Requests and owned objects
// ---------------------------------------------------------------------------
struct SpawnRequest {
    std::string id;
    uint64_t model = 0u;
    vise::Vec3 pos{};
    float heading = 0.0f;
    float pitch = 0.0f; // radians, about the object's side axis
    float roll = 0.0f;  // radians, about the object's front axis (pi = upside down)
    bool z_is_top = false; // pos.z is where the object's highest point should end up
    bool z_is_bottom = false; // pos.z is where the object's lowest point should end up (after pitch and roll)
    float scale = 1.0f;    // 1 = leave the size alone
    bool ground = true;
    bool freeze = true;
    bool dynamic = false;
    bool keep_whole = true; // false lets breakable pieces come off (needed to grab the wire bin)
    float fit_long = 0.0f;  // > 0: pick the scale so the longer side (width or depth) is this many metres
};

// Take a piece that broke off one of our objects, and make it an object of its own.
struct GrabRequest {
    std::string id;     // name for the piece once we have it
    std::string from;   // our object it broke off
    vise::Vec3 pos{};   // where its bottom should go (z = bottom height)
    float ground = 0.0f; // ground height there, to work out how high its origin sits
    float heading = 0.0f;
    float scale = 1.0f;
    bool delete_from = true;
    bool break_first = false; // break every part off "from" before looking (JSON "break")
};

struct Request {
    enum Kind { Hello, Spawn, Delete, Clear, Check, Grab, Who, Give } kind = Hello;
    SpawnRequest spawn;
    std::string id;
    GrabRequest grab;
};

struct Owned {
    vise::NativeHandle handle{};
    SpawnRequest asked;
};

enum class Phase { Idle, WaitingModel, WaitingEntity };

struct Active {
    Phase phase = Phase::Idle;
    SpawnRequest req;
    AsyncTask task;
    double elapsed = 0.0;
    int submit_retries = 0;
    bool logged_model_wait = false;
    vise::Vec3 create_pos{}; // where the object's origin should end up (differs from req.pos with z_is_top/bottom)
    float model_min_z = 0.0f; // lowest point of the model's size box, before any turn
};

std::mutex g_mutex;
std::deque<Request> g_inbox; // filled by event callbacks, drained on our tick
std::map<std::string, Owned> g_owned;
std::deque<SpawnRequest> g_spawn_queue;
Active g_active;
// Tasks that timed out while still running stay pinned forever (as in vise-menu);
// counting them makes a leak visible in the log.
int g_abandoned_tasks = 0;

// Objects whose delete was deferred: checked again after a second, so the log says if any were left.
struct PendingGone {
    std::string id;
    vise::NativeHandle handle{};
    double wait = 0.0;
    int tries = 0;
};
std::vector<PendingGone> g_pending_gone;

// Model name check: one model at a time, only while no spawn is running (both load and release models).
struct CheckItem {
    std::string name;
    uint64_t model = 0u;
};
std::deque<CheckItem> g_check_queue;
struct ActiveCheck {
    bool on = false;
    CheckItem item;
    double elapsed = 0.0;
};
ActiveCheck g_check;
int g_check_found = 0, g_check_done = 0;

void report_check(const CheckItem& c, const char* what) {
    log_line(VISE_LOG_INFO, "name check: " + c.name + " " + hex64(c.model) + " " + what);
}

void step_check(double dt) {
    if (g_check.on) {
        g_check.elapsed += dt;
        if (!has_model_loaded(g_check.item.model)) {
            if (g_check.elapsed < 5.0) return;
            report_check(g_check.item, "EXISTS, but did not load within 5 s (size unknown)");
        } else {
            vise::Vec3 mn{}, mx{};
            char b[200]{};
            if (model_dimensions(g_check.item.model, mn, mx)) {
                std::snprintf(b, sizeof(b), "EXISTS, size %.2f x %.2f x %.2f m (w x d x h), bottom %.2f top %.2f",
                              mx.x - mn.x, mx.y - mn.y, mx.z - mn.z, mn.z, mx.z);
            } else {
                std::snprintf(b, sizeof(b), "EXISTS, size unknown");
            }
            report_check(g_check.item, b);
        }
        release_model(g_check.item.model);
        ++g_check_found;
        g_check = {};
        return;
    }
    if (g_check_queue.empty() || g_active.phase != Phase::Idle) return;
    const CheckItem c = g_check_queue.front();
    g_check_queue.pop_front();
    ++g_check_done;
    if (!model_valid(c.model)) {
        report_check(c, "no such model");
    } else {
        request_model(c.model);
        g_check.on = true;
        g_check.item = c;
        g_check.elapsed = 0.0;
    }
    if (g_check_queue.empty() && !g_check.on) {
        log_line(VISE_LOG_INFO, "name check finished: " + std::to_string(g_check_found) + " of " +
                                    std::to_string(g_check_done) + " names exist");
    }
}

bool same_spot(const SpawnRequest& a, const SpawnRequest& b) {
    return a.model == b.model && std::fabs(a.pos.x - b.pos.x) < 0.05f &&
           std::fabs(a.pos.y - b.pos.y) < 0.05f && std::fabs(a.pos.z - b.pos.z) < 0.05f &&
           std::fabs(a.heading - b.heading) < 0.01f && std::fabs(a.pitch - b.pitch) < 0.01f &&
           std::fabs(a.roll - b.roll) < 0.01f && a.z_is_top == b.z_is_top && a.z_is_bottom == b.z_is_bottom &&
           std::fabs(a.scale - b.scale) < 0.001f && a.ground == b.ground &&
           a.freeze == b.freeze && a.dynamic == b.dynamic && a.keep_whole == b.keep_whole;
}

void send_result(const std::string& id, bool ok, bool kept, const std::string& reason,
                 vise::NativeHandle h, vise::Vec3 at, float heading) {
    char nums[160]{};
    std::snprintf(nums, sizeof(nums), "\"x\":%.3f,\"y\":%.3f,\"z\":%.3f,\"heading\":%.4f",
                  std::isfinite(at.x) ? at.x : 0.0f, std::isfinite(at.y) ? at.y : 0.0f,
                  std::isfinite(at.z) ? at.z : 0.0f, std::isfinite(heading) ? heading : 0.0f);
    std::string json = "{\"id\":\"" + json_escape(id) + "\",\"ok\":" + (ok ? "true" : "false") +
                       ",\"kept\":" + (kept ? "true" : "false") + ",\"reason\":\"" + json_escape(reason) +
                       "\",\"handle\":\"" + (ok ? handle_hex(h) : std::string()) + "\"," + nums + "}";
    emit("discgolf:obj_result", json);
}

void delete_owned(const std::string& id, const char* why) {
    auto it = g_owned.find(id);
    if (it == g_owned.end()) return;
    const bool existed = entity_exists(it->second.handle);
    const bool gone_now = !existed || delete_object(it->second.handle);
    log_line(VISE_LOG_INFO, "removed " + id + " (" + why + "): existed=" + (existed ? "yes" : "no") +
                                (gone_now ? ", gone right away" : ", delete deferred; checking again in 1 s"));
    if (!gone_now) g_pending_gone.push_back(PendingGone{id, it->second.handle, 0.0, 0});
    g_owned.erase(it);
    emit("discgolf:obj_deleted", "{\"id\":\"" + json_escape(id) + "\"}");
}

void finish_active(bool ok, const std::string& reason, vise::NativeHandle h) {
    const SpawnRequest req = g_active.req;
    const vise::Vec3 wanted = g_active.create_pos; // where the origin should be
    release_model(req.model);
    g_active = {};
    if (!ok) {
        log_line(VISE_LOG_WARN, "spawn " + req.id + " failed: " + reason);
        send_result(req.id, false, false, reason, {}, req.pos, req.heading);
        return;
    }
    set_mission(h);
    if (req.keep_whole) keep_whole(h);
    set_heading(h, req.heading);
    bool grounded = false;
    if (req.ground) grounded = place_on_ground(h);
    const bool rotated = req.pitch != 0.0f || req.roll != 0.0f;
    if (rotated) set_rotation(h, {req.pitch, req.roll, req.heading});
    if (req.scale != 1.0f) {
        // Uniform resize. Mike confirmed in game that x0.5 gives a half-size barrier (2026-12-13).
        set_scale(h, req.scale);
        char sb[160]{};
        std::snprintf(sb, sizeof(sb), "scale for %s: x%.2f", req.id.c_str(), req.scale);
        log_line(VISE_LOG_INFO, sb);
    }
    if (rotated) {
        // Read back after the resize, so we also see if resizing undoes the turn.
        const vise::Vec3 r = get_rotation(h);
        char rb[220]{};
        std::snprintf(rb, sizeof(rb),
                      "rotation for %s: asked pitch %.3f roll %.3f heading %.3f, got %.3f %.3f %.3f (read after resize)",
                      req.id.c_str(), req.pitch, req.roll, req.heading, r.x, r.y, r.z);
        log_line(VISE_LOG_INFO, rb);
    }
    const float heading_after_ground = get_heading(h);
    if (!req.ground) {
        // Check the height and put it right if the game moved it (see the create call above).
        const vise::Vec3 now = get_coords(h);
        if (std::isfinite(now.z) && std::fabs(now.z - wanted.z) > 0.03f) {
            set_coords(h, {now.x, now.y, wanted.z});
            const vise::Vec3 fixed = get_coords(h);
            char hb[220]{};
            std::snprintf(hb, sizeof(hb), "height for %s: origin was at z %.2f, wanted %.2f, moved it; now %.2f",
                          req.id.c_str(), now.z, wanted.z, fixed.z);
            log_line(VISE_LOG_INFO, hb);
        }
    }
    if (req.freeze) freeze(h, true);
    collision_on(h);
    if (req.scale != 1.0f && req.keep_whole) keep_whole(h); // again after the resize, in case that split it
    const vise::Vec3 at = get_coords(h);
    char b[320]{};
    std::snprintf(b, sizeof(b),
                  "spawned %s model %s handle %s at %.2f, %.2f, %.2f (asked z %.2f); heading asked %.3f got %.3f; "
                  "on_ground=%s frozen=%s",
                  req.id.c_str(), hex64(req.model).c_str(), handle_hex(h).c_str(), at.x, at.y, at.z, req.pos.z,
                  req.heading, heading_after_ground, req.ground ? (grounded ? "yes" : "FAILED") : "not asked",
                  req.freeze ? "yes" : "no");
    log_line(VISE_LOG_INFO, b);
    g_owned[req.id] = Owned{h, req};
    send_result(req.id, true, false, req.ground && !grounded ? "ground_place_failed" : "", h, at,
                heading_after_ground);
}

void start_spawn(const SpawnRequest& req) {
    // Same object already standing where it was asked: keep it.
    auto it = g_owned.find(req.id);
    if (it != g_owned.end()) {
        if (same_spot(it->second.asked, req) && entity_exists(it->second.handle)) {
            send_result(req.id, true, true, "", it->second.handle, get_coords(it->second.handle),
                        get_heading(it->second.handle));
            return;
        }
        delete_owned(req.id, "replaced");
    }
    g_active = {};
    g_active.phase = Phase::WaitingModel;
    g_active.req = req;
    request_model(req.model);
    request_collision(req.pos);
    char b[200]{};
    std::snprintf(b, sizeof(b), "spawn %s: requested model %s at %.2f, %.2f, %.2f heading %.3f",
                  req.id.c_str(), hex64(req.model).c_str(), req.pos.x, req.pos.y, req.pos.z, req.heading);
    log_line(VISE_LOG_INFO, b);
}

void step_active(double dt) {
    if (g_active.phase == Phase::Idle) return;
    g_active.elapsed += dt;

    if (g_active.phase == Phase::WaitingModel) {
        if (!has_model_loaded(g_active.req.model)) {
            if (g_active.elapsed > 12.0) {
                // vise-menu gives up after 12 s too (trainer.cpp advance_object_spawn).
                finish_active(false, "model_not_loaded_after_12s (is the code an object model?)", {});
            } else if (!g_active.logged_model_wait && g_active.elapsed > 2.0) {
                g_active.logged_model_wait = true;
                log_line(VISE_LOG_INFO, "spawn " + g_active.req.id + ": still loading the model");
            }
            return;
        }
        if (g_active.submit_retries == 0) {
            // Log the model's size once per spawn, and work out the create height for "z_is_top".
            g_active.create_pos = g_active.req.pos;
            vise::Vec3 mn{}, mx{};
            const bool dims = model_dimensions(g_active.req.model, mn, mx);
            if (dims) g_active.model_min_z = mn.z;
            char db[260]{};
            if (dims) {
                std::snprintf(db, sizeof(db),
                              "model %s size: min %.3f, %.3f, %.3f  max %.3f, %.3f, %.3f  (%.2f x %.2f x %.2f m)",
                              hex64(g_active.req.model).c_str(), mn.x, mn.y, mn.z, mx.x, mx.y, mx.z, mx.x - mn.x,
                              mx.y - mn.y, mx.z - mn.z);
            } else {
                std::snprintf(db, sizeof(db), "model %s size: GET_MODEL_DIMENSIONS gave nothing usable",
                              hex64(g_active.req.model).c_str());
            }
            log_line(VISE_LOG_INFO, db);
            if (g_active.req.fit_long > 0.0f && dims) {
                const float longest = std::max(mx.x - mn.x, mx.y - mn.y);
                if (longest > 0.01f) {
                    g_active.req.scale = std::clamp(g_active.req.fit_long / longest, 0.05f, 20.0f);
                    char fb[200]{};
                    std::snprintf(fb, sizeof(fb), "spawn %s: longer side %.2f m, so scale x%.2f to make it %.2f m",
                                  g_active.req.id.c_str(), longest, g_active.req.scale, g_active.req.fit_long);
                    log_line(VISE_LOG_INFO, fb);
                }
            }
            if (g_active.req.z_is_top || g_active.req.z_is_bottom) {
                if (!dims) {
                    finish_active(false, "no_model_size (needed to sink it)", {});
                    return;
                }
                // Highest point of the box after pitch and roll (heading doesn't change heights).
                // Exact when only one of pitch and roll is used, or both are 0 or pi.
                const float sr = std::sin(g_active.req.roll), cr = std::cos(g_active.req.roll);
                const float sp = std::sin(g_active.req.pitch), cp = std::cos(g_active.req.pitch);
                float top = -1e30f, low = 1e30f;
                for (int i = 0; i < 8; ++i) {
                    const float x = (i & 1) ? mx.x : mn.x;
                    const float y = (i & 2) ? mx.y : mn.y;
                    const float z = (i & 4) ? mx.z : mn.z;
                    const float z1 = -x * sr + z * cr;   // roll about the front (y) axis
                    const float z2 = y * sp + z1 * cp;   // then pitch about the side (x) axis
                    top = std::max(top, z2);
                    low = std::min(low, z2);
                }
                // A resized object grows or shrinks around its origin (assumed, not verified), so the
                // highest point moves by the same factor.
                top *= g_active.req.scale;
                low *= g_active.req.scale;
                const bool want_top = g_active.req.z_is_top;
                const float edge = want_top ? top : low;
                g_active.create_pos.z = g_active.req.pos.z - edge;
                char tb[240]{};
                std::snprintf(tb, sizeof(tb), "spawn %s: %s wanted at z %.2f, %s point is %.3f from the origin "
                              "(at x%.2f size, after pitch %.3f and roll %.3f), so creating at z %.2f",
                              g_active.req.id.c_str(), want_top ? "top" : "bottom", g_active.req.pos.z,
                              want_top ? "highest" : "lowest", edge, g_active.req.scale, g_active.req.pitch,
                              g_active.req.roll, g_active.create_pos.z);
                log_line(VISE_LOG_INFO, tb);
            }
        }
        std::string reason;
        // The create call puts the model's lowest point (its size box, before any turn) at the z it is
        // given, not its origin. Every spawn in Mike's logs (2026-12-13) came back higher by minus that
        // lowest point: concrete slab +0.49 (min z -0.490), sign post +0.24 (-0.231), tables +0.00 (0.000).
        // So ask for origin z + min z, and the origin lands where we want it.
        vise::Vec3 submit_pos = g_active.create_pos;
        submit_pos.z += g_active.model_min_z;
        if (g_active.submit_retries == 0 && std::fabs(g_active.model_min_z) > 0.005f) {
            char cb[220]{};
            std::snprintf(cb, sizeof(cb), "spawn %s: origin wanted at z %.2f; the model's lowest point is %.3f, so "
                          "giving the create call z %.2f", g_active.req.id.c_str(), g_active.create_pos.z,
                          g_active.model_min_z, submit_pos.z);
            log_line(VISE_LOG_INFO, cb);
        }
        if (submit_object_create(g_active.req.model, submit_pos, g_active.req.dynamic, g_active.task,
                                 reason)) {
            log_line(VISE_LOG_INFO, "spawn " + g_active.req.id + ": model loaded, create task submitted and pinned (after " +
                                        std::to_string(g_active.submit_retries) + " token waits)");
            g_active.phase = Phase::WaitingEntity;
            g_active.elapsed = 0.0;
            return;
        }
        const bool transient = reason.rfind("no_tls_prog", 0) == 0 || reason.rfind("no_task_token", 0) == 0;
        // vise-menu gives up after 90 ticks (trainer.cpp kMaxTaskSubmitRetries), but Mike's second spawn
        // in a row needed more than that (vise.log 2026-12-13). Nothing is pinned yet while we wait,
        // so waiting longer is safe: up to 900 ticks, about 15 s.
        if (transient && g_active.submit_retries < 900) {
            ++g_active.submit_retries;
            if (g_active.submit_retries == 1 || g_active.submit_retries % 150 == 0) {
                log_line(VISE_LOG_INFO, "spawn " + g_active.req.id + ": waiting for a script task token (" + reason +
                                            "), try " + std::to_string(g_active.submit_retries));
            }
            return;
        }
        finish_active(false, "submit_failed: " + reason, {});
        return;
    }

    if (g_active.phase == Phase::WaitingEntity) {
        vise::NativeHandle h{};
        std::string reason;
        const int r = poll_object_task(g_active.task, h, reason);
        if (r == 0) return;
        if (r < 0) {
            if (reason.rfind("timeout", 0) == 0) ++g_abandoned_tasks;
            finish_active(false, reason, {});
            return;
        }
        if (!entity_exists(h)) {
            finish_active(false, "task_done_but_entity_missing", {});
            return;
        }
        log_line(VISE_LOG_INFO, "spawn " + g_active.req.id + ": task finished and unpinned");
        finish_active(true, "", h);
    }
}

// ---------------------------------------------------------------------------
// Grabbing a piece that broke off (discgolf:piece_grab)
// ---------------------------------------------------------------------------
// Mike's basket test (2026-12-13) left the wire bin of 0x90985F3AA7604586 on the ground beside the
// resized wooden bin, at full size. If that loose piece is an object of its own, we can look it up by
// model near the wooden bin, move it, resize it, freeze it, and hide or remove the wooden bin.
// None of this is verified yet; every step is logged.
struct ActiveGrab {
    GrabRequest req;
    std::string remove_mode;   // "hide", "hide_then_delete", or "keep"
    double elapsed = 0.0;      // since asked
    double since_parent = -1.0; // since the object it breaks off was there
    double search_wait = 0.0;
    vise::NativeHandle piece{};
    double since_found = -1.0;
    vise::NativeHandle parent{};
    double since_placed = -1.0;
    bool parent_deleted = false;
    std::vector<std::string> seen; // handles the search came across, for the log
};
std::vector<ActiveGrab> g_grabs;

std::string owned_name(vise::NativeHandle h) {
    for (const auto& kv : g_owned) {
        if (kv.second.handle == h) return kv.first;
    }
    return {};
}

float dist3(vise::Vec3 a, vise::Vec3 b) {
    const float dx = a.x - b.x, dy = a.y - b.y, dz = a.z - b.z;
    return std::sqrt(dx * dx + dy * dy + dz * dz);
}

vise::NativeHandle find_piece(ActiveGrab& g, vise::NativeHandle parent, vise::Vec3 pc, uint64_t model) {
    // The closest-object call gives one answer, and the wooden bin itself is usually the closest, so ask
    // from the bin and from 8 spots round it, at its height and just above the ground.
    const float heights[2] = {pc.z, g.req.ground + 0.2f};
    for (float hz : heights) {
        for (int k = 0; k < 9; ++k) {
            const float a = static_cast<float>(k) * 0.785398f;
            const vise::Vec3 q = k == 0 ? vise::Vec3{pc.x, pc.y, hz}
                                        : vise::Vec3{pc.x + std::cos(a), pc.y + std::sin(a), hz};
            for (int m = 0; m < 2; ++m) {
                const vise::NativeHandle h = closest_object(q, 3.0f, model, m == 1);
                if (!h.valid() || !entity_exists(h)) continue;
                const std::string hx = handle_hex(h);
                const vise::Vec3 at = get_coords(h);
                const std::string ours = owned_name(h);
                if (std::find(g.seen.begin(), g.seen.end(), hx) == g.seen.end()) {
                    g.seen.push_back(hx);
                    char b[300]{};
                    std::snprintf(b, sizeof(b), "piece search for %s: found handle %s (%s) at %.2f, %.2f, %.2f, "
                                  "%.2f m from %s",
                                  g.req.id.c_str(), hx.c_str(), ours.empty() ? "not one of ours" : ours.c_str(),
                                  at.x, at.y, at.z, dist3(at, pc), g.req.from.c_str());
                    log_line(VISE_LOG_INFO, b);
                }
                if (h == parent || !ours.empty()) continue;
                if (dist3(at, pc) > 3.5f) continue; // a copy that was already in the world
                return h;
            }
        }
    }
    return {};
}

void grab_failed(ActiveGrab& g, const std::string& reason) {
    log_line(VISE_LOG_WARN, "piece grab " + g.req.id + " failed: " + reason + " (handles seen: " +
                                std::to_string(g.seen.size()) + ")");
    send_result(g.req.id, false, false, reason, {}, g.req.pos, g.req.heading);
}

// Returns false when this grab is finished (done or failed).
bool step_grab(ActiveGrab& g, double dt) {
    g.elapsed += dt;
    if (!g.piece.valid()) {
        auto it = g_owned.find(g.req.from);
        if (it == g_owned.end() || !entity_exists(it->second.handle)) {
            if (g.elapsed > 30.0) {
                grab_failed(g, "the object it should come off (" + g.req.from + ") never appeared");
                return false;
            }
            return true;
        }
        if (g.since_parent < 0.0) {
            g.since_parent = 0.0;
            if (g.req.break_first) {
                vise::NativeCall nc{};
                nc.push_handle(it->second.handle);
                const bool ok = call_native(hash::BREAK_ALL_OBJECT_FRAGMENT_BONES, nc);
                log_line(ok ? VISE_LOG_INFO : VISE_LOG_WARN,
                         "piece grab " + g.req.id + ": asked the game to break every part off " + g.req.from +
                             (ok ? " (call went through)" : " (call FAILED)"));
            }
            log_line(VISE_LOG_INFO, "piece grab " + g.req.id + ": looking for a loose piece of " + g.req.from);
        } else {
            g.since_parent += dt;
        }
        g.search_wait -= dt;
        if (g.search_wait > 0.0) return true;
        g.search_wait = 0.25;
        const vise::NativeHandle parent = it->second.handle;
        const vise::Vec3 pc = get_coords(parent);
        const vise::NativeHandle h = find_piece(g, parent, pc, it->second.asked.model);
        if (!h.valid()) {
            if (g.since_parent > 8.0) {
                grab_failed(g, "no_loose_piece (nothing but " + g.req.from +
                                   " itself, or copies further away, in 8 s)");
                return false;
            }
            return true;
        }
        g.piece = h;
        g.parent = parent;
        g.since_found = 0.0;
        const vise::Vec3 at = get_coords(h);
        const bool att = is_attached(h);
        const vise::NativeHandle to = att ? attached_to(h) : vise::NativeHandle{};
        char b[420]{};
        std::snprintf(b, sizeof(b),
                      "piece grab %s: FOUND a loose piece, handle %s, model %s, at %.2f, %.2f, %.2f; from %s it is "
                      "%.2f across, %.2f along, %.2f up/down (its own heading %.3f); attached=%s%s%s",
                      g.req.id.c_str(), handle_hex(h).c_str(), hex64(entity_model(h)).c_str(), at.x, at.y, at.z,
                      g.req.from.c_str(), at.x - pc.x, at.y - pc.y, at.z - pc.z, get_heading(h), att ? "yes" : "no",
                      att ? " to " : "", att ? handle_hex(to).c_str() : "");
        log_line(VISE_LOG_INFO, b);
        return true;
    }
    if (g.since_placed < 0.0) {
        g.since_found += dt;
        if (!entity_exists(g.piece)) {
            grab_failed(g, "the piece disappeared before it could be moved");
            return false;
        }
        if (g.since_found < 2.0) return true; // let it come to rest on the ground first
        const vise::Vec3 rest = get_coords(g.piece);
        const float origin_up = rest.z - g.req.ground; // how far its origin sits above its bottom, if upright
        const vise::Vec3 target{g.req.pos.x, g.req.pos.y, g.req.pos.z + origin_up * g.req.scale};
        set_mission(g.piece);
        set_coords(g.piece, target);
        set_heading(g.piece, g.req.heading);
        if (g.req.scale != 1.0f) set_scale(g.piece, g.req.scale);
        freeze(g.piece, true);
        collision_on(g.piece);
        const vise::Vec3 got = get_coords(g.piece);
        char b[400]{};
        std::snprintf(b, sizeof(b),
                      "piece grab %s: at rest at %.2f, %.2f, %.2f (origin %.2f m above the ground there); moved to "
                      "%.2f, %.2f, %.2f (asked %.2f, %.2f, %.2f), heading %.3f, scale x%.2f, frozen",
                      g.req.id.c_str(), rest.x, rest.y, rest.z, origin_up, got.x, got.y, got.z, target.x, target.y,
                      target.z, get_heading(g.piece), g.req.scale);
        log_line(VISE_LOG_INFO, b);
        if (g_owned.count(g.req.id) != 0u) delete_owned(g.req.id, "replaced");
        Owned o;
        o.handle = g.piece;
        o.asked.id = g.req.id;
        o.asked.model = entity_model(g.piece);
        o.asked.pos = target;
        o.asked.heading = g.req.heading;
        o.asked.scale = g.req.scale;
        o.asked.ground = false;
        o.asked.freeze = true;
        g_owned[g.req.id] = o;
        send_result(g.req.id, true, false, "", g.piece, got, g.req.heading);
        auto it = g_owned.find(g.req.from);
        if (g.remove_mode == "keep") {
            log_line(VISE_LOG_INFO, "piece grab " + g.req.id + ": left " + g.req.from + " as it is");
        } else if (it != g_owned.end() && it->second.handle == g.parent) {
            hide(g.parent);
            log_line(VISE_LOG_INFO, "piece grab " + g.req.id + ": hid " + g.req.from + " (no longer seen or solid)");
        }
        g.since_placed = 0.0;
        return true;
    }
    g.since_placed += dt;
    if (g.remove_mode == "hide_then_delete" && !g.parent_deleted && g.since_placed > 3.0) {
        g.parent_deleted = true;
        delete_owned(g.req.from, "its piece was taken");
        return true;
    }
    const double check_at = g.remove_mode == "hide_then_delete" ? 5.0 : 2.0;
    if (g.since_placed > check_at) {
        const bool alive = entity_exists(g.piece);
        const vise::Vec3 now = alive ? get_coords(g.piece) : vise::Vec3{};
        char b[260]{};
        std::snprintf(b, sizeof(b), "piece grab %s: check after %s: piece %s%s", g.req.id.c_str(),
                      g.parent_deleted ? "removing the wooden bin"
                      : g.remove_mode == "keep" ? "leaving the wooden bin" : "hiding the wooden bin",
                      alive ? "STILL THERE" : "GONE", alive ? "" : " (it went with the object it came off)");
        log_line(alive ? VISE_LOG_INFO : VISE_LOG_WARN, b);
        if (alive) {
            char c[160]{};
            std::snprintf(c, sizeof(c), "piece grab %s: now at %.2f, %.2f, %.2f", g.req.id.c_str(), now.x, now.y, now.z);
            log_line(VISE_LOG_INFO, c);
        }
        return false;
    }
    return true;
}

// discgolf:who - the script's F5 hit something; say whether it is one of ours or a piece of one.
void report_who(const std::string& hex) {
    vise::NativeHandle h{};
    if (hex.size() != 32u) {
        log_line(VISE_LOG_WARN, "F5 check: bad handle text '" + hex.substr(0, 40) + "'");
        return;
    }
    unsigned char bytes[16]{};
    for (size_t i = 0; i < 16u; ++i) {
        bytes[i] = static_cast<unsigned char>(std::strtoul(hex.substr(i * 2u, 2u).c_str(), nullptr, 16));
    }
    std::memcpy(&h.lo, bytes, 8);
    std::memcpy(&h.hi, bytes + 8, 8);
    if (!entity_exists(h)) {
        log_line(VISE_LOG_INFO, "F5 check: handle " + hex + " is not an entity that exists");
        return;
    }
    const std::string ours = owned_name(h);
    const vise::Vec3 at = get_coords(h);
    const bool att = is_attached(h);
    const vise::NativeHandle to = att ? attached_to(h) : vise::NativeHandle{};
    std::string nearest;
    float best = 1e30f;
    for (const auto& kv : g_owned) {
        if (kv.second.handle == h) continue;
        const float d = dist3(get_coords(kv.second.handle), at);
        if (d < best) {
            best = d;
            nearest = kv.first;
        }
    }
    char b[460]{};
    std::snprintf(b, sizeof(b),
                  "F5 check: handle %s, model %s, at %.2f, %.2f, %.2f: %s%s; attached=%s%s%s%s; nearest object of "
                  "ours: %s (%.2f m)",
                  hex.c_str(), hex64(entity_model(h)).c_str(), at.x, at.y, at.z,
                  ours.empty() ? "NOT one of ours" : "it is ours: ", ours.c_str(), att ? "yes" : "no",
                  att ? " to " : "", att ? handle_hex(to).c_str() : "",
                  (att && !owned_name(to).empty()) ? (" (" + owned_name(to) + ")").c_str() : "",
                  nearest.empty() ? "none" : nearest.c_str(), nearest.empty() ? 0.0f : best);
    log_line(VISE_LOG_INFO, b);
}


// ---------------------------------------------------------------------------
// Giving the player a weapon (discgolf:give_item). A port of vise-menu's Acquire / Equip Weapon:
// submit_give_item_task_impl and poll_async_entity_task (scarlett_runtime.cpp lines 3524-3667) and the
// pending-weapon steps in trainer.cpp (lines 4700-4790). Like the object create, the give returns a task
// that must be pinned until it finishes, which Luau can't do.
// ---------------------------------------------------------------------------
vise::NativeHandle player_ped() {
    vise::NativeCall nc{};
    if (!call_native(hash::PLAYER_PED_ID, nc)) return {};
    return nc.return_handle();
}

bool ped_has_weapon(vise::NativeHandle ped, uint32_t key) {
    vise::NativeCall a{};
    a.push_handle(ped);
    a.push_u64(key);
    a.push_i32(0);
    a.push_bool(false);
    if (call_native(hash::HAS_PED_GOT_WEAPON, a) && a.return_bool()) return true;
    vise::NativeCall b{};
    b.push_handle(ped);
    b.push_u64(key);
    return call_native(hash::IS_PED_CARRYING_WEAPON, b) && b.return_bool();
}

// Fills ammo and puts the weapon in his hand: the same calls, in the same order, as trainer.cpp lines 4763-4777.
void equip_weapon(vise::NativeHandle ped, uint32_t key) {
    vise::NativeCall at{};
    at.push_handle(ped);
    at.push_u64(key);
    const uint32_t ammo_type = call_native(hash::GET_PED_AMMO_TYPE_FROM_WEAPON, at)
                                   ? static_cast<uint32_t>(at.return_u64())
                                   : 0u;
    if (ammo_type != 0u) {
        alignas(16) int32_t max_ammo = 0;
        vise::NativeCall mx{};
        mx.push_handle(ped);
        mx.push_u64(static_cast<uint64_t>(reinterpret_cast<uintptr_t>(&max_ammo)));
        mx.push_u64(key);
        (void)call_native(hash::GET_MAX_AMMO, mx);
        if (max_ammo <= 0) max_ammo = 9999;
        vise::NativeCall sa{};
        sa.push_handle(ped);
        sa.push_u64(ammo_type);
        sa.push_i32(max_ammo);
        sa.push_u64(0u);
        (void)call_native(hash::SET_PED_AMMO_BY_TYPE, sa);
    }
    vise::NativeCall sc{};
    sc.push_handle(ped);
    sc.push_u64(key);
    sc.push_bool(true);
    sc.push_i32(0);
    sc.push_bool(false);
    sc.push_bool(false);
    sc.push_i32(4);
    (void)call_native(hash::SET_CURRENT_PED_WEAPON, sc);
    vise::NativeCall rf{};
    rf.push_handle(ped);
    (void)call_native(hash::REFILL_CURRENT_WEAPON_AMMO, rf);
}

// Returns true when the task was submitted and pinned. Same transient reasons as submit_object_create.
bool submit_give_item(vise::NativeHandle ped, uint32_t item, AsyncTask& out, std::string& reason) {
    out = {};
    reason.clear();
    const uintptr_t base = game_image_base();
    if (base == 0u) {
        reason = "no_img_base (not game_scarlett_master.exe 1.0.2.1?)";
        return false;
    }
    if (!is_exec_rva(kRvaTaskPin) || !is_exec_rva(kRvaTaskUnpin)) {
        reason = "pin_rva_not_exec";
        return false;
    }
    int32_t slot = -1;
    uintptr_t prog = 0u;
    uint32_t ranges = 0u;
    const uint32_t token = find_script_task_token_diag(base, kVehicleTaskTypeHash, slot, prog, ranges);
    if (token == 0u) {
        if (prog == 0u) {
            reason = "no_tls_prog";
        } else {
            char b[96]{};
            std::snprintf(b, sizeof(b), "no_task_token(slot=%d,prog=0x%llX,ranges=%u)",
                          static_cast<int>(slot), static_cast<unsigned long long>(prog),
                          static_cast<unsigned>(ranges));
            reason = b;
        }
        return false;
    }
    // {ped.lo, ped.hi, 0, 0, item, (count | 0xFFFFFFFF << 32), (0xE4DF46D5 << 32), fit, 0, veh_token}
    // (scarlett_runtime.cpp lines 3559-3571; count = 1 as in trainer.cpp)
    vise::NativeCall nc{};
    nc.push_handle(ped);
    nc.push_u64(0u);
    nc.push_u64(0u);
    nc.push_u64(static_cast<uint64_t>(item));
    nc.push_u64(1ULL | (0xFFFFFFFFULL << 32u));
    nc.push_u64(0xE4DF46D5ULL << 32u);
    nc.push_u64(kGiveFitSwapRemove);
    nc.push_u64(0u);
    nc.push_u64(static_cast<uint64_t>(token));
    if (!call_native(hash::GIVE_ITEM_TO_PED_ASYNC, nc)) {
        reason = "native_call_failed";
        return false;
    }
    const uintptr_t task = static_cast<uintptr_t>(nc.return_u64());
    if (task < 0x10000u || !is_readable_region(task, 0x40u)) {
        reason = "bad_task_ptr(" + hex64(task) + ")";
        return false;
    }
    if (!seh_pin_task(base, out.holder, task)) {
        out = {};
        reason = "pin_failed";
        return false;
    }
    out.active = true;
    out.strong_handle = static_cast<uint32_t>(out.holder[0]); // 0 = finishes cleanly next tick (as vise-menu)
    out.tls_slot = (slot >= 0) ? slot : g_cached_tls_slot.load(std::memory_order_acquire);
    out.frames_polled = 0;
    out.max_frames = 90;
    return true;
}

// 0 = still running, 1 = finished, -1 = refused or timed out (reason says which).
int poll_give_item(AsyncTask& task, std::string& reason) {
    if (!task.active) return 1;
    if (task.strong_handle == 0u) {
        task.active = false; // vise-menu does not unpin here either (scarlett_runtime.cpp lines 3627-3630)
        return 1;
    }
    const uintptr_t base = game_image_base();
    if (base == 0u || !is_exec_rva(kRvaTaskUnpin)) {
        task.active = false;
        reason = "no_img_base";
        return -1;
    }
    const uintptr_t at = resolve_strong_handle(task.tls_slot, task.strong_handle);
    uint64_t q[8]{};
    if (at >= 0x10000u && safe_read_bytes(at, q, sizeof(q))) {
        const uint32_t status = static_cast<uint32_t>((q[2] >> 16u) & 0xFFu);
        if (status >= 5u) {
            (void)seh_unpin_task(base, task.holder);
            task.active = false;
            if (status == 5u) return 1;
            reason = "the game refused it (status " + std::to_string(status) + ")";
            return -1;
        }
    }
    ++task.frames_polled;
    if (task.frames_polled >= task.max_frames) {
        // Never unpin a still-running task (releasing an in-flight task corrupts the script heap).
        task.active = false;
        ++g_abandoned_tasks;
        reason = "the give step was still running after 90 ticks (left pinned on purpose)";
        return -1;
    }
    return 0;
}

struct ActiveGive {
    bool wanted = false;    // asked for, waiting for the spawner to be free
    bool on = false;
    uint32_t item = 0u;
    vise::NativeHandle ped{};
    AsyncTask task{};
    bool submitted = false;
    double elapsed = 0.0;   // since it started
    double since_submit = 0.0;
    std::string last_reason;
};
ActiveGive g_give;

void finish_give(bool ok, bool had, const std::string& reason) {
    char item[16]{};
    std::snprintf(item, sizeof(item), "0x%08X", g_give.item);
    log_line(ok ? VISE_LOG_INFO : VISE_LOG_WARN,
             std::string("give ") + item + ": " +
                 (ok ? (had ? "he already had it; put it in his hand" : "given and put in his hand")
                     : "FAILED: " + reason) +
                 " (" + std::to_string(static_cast<int>(g_give.elapsed * 1000.0)) + " ms)");
    emit("discgolf:give_result", std::string("{\"item\":\"") + item + "\",\"ok\":" + (ok ? "true" : "false") +
                                     ",\"had\":" + (had ? "true" : "false") + ",\"reason\":\"" +
                                     json_escape(reason) + "\"}");
    // A task that timed out stays pinned on purpose; its holder is dropped with the rest.
    g_give = {};
}

void start_give() {
    const uint32_t item = g_give.item;
    g_give = {};
    g_give.on = true;
    g_give.item = item;
    g_give.ped = player_ped();
    if (!g_give.ped.valid()) {
        finish_give(false, false, "no player");
        return;
    }
    if (ped_has_weapon(g_give.ped, item)) {
        equip_weapon(g_give.ped, item);
        finish_give(true, true, "");
        return;
    }
    char b[96]{};
    std::snprintf(b, sizeof(b), "give 0x%08X: he doesn't have it; asking the game for it", item);
    log_line(VISE_LOG_INFO, b);
}

void step_give(double dt) {
    if (!g_give.on) return;
    g_give.elapsed += dt;
    const vise::NativeHandle ped = player_ped();
    if (!ped.valid() || !(ped == g_give.ped)) {
        // vise-menu drops the give when the player ped changes (trainer.cpp lines 4705-4711).
        finish_give(false, false, "the player changed (character switch?)");
        return;
    }
    if (!g_give.submitted) {
        std::string reason;
        if (submit_give_item(ped, g_give.item, g_give.task, reason)) {
            g_give.submitted = true;
            log_line(VISE_LOG_INFO, "give: the game took the request; waiting for it");
        } else if ((reason.rfind("no_tls_prog", 0) == 0 || reason.rfind("no_task_token", 0) == 0) &&
                   g_give.elapsed < 15.0) {
            if (reason != g_give.last_reason) {
                log_line(VISE_LOG_INFO, "give: not ready yet (" + reason + "), trying again");
                g_give.last_reason = reason;
            }
            return;
        } else {
            finish_give(false, false, reason);
            return;
        }
    }
    g_give.since_submit += dt;
    if (g_give.task.active) {
        std::string reason;
        const int r = poll_give_item(g_give.task, reason);
        if (r < 0) {
            if (reason.rfind("the game refused", 0) == 0) {
                finish_give(false, false, reason);
                return;
            }
            log_line(VISE_LOG_WARN, "give: " + reason);
        }
    }
    if (ped_has_weapon(ped, g_give.item)) {
        equip_weapon(ped, g_give.item);
        finish_give(true, false, "");
        return;
    }
    if (g_give.since_submit >= 4.0) { // vise-menu waits 4 s too (trainer.cpp line 4788)
        finish_give(false, false, "the game didn't confirm it within 4 s (carry slot full?)");
    }
}

void handle_request(const Request& r) {
    switch (r.kind) {
    case Request::Hello: {
        char b[96]{};
        std::snprintf(b, sizeof(b), "{\"version\":\"%s\",\"objects\":%d,\"stuck_tasks\":%d}", kVersion,
                      static_cast<int>(g_owned.size()), g_abandoned_tasks);
        log_line(VISE_LOG_INFO, std::string("hello from the script; answering ") + b);
        emit("discgolf:obj_hello_reply", b);
        break;
    }
    case Request::Spawn: {
        // Drop an older queued request for the same id.
        g_spawn_queue.erase(std::remove_if(g_spawn_queue.begin(), g_spawn_queue.end(),
                                           [&](const SpawnRequest& q) { return q.id == r.spawn.id; }),
                            g_spawn_queue.end());
        g_spawn_queue.push_back(r.spawn);
        break;
    }
    case Request::Delete:
        g_spawn_queue.erase(std::remove_if(g_spawn_queue.begin(), g_spawn_queue.end(),
                                           [&](const SpawnRequest& q) { return q.id == r.id; }),
                            g_spawn_queue.end());
        delete_owned(r.id, "asked");
        break;
    case Request::Check:
        if (g_check_queue.empty() && !g_check.on) {
            g_check_found = 0;
            g_check_done = 0;
        }
        if (g_check_queue.size() < 512u) g_check_queue.push_back(CheckItem{r.id, r.spawn.model});
        break;
    case Request::Grab: {
        g_grabs.erase(std::remove_if(g_grabs.begin(), g_grabs.end(),
                                     [&](const ActiveGrab& g) { return g.req.id == r.grab.id; }),
                      g_grabs.end());
        ActiveGrab g;
        g.req = r.grab;
        g.remove_mode = r.id;
        g_grabs.push_back(g);
        break;
    }
    case Request::Who:
        report_who(r.id);
        break;
    case Request::Give:
        if (g_give.on || g_give.wanted) {
            log_line(VISE_LOG_INFO, "give: one is already under way; ignoring the second ask");
            break;
        }
        g_give.wanted = true;
        g_give.item = static_cast<uint32_t>(r.spawn.model);
        break;
    case Request::Clear: {
        g_grabs.clear();
        g_spawn_queue.clear();
        std::vector<std::string> ids;
        for (const auto& kv : g_owned) ids.push_back(kv.first);
        for (const auto& id : ids) delete_owned(id, "clear");
        log_line(VISE_LOG_INFO, "cleared " + std::to_string(ids.size()) + " object(s)");
        break;
    }
    }
}

// ---------------------------------------------------------------------------
// VISE callbacks
// ---------------------------------------------------------------------------
void VISE_CALL on_tick(void*, double dt) {
    std::deque<Request> inbox;
    {
        std::lock_guard<std::mutex> lk(g_mutex);
        inbox.swap(g_inbox);
    }
    for (const auto& r : inbox) handle_request(r);

    step_active(dt);
    for (auto it = g_grabs.begin(); it != g_grabs.end();) {
        if (step_grab(*it, dt)) {
            ++it;
        } else {
            it = g_grabs.erase(it);
        }
    }

    for (auto it = g_pending_gone.begin(); it != g_pending_gone.end();) {
        it->wait += dt;
        if (it->wait < 1.0) {
            ++it;
            continue;
        }
        it->wait = 0.0;
        ++it->tries;
        if (!entity_exists(it->handle)) {
            log_line(VISE_LOG_INFO, "old " + it->id + " is gone now (deferred delete worked)");
            it = g_pending_gone.erase(it);
        } else if (it->tries < 3) {
            delete_object(it->handle); // try once more, same steps
            ++it;
        } else {
            log_line(VISE_LOG_WARN, "old " + it->id + " is STILL in the world after 3 tries; it was left behind");
            it = g_pending_gone.erase(it);
        }
    }
    const bool was_checking = g_check.on;
    step_check(dt);
    if (was_checking && !g_check.on && g_check_queue.empty()) {
        log_line(VISE_LOG_INFO, "name check finished: " + std::to_string(g_check_found) + " of " +
                                    std::to_string(g_check_done) + " names exist");
    }
    // One game task at a time: a give waits for the current spawn, and spawns wait for the give.
    if (g_give.wanted && !g_give.on && g_active.phase == Phase::Idle && !g_check.on) {
        start_give();
    }
    step_give(dt);
    if (g_active.phase == Phase::Idle && !g_check.on && !g_give.on && !g_give.wanted && !g_spawn_queue.empty()) {
        const SpawnRequest next = g_spawn_queue.front();
        g_spawn_queue.pop_front();
        start_spawn(next);
    }
}

void queue(Request r) {
    std::lock_guard<std::mutex> lk(g_mutex);
    if (g_inbox.size() < 256u) g_inbox.push_back(std::move(r));
}

void VISE_CALL on_hello(void*, vise_str_view_t, vise_str_view_t) {
    queue(Request{Request::Hello, {}, {}, {}});
}

void VISE_CALL on_spawn(void*, vise_str_view_t, vise_str_view_t payload) {
    const std::string_view p = vise::view(payload);
    Request r;
    r.kind = Request::Spawn;
    const JsonValue id = json_get(p, "id");
    const JsonValue model = json_get(p, "model");
    const JsonValue x = json_get(p, "x"), y = json_get(p, "y"), z = json_get(p, "z");
    const JsonValue heading = json_get(p, "heading");
    if (id.kind != JsonValue::String || id.str.empty() || model.kind != JsonValue::String ||
        x.kind != JsonValue::Number || y.kind != JsonValue::Number || z.kind != JsonValue::Number) {
        log_line(VISE_LOG_WARN, "ignored a spawn request with missing fields: " + std::string(p.substr(0, 200)));
        return;
    }
    if (!parse_model(model.str, r.spawn.model)) {
        log_line(VISE_LOG_WARN, "ignored spawn " + id.str + ": model must look like 0x0123456789ABCDEF, got '" +
                                    model.str + "'");
        return;
    }
    r.spawn.id = id.str;
    r.spawn.pos = {static_cast<float>(x.num), static_cast<float>(y.num), static_cast<float>(z.num)};
    r.spawn.heading = heading.kind == JsonValue::Number ? static_cast<float>(heading.num) : 0.0f;
    const JsonValue pitch = json_get(p, "pitch"), roll = json_get(p, "roll"), top = json_get(p, "z_is_top");
    r.spawn.pitch = pitch.kind == JsonValue::Number ? static_cast<float>(pitch.num) : 0.0f;
    r.spawn.roll = roll.kind == JsonValue::Number ? static_cast<float>(roll.num) : 0.0f;
    r.spawn.z_is_top = top.kind == JsonValue::Bool ? top.b : false;
    const JsonValue bottom = json_get(p, "z_is_bottom");
    r.spawn.z_is_bottom = bottom.kind == JsonValue::Bool ? bottom.b : false;
    const JsonValue scale = json_get(p, "scale");
    r.spawn.scale = scale.kind == JsonValue::Number ? static_cast<float>(scale.num) : 1.0f;
    if (!std::isfinite(r.spawn.scale) || r.spawn.scale < 0.05f || r.spawn.scale > 20.0f) {
        log_line(VISE_LOG_WARN, "ignored spawn " + id.str + ": scale must be between 0.05 and 20");
        return;
    }
    if (!std::isfinite(r.spawn.pitch) || !std::isfinite(r.spawn.roll)) {
        log_line(VISE_LOG_WARN, "ignored spawn " + id.str + ": pitch or roll is not a number");
        return;
    }
    const JsonValue ground = json_get(p, "ground"), frz = json_get(p, "freeze"), dyn = json_get(p, "dynamic");
    r.spawn.ground = ground.kind == JsonValue::Bool ? ground.b : true;
    r.spawn.freeze = frz.kind == JsonValue::Bool ? frz.b : true;
    r.spawn.dynamic = dyn.kind == JsonValue::Bool ? dyn.b : false;
    const JsonValue fit = json_get(p, "fit_long");
    r.spawn.fit_long = fit.kind == JsonValue::Number && std::isfinite(fit.num) && fit.num > 0.0 && fit.num < 50.0
                           ? static_cast<float>(fit.num)
                           : 0.0f;
    const JsonValue whole = json_get(p, "keep_whole");
    r.spawn.keep_whole = whole.kind == JsonValue::Bool ? whole.b : true;
    if (!std::isfinite(r.spawn.pos.x) || !std::isfinite(r.spawn.pos.y) || !std::isfinite(r.spawn.pos.z) ||
        !std::isfinite(r.spawn.heading)) {
        log_line(VISE_LOG_WARN, "ignored spawn " + id.str + ": position or heading is not a number");
        return;
    }
    queue(std::move(r));
}

void VISE_CALL on_delete(void*, vise_str_view_t, vise_str_view_t payload) {
    const JsonValue id = json_get(vise::view(payload), "id");
    if (id.kind != JsonValue::String || id.str.empty()) return;
    Request r;
    r.kind = Request::Delete;
    r.id = id.str;
    queue(std::move(r));
}

void VISE_CALL on_check(void*, vise_str_view_t, vise_str_view_t payload) {
    const std::string_view p = vise::view(payload);
    const JsonValue name = json_get(p, "name"), model = json_get(p, "model");
    if (name.kind != JsonValue::String || model.kind != JsonValue::String) return;
    Request r;
    r.kind = Request::Check;
    r.id = name.str.substr(0, 120);
    if (!parse_model(model.str, r.spawn.model)) {
        log_line(VISE_LOG_WARN, "name check: bad code for " + r.id + ": '" + model.str + "'");
        return;
    }
    queue(std::move(r));
}

void VISE_CALL on_clear(void*, vise_str_view_t, vise_str_view_t) {
    queue(Request{Request::Clear, {}, {}, {}});
}

// discgolf:piece_grab { id, from, x, y, z (where its bottom goes), ground, heading, scale, remove }
void VISE_CALL on_grab(void*, vise_str_view_t, vise_str_view_t payload) {
    const std::string_view p = vise::view(payload);
    const JsonValue id = json_get(p, "id"), from = json_get(p, "from");
    const JsonValue x = json_get(p, "x"), y = json_get(p, "y"), z = json_get(p, "z"), gz = json_get(p, "ground");
    if (id.kind != JsonValue::String || from.kind != JsonValue::String || id.str.empty() || from.str.empty() ||
        x.kind != JsonValue::Number || y.kind != JsonValue::Number || z.kind != JsonValue::Number ||
        gz.kind != JsonValue::Number) {
        log_line(VISE_LOG_WARN, "ignored a piece grab with missing fields: " + std::string(p.substr(0, 200)));
        return;
    }
    Request r;
    r.kind = Request::Grab;
    r.grab.id = id.str;
    r.grab.from = from.str;
    r.grab.pos = {static_cast<float>(x.num), static_cast<float>(y.num), static_cast<float>(z.num)};
    r.grab.ground = static_cast<float>(gz.num);
    const JsonValue heading = json_get(p, "heading"), scale = json_get(p, "scale"), rm = json_get(p, "remove");
    r.grab.heading = heading.kind == JsonValue::Number ? static_cast<float>(heading.num) : 0.0f;
    r.grab.scale = scale.kind == JsonValue::Number ? static_cast<float>(scale.num) : 1.0f;
    r.id = rm.kind == JsonValue::String ? rm.str : std::string("hide");
    const JsonValue brk = json_get(p, "break");
    r.grab.break_first = brk.kind == JsonValue::Bool && brk.b;
    if (!std::isfinite(r.grab.scale) || r.grab.scale < 0.05f || r.grab.scale > 20.0f ||
        !std::isfinite(r.grab.pos.x) || !std::isfinite(r.grab.pos.y) || !std::isfinite(r.grab.pos.z) ||
        !std::isfinite(r.grab.ground) || !std::isfinite(r.grab.heading)) {
        log_line(VISE_LOG_WARN, "ignored piece grab " + id.str + ": a number is out of range");
        return;
    }
    queue(std::move(r));
}

// discgolf:give_item { item = "0x48281305" (a 32-bit weapon key) }
void VISE_CALL on_give(void*, vise_str_view_t, vise_str_view_t payload) {
    const JsonValue item = json_get(vise::view(payload), "item");
    uint64_t key = 0u;
    if (item.kind != JsonValue::String || !parse_model(item.str, key) || key > 0xFFFFFFFFull) {
        log_line(VISE_LOG_WARN, "ignored a give: item must look like 0x48281305");
        return;
    }
    Request r;
    r.kind = Request::Give;
    r.spawn.model = key;
    queue(std::move(r));
}

// discgolf:who { handle = 32 hex digits, the entity bytes F5's ray returned }
void VISE_CALL on_who(void*, vise_str_view_t, vise_str_view_t payload) {
    const JsonValue h = json_get(vise::view(payload), "handle");
    if (h.kind != JsonValue::String) return;
    Request r;
    r.kind = Request::Who;
    r.id = h.str.substr(0, 64);
    queue(std::move(r));
}

} // namespace

VISE_PLUGIN_ENTRY(const vise_host_api_v1* host_api, vise_plugin_info_v1* info) {
    const vise::Host api(host_api);
    if (const auto st = api.check(); st != VISE_OK) return st;
    if (g_host_api != nullptr) return VISE_ERR_ALREADY_REGISTERED;
    if (const auto st = vise::fill_info(info, "discgolf-spawner", kVersion, "Mike"); st != VISE_OK) return st;
    if (!api.has_events()) {
        api.log(VISE_LOG_ERROR, "Disc golf: [spawner] this VISE has no event bus; not loading");
        return VISE_ERR_NOT_SUPPORTED;
    }
    g_host_api = host_api;
    if (!api.has_natives()) {
        log_line(VISE_LOG_WARN, "natives are not available (offline host?); spawning will not work");
    }
    const uintptr_t base = game_image_base();
    log_line(VISE_LOG_INFO, std::string("loaded v") + kVersion + "; game image " +
                                (base ? hex64(base) + " matches 1.0.2.1" : std::string("NOT matched (wrong build?)")) +
                                "; pin helper " + (is_exec_rva(kRvaTaskPin) ? "ok" : "missing") +
                                ", unpin helper " + (is_exec_rva(kRvaTaskUnpin) ? "ok" : "missing"));

    vise_status_t st = api.register_tick(&on_tick, nullptr, &g_tick);
    if (st == VISE_OK) st = api.subscribe_event("discgolf:obj_hello", &on_hello, nullptr, &g_sub_hello);
    if (st == VISE_OK) st = api.subscribe_event("discgolf:obj_spawn", &on_spawn, nullptr, &g_sub_spawn);
    if (st == VISE_OK) st = api.subscribe_event("discgolf:obj_delete", &on_delete, nullptr, &g_sub_delete);
    if (st == VISE_OK) st = api.subscribe_event("discgolf:obj_clear", &on_clear, nullptr, &g_sub_clear);
    if (st == VISE_OK) st = api.subscribe_event("discgolf:model_check", &on_check, nullptr, &g_sub_check);
    if (st == VISE_OK) st = api.subscribe_event("discgolf:piece_grab", &on_grab, nullptr, &g_sub_grab);
    if (st == VISE_OK) st = api.subscribe_event("discgolf:who", &on_who, nullptr, &g_sub_who);
    if (st == VISE_OK) st = api.subscribe_event("discgolf:give_item", &on_give, nullptr, &g_sub_give);
    if (st != VISE_OK) {
        log_line(VISE_LOG_ERROR, std::string("setup failed: ") + vise_status_name(st));
        g_host_api = nullptr;
        return st;
    }
    return VISE_OK;
}

VISE_PLUGIN_SHUTDOWN(const vise_host_api_v1* host_api) {
    if (g_host_api == nullptr || host_api != g_host_api) return;
    const vise::Host api(host_api);
    (void)api.unsubscribe_event(g_sub_hello);
    (void)api.unsubscribe_event(g_sub_spawn);
    (void)api.unsubscribe_event(g_sub_delete);
    (void)api.unsubscribe_event(g_sub_clear);
    (void)api.unsubscribe_event(g_sub_check);
    (void)api.unsubscribe_event(g_sub_grab);
    (void)api.unsubscribe_event(g_sub_who);
    (void)api.unsubscribe_event(g_sub_give);
    (void)api.unregister_tick(g_tick);
    // Natives can't be called here (not a script tick), so spawned pads stay until the game unloads them.
    log_line(VISE_LOG_INFO, "shutdown; " + std::to_string(g_owned.size()) + " object(s) left in the world");
    g_host_api = nullptr;
}
