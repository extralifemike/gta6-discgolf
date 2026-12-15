-- Disc golf course: several holes, a basket you can see, and a key to get a disc.
--
-- Building the course (works on the hole shown on screen):
--   End or LB + D-pad up     : tee here (F9 opens the framerate graph, so it isn't used)
--   F6  or LB + D-pad down   : basket here (F10 opens the game's port menu, so it isn't used)
--   PgDn or LB + D-pad right : next hole (makes a new one after the last)
--   PgUp or LB + D-pad left  : previous hole
--   F1 or LB + RS click  : top-down course editor (F1, not Insert: Mike, 17:48, Insert also opens the VISE menu;
--     VISE docs/getting-started.md line 89: the VISE menu is F4 or Insert) (see the editor section). Not LB + RB: Mike, 14:57,
--                              the game uses hold LB + RB to open its item menu.
-- Playing:
--   F11 or LB + X : bring back the disc you last held; with none, give you a Wheee Disc and put it in your hand
--   HOME or LB + B : take you to where you last had a disc (first time: the island frisbee)
--   F12 or LB + Y : start a new round from hole 1
--   F7  or LB + A : next disc (all 7 in turn)
--   D-pad left (alone) or Left arrow : the bag. Press once: he squats, sets it down and it opens. Later, next
--            to it, press again to open it and pick a disc (D-pad up/down or arrows, A or Enter takes, B or Backspace closes).
--            The last row picks the bag back up. Walk 60 m away and it goes back on your back by itself.
--   Putting: with the putter, within 66 ft of a basket, aim at it (LT / right mouse): a white ring sits on the chains.
--            Hold throw (RT / left mouse) and the pink ring closes in; let go when it meets the white ring.
--   Delete or LB + Back, twice : delete the hole you are on
--
-- Keys taken, so a new key doesn't clash. By this script: F5, F6, F7, F8, F11, F12, End, Delete, Home,
-- F1, PgUp, PgDn, Backspace, Minus, Equals, Numpad 1-9, Left arrow (bag); in the editor also T, G, P, U, R, C,
-- Enter; in the open bag also Up, Down, Enter.
-- Pad (LB + button): D-pad up/down/left/right, A, B, X, Y, RS click, Back. D-pad left alone opens the bag (no game
-- action is listed for it in docs/mnk-controls.md; untested in game). The editor and the open bag also use pad
-- buttons alone and RS. Never use LB + RB: the game opens its item menu with it (Mike, 14:57).
-- Never use (Mike): F9 opens the framerate graph, F10 opens the game's port menu.
-- A throw counts when the disc leaves your hand. It's in when it flies
-- through the basket's chains or lands in its tray.

local DISC_MODEL = "0x09988C074D0943B4"
local PAR = 3
-- Price of the Disc Golf Bag in the Disc Golf phone app, in game dollars (Mike, 16:49: $500, "it comes with all
-- the discs"). Change the number to change the price.
local BAG_PRICE = 500

-- Your seven discs (Mike, 2026-12-14 03:11: "1 of each", 03:12: "different colors"; 14:42: "an understable,
-- straight, and overstable driver and midrange" in the bag). Pick one from the bag (D-pad left), or F7 / LB + A
-- for the next one; it's remembered. Flight numbers are the usual four: speed, glide, turn, fade (a putter like an
-- Aviar, a midrange like a Buzzz, a distance driver). reach = how far it goes at full power on flat ground, in
-- metres (only the driver gets to about 350 ft). tint = the game's colour number for the disc (0 = as it comes;
-- untested which numbers this disc has, vise.log says what the game read back). Curves are for a right-handed
-- backhand: turn bends it right early, fade bends it left at the end. flip = true mirrors them (left-handed
-- backhand or right-handed forehand). Throws under 25 m fly the game's own way, with any disc.
local DISCS = {
    -- The putter must stay named "Putter": the putt meter only shows for it.
    -- Tints 1, 2 and 3 look different in game (Mike, 13:57); 4 to 7 are untested, vise.log says what the game read back.
    { name = "Putter", speed = 2, glide = 3, turn = 0, fade = 1, reach = 64, title = "Pocket Change", icon = "pocket-change", rgb = { 0.2, 0.65, 0.25 }, tint = 1 },
    { name = "Mid understable", speed = 5, glide = 5, turn = -2, fade = 0, reach = 86, title = "Sunset Turn", icon = "sunset-turn", rgb = { 0.98, 0.85, 0.1 }, tint = 4 },
    { name = "Mid straight", speed = 5, glide = 5, turn = -1, fade = 1, reach = 84, title = "Ocean Drive", icon = "ocean-drive", rgb = { 0.3, 0.78, 0.92 }, tint = 2 },
    { name = "Mid overstable", speed = 5, glide = 4, turn = 0, fade = 3, reach = 80, title = "Undertow", icon = "undertow", rgb = { 0.92, 0.92, 0.9 }, tint = 5 },
    { name = "Driver understable", speed = 12, glide = 5, turn = -3, fade = 1, reach = 110, title = "Night Glide", icon = "night-glide", rgb = { 0.12, 0.12, 0.14 }, tint = 6 },
    { name = "Driver straight", speed = 12, glide = 5, turn = -1, fade = 2, reach = 108, title = "Causeway", icon = "causeway", rgb = { 1.0, 0.5, 0.1 }, tint = 3 },
    { name = "Driver overstable", speed = 12, glide = 4, turn = 0, fade = 4, reach = 103, title = "Hurricane", icon = "hurricane", rgb = { 0.95, 0.4, 0.7 }, tint = 7 },
    flip = false,
}

-- Real objects at each basket and tee, spawned by the discgolf-spawner.asi plugin.
-- Each part is a game prop: model = the 0x code F5 shows, up = metres above the ground,
-- turn = degrees to turn it, scale = size (1 = normal, 0.5 = half; Mike checked x0.5 in game).
-- Tee parts are turned to face their basket first, then by turn.
-- Leave a list empty to spawn nothing there. Changing a list respawns everything.
local BASKET_PARTS = {
    -- Our own basket: the rack model mint_skateboards_dsp_01a rewritten by discgolf_basket_zdr.py (test 2 passed
    -- in game 2026-12-13: stands on the ground at real size, no collision of its own). It is built at 0.30 of real
    -- size with its origin at the bottom of the pole, so x3.33 is real size and up = 0 puts it on the ground.
    -- Needs mods\stream\discgolf\mint_skateboards_dsp_01a.zdr from that generator.
    { model = "0x6EFFD188BE34A35C", up = 0.0, scale = 1 / 0.30, turn = 0, name = "basket (our model)" },
    -- The concrete road barrier F5 found (vise.log, 2026-12-13), the first spawn test. Not used.
    -- { model = "0x46CF3DD9DA1C93F4", up = 0.0, turn = 0 },
    -- Trash can F5 found (vise.log, 2026-12-13), a basket candidate. To try it, delete the barrier
    -- line above and the two dashes in front of this one. F3 logs its size first.
    -- { model = "0x28461109CD2F77E4", up = 0.0, turn = 0 },
    -- Wire mesh trash basket F5 found (vise.log, 2026-12-13), a basket body candidate. Same idea:
    -- delete the dashes to try it. F3 logs its size.
    -- { model = "0x90985F3AA7604586", up = 0.0, turn = 0 },
    -- Metal table F5 found (vise.log, 2026-12-13), a pole candidate. F3 logs its size.
    -- { model = "0x613FEE213E882E7C", up = 0.0, turn = 0 },
}
-- Basket built from props (tried 2026-12-13, set aside: it looked like plates on a post). Not used.
-- Sizes from Mike's F3 log (2026-12-13):
--   metal table 0.83 x 0.83 x 0.75 m, wire basket 1.30 x 0.88 x 1.09 m, trash can 0.69 x 0.69 x 0.93 m.
--   route sign post 0x9FE9058B914FC4F0 0.61 x 0.18 x 3.58 m (its F3 log, 2026-12-13).
local SCALED_BASKET = {
    -- Pole: the route sign post upside down at normal size. Its old bottom (now the top) sits 1.65 m up,
    -- so about 1.9 m, the sign included, is under the ground and only plain post shows.
    { model = "0x9FE9058B914FC4F0", flip = true, up = 1.65, scale = 1, turn = 0, name = "pole (sunk sign post)" },
    -- Tray: the metal table the right way up at x0.75, a round top 62 cm wide and 56 cm up.
    { model = "0x613FEE213E882E7C", up = 0.0, scale = 0.75, turn = 0, name = "tray (table)" },
    -- Top band: the same table, its top at 1.40 m (bottom 0.84 m up, 0.56 m tall), held in the air.
    { model = "0x613FEE213E882E7C", up = 0.84, scale = 0.75, turn = 0, name = "top band (table)" },
}
-- The trash can as the top ring: x0.87 makes it 60 cm wide, the same as the drawn band. Its top
-- sits at 1.40 m, so its body hangs down to about 0.59 m. Not used.
local SCALED_RING = { model = "0x28461109CD2F77E4", up = 0.59, scale = 0.87, turn = 0, name = "ring (trash can)" }
-- Set to true to use the prop basket at every hole instead of the barrier.
local USE_SCALED_BASKET = false
if USE_SCALED_BASKET then
    BASKET_PARTS = table.clone(SCALED_BASKET)
end
-- Tee pad: the concrete slab Mike found (0xA7118150DF1A8ECF, 3.13 x 0.30 x 2.11 m standing up, from his
-- F3 log 2026-12-13). Tipping it forwards lays it flat (concretetest_3 lay flat in that test), so it
-- becomes 3.13 x 2.11 m and 0.30 m thick. At exactly 90 degrees the game read the turn back as a roll and
-- the heading as 4.712 every time (Mike's log 2026-12-13), so the turn couldn't be checked. 89.9 degrees
-- (5 mm of tilt over 3 m) should keep heading and tilt apart in the read-back. bottom = true makes "up"
-- the height of its lowest point. Laid flat, the slab runs from 0.155 m below its origin to 0.142 m above
-- (size box, tipped), so it is 0.30 m thick. up = -0.22 puts its top about 8 cm above the ground. With the
-- top 2 cm up (Mike's log and test, 2026-12-13) he couldn't see it at all among the grass.
-- turn = 90 is meant to point the long side at the basket. The rotation read-back's middle number always
-- matched the asked heading (minus a full turn), so the turn is applied; which way the long side ends up
-- is not seen yet.
local TEE_PAD_TOP = 0.142 -- metres from the slab's origin up to its top, laid flat
local padCheck = {} -- tee pads we asked for: id -> { gz, x, y, h }, so their real top can be logged
local TEE_PAD = { model = "0xA7118150DF1A8ECF", pitch = math.rad(89.9), bottom = true, up = -0.22, turn = 90,
    name = "tee pad (concrete slab, flat)" }
local TEE_PARTS = {
    TEE_PAD,
}
-- flip = true turns a part upside down and sinks it so only its old bottom shows, "up" metres
-- above the ground. The plugin reads the model's size to work out how deep (logged in vise.log).
-- Second test: a dumpster F5 found (vise.log, 2026-12-13) used as a tee pad. Set to true to try it.
-- If its long side points across the fairway instead of along it, set its turn to 90.
local DUMPSTER_TEE = false
if DUMPSTER_TEE then
    table.insert(TEE_PARTS, { model = "0x37344E9D4CB00B1C", up = 0.03, turn = 0, flip = true })
end
local OBJECT_RANGE = 150 -- spawn a hole's parts once you are this close (metres)

-- Our basket model's tray bottom (discgolf_basket_zdr.py: tray 0.50 to 0.72 m up)
local TRAY_LOW = 0.50
-- How a caught disc sits in the tray. Sizes: the disc model is 0.27 x 0.27 x 0.03 m with its origin at the
-- middle of its bottom face (spawner log 2026-12-13 16:26: min -0.136, -0.136, 0; max 0.136, 0.136, 0.031).
-- Our basket's pole is 0.024 m round and the tray floor 0.265 m round at 0.50 m up (dgbasket/
-- discgolf_basket_zdr.py POLE_R, TRAY_R0, TRAY_Z0). A flat disc can't fit between pole and wall (0.27 m
-- across, 0.24 m of room), so the old flat rest 0.12 m off the pole sat inside the pole. Mike, 2026-12-14
-- 02:02: when it was flat and inside the pole he couldn't pick it up; when it sat at an angle he could.
-- Tilted 35 deg its footprint is 0.111 m round, so 0.145 m off the pole clears the pole by 1 cm and the
-- wall by 1 cm. The low edge sits on the tray floor: origin 0.136 x sin 35 = 0.078 m above it.
-- tray.tilt: that 35 deg. tray.wait: stand by the basket this long (s) without picking it out, and it drops
-- out onto the ground beside you.
local TRAY_OFF = 0.145
-- CATCH_R is how close the disc's centre must come to the pole. It was 0.45; Mike's vise.log (2026-12-13 17:34)
-- had four throws into the basket at 0.46, 0.50, 0.52 and 0.58 m that then bounced away: the basket model's
-- collision stops the disc's centre about half a metre out. The band is 0.30 m round and the disc about 0.135 m,
-- so 0.60 counts a disc touching the basket between the tray and the top band. It can't tell a disc in the
-- chains from one clipping the outside, so a near miss may count too.
local CATCH_R, CATCH_LOW, CATCH_HIGH = 0.60, 0.45, 1.32 -- a disc over the top band (1.32) doesn't count
local realBasket = {} -- hole number -> true once its basket object is in the world

---------------------------------------------------------------- storage

local function spot(v)
    if type(v) == "table" and type(v.x) == "number" then
        -- heading (radians) is kept for tees: the way you were looking when you set it
        return { x = v.x, y = v.y, z = v.z, heading = (type(v.heading) == "number") and v.heading or nil }
    end
    return nil
end

-- Courses (Mike, 2026-12-14 17:25: he wants several courses; item 5: a course file shipped with the mod).
-- 1. The mod ships its courses in scripts\lib\discgolf_courses.luau, a require() module (luau-cookbook.md line 63,
--    the same way lib\discgolf_pictures.luau is loaded).
-- 2. What he builds in the game is kept in vise.storage key "courses" (luau-cookbook.md "Persistent JSON Config &
--    Storage"), so a course he has saved wins over the same name in the file. A course in the file that he
--    doesn't have yet is added.
-- 3. Before courses there was one list of holes under "course" (and "best_round"); that becomes "Course 1".
-- 4. The whole set is written to vise.log as "Disc golf: course file:" lines at load and when the editor closes,
--    ready to be copied into the shipped file (Luau can't write files; the cookbook lists no file API).
-- crs.list: the courses { name, holes, bestRound }; crs.idx: the one you're on. One table, because the script is
-- at Luau's 200-local limit.
local crs = { list = {}, idx = 1 }
do
    local function num(v) return (type(v) == "number") and v or nil end
    local function readHole(h)
        if type(h) ~= "table" then return nil end
        local par = num(h.par)
        if par ~= 4 and par ~= 5 then par = nil end -- 3 is the default and isn't stored
        return { tee = spot(h.tee), basket = spot(h.basket), best = num(h.best), plays = num(h.plays) or 0,
            total = num(h.total) or 0, par = par }
    end
    local function readCourse(c, n)
        local holes = {}
        if type(c.holes) == "table" then
            for _, h in ipairs(c.holes) do
                local r = readHole(h)
                if r then table.insert(holes, r) end
            end
        end
        if #holes == 0 then table.insert(holes, { plays = 0, total = 0 }) end
        local name = (type(c.name) == "string" and c.name ~= "") and c.name or ("Course " .. n)
        -- key: names the course's objects (crs.partId). Saved before keys existed: from where it sat in the list
        -- (1 = the old ids basket1_1..., n = c<n>_basket1_1...), so nothing is respawned under a new id.
        local key = (type(c.key) == "string") and c.key or (n == 1 and "" or ("c" .. n))
        return { name = name, key = key, holes = holes, bestRound = num(c.bestRound), map = type(c.map) == "table" and c.map or nil }
    end
    local stored = vise.storage.get("courses")
    if type(stored) == "table" and type(stored.list) == "table" then
        for _, c in ipairs(stored.list) do
            if type(c) == "table" then table.insert(crs.list, readCourse(c, #crs.list + 1)) end
        end
        crs.idx = math.floor(num(stored.active) or 1)
        vise.log(string.format("Disc golf: courses: %d saved course(s) read", #crs.list))
    end
    if #crs.list == 0 then
        local holes = {}
        local old = vise.storage.get("course")
        if type(old) == "table" then
            for _, h in ipairs(old) do
                local r = readHole(h)
                if r then table.insert(holes, r) end
            end
        end
        if #holes == 0 and (spot(vise.storage.get("tee")) or spot(vise.storage.get("basket"))) then
            -- Bring over the hole from the one-hole script, if there was one.
            table.insert(holes, { tee = spot(vise.storage.get("tee")), basket = spot(vise.storage.get("basket")),
                plays = 0, total = 0 })
        end
        if #holes > 0 and not vise.storage.get("course1_removed") then
            table.insert(crs.list, { name = "Course 1", key = "", holes = holes, bestRound = num(vise.storage.get("best_round")) })
            vise.log(string.format("Disc golf: courses: your %d saved hole(s) are now Course 1", #holes))
        end
    end
    -- Mike, 2026-12-14 22:00: "can we remove course 1 from the game". Done once: his saved Course 1 (the first
    -- course, old ids basket1_1...) is dropped, its objects are taken out of the world, and storage remembers it.
    if not vise.storage.get("course1_removed") then
        for ci = #crs.list, 1, -1 do
            local c = crs.list[ci]
            if c.key == "" and c.name == "Course 1" then
                for i = 1, #c.holes + 1 do
                    for k = 1, 4 do
                        vise.events.emit("discgolf:obj_delete", { id = string.format("basket%d_%d", i, k) })
                        vise.events.emit("discgolf:obj_delete", { id = string.format("tee%d_%d", i, k) })
                    end
                end
                table.remove(crs.list, ci)
                if crs.idx == ci then crs.idx = 1 elseif crs.idx > ci then crs.idx -= 1 end
                vise.log(string.format("Disc golf: courses: Course 1 removed (Mike asked); %d hole(s) and their "
                    .. "objects gone", #c.holes))
                crs.dirty = true
            end
        end
        vise.storage.set("course1_removed", true)
    end
    local okF, file = pcall(require, "discgolf_courses")
    if okF and type(file) == "table" and type(file.courses) == "table" then
        local added, kept = 0, 0
        for _, c in ipairs(file.courses) do
            if type(c) == "table" and type(c.name) == "string" then
                local have = false
                for _, mine in ipairs(crs.list) do
                    if mine.name == c.name or (type(c.key) == "string" and mine.key == c.key) then
                        have = true
                        if type(c.map) == "table" then mine.map = c.map end -- the shipped map picture's fit
                        if mine.name ~= c.name and string.match(mine.name, "^Course %d+$") then
                            vise.log(string.format("Disc golf: courses: your %s is now called %s (course file)",
                                mine.name, c.name))
                            mine.name = c.name
                            crs.dirty = true
                        end
                    end
                end
                if have then
                    kept += 1
                else
                    table.insert(crs.list, readCourse(c, #crs.list + 1))
                    added += 1
                end
            end
        end
        vise.log(string.format("Disc golf: courses: course file (lib\\discgolf_courses.luau) has %d course(s): %d added, "
            .. "%d already saved in the game (the saved one is used)", #file.courses, added, kept))
    else
        vise.log("Disc golf: courses: course file lib\\discgolf_courses.luau not loaded: " .. tostring(file))
    end
    if #crs.list == 0 then
        table.insert(crs.list, { name = "Course 1", key = "c1", holes = { { plays = 0, total = 0 } } })
    end
    if crs.idx < 1 or crs.idx > #crs.list then crs.idx = 1 end
end
local course = crs.list[crs.idx].holes -- the holes of the course you're on
crs.best = crs.list[crs.idx].bestRound -- best round on this course

local function saveCourse()
    crs.list[crs.idx].bestRound = crs.best
    vise.storage.set("courses", { active = crs.idx, list = crs.list })
end
-- Course 1 removed or a course renamed by the course file at load: saved now, so it sticks.
if crs.dirty then
    crs.dirty = nil
    saveCourse()
    vise.log("Disc golf: courses: saved the course list (" .. #crs.list .. " course(s))")
end

-- Object ids. Course 1 keeps the ids from before courses (basket1_1, tee1_1...), so nothing respawns.
function crs.partId(kind, ci, i, k)
    local key = crs.list[ci] and crs.list[ci].key or ("c" .. ci)
    if key == "" then return string.format("%s%d_%d", kind, i, k) end
    return string.format("%s_%s%d_%d", key, kind, i, k)
end

-- A key no course has: c<n>, n one more than the highest in use (so a removed course's ids aren't reused).
function crs.newKey()
    local top = 1
    for _, c in ipairs(crs.list) do
        local n = tonumber(string.match(c.key or "", "^c(%d+)$") or "")
        if n and n > top then top = n end
    end
    return "c" .. (top + 1)
end

-- The course file, written to vise.log line by line (Mike sends vise.log; the lines become the shipped file).
function crs.export(why)
    local function sp(t, withHeading)
        if not t then return "nil" end
        local out = string.format("{ x = %.3f, y = %.3f, z = %.3f", t.x, t.y, t.z)
        if withHeading and t.heading then out ..= string.format(", heading = %.4f", t.heading) end
        return out .. " }"
    end
    local L = { "return {", "    version = 1,", "    courses = {" }
    for _, c in ipairs(crs.list) do
        table.insert(L, "        {")
        table.insert(L, string.format("            name = %q,", c.name))
        table.insert(L, string.format("            key = %q,", c.key or ""))
        local m = c.map
        if m then table.insert(L, string.format("            map = { %.6f, %.9f, %.6f, %.9f },", m[1], m[2], m[3], m[4])) end
        table.insert(L, "            holes = {")
        for _, h in ipairs(c.holes) do
            table.insert(L, string.format("                { par = %d, tee = %s, basket = %s },", h.par or 3,
                sp(h.tee, true), sp(h.basket, false)))
        end
        table.insert(L, "            },")
        table.insert(L, "        },")
    end
    table.insert(L, "    },")
    table.insert(L, "}")
    vise.log(string.format("Disc golf: course file: START (%s; %d course(s); copy the lines after \"course file: \")",
        why, #crs.list))
    for _, line in ipairs(L) do vise.log("Disc golf: course file: " .. line) end
    vise.log("Disc golf: course file: END")
end
-- Par of hole i on the course you're on (Mike, 17:48: some holes par 4 or 5; editor keys 3 / 4 / 5 or RB).
function crs.par(i)
    local h = course[i]
    return (h and h.par) or PAR
end

saveCourse() -- keeps the "courses" list from the first load on (also after the old "course" list moved into it)
crs.export("script loaded")
-- Set when a tee or basket is placed, so the real objects follow straight away instead of within 5 s.
local objAskNow = false

---------------------------------------------------------------- state

local holeIdx = 1
local scores = {} -- throws per hole in this round
local throws = 0
local holeDone = false
local lastDist, toBasket = nil, nil
local message, messageUntil = nil, 0
local clock = 0

-- Our basket is a file vise-vfs swaps in for the game's skateboard rack (OUR_MODEL). vise-vfs can only swap it if
-- the game hasn't loaded the rack yet, and it hooks in only after the world has loaded. In Mike's vise.log
-- (2026-12-13, 16:19) the script asked for basket1_1 just before "[vise-vfs] [stream] hooked ...", so the game
-- loaded the stock rack and vise-vfs logged "[stream:skipped_loaded] ... mint_skateboards_dsp_01a.zdr" and
-- "late_replacements=0": skateboards for the rest of that session. In test 2 the basket was placed later and it
-- worked. vise.log has no times, so how long the hook takes isn't known; STREAM_WAIT is a safe guess with room
-- to spare. Nothing asks for OUR_MODEL until you've been in the world that long.
-- 17:38 the same thing happened with the wait in place: Mike loaded his save next to hole 1, and the log shows no
-- "holding" line, so the 25 s had already passed before the world was up (the script ticks during the loading
-- screen too). So the clock now only runs while the screen is faded in (CAMERA::IS_SCREEN_FADED_IN, ->b,
-- docs/natives-verified-1.0.2.1.md line 61).
local OUR_MODEL = "0x6EFFD188BE34A35C"
-- Mike, 15:56: why so long? Since VISE 0.5.2 vise-vfs swaps the rack at startup: every vise.log of his on 0.6.0
-- (Dec 15) has "[stream:intercepted_at_mount] ...mint_skateboards_dsp_01a.zdr" at line 98, long before the world.
local STREAM_WAIT = 1 -- seconds with the screen faded in before we ask for OUR_MODEL (was 30)
local worldTime = 0 -- seconds with you in the world and the screen faded in (long loading hitches don't count)
local fadeLogged = false
local streamHoldLogged = {} -- part id -> true once its hold is logged
local streamReadyLogged = false
local function streamReady()
    return worldTime >= STREAM_WAIT
end
-- Both sides upper-cased: OUR_MODEL is written "0x...", and string.upper turns the model's "0x" into "0X". Until
-- 2026-12-13 17:45 only the model was upper-cased, so this never matched and the wait above never held anything
-- (Mike's vise.log: no "holding" line, basket asked for before the vise-vfs hook every load).
local function holdsOurModel(model)
    return type(model) == "string" and string.upper(model) == string.upper(OUR_MODEL)
end

local disc = nil
local inHand = false
local flying = false
local throwFrom = nil
local lastDiscPos = nil
local stillTime = 0
local caughtDisc = nil -- disc held in the basket until you walk up
local caughtBasket = nil -- the basket it's in (stays set when the next hole starts)
local caughtAt = 0
-- (caughtNearLogged was here; never read, removed to stay under the 200-local limit)
local caughtClosest, caughtDiagAt, caughtDiagN, caughtWatch = math.huge, 0, 0, nil
-- The disc in the basket and the drop-out fallback (one table: this script is at Luau's 200-locals limit).
-- near: seconds you've stood within DROP_R of the basket with the disc in it; disc/at: the disc that dropped
-- out and when; spot: where it was put, to log how far it moved 1.5 s later.
local tray = { near = 0, disc = nil, at = 0, spot = nil, tilt = math.rad(35), wait = 6, settle = 0, vlog = 0,
    -- rest: where the caught disc is held (x, y, z, heading); fixes/hlog: how often the hold had to put it back.
    -- dropOn: the drop-out fallback (off: it flew away, and Mike wants to take it out of the basket).
    rest = nil, fixes = 0, hlog = 0, dropOn = false }
-- ENTITY::SET_ENTITY_HAS_GRAVITY 0x5EF7C058F31248D7 (h,b->), docs/natives-verified-1.0.2.1.md line 120.
local GRAVITY = "0x5EF7C058F31248D7"
local basketCollisionOff -- defined by the object results handler
local aimWatch, aimRelease, aimFlight, aimLanded -- aim check, defined further down
local fly = {} -- long-throw flight (distance), filled in further down
-- The real FREEZE_ENTITY_POSITION (h,b->). The name ENTITY::FREEZE_ENTITY_POSITION in the native map
-- is 0x2142081B5B71B7FE, which is really ENTITY::_SET_CARRIABLE_PICKUP_LIGHT
-- (docs/natives-verified-1.0.2.1.md lines 19 and 98). Until 2026-12-13 18:00 this script called that by
-- name on caught discs, so they were never frozen and their pickup light was switched instead.
local FREEZE = "0x294E68AB82610485"
-- Walking this close to the basket (m, flat) drops the disc out of it, onto the ground DROP_SIDE m to your
-- side (square to the line from you to the pole), out of your path. The first try put it 0.45 m from the
-- pole between you and it, about 0.5 m in front of you as you walked in, and it flew off (Mike, 2026-12-14
-- 02:01; vise.log: 1.68 m away a second later, 0.25 m above him, then 2.43 m). F11 puts a disc 1.2 m from
-- you and it has never flown, so this keeps a similar gap.
local DROP_R, DROP_SIDE = 1.0, 1.1

local blipId = nil
local blipFor = nil

local mapPlayer = nil -- player position for the phone map
-- Phone app: a home-screen tile that opens the scorecard on the phone screen.
local appId = nil          -- id VISE gave our tile
local appTried = false
local appOpen = false      -- scorecard showing on the phone
-- (appPolls was here; never read, removed to stay under the 200-local limit)
local DEFAULT_PHONE_RECT = { x = 0.462, y = 0.255, w = 0.145, h = 0.585 }
local phoneRect = DEFAULT_PHONE_RECT
do
    local r = vise.storage.get("phone_rect")
    if type(r) == "table" and type(r.x) == "number" and type(r.w) == "number" then
        phoneRect = { x = r.x, y = r.y, w = r.w, h = r.h }
    end
end
local rectChangedAt = nil
-- The phone in your hand: where its screen's four corners are on screen (normalized,
-- clockwise from top left), so the card can be drawn onto the tilted phone.
-- The screen's size on the phone model (metres from its middle: left, right, bottom, top)
-- comes from Sylvester404's VICEHUSTLING mod (CC BY-NC 4.0), which measured it.
local PHONE_FACE = { -0.0426, 0.0358, -0.0572, 0.0802 }
local phoneEnt = nil
local faceTries = 0
local faceQuad = nil       -- { x0,y0, x1,y1, x2,y2, x3,y3 } normalized, or nil
local faceLogged = false

local phoneLogged = false
local screenStep = nil      -- draws the card on the phone's own screen (set further down)
local screenLive = false    -- true while the card is on the phone's own screen
local function phoneIsOpen()
    local g = vise.gameui
    if type(g) ~= "table" or type(g.phone) ~= "table" then return false end
    local ok, open = pcall(g.phone.is_open)
    return ok and open == true
end

local segments = {} -- screen lines for the basket, filled on the tick, drawn on the HUD
local view = { w = 2560, h = 1440 }

local fetch = nil -- the "get a disc" job

-- Where a disc was last seen. Starts at the island frisbee Mike found.
local discSpot = spot(vise.storage.get("disc_spot")) or { x = -3793.46, y = -5238.03, z = 1.34 }
local discSpotSavedAt = 0

local identifyAimed

local function say(text, seconds)
    message = text
    messageUntil = clock + (seconds or 4)
    vise.log("Disc golf: " .. text)
end

local function call(name, sig, ...)
    local r = table.pack(pcall(vise.native.call, name, sig, ...))
    if not r[1] then
        return nil, r[2]
    end
    return table.unpack(r, 2, r.n)
end

local function flat(a, b)
    local dx, dy = a.x - b.x, a.y - b.y
    return math.sqrt(dx * dx + dy * dy)
end

local function hole()
    return course[holeIdx]
end

---------------------------------------------------------------- blip

local function removeBlip()
    if blipId == nil then return end
    local b = buffer.create(4)
    buffer.writei32(b, 0, blipId)
    pcall(vise.native.call, "MAP::REMOVE_BLIP", "buf->", b)
    blipId, blipFor = nil, nil
end

-- Mike, 17:48: mark where the thrown disc came to rest so it is easy to find. Same waypoint style as the
-- basket blip above (BLIP_STYLE_WAYPOINT 0x85C4987B, the style proven to draw a world marker,
-- docs/game-ui-framework.md), coloured yellow with MAP::_BLIP_OVERRIDE_COLOUR (id, true, COLOR_YELLOW
-- 0x96085F9C), set after the sprite as scripts/lib/game_ui.luau does. Removed when he picks the disc up
-- or it is caught.
function crs.unmarkDisc(why)
    if crs.discBlip == nil then return end
    local b = buffer.create(4)
    buffer.writei32(b, 0, crs.discBlip)
    local ok, err = pcall(vise.native.call, "MAP::REMOVE_BLIP", "buf->", b)
    vise.log("Disc golf: disc marker removed (" .. why .. ") ok=" .. tostring(ok) .. (ok and "" or " " .. tostring(err)))
    crs.discBlip = nil
end

function crs.markDisc(at)
    crs.unmarkDisc("new landing")
    local id, err = call("MAP::BLIP_ADD_FOR_COORDS", "u32,v3->i32", 0x85C4987B, at.x, at.y, at.z)
    if id == nil then
        vise.log("Disc golf: disc marker failed: " .. tostring(err))
        return
    end
    crs.discBlip = id
    local okC, colErr = call("MAP::_BLIP_OVERRIDE_COLOUR", "i32,b,u32->b", id, true, 0x96085F9C)
    vise.log(string.format("Disc golf: disc marker %s at (%.1f, %.1f, %.1f), yellow=%s%s", tostring(id), at.x, at.y, at.z,
        tostring(okC), colErr and (" " .. tostring(colErr)) or ""))
end

local function syncBlip()
    local h = hole()
    local b = h and h.basket
    if b == nil then
        removeBlip()
        return
    end
    local key = string.format("%d:%.2f:%.2f", holeIdx, b.x, b.y)
    if blipFor == key then return end
    removeBlip()
    -- Mike, 20:30: "Now there are two markers. Let's get rid of the standard blue one, make the basket blue, and
    -- have it show the basket number." The standard blue one is the world marker the waypoint style draws
    -- (BLIP_STYLE_WAYPOINT is the style docs/game-ui-framework.md says draws a world marker). So the basket's map
    -- pin now uses a style of our own (vise.gameui.map.style_add, docs/ui/map.md: seen on the radar and pause map
    -- on 1.0.2.1) whose parent is the safehouse style, which has no world marker, coloured blue. On screen, our
    -- basket-shaped marker (crs.pinLines) is the only marker, blue, with the hole number. If the style can't be
    -- made, there is no map pin for the basket (vise.log says why), rather than bringing the blue marker back.
    -- Mike, 14:23: "the baskets are considered safe houses". A style with the safehouse parent is filed under the
    -- pause map's Safehouses filter (docs/ui/map.md). So: our own filter row "Disc Golf" as its category and no
    -- parent (then the filters test our style, not the safehouse), our app icon as the sprite, and the name
    -- "Disc golf basket" (text_key + MAP::_BLIP_SET_TEXT_BY_HASH, as scripts/lib/game_ui.luau does). Untried here.
    if crs.blipStyle == nil then
        local g, gm = vise.gameui, vise.gameui and vise.gameui.map
        local function try(f, ...)
            if type(f) ~= "function" then return nil, "missing" end
            local ok, v, e = pcall(f, ...)
            if ok and type(v) == "number" and v ~= 0 then return v end
            return nil, tostring(ok and e or v)
        end
        local row, e1 = try(gm and gm.row_add, "discgolf", { label = "Disc Golf" })
        local spr, e2 = try(gm and gm.sprite_add, "discgolf_basket", { image = "discgolf/icon.png", shape = "circle" })
        local st, e3
        if row then st, e3 = try(gm.style_add, "discgolf_basket", { category = row, sprite = spr, sprite_color = not spr and 0x3A8CFF or nil }) end
        crs.blipStyle = st or false
        crs.blipText = try(g and g.text_key, "Disc golf basket")
        vise.log(string.format("Disc golf: basket map pin: filter row %s, icon %s, style %s, name %s", tostring(row or e1),
            tostring(spr or e2), st and string.format("0x%08X", st) or ("not made (" .. tostring(e3) .. "), no map pin"),
            tostring(crs.blipText)))
    end
    if not crs.blipStyle then
        blipFor = key
        return
    end
    local id = call("MAP::BLIP_ADD_FOR_COORDS", "u32,v3->i32", crs.blipStyle, b.x, b.y, b.z)
    vise.log(string.format("Disc golf: basket map pin for hole %d: %s", holeIdx, tostring(id)))
    if id ~= nil then
        blipId, blipFor = id, key
        if crs.blipText then call("MAP::_BLIP_SET_TEXT_BY_HASH", "i32,u32->", id, crs.blipText) end
    end
end

---------------------------------------------------------------- basket drawing

local sx = buffer.create(4)
local sy = buffer.create(4)

local function project(x, y, z)
    local ok, onScreen = pcall(vise.native.call, "GRAPHICS::GET_SCREEN_COORD_FROM_WORLD_COORD", "v3,buf,buf->b", x, y, z, sx, sy)
    if not ok or not onScreen then return nil end
    return { buffer.readf32(sx, 0), buffer.readf32(sy, 0) }
end

local function addLine(list, p, q, colour, width)
    if p and q then
        table.insert(list, { p[1], p[2], q[1], q[2], colour, width })
    end
end

local METAL = { 0.80, 0.80, 0.82, 1 }
local BAND = { 1.00, 0.80, 0.10, 1 }

-- Mike, 20:14: a pin over the basket shaped like the basket (like the drawn stand-in), in its own colour (red;
-- the disc's marker is yellow). Drawn on screen with the same lines as the stand-in, at a fixed size, above the
-- current hole's basket, from crs.PIN_NEAR m out (closer than that you can see the basket itself). Not in the
-- course editor. The game's map pins can only use the game's own icons, so this one is on screen only.
-- Mike, 02:59 and 03:01: no big blue "1" tag. "Maybe have a small number above it, without a big box around
-- it, and use the yellow and white indicator, but just above the basket." So the pin is the small basket icon in
-- the drawn basket's colours (yellow band, white pole and tray), just above the basket (crs.PIN_UP m over the
-- ground, the basket is 1.37 m tall), with the hole number in small plain text over it. It shows whether or not
-- the real basket is standing. Mike, 14:11: current basket only, hidden close up, measured from him (14:23: 20 m
-- was much too close, now 40 m: crs.PIN_NEAR). The drawn stand-in basket is gone (14:23: not needed).
crs.PIN_ON = true
crs.PIN_NEAR, crs.PIN_PX, crs.PIN_UP = 40, 32, 1.8
crs.PIN_COL = METAL -- white
crs.PIN_BAND = BAND -- yellow
crs.PIN_DARK = { 0, 0, 0, 0.55 }
function crs.pinLines(list, campos, b)
    crs.pinText = nil
    if b == nil or campos == nil then return end
    local me = crs.me or campos
    if math.sqrt((b.x - me.x) ^ 2 + (b.y - me.y) ^ 2 + (b.z - me.z) ^ 2) < crs.PIN_NEAR then return end
    local a = project(b.x, b.y, b.z + crs.PIN_UP)
    if a == nil then return end
    local u, v = crs.PIN_PX / view.w, crs.PIN_PX / view.h -- one icon unit in screen fractions
    local function pt(x, y) return { a[1] + x * u, a[2] - y * v } end
    local shape = {}
    local function ell(y, rx, ry, n)
        local out = {}
        for i = 0, n - 1 do
            local t = i / n * math.pi * 2
            out[i + 1] = pt(math.cos(t) * rx, y + math.sin(t) * ry)
        end
        return out
    end
    local band, tray = ell(0.88, 0.36, 0.07, 12), ell(0.32, 0.30, 0.06, 12)
    local collar = pt(0, 0.50)
    table.insert(shape, { pt(0, 0), pt(0, 0.96), 1.0 })                  -- pole
    for i = 1, 12 do
        local j = i % 12 + 1
        table.insert(shape, { band[i], band[j], 1.0, crs.PIN_BAND })      -- top band
        table.insert(shape, { tray[i], tray[j], 1.0 })                    -- tray rim
        if i % 2 == 0 then table.insert(shape, { band[i], collar, 0.55 }) end -- chains
    end
    table.insert(shape, { pt(-0.30, 0.32), pt(-0.22, 0.20), 1.0 })      -- tray sides
    table.insert(shape, { pt(0.30, 0.32), pt(0.22, 0.20), 1.0 })
    table.insert(shape, { pt(-0.22, 0.20), pt(0.22, 0.20), 1.0 })
    local num = pt(0, 1.22) -- the hole number above the icon (small plain text, Mike 03:01), drawn by drawBasket
    crs.pinText = { num[1], num[2], tostring(holeIdx) }
    for _, s_ in ipairs(shape) do addLine(list, s_[1], s_[2], crs.PIN_DARK, 5 * s_[3]) end -- dark edge, reads on sky
    for _, s_ in ipairs(shape) do addLine(list, s_[1], s_[2], s_[4] or crs.PIN_COL, 2.5 * s_[3]) end
end

-- Mike, 14:35: show the next tee once the disc is out of the basket, until he's within 20 m of it. Shown while
-- the hole has no throws yet and no disc sits in a basket; once he's been within crs.TEE_NEAR m it stays off for
-- that hole. A green arrow pointing down at the pad, crs.PIN_UP m over it, with "TEE n" above.
crs.TEE_NEAR, crs.teeSeen, crs.TEE_COL = 20, {}, { 0.30, 0.90, 0.45, 1 }
function crs.teeLines(list)
    crs.teeText = nil
    local h, me = hole(), crs.me
    if not (crs.on and h and h.tee and me) or throws > 0 or caughtDisc or crs.teeSeen[holeIdx] then return end
    local t = h.tee
    if math.sqrt((t.x - me.x) ^ 2 + (t.y - me.y) ^ 2 + (t.z - me.z) ^ 2) < crs.TEE_NEAR then
        crs.teeSeen[holeIdx] = true
        vise.log(string.format("Disc golf: next tee marker off: you're within %d m of hole %d's tee", crs.TEE_NEAR, holeIdx))
        return
    end
    local a = project(t.x, t.y, t.z + crs.PIN_UP)
    if a == nil then return end
    local u, v = crs.PIN_PX / view.w, crs.PIN_PX / view.h
    local function pt(x, y) return { a[1] + x * u, a[2] - y * v } end
    local sh = { { pt(-0.35, 0.55), pt(0.35, 0.55) }, { pt(-0.35, 0.55), pt(0, 0) }, { pt(0.35, 0.55), pt(0, 0) },
        { pt(0, 0.55), pt(0, 1.0) } }
    for _, s_ in ipairs(sh) do addLine(list, s_[1], s_[2], crs.PIN_DARK, 6) end
    for _, s_ in ipairs(sh) do addLine(list, s_[1], s_[2], crs.TEE_COL, 3) end
    local num = pt(0, 1.3)
    crs.teeText = { num[1], num[2], "TEE " .. holeIdx }
end

local function buildBasket(campos, noPin)
    local h = hole()
    local list = {}
    if not noPin and crs.PIN_ON then crs.pinLines(list, campos, h and h.basket); crs.teeLines(list) end
    segments = list
end

---------------------------------------------------------------- getting a disc

local function bringDisc(obj, ped, pos)
    local fx, fy = call("ENTITY::GET_ENTITY_FORWARD_VECTOR", "h->v3", ped)
    fx, fy = fx or 0, fy or 1
    -- In front of you, unless a basket is there: then behind you. Putting it inside the basket's collision
    -- can throw it (Mike, 2026-12-14 00:57: the disc that popped out "sometimes flew away").
    local tx, ty = pos.x + fx * 1.2, pos.y + fy * 1.2
    for _, hh in ipairs(course) do
        local hb = hh.basket
        if hb and flat({ x = tx, y = ty }, hb) < 1.0 then
            fx, fy = -fx, -fy
            vise.log("Disc golf: a basket is in front of you, so the disc goes behind you")
            break
        end
    end
    call(FREEZE, "h,b->", obj, false)
    call(GRAVITY, "h,b->", obj, true)
    if obj == caughtDisc then caughtDisc, caughtBasket, tray.rest = nil, nil, nil end
    if fly.rest and obj == fly.rest.e then fly.release("brought back with F11") end
    if fly.hidden == obj then fly.cancel("F11") end
    -- F11 while the disc is still flying ends that throw where it was. Without this the next tick saw the
    -- disc jump to your feet (log 2026-12-14 01:29: "this tick moved 27.81 m") and the jump crossed the
    -- basket, so it scored a hole-in-one.
    if flying then
        vise.log("Disc golf: F11 while the disc was flying; that throw ends here and can't score")
        flying, lastDiscPos = false, nil
    end
    local _, err = call("ENTITY::SET_ENTITY_COORDS", "h,v3,b,b,b,b,f32->", obj, pos.x + fx * 1.2, pos.y + fy * 1.2, pos.z + 0.3, false, false, false, false, 0)
    call("ENTITY::SET_ENTITY_VELOCITY", "h,v3->", obj, 0, 0, 0)
    if err then vise.log("Disc golf: moving the disc failed: " .. tostring(err)) end
    disc = obj
    say("Disc's at your feet.")
end

---------------------------------------------------------------- disc probe (read only)
-- What makes the island disc something you can pick up? A disc spawned with the same model can't be
-- picked up (Mike, 2026-12-13 16:26), so the game must know something more about the island one. This only
-- READS: each call is logged before it runs, so if one goes wrong the last line shows which. Names and
-- signatures are from VISE's natives list (profiles/natives.1.0.2.1.json and docs/re-shards); the ones marked
-- "not fully confirmed" there are rage.tools guesses of medium or low confidence.
local probeBaseLogged = false
local function fmt(v)
    if type(v) == "number" and v == math.floor(v) and v >= 0 then return string.format("%d (0x%08X)", v, v) end
    return tostring(v)
end
-- The disc in your hand is a weapon: the disc check (Mike's vise.log, 2026-12-13 17:09) read weapon 0x48281305
-- in hand while holding the island disc, and 0 with empty hands. vise-menu's weapon list names that key
-- "Wheee Disc" under Tools & Sports (plugins/vise-menu/src/trainer.cpp line 430, VISE 0.5.0).
local DISC_WEAPON = 0x48281305
-- The spawner plugin's version, from its hello reply. 0.5.0 and later can give you a Wheee Disc.
local spawnerVersion = nil
local giveAskedAt = nil
local function probeOne(label, name, sig, ...)
    vise.log("Disc golf: probe: calling " .. name)
    local r = table.pack(pcall(vise.native.call, name, sig, ...))
    if not r[1] then
        vise.log(string.format("Disc golf: probe: %s = error %s", label, tostring(r[2])))
        return
    end
    local out = {}
    for i = 2, r.n do table.insert(out, fmt(r[i])) end
    vise.log(string.format("Disc golf: probe: %s = %s", label, #out > 0 and table.concat(out, ", ") or "(nothing)"))
end
local function probePed(when, ped)
    -- docs/natives-verified-1.0.2.1.md: verified, h -> u32 weapon hash
    probeOne(when .. ": weapon in hand", "WEAPON::GET_SELECTED_PED_WEAPON", "h->u32", ped)
    -- Does he own a Wheee Disc right now? (same signatures vise-menu uses, see DISC_WEAPON)
    probeOne(when .. ": has a Wheee Disc", "WEAPON::HAS_PED_GOT_WEAPON", "h,u32,i32,b->b", ped, DISC_WEAPON, 0, false)
    probeOne(when .. ": carrying a Wheee Disc", "WEAPON::IS_PED_CARRYING_WEAPON", "h,u32->b", ped, DISC_WEAPON)
    -- docs/re-shards/sweep-ped-entity-player: h -> h, not fully confirmed
    probeOne(when .. ": entity he is carrying", "PED::_GET_CHARACTER_CARRYING_ENTITY", "h->h", ped)
end
local function probeDisc(when, e)
    vise.log("Disc golf: probe: " .. when .. " (disc handle " .. tostring(e) .. ")")
    probeOne(when .. ": entity type", "ENTITY::GET_ENTITY_TYPE", "h->u32", e) -- verified
    probeOne(when .. ": mission entity", "ENTITY::IS_ENTITY_A_MISSION_ENTITY", "h->b", e) -- corroborated
    probeOne(when .. ": owner script", "ENTITY::GET_ENTITY_SCRIPT", "h->i32", e) -- inferred-high
    probeOne(when .. ": carriable state", "ENTITY::GET_CARRIABLE_ENTITY_STATE", "h->u32", e) -- corroborated
    probeOne(when .. ": carry type", "ENTITY::_GET_CARRIABLE_ENTITY_CARRY_TYPE", "h->i32", e) -- not fully confirmed
end

-- A new disc, made by the discgolf-spawner plugin (making one straight from Luau crashed the game; the plugin
-- does the create step safely, as it does for the baskets and tee pads). It is a normal loose object: not frozen,
-- with physics, so it drops to the ground in front of you. One spare at a time: asking again replaces it.
local spareAskedAt = nil
local function spawnDisc(ped, pos)
    local fx, fy = call("ENTITY::GET_ENTITY_FORWARD_VECTOR", "h->v3", ped)
    fx, fy = fx or 0, fy or 1
    local heading = call("ENTITY::GET_ENTITY_HEADING", "h->f32", ped) or 0
    local x, y, z = pos.x + fx * 1.2, pos.y + fy * 1.2, pos.z + 0.3
    vise.events.emit("discgolf:obj_spawn", {
        id = "spare_disc", model = DISC_MODEL, x = x, y = y, z = z, heading = heading, -- GET_ENTITY_HEADING is read as radians
        scale = 1, ground = false, freeze = false, dynamic = true,
    })
    spareAskedAt = clock
    vise.log(string.format("Disc golf: spare disc asked for at %.2f, %.2f, %.2f (model %s, not frozen, physics on)",
        x, y, z, DISC_MODEL))
    say("Making you a new disc...", 3)
end

-- Puts a Wheee Disc in your hand if you own one. Signatures and arguments as vise-menu's weapon equip uses
-- them (trainer.cpp begin_weapon_acquire): HAS_PED_GOT_WEAPON(ped, key, 0, false) and
-- SET_CURRENT_PED_WEAPON(ped, key, true, 0, false, false, 4); both are in docs/natives-verified-1.0.2.1.md.
-- Getting one you don't own needs the game's inventory step; the spawner plugin does that (discgolf:give_item).
local function equipDisc(ped)
    local has = call("WEAPON::HAS_PED_GOT_WEAPON", "h,u32,i32,b->b", ped, DISC_WEAPON, 0, false)
    vise.log("Disc golf: F11: you " .. (has and "have" or "don't have") .. " a Wheee Disc")
    if not has then return false end
    local ok, err = pcall(vise.native.call, "WEAPON::SET_CURRENT_PED_WEAPON", "h,u32,b,i32,b,b,i32->",
        ped, DISC_WEAPON, true, 0, false, false, 4)
    vise.log("Disc golf: F11: put the Wheee Disc in your hand ok=" .. tostring(ok) .. " " .. tostring(err))
    return ok
end

local function runFetch(dt, ped, pos)
    if fetch == nil then return end
    fetch = nil
    -- 1. The disc you last threw, if it's still around: bring it back.
    -- 2. Otherwise a Wheee Disc you own: put it in your hand.
    -- 3. Otherwise: ask the spawner plugin to give you one (it answers on discgolf:give_result).
    -- (spawnDisc above makes a plain disc object, but you can't pick that up, so it isn't used.)
    vise.log("Disc golf: F11 pressed; checking the last disc")
    if disc and call("ENTITY::DOES_ENTITY_EXIST", "h->b", disc) then
        bringDisc(disc, ped, pos)
    elseif equipDisc(ped) then
        say(DISCS[fly.di].title .. " in your hand.", 4)
    elseif giveAskedAt and clock - giveAskedAt < 25 then
        say("Still getting your disc...", 3)
    elseif spawnerVersion and spawnerVersion >= "0.5.0" then
        giveAskedAt = clock
        vise.log("Disc golf: F11: asking the spawner plugin to give you a Wheee Disc")
        vise.events.emit("discgolf:give_item", { item = string.format("0x%08X", DISC_WEAPON) })
        say("Getting you a Wheee Disc...", 4)
    else
        vise.log("Disc golf: F11: can't give a disc, spawner plugin version is " .. tostring(spawnerVersion)
            .. " (needs 0.5.0 or later)")
        say("No disc, and the plugin is too old to give one. Rebuild it (steps in the README), or get one: "
            .. "F4 > Weapon Menu > Acquire / Equip Weapon > Tools & Sports > Wheee Disc", 10)
    end
end

---------------------------------------------------------------- holes and rounds

local function startHole(i)
    holeIdx = i
    throws, holeDone, lastDist, crs.adv = 0, false, nil, nil
    blipFor = nil
end

local function roundTotals()
    local total, played, par = 0, 0, 0
    for i = 1, #course do
        if scores[i] then
            total += scores[i]
            played += 1
            par += crs.par(i)
        end
    end
    return total, played, par
end

local function finishHole()
    holeDone = true
    local h = hole()
    scores[holeIdx] = throws
    local hp = crs.par(holeIdx)
    local text = string.format("Hole %d (par %d): in for %d (%s).", holeIdx, hp, throws,
        throws == hp and "par" or (throws < hp and (hp - throws) .. " under" or (throws - hp) .. " over"))
    if fly.pw then text = fly.pw .. "! " .. text; fly.pw = nil end
    h.plays = (h.plays or 0) + 1
    h.total = (h.total or 0) + throws
    if h.best == nil or throws < h.best then
        h.best = throws
    end
    saveCourse()
    local total, played, parPlayed = roundTotals()
    if played == #course then
        local diff = total - parPlayed
        text ..= string.format(" Round done: %d (%s%d).", total, diff >= 0 and "+" or "", diff)
        if crs.best == nil or total < crs.best then
            crs.best = total
            crs.roundNewBest = true
            saveCourse()
            text ..= " New best round!"
        end
    end
    say(text, 8)
end

local function nextUnplayed()
    for i = holeIdx + 1, #course do
        if not scores[i] then return i end
    end
    return nil
end

---------------------------------------------------------------- input

local function pressed(key, pad)
    return vise.input.just_pressed(key)
        or (vise.input.pad_is_down("LB") and vise.input.pad_just_pressed(pad))
end

---------------------------------------------------------------- what am I looking at (F5)
-- Signatures as vise-menu uses them (raycast_from_camera_ex in trainer.cpp):
--   START_EXPENSIVE_SYNCHRONOUS_SHAPE_TEST_LOS_PROBE (v3 start, v3 end, i32 flags, Entity ignore, i32 4) -> i32
--   GET_SHAPE_TEST_RESULT (i32, i32*, AlignedVec3*, AlignedVec3*, Entity*, b) -> i32 (2 = done)
local rayHit = buffer.create(16)
local rayPos = buffer.create(16)
local rayNormal = buffer.create(16)
local rayEnt = buffer.create(16)

-- Casts a ray from a camera at (cx, cy, cz) turned rx (tilt) and rz (heading), both radians.
-- Returns nil when nothing was hit within 150 m, or a table:
--   { x, y, z = where it hit, dist, ent = the entity bytes (empty for the map), map = true for the map }
local function castRay(cx, cy, cz, rx, rz, ignore)
    local fx = -math.sin(rz) * math.cos(rx)
    local fy = math.cos(rz) * math.cos(rx)
    local fz = math.sin(rx)
    local sx, sy, sz = cx + fx * 1.25, cy + fy * 1.25, cz + fz * 1.25
    local ex, ey, ez = cx + fx * 150, cy + fy * 150, cz + fz * 150
    local handle = vise.native.call("SHAPETEST::START_EXPENSIVE_SYNCHRONOUS_SHAPE_TEST_LOS_PROBE",
        "v3,v3,i32,h,i32->i32", sx, sy, sz, ex, ey, ez, -1, ignore, 4)
    if handle == nil or handle == 0 then return nil, "no_ray" end
    for _, b in ipairs({ rayHit, rayPos, rayNormal, rayEnt }) do buffer.fill(b, 0, 0) end
    local status = vise.native.call("SHAPETEST::GET_SHAPE_TEST_RESULT", "i32,buf,buf,buf,buf,b->i32",
        handle, rayHit, rayPos, rayNormal, rayEnt, false)
    local hit = buffer.readi32(rayHit, 0)
    if status ~= 2 or hit == 0 then return nil, "nothing" end
    local hx, hy, hz = buffer.readf32(rayPos, 0), buffer.readf32(rayPos, 4), buffer.readf32(rayPos, 8)
    local empty = buffer.readu32(rayEnt, 0) == 0 and buffer.readu32(rayEnt, 4) == 0
        and buffer.readu32(rayEnt, 8) == 0 and buffer.readu32(rayEnt, 12) == 0
    return {
        x = hx, y = hy, z = hz,
        dist = math.sqrt((hx - cx) ^ 2 + (hy - cy) ^ 2 + (hz - cz) ^ 2),
        ent = buffer.readstring(rayEnt, 0, 16),
        map = empty,
    }
end

-- Says what a ray hit. Returns the model code when it hit an object.
local function nameHit(r, why)
    if r == nil then
        say(why == "no_ray" and "Look-at: the game gave no ray. Try again." or "Look-at: nothing hit within 150 m.")
        return nil
    end
    vise.log(string.format("Disc golf: look-at hit at %.1f, %.1f, %.1f, %.1f m away", r.x, r.y, r.z, r.dist))
    if r.map then
        say(string.format("Look-at: part of the map (ground or building), %.1f m away. Can't be spawned.", r.dist), 8)
        return nil
    end
    -- Ask the spawner whether this is one of our objects, or a piece of one (logged as "F5 check").
    local hex = {}
    for i = 1, #r.ent do hex[i] = string.format("%02X", string.byte(r.ent, i)) end
    pcall(vise.events.emit, "discgolf:who", { handle = table.concat(hex) })
    local model = call("ENTITY::GET_ENTITY_MODEL", "h->u64", r.ent)
    if model == nil then
        say(string.format("Look-at: hit something %.1f m away but couldn't read its model.", r.dist), 8)
        return nil
    end
    vise.log(string.format("Disc golf: look-at object model %s", tostring(model)))
    say(string.format("Look-at: object model %s, %.1f m away (also in vise.log)", tostring(model), r.dist), 10)
    return model
end

identifyAimed = function(ped)
    local cx, cy, cz = vise.native.call("CAMERA::GET_GAMEPLAY_CAM_COORD", "->v3")
    local rx, _, rz = vise.native.call("CAMERA::GET_GAMEPLAY_CAM_ROT", "i32->v3", 2)
    if math.abs(rx) > 6.3 or math.abs(rz) > 6.3 then
        rx, rz = math.rad(rx), math.rad(rz) -- in case the game gives degrees
    end
    nameHit(castRay(cx, cy, cz, rx, rz, ped))
end

---------------------------------------------------------------- course editor (top-down view)
-- F1 (or LB + right stick click) opens a camera high above you looking straight down.
--   WASD / left stick : move the crosshair     Shift : faster
--   Z / RT : zoom in     X / LT : zoom out
--   T / X button : tee for this hole here      G / Y button : basket for this hole here
--   PgDn / D-pad right : next hole (makes one after the last)   PgUp / D-pad left : previous hole
--   Enter / A : close and stand at the crosshair
--   F1, Backspace or B : close and go back to where you were
--   C / right stick click : free camera (fly and look around, see "free camera" below)

local FREEZE_PED = FREEZE -- the real FREEZE_ENTITY_POSITION (h,b->)
local ED_CAM_HASH = vise.joaat("DEFAULT_SCRIPTED_CAMERA")
local ED_PITCH = math.rad(-89.5)
local ed = { on = false, cam = nil, x = 0, y = 0, ground = nil, height = 60, camZ = 0,
    marks = {}, link = nil, groundLogged = false, noGround = false,
    -- free camera
    free = false, fx = 0, fy = 0, fz = 0, yaw = 0, pitch = 0, aim = nil, aimAt = -1,
    pick = 1, pickScale = 1, placed = {}, placeN = 0 }
local gzBuf = buffer.create(16)
local gnBuf = buffer.create(16)

local function groundAt(x, y, fromZ)
    buffer.writef32(gzBuf, 0, 0)
    local ok, found = pcall(vise.native.call, "MISC::GET_GROUND_Z_AND_NORMAL_FOR_3D_COORD", "v3,buf,buf->b",
        x, y, fromZ, gzBuf, gnBuf)
    if not ed.groundLogged then
        ed.groundLogged = true
        vise.log(string.format("Disc golf: editor ground probe ok=%s found=%s z=%.2f", tostring(ok), tostring(found),
            buffer.readf32(gzBuf, 0)))
    end
    if ok and found then return buffer.readf32(gzBuf, 0) end
    return nil
end

local function editorExit(ped, standAt)
    call("CAMERA::RENDER_SCRIPT_CAMS", "b,b,i32,b,b,i32->", false, true, 400, true, false, 0)
    if ed.cam ~= nil then
        local exists = call("CAMERA::DOES_CAM_EXIST", "i32->b", ed.cam)
        if exists then
            call("CAMERA::SET_CAM_ACTIVE", "i32,b->", ed.cam, false)
            call("CAMERA::DESTROY_CAM", "i32,b->", ed.cam, false)
        end
    end
    call("STREAMING::CLEAR_FOCUS", "->")
    if ped then
        call(FREEZE_PED, "h,b->", ped, false)
        if standAt then
            local _, err = call("ENTITY::SET_ENTITY_COORDS", "h,v3,b,b,b,b,f32->", ped,
                standAt.x, standAt.y, standAt.z + 1.0, false, false, false, false, 0)
            if err then vise.log("Disc golf: editor move failed " .. tostring(err)) end
        end
    end
    if ed.photo then ed.photoOff("editor closed") end
    ed.on, ed.cam, ed.marks, ed.link = false, nil, {}, nil
    ed.free, ed.aim = false, nil
    vise.log("Disc golf: editor closed (camera given back)")
    crs.export("editor closed")
end

local function editorEnter(ped, pos)
    ed.x, ed.y = pos.x, pos.y
    ed.ground = groundAt(pos.x, pos.y, pos.z + 30) or (pos.z - 1)
    ed.height = 60
    ed.camZ = ed.ground + ed.height
    local cam, err = call("CAMERA::CREATE_CAMERA_WITH_PARAMS", "u32,v3,v3,f32,b,i32->i32", ED_CAM_HASH,
        ed.x, ed.y, ed.camZ, ED_PITCH, 0, 0, 50, true, 2)
    vise.log("Disc golf: editor camera " .. tostring(cam) .. " " .. tostring(err))
    if not cam or cam == 0 then
        say("Couldn't open the overhead view. Send me the Disc golf lines from vise.log.")
        return
    end
    ed.cam = cam
    ed.on = true
    call("CAMERA::SET_CAM_ACTIVE", "i32,b->", cam, true)
    call("CAMERA::RENDER_SCRIPT_CAMS", "b,b,i32,b,b,i32->", true, true, 400, true, false, 0)
    local _, ferr = call(FREEZE_PED, "h,b->", ped, true)
    vise.log("Disc golf: editor open, player held still " .. tostring(ferr))
    say(string.format("Course editor: %s, hole %d. T = tee, G = basket, 3 / 4 / 5 = par, F1 = close.", crs.list[crs.idx].name,
        holeIdx), 5)
end

local function keyOrPad(key, pad)
    return vise.input.just_pressed(key) or vise.input.pad_just_pressed(pad)
end

---------------------------------------------------------------- free camera (inside the editor)
-- C (or right stick click) in the editor switches between the overhead view and a free camera.
-- The free camera flies through anything (it's a camera, not you) and aims with the crosshair:
--   W / S forward / back where you look   A / D sideways   E / Q up / down (pad RT / LT)
--   arrow keys (or right stick, or the mouse after F2) look around   Shift faster
--   F5 : what's under the crosshair; if it's an object, it becomes the prop to place
--   R / D-pad up : next prop to place     - / = : smaller / bigger
--   P / RB : place that prop where the crosshair hits, facing the way you look
--   U / D-pad down : take the last placed prop away
--   T / G : tee / basket for this hole where the crosshair hits
-- Placed props are for trying things out. They stay until the script is taken out, and every
-- placement is logged with its code, spot, heading and scale so it can become a real part.
local PLACE_LIST = {
    -- Our basket (test 2): the rack model mint_skateboards_dsp_01a rewritten by discgolf_basket_zdr.py. It is built
    -- at 0.30 of real size, so the third value makes x1.00 in the editor real size (x3.33 sent to the plugin).
    { "disc golf basket (test 2)", "0x6EFFD188BE34A35C", 1 / 0.30 },
    { "concrete barrier", "0x46CF3DD9DA1C93F4" }, { "fence panel", "0xC859400E45502CFE" },
    { "dumpster", "0x37344E9D4CB00B1C" }, { "trash can", "0x28461109CD2F77E4" },
    { "wooden bin + wire bin", "0x90985F3AA7604586" }, { "metal table", "0x613FEE213E882E7C" },
    { "pole Mike found", "0x9FE9058B914FC4F0" }, { "wooden boards", "0xCF44281CABEE0D45" },
    { "concrete piece", "0xA7118150DF1A8ECF" },
}
local FREE_SPEED = 6 -- metres a second; Shift is 4 times that
local FREE_TURN = math.rad(90) -- degrees a second at full stick

local function freeEnter()
    -- Start a little back from the overhead crosshair, looking at it 45 degrees down.
    local d = math.min(ed.height, 20)
    ed.yaw = 0 -- facing north
    ed.pitch = math.rad(-45)
    ed.fx, ed.fy = ed.x, ed.y - d * 0.7
    ed.fz = (ed.ground or ed.camZ - ed.height) + d * 0.7
    ed.free, ed.aim, ed.aimAt = true, nil, -1
    vise.log(string.format("Disc golf: free camera on at %.1f, %.1f, %.1f", ed.fx, ed.fy, ed.fz))
    say("Free camera. WASD fly, E / Q up / down, arrows look, G basket here, T tee here, P place, C back to overhead.", 6)
end

local function freeLeave()
    ed.free, ed.aim = false, nil
    ed.x, ed.y = ed.fx, ed.fy
    vise.log("Disc golf: free camera off, back to the overhead view")
end

local function freeStep(dt, ped)
    -- Look
    local turn, tilt = -vise.input.pad_axis("RX"), vise.input.pad_axis("RY")
    if vise.input.is_down("LEFT") and not phoneIsOpen() then turn += 1 end
    if vise.input.is_down("RIGHT") and not phoneIsOpen() then turn -= 1 end
    if vise.input.is_down("UP") and not phoneIsOpen() then tilt += 1 end
    if vise.input.is_down("DOWN") and not phoneIsOpen() then tilt -= 1 end
    ed.yaw = (ed.yaw + math.clamp(turn, -1, 1) * FREE_TURN * dt) % (2 * math.pi)
    ed.pitch = math.clamp(ed.pitch + math.clamp(tilt, -1, 1) * FREE_TURN * 0.8 * dt, math.rad(-89), math.rad(89))

    -- Fly. Front for heading h is (-sin h, cos h), as vise-menu works it out (trainer.cpp ~16020).
    local cp = math.cos(ed.pitch)
    local fwx, fwy, fwz = -math.sin(ed.yaw) * cp, math.cos(ed.yaw) * cp, math.sin(ed.pitch)
    local rtx, rty = math.cos(ed.yaw), math.sin(ed.yaw)
    local mx = vise.input.pad_axis("LX")
    local my = vise.input.pad_axis("LY")
    if vise.input.is_down("W") then my += 1 end
    if vise.input.is_down("S") then my -= 1 end
    if vise.input.is_down("D") then mx += 1 end
    if vise.input.is_down("A") then mx -= 1 end
    local mz = vise.input.pad_axis("RT") - vise.input.pad_axis("LT")
    if vise.input.is_down("E") then mz += 1 end
    if vise.input.is_down("Q") then mz -= 1 end
    mx, my, mz = math.clamp(mx, -1, 1), math.clamp(my, -1, 1), math.clamp(mz, -1, 1)
    local speed = FREE_SPEED
    if vise.input.is_down("SHIFT") or vise.input.pad_is_down("LS") then speed *= 4 end
    ed.fx += (fwx * my + rtx * mx) * speed * dt
    ed.fy += (fwy * my + rty * mx) * speed * dt
    ed.fz += (fwz * my + mz) * speed * dt
    call("CAMERA::SET_CAM_COORD", "i32,v3,b->", ed.cam, ed.fx, ed.fy, ed.fz, false)
    call("CAMERA::SET_CAM_ROT", "i32,v3,i32,b->", ed.cam, ed.pitch, 0, ed.yaw, 2, false)
    call("STREAMING::SET_FOCUS_POS_AND_VEL", "v3,v3->", ed.fx, ed.fy, ed.fz, 0, 0, 0)

    -- What the crosshair points at, ten times a second
    if clock - ed.aimAt > 0.1 then
        ed.aimAt = clock
        local okR, r = pcall(castRay, ed.fx, ed.fy, ed.fz, ed.pitch, ed.yaw, ped)
        ed.aim = okR and r or nil
    end
    ed.noGround = (ed.aim == nil)
    ed.ground = ed.aim and ed.aim.z or ed.ground

    if vise.input.just_pressed("F5") then
        local okR, r, why = pcall(castRay, ed.fx, ed.fy, ed.fz, ed.pitch, ed.yaw, ped)
        local model = okR and nameHit(r, why) or nil
        if model then
            local code = tostring(model)
            local idx = nil
            for i, item in ipairs(PLACE_LIST) do
                if string.upper(item[2]) == string.upper(code) then idx = i end
            end
            if idx == nil then
                table.insert(PLACE_LIST, { "F5 find " .. code, code })
                idx = #PLACE_LIST
            end
            ed.pick = idx
            say(string.format("Prop to place: %s. P puts one at the crosshair.", PLACE_LIST[idx][1]), 6)
        end
    end
    if keyOrPad("R", "DPAD_UP") and not phoneIsOpen() then
        ed.pick = ed.pick % #PLACE_LIST + 1
        say("Prop to place: " .. PLACE_LIST[ed.pick][1], 3)
    end
    if vise.input.just_pressed("MINUS") then ed.pickScale = math.max(0.1, ed.pickScale / 1.1) end
    if vise.input.just_pressed("EQUALS") then ed.pickScale = math.min(5, ed.pickScale * 1.1) end

    local at = ed.aim and { x = ed.aim.x, y = ed.aim.y, z = ed.aim.z } or nil
    if keyOrPad("P", "RB") and not vise.input.pad_is_down("LB") then
        if at == nil then
            say("The crosshair isn't on anything within 150 m.")
        elseif holdsOurModel(PLACE_LIST[ed.pick][2]) and not streamReady() then
            say(string.format("Our basket model isn't safe to load yet. Try again in %.0f s.",
                STREAM_WAIT - worldTime), 4)
        elseif PLACE_LIST[ed.pick][1] == "disc golf basket (test 2)" then
            -- A basket placed with P used to be only a prop: throws were scored against the hole's real basket
            -- somewhere else (Mike's vise.log 2026-12-13: placed_1, no catches). So P with the basket does what
            -- G does: it moves this hole's basket here, at real size.
            hole().basket = { x = at.x, y = at.y, z = at.z }
            hole().best = nil
            hole().plays, hole().total = 0, 0
            objAskNow = true
            saveCourse()
            startHole(holeIdx)
            vise.log(string.format("Disc golf: P with the basket: hole %d's basket moved to %.2f, %.2f, %.2f",
                holeIdx, at.x, at.y, at.z))
            say(string.format("Basket for hole %d set here (P with the basket works like G).", holeIdx), 5)
        else
            ed.placeN += 1
            local id = string.format("placed_%d", ed.placeN)
            local item = PLACE_LIST[ed.pick]
            local built = item[3] or 1 -- our own models are built small; this brings them to real size
            vise.events.emit("discgolf:obj_spawn", {
                id = id, model = item[2], x = at.x, y = at.y, z = at.z, heading = ed.yaw,
                scale = ed.pickScale * built, ground = false, freeze = true, dynamic = false,
            })
            table.insert(ed.placed, id)
            vise.log(string.format("Disc golf: placed %s = %s %s at %.2f, %.2f, %.2f, heading %.3f, scale x%.2f (sent x%.3f)",
                id, item[1], item[2], at.x, at.y, at.z, ed.yaw, ed.pickScale, ed.pickScale * built))
            say(string.format("Placed %s (x%.2f).", item[1], ed.pickScale), 3)
        end
    end
    if keyOrPad("U", "DPAD_DOWN") and #ed.placed > 0 and not phoneIsOpen() then
        local id = table.remove(ed.placed)
        vise.events.emit("discgolf:obj_delete", { id = id })
        vise.log("Disc golf: took away " .. id)
        say("Took the last one away.", 3)
    end
    return at
end

-- Logs each press of these keys, so vise.log shows what reached the script (Mike pressed G and the log had
-- nothing, 2026-12-13). Uses is_down with its own edge check, so it can't use up a just_pressed the
-- editor itself reads.
local KEY_LOG_EDITOR = { "T", "G", "P", "U", "R", "C", "F5", "MINUS", "EQUALS", "F1", "BACKSPACE", "3", "4", "5" }
local KEY_LOG_OUTSIDE = { "T", "G", "P" }
local keyWasDown = {}
local function logKeys(keys, where)
    for _, k in ipairs(keys) do
        local okD, down = pcall(vise.input.is_down, k)
        down = okD and down == true
        local key = where .. k
        if down and not keyWasDown[key] then
            vise.log(string.format("Disc golf: key %s pressed (%s)", k, where))
        end
        keyWasDown[key] = down
    end
end

-- Returns true while the editor owns this tick.
---------------------------------------------------------------- map photo (inside the editor)
-- Mike, 22:21: M (pad: hold left stick in, click right stick) in the overhead view frames the whole course straight
-- down, north up, with nothing drawn on screen, for a screenshot that becomes the course's phone map. M again goes back
-- to the editor. The phone map draws the course lines itself (in-game lines dropped, Mike 02:50). Hiding the game HUD: HUD::_SET_HUD_ENABLED
-- 0xE51744387071BD00 "b->" (VISE docs/natives-verified-1.0.2.1.md line 78) and MAP::_SET_SHOW_MINIMAP_OVERRIDE
-- "b->" (docs/re-deep/cam-hud-streaming-1.0.2.1.md line 138, the DISPLAY_RADAR replacement); both used the same way
-- by VISE's scripts/examples/photo_mode_director.luau. Alignment comes from where the game itself projects each tee
-- and basket on screen (GET_SCREEN_COORD_FROM_WORLD_COORD), so it doesn't depend on the camera's FOV.
function ed.photoKey()
    return vise.input.just_pressed("M") or (vise.input.pad_is_down("LS") and vise.input.pad_just_pressed("RS"))
end
function ed.hud(show)
    local _, e1 = call("0xE51744387071BD00", "b->", show)
    local _, e2 = call("MAP::_SET_SHOW_MINIMAP_OVERRIDE", "b->", show)
    vise.log("Disc golf: map photo: game HUD and minimap " .. (show and "on" or "off") .. " (" .. tostring(e1) .. ", " .. tostring(e2) .. ")")
end
function ed.photoOn()
    local x0, x1, y0, y1, zs, n = math.huge, -math.huge, math.huge, -math.huge, 0, 0
    for _, h in ipairs(course) do
        for _, t in ipairs({ h.tee or false, h.basket or false }) do
            if t then
                x0, x1, y0, y1 = math.min(x0, t.x), math.max(x1, t.x), math.min(y0, t.y), math.max(y1, t.y)
                zs, n = zs + t.z, n + 1
            end
        end
    end
    if n == 0 then say("Set a tee or a basket on this course first.") return end
    if ed.free then freeLeave() end
    -- the area the phone's map shows: the course plus a margin, made as tall as the map (1.35 x its width)
    local w, h = (x1 - x0) * 1.15 + 40, (y1 - y0) * 1.15 + 40
    if h < w * 1.35 then h = w * 1.35 else w = h / 1.35 end
    local asp = view.h / math.max(view.w, 1)
    -- FOV 50 is up-and-down (Mike's log 02:44: 551 m of ground top to bottom from 592 m up), and the camera's
    -- -89.5 tilt looks height * tan(0.5) north of it, so it sits that far south.
    local ht = math.clamp(math.max(h / 2, w / 2 * asp) / math.tan(math.rad(25)) / 0.96, 30, 2000)
    ed.photo = { cx = (x0 + x1) / 2, cy = (y0 + y1) / 2 - ht * math.tan(math.rad(0.5)), z = zs / n, t = 0, height = ht }
    ed.hud(false)
    vise.log(string.format("Disc golf: map photo: framing %s (%d tees and baskets), area %.0f x %.0f m", crs.list[crs.idx].name,
        n, w, h))
end
function ed.photoOff(why)
    ed.photo = nil
    ed.hud(true)
    vise.log("Disc golf: map photo: off (" .. why .. "), game HUD back on")
end
-- Every frame: hold the camera; after it settles, check the map area fills the screen and nudge until it does.
function ed.photoStep(dt)
    local p = ed.photo
    -- every frame, in case the game sets them back
    call("0xE51744387071BD00", "b->", false)
    call("MAP::_SET_SHOW_MINIMAP_OVERRIDE", "b->", false)
    call("CAMERA::SET_CAM_COORD", "i32,v3,b->", ed.cam, p.cx, p.cy, p.z + p.height, false)
    call("CAMERA::SET_CAM_ROT", "i32,v3,i32,b->", ed.cam, ED_PITCH, 0, 0, 2, false)
    call("STREAMING::SET_FOCUS_POS_AND_VEL", "v3,v3->", p.cx, p.cy, p.z, 0, 0, 0)
    ed.x, ed.y, ed.height, ed.camZ = p.cx, p.cy, p.height, p.z + p.height
    p.t += dt
    if p.done then
        local P = ed.photoPts
        for _ = 1, 3 do
            local r = P and table.remove(P, 1)
            if r then vise.log(string.format("Disc golf: map photo: point %.2f, %.2f at screen %.4f, %.4f", r[1], r[2], r[3], r[4])) end
        end
        return
    end
    if p.t < 1 then return end
    p.done = true
    ed.photoFit()
end
local function editorStep(dt, ped, pos)
    if ed.on then
        logKeys(KEY_LOG_EDITOR, ed.free and "editor, free camera" or "editor, overhead view")
    else
        logKeys(KEY_LOG_OUTSIDE, "outside the editor: these only work in the editor, F1 opens it")
    end
    local toggle = vise.input.just_pressed("F1")
        or (vise.input.pad_is_down("LB") and vise.input.pad_just_pressed("RS"))
    if not ed.on then
        if toggle then
            if phoneIsOpen() then
                say("Put the phone away first, then press F1.")
            else
                editorEnter(ped, pos)
            end
        end
        return ed.on
    end

    if toggle or vise.input.just_pressed("BACKSPACE") or vise.input.pad_just_pressed("B") then
        editorExit(ped, nil)
        say("Editor closed.")
        return true
    end
    local exists = call("CAMERA::DOES_CAM_EXIST", "i32->b", ed.cam)
    if not exists then
        editorExit(ped, nil)
        say("The game took the camera back, so the editor closed.")
        return true
    end

    if ed.photoKey() then
        if ed.photo then ed.photoOff("M pressed") else ed.photoOn() end
        return true
    end
    if ed.photo then ed.photoStep(dt) return true end
    if keyOrPad("C", "RS") then
        if ed.free then freeLeave() else freeEnter() end
    end
    local here
    if ed.free then
        here = freeStep(dt, ped)
    else
        -- Move and zoom
        local mx = vise.input.pad_axis("LX")
        local my = vise.input.pad_axis("LY")
        if vise.input.is_down("W") then my += 1 end
        if vise.input.is_down("S") then my -= 1 end
        if vise.input.is_down("D") then mx += 1 end
        if vise.input.is_down("A") then mx -= 1 end
        local speed = ed.height * 0.9
        if vise.input.is_down("SHIFT") or vise.input.pad_is_down("LS") then speed *= 3 end
        ed.x += math.clamp(mx, -1, 1) * speed * dt
        ed.y += math.clamp(my, -1, 1) * speed * dt
        local zoom = vise.input.pad_axis("LT") - vise.input.pad_axis("RT")
        if vise.input.is_down("Z") then zoom -= 1 end
        if vise.input.is_down("X") then zoom += 1 end
        ed.height = math.clamp(ed.height * math.exp(zoom * 1.3 * dt), 10, 2000)

        local g = groundAt(ed.x, ed.y, ed.camZ + 50)
        ed.noGround = (g == nil)
        if g then ed.ground = g end
        local want = ed.ground + ed.height
        ed.camZ += (want - ed.camZ) * math.min(1, 6 * dt)
        call("CAMERA::SET_CAM_COORD", "i32,v3,b->", ed.cam, ed.x, ed.y, ed.camZ, false)
        call("CAMERA::SET_CAM_ROT", "i32,v3,i32,b->", ed.cam, ED_PITCH, 0, 0, 2, false)
        call("STREAMING::SET_FOCUS_POS_AND_VEL", "v3,v3->", ed.x, ed.y, ed.ground, 0, 0, 0)
        here = (not ed.noGround) and { x = ed.x, y = ed.y, z = ed.ground } or nil
    end

    -- Place things
    if keyOrPad("T", "X") then
        if here == nil then
            say("No ground found under the crosshair. Move a little and try again.")
        else
            -- Facing: the way the free camera looks, or the top of the screen in the overhead view.
            hole().tee = { x = here.x, y = here.y, z = here.z, heading = ed.free and ed.yaw or 0 }
            objAskNow = true
            saveCourse()
            startHole(holeIdx)
            say(string.format("Tee for hole %d set.", holeIdx))
        end
    end
    if keyOrPad("G", "Y") then
        if here == nil then
            say("No ground found under the crosshair. Move a little and try again.")
        else
            hole().basket = here
            vise.log(string.format("Disc golf: G: hole %d's basket set at %.2f, %.2f, %.2f", holeIdx, here.x, here.y, here.z))
            hole().best = nil
            hole().plays, hole().total = 0, 0
            objAskNow = true
            saveCourse()
            startHole(holeIdx)
            say(string.format("Basket for hole %d set.", holeIdx))
        end
    end
    -- Par for this hole: 3 / 4 / 5 on the keyboard (either view), RB cycles 3, 4, 5 in the overhead view
    -- (in the free camera RB places a prop).
    do
        local want = nil
        if vise.input.just_pressed("3") then want = 3 end
        if vise.input.just_pressed("4") then want = 4 end
        if vise.input.just_pressed("5") then want = 5 end
        if not ed.free and vise.input.pad_just_pressed("RB") then
            local p = crs.par(holeIdx)
            want = (p >= 5) and 3 or p + 1
        end
        if want then
            hole().par = (want ~= 3) and want or nil
            saveCourse()
            vise.log(string.format("Disc golf: %s hole %d is now par %d", crs.list[crs.idx].name, holeIdx, want))
            say(string.format("Hole %d: par %d.", holeIdx, want), 3)
        end
    end
    -- Courses (overhead view only; in the free camera the D-pad picks props). Home / D-pad up: next course.
    -- N / D-pad down twice within 4 s: a new course, empty, ready for its hole 1.
    if not ed.free and keyOrPad("HOME", "DPAD_UP") and not phoneIsOpen() then
        crs.switch(crs.idx % #crs.list + 1)
        say(string.format("%s (%d of %d): hole 1 of %d.", crs.list[crs.idx].name, crs.idx, #crs.list, #course), 5)
    end
    if not ed.free and keyOrPad("N", "DPAD_DOWN") and not phoneIsOpen() then
        if crs.newAsk and clock - crs.newAsk < 4 then
            crs.newAsk = nil
            -- Names for Mike's next two courses (Mike, 22:01: "Bogey Bluffs" second, "Hilltop Heartbreak" third).
            local key, nm = crs.newKey(), nil
            for _, want in ipairs({ "Bogey Bluffs", "Hilltop Heartbreak" }) do
                local used = false
                for _, c in ipairs(crs.list) do used = used or c.name == want end
                if not used and not nm then nm = want end
            end
            table.insert(crs.list, { name = nm or ("Course " .. string.sub(key, 2)), key = key, holes = { { plays = 0, total = 0 } } })
            crs.switch(#crs.list)
            vise.log(string.format("Disc golf: courses: made %s", crs.list[crs.idx].name))
            say(string.format("New course: %s. Set hole 1 with T and G.", crs.list[crs.idx].name), 6)
        else
            crs.newAsk = clock
            say("Make a new course? Press N (or D-pad down) again to confirm.", 4)
        end
    end
    -- Mike, 21:51: while the phone is out, D-pad left / right (and the arrow keys) only turn the app's pages.
    if keyOrPad("PAGEDOWN", "DPAD_RIGHT") and not phoneIsOpen() then
        if holeIdx == #course then
            table.insert(course, { tee = nil, basket = nil, best = nil, plays = 0, total = 0 })
            saveCourse()
        end
        startHole(holeIdx + 1)
        say(string.format("Editing hole %d of %d.", holeIdx, #course))
    end
    if keyOrPad("PAGEUP", "DPAD_LEFT") and holeIdx > 1 and not phoneIsOpen() then
        startHole(holeIdx - 1)
        say(string.format("Editing hole %d of %d.", holeIdx, #course))
    end
    if keyOrPad("RETURN", "A") then
        if here == nil then
            say("The crosshair isn't on the ground. Aim at the ground and press Enter again.")
        else
            editorExit(ped, here)
            say("You're at the crosshair.")
            return true
        end
    end

    -- Where every tee and basket sits on screen, for the HUD
    local marks = {}
    local cur = { tee = nil, basket = nil }
    for i, h in ipairs(course) do
        for _, kind in ipairs({ "tee", "basket" }) do
            local s = h[kind]
            if s then
                local p = project(s.x, s.y, s.z)
                if p then
                    table.insert(marks, { p[1], p[2], kind, i, i == holeIdx })
                    if i == holeIdx then cur[kind] = p end
                end
            end
        end
    end
    ed.marks = marks
    local hc = hole()
    if cur.tee and cur.basket and hc.tee and hc.basket then
        ed.link = { cur.tee, cur.basket, flat(hc.tee, hc.basket) }
    else
        ed.link = nil
    end
    return true
end

vise.events.on("vise.mods.restore_all", function()
    ed.wantClose = true
end)

---------------------------------------------------------------- real objects (discgolf-spawner.asi)
-- Luau can't spawn objects safely (the create task has to be pinned), so the plugin does it.
-- We send it requests with vise.events.emit and it answers on "discgolf:obj_result".
-- The plugin keeps an object that is already where we asked, so asking again is cheap.

local obj = { helloAt = 0, answered = false, warned = false, lastAsk = -100, started = false, results = {}, ground = {} }

local function partsSig()
    local s = {}
    for _, list in ipairs({ BASKET_PARTS, TEE_PARTS }) do
        for _, p in ipairs(list) do
            table.insert(s, string.format("%s/%.2f/%.1f/%s/%.3f/%.3f/%s", tostring(p.model), p.up or 0, p.turn or 0,
                tostring(p.flip == true), p.scale or 1, p.pitch or 0, tostring(p.bottom == true)))
        end
        table.insert(s, "|")
    end
    return table.concat(s, ",")
end

vise.events.on("discgolf:obj_hello_reply", function(p)
    obj.answered = true
    p = type(p) == "table" and p or {}
    if type(p.version) == "string" then spawnerVersion = p.version end
    vise.log(string.format("Disc golf: spawner plugin answered: version %s, objects %s, stuck tasks %s",
        tostring(p.version), tostring(p.objects), tostring(p.stuck_tasks)))
end)

-- The plugin's answer to discgolf:give_item (F11 with no disc).
vise.events.on("discgolf:give_result", function(p)
    if type(p) ~= "table" then return end
    local took = giveAskedAt and string.format("%.1f s", clock - giveAskedAt) or "?"
    giveAskedAt = nil
    vise.log(string.format("Disc golf: give result: item %s, ok %s, already had %s, reason '%s', took %s",
        tostring(p.item), tostring(p.ok), tostring(p.had), tostring(p.reason), took))
    if p.ok then
        say(DISCS[fly.di].title .. " in your hand.", 4)
    else
        say("Couldn't give you a disc (" .. tostring(p.reason) .. "). Send me vise.log.", 8)
    end
end)

-- Basket collision off. Our basket is the skateboard rack's model with new shapes, but its collision is
-- still the rack's: a flat wall, not the round basket. Facts: every reticle ray and F5 look-at that hit a
-- basket stopped on a flat face about 0.12 m south of the pole (y = -5950.28 to -5950.30 at hole 1 across
-- 1.4 m of x, out to 1.1 m from the pole; y = -5954.42 at hole 2), in the logs of 2026-12-14 00:44 to
-- 01:08, while the visible tray is only 0.29 m round. The game also still reports the rack's size for it
-- (1.77 x 0.04 x 0.89 m before the x3.33 scale). That wall gave Mike invisible obstacles at hole 1, kept
-- him from picking a disc out of hole 1's tray (the disc sat on the far side of it) and bounced short
-- throws away. Catches don't need it: the catch zone is worked out by this script. Trade-off: a miss now
-- goes through the basket instead of bouncing. ENTITY::SET_ENTITY_COLLISION 0xF6BAC47309907DF6 (h,b,b,b->)
-- and GET_ENTITY_COLLISION_DISABLED 0xF0BA562555D0522C (h->b): docs/natives-verified-1.0.2.1.md.
local BASKET_SOLID = false
local collisionDone = {}
basketCollisionOff = function(id, hex)
    if BASKET_SOLID or collisionDone[hex] or #hex ~= 32 then return end
    collisionDone[hex] = true
    local bytes = {}
    for i = 1, 32, 2 do
        local v = tonumber(string.sub(hex, i, i + 1), 16)
        if v == nil then return end
        bytes[#bytes + 1] = string.char(v)
    end
    local h = table.concat(bytes)
    local _, err = call("0xF6BAC47309907DF6", "h,b,b,b->", h, false, false, false)
    local off = call("0xF0BA562555D0522C", "h->b", h)
    vise.log(string.format("Disc golf: %s collision off (it was the skateboard rack's flat wall): %s; the game "
        .. "now says collision disabled = %s", id, err and ("FAILED " .. tostring(err)) or "ok", tostring(off)))
end

vise.events.on("discgolf:obj_result", function(p)
    if type(p) ~= "table" or type(p.id) ~= "string" then return end
    local before = obj.results[p.id]
    obj.results[p.id] = p
    if p.id == "flight_disc" then fly.onResult(p) end
    local bc, bh = string.match(p.id, "^c(%d+)_basket(%d+)_1$")
    if not bh then bc, bh = "1", string.match(p.id, "^basket(%d+)_1$") end
    if bh and tonumber(bc) == crs.idx then realBasket[tonumber(bh)] = (p.ok == true) end
    if bh and p.ok and type(p.handle) == "string" then basketCollisionOff(p.id, p.handle) end
    if p.kept and before and before.ok then return end -- already there, nothing new to say
    if p.ok then
        vise.log(string.format("Disc golf: %s is in the world at %.2f, %.2f, %.2f, heading %.2f",
            p.id, p.x or 0, p.y or 0, p.z or 0, p.heading or 0))
        local c = padCheck[p.id]
        if c and type(p.z) == "number" then
            -- Where the slab's top really is (read-back origin plus its top), against the ground at the
            -- middle and 1.5 m out each way, so a slope shows up.
            local top = p.z + TEE_PAD_TOP
            local fx, fy = -math.sin(c.h), math.cos(c.h)
            local lo, hi = c.gz, c.gz
            for _, d in ipairs({ { 1.5, 0 }, { -1.5, 0 }, { 0, 1.0 }, { 0, -1.0 } }) do
                local gx = c.x + fx * d[1] + fy * d[2]
                local gy = c.y + fy * d[1] - fx * d[2]
                local g = groundAt(gx, gy, c.gz + 2)
                if g then lo, hi = math.min(lo, g), math.max(hi, g) end
            end
            vise.log(string.format("Disc golf: tee pad %s: top of the slab at z %.2f, ground %.2f in the middle "
                .. "(%.2f to %.2f round it), so the top is %.0f cm above the middle (%.0f to %.0f cm round it)",
                p.id, top, c.gz, lo, hi, (top - c.gz) * 100, (top - hi) * 100, (top - lo) * 100))
        end
    else
        vise.log("Disc golf: " .. p.id .. " could not be spawned: " .. tostring(p.reason))
        say("Couldn't spawn " .. p.id .. ". Send me the Disc golf lines from vise.log.", 6)
    end
    if p.id == "spare_disc" and p.ok and not p.kept then
        say("New disc in front of you. Try picking it up.", 6)
    end
end)

-- The spawn request for one part standing on ground height gz.
local function partRequest(id, part, x, y, gz, heading)
    return {
        id = id,
        model = part.model,
        x = x, y = y, z = gz + (part.up or 0),
        heading = heading + math.rad(part.turn or 0),
        pitch = part.pitch or 0, -- radians, tips it forwards; pi / 2 lays the concrete slab flat
        roll = part.flip and math.pi or 0, -- radians; pi = upside down
        z_is_top = part.flip == true, -- for a flipped part, z is where its top (old bottom) goes
        z_is_bottom = part.flip ~= true and part.bottom == true, -- z is where its lowest point goes
        scale = part.scale or 1,
        ground = false, -- we set the height ourselves: ground plus "up"
        freeze = true,
        dynamic = false,
    }
end

local function askPart(id, part, spot, heading)
    local done = obj.results[id]
    if done and done.ok == false then return end -- failed once; tried again after a script reload
    if holdsOurModel(part.model) and not streamReady() then
        if not streamHoldLogged[id] then
            streamHoldLogged[id] = true
            vise.log(string.format("Disc golf: holding basket spawn %s until the screen has been faded in %d s "
                .. "(%.0f s so far), so vise-vfs can swap our model in first", id, STREAM_WAIT, worldTime))
        end
        return
    end
    -- Measure the ground once per spot and keep it, even across reloads, so our own object
    -- sitting there can't fool the probe and creep upward.
    local key = string.format("%.2f,%.2f,%.2f", spot.x, spot.y, spot.z)
    local g = obj.ground[id] or vise.storage.get("ground_" .. id)
    if type(g) ~= "table" or g.key ~= key or type(g.z) ~= "number" then
        g = { key = key, z = groundAt(spot.x, spot.y, spot.z + 2) or spot.z }
        vise.storage.set("ground_" .. id, g)
    end
    obj.ground[id] = g
    if part == TEE_PAD then
        padCheck[id] = { gz = g.z, x = spot.x, y = spot.y, h = heading + math.rad(part.turn or 0) }
    end
    vise.events.emit("discgolf:obj_spawn", partRequest(id, part, spot.x, spot.y, g.z, heading))
end

-- Runs on every tick, also while the editor is open.

local function objectsStep(pos)
    if #BASKET_PARTS == 0 and #TEE_PARTS == 0 then return end
    if not obj.started then
        obj.started = true
        local sig = partsSig()
        if vise.storage.get("parts_sig") ~= sig then
            -- The part lists changed since last time, so the old objects go first.
            vise.events.emit("discgolf:obj_clear", nil)
            vise.storage.set("parts_sig", sig)
            vise.log("Disc golf: part lists changed, asked the spawner to clear old objects")
        end
        vise.events.emit("discgolf:obj_hello", nil)
        obj.helloAt = clock
        vise.log(string.format("Disc golf: real objects on: %d basket part(s), %d tee part(s)",
            #BASKET_PARTS, #TEE_PARTS))
    end
    if not obj.answered then
        if not obj.warned and clock - obj.helloAt > 5 then
            obj.warned = true
            vise.log("Disc golf: the spawner plugin did not answer. Is discgolf-spawner.asi in the plugins folder?")
            say("The disc golf spawner plugin isn't answering. See vise.log.", 6)
        end
        return
    end
    -- Ask again every 5 s (the plugin keeps what's there), or at once after a tee or basket was placed.
    if not objAskNow and clock - obj.lastAsk < 5 then return end
    objAskNow = false
    obj.lastAsk = clock
    for ci, c in ipairs(crs.list) do
    for i, h in ipairs(c.holes) do
        if h.basket and flat(pos, h.basket) < OBJECT_RANGE then
            for k, part in ipairs(BASKET_PARTS) do
                askPart(crs.partId("basket", ci, i, k), part, h.basket, 0)
            end
        end
        if h.tee and flat(pos, h.tee) < OBJECT_RANGE then
            -- Face the basket. With no basket yet, face the way you looked when you set the tee. Both are
            -- worked out on every ask, so moving either one turns the pad (the plugin replaces it).
            local face = h.tee.heading or 0
            if h.basket then
                -- Heading (radians) that points an object's front at the basket. vise-menu uses
                -- front = (-sin h, cos h) to put a spawn in front of you (trainer.cpp, object spawner).
                face = math.atan2(-(h.basket.x - h.tee.x), h.basket.y - h.tee.y)
            end
            for k, part in ipairs(TEE_PARTS) do
                askPart(crs.partId("tee", ci, i, k), part, h.tee, face)
            end
        end
    end
    end
end

---------------------------------------------------------------- tick

local holeAdvanceAt = nil

local function phoneFind(ped)
    phoneEnt = nil
    local model = call("MOBILE::_GET_MOBILE_PHONE_MODEL_FOR_PED", "h->u32", ped)
    for _, name in ipairs({ "ENTITY::_GET_ENTITY_ATTACHED_TO_PED_RIGHT_HAND", "ENTITY::_GET_ENTITY_ATTACHED_TO_PED_LEFT_HAND" }) do
        local e = call(name, "h->h", ped)
        if e and vise.native.handle_valid(e) then
            local m = call("ENTITY::GET_ENTITY_MODEL", "h->u32", e)
            if type(m) == "number" and m ~= 0 and m == model then
                phoneEnt = e
                vise.log("Disc golf: phone found in your hand (object " .. tostring(e) .. ")")
                return
            end
        end
    end
    faceTries += 1
    if faceTries == 20 then
        vise.log("Disc golf: could not find the phone in your hand; the card uses the numpad spot")
    end
end

local faceMiss = 0
local function phoneTrack(ped)
    -- Keep the last good corners through a missed read or two, so the card doesn't flick
    -- back to the numpad spot for a frame.
    faceMiss += 1
    if faceMiss > 15 then faceQuad = nil end
    if faceTries >= 20 or ped == nil then return end
    if phoneEnt == nil or not vise.native.handle_valid(phoneEnt) then
        phoneFind(ped)
        if phoneEnt == nil then return end
    end
    local q = {}
    for i = 0, 3 do
        local ox = (i == 0 or i == 3) and PHONE_FACE[1] or PHONE_FACE[2]
        local oz = i < 2 and PHONE_FACE[4] or PHONE_FACE[3]
        local x, y, z = call("ENTITY::GET_OFFSET_FROM_ENTITY_IN_WORLD_COORDS", "h,v3->v3", phoneEnt, ox, 0, oz)
        if type(x) ~= "number" then
            phoneEnt = nil
            return
        end
        local sp = project(x, y, z)
        if sp == nil or sp[1] < -0.5 or sp[1] > 1.5 or sp[2] < -0.5 or sp[2] > 1.5 then return end
        q[i * 2 + 1], q[i * 2 + 2] = sp[1], sp[2]
    end
    -- Only a screen of some size, the right way up, counts.
    if q[3] - q[1] > 0.03 and q[8] - q[2] > 0.08 then
        faceQuad = q
        faceMiss = 0
        if not faceLogged then
            faceLogged = true
            vise.log(string.format("Disc golf: phone screen found at %.3f,%.3f %.3f,%.3f %.3f,%.3f %.3f,%.3f",
                q[1], q[2], q[3], q[4], q[5], q[6], q[7], q[8]))
        end
    end
end

-- The height the catch zone is measured from. The catch numbers (CATCH_LOW, CATCH_HIGH, TRAY_LOW) are heights
-- above the bottom of the pole, so they must start where the real basket stands, not at the saved basket spot:
-- F10 (now F6) used to save where you stand (GET_ENTITY_COORDS of you, which is not your feet), while the real basket is put on
-- the ground under that spot. So use, in this order: the real basket's own position read back by the plugin
-- (its origin is the bottom of the pole), the ground measured under the spot, then the saved spot.
local catchBaseLogged = {}
local function catchBase(i, b)
    local id = crs.partId("basket", crs.idx, i, 1)
    local r = obj.results[id]
    local g = obj.ground[id]
    local base, src
    if r and r.ok and type(r.z) == "number" then
        base, src = r.z, "the real basket's pole bottom"
    elseif g and type(g.z) == "number" then
        base, src = g.z, "the ground under the basket spot"
    else
        base, src = b.z, "the saved basket spot (no ground found)"
    end
    if catchBaseLogged[i] ~= base then
        catchBaseLogged[i] = base
        vise.log(string.format("Disc golf: catch zone for hole %d starts at z %.2f (%s); the saved basket spot is "
            .. "z %.2f, %.2f m %s", i, base, src, b.z, math.abs(b.z - base), b.z >= base and "higher" or "lower"))
    end
    return base
end

-- Delete (or LB + Back), pressed twice within 4 s: removes the hole you're on. Later holes move up one
-- number, so their objects are deleted here and asked for again under the new numbers.
function obj.deleteHole()
    if #course <= 1 then
        say("That's the only hole, so it stays. Move it with T and G (or End and F6).", 6)
        return
    end
    local gone, last = holeIdx, #course
    for j = gone, last do
        for k = 1, math.max(#BASKET_PARTS, 1) do
            local id = crs.partId("basket", crs.idx, j, k)
            vise.events.emit("discgolf:obj_delete", { id = id })
            obj.results[id], obj.ground[id] = nil, nil
        end
        for k = 1, math.max(#TEE_PARTS, 1) do
            local id = crs.partId("tee", crs.idx, j, k)
            vise.events.emit("discgolf:obj_delete", { id = id })
            obj.results[id], obj.ground[id] = nil, nil
        end
        realBasket[j], catchBaseLogged[j] = nil, nil
        scores[j] = scores[j + 1]
    end
    table.remove(course, gone)
    saveCourse()
    objAskNow = true
    startHole(math.min(gone, #course))
    vise.log(string.format("Disc golf: deleted hole %d; the course now has %d hole(s), you're on hole %d",
        gone, #course, holeIdx))
    say(string.format("Hole %d deleted. Hole %d of %d.", gone, holeIdx, #course), 6)
end

-- The course you're on. Every course's tees and baskets stay in the world (objectsStep spawns them all when
-- you're near), so switching only changes which holes you play and score.
function crs.switch(ci)
    if ci < 1 or ci > #crs.list then return end
    crs.idx = ci
    course = crs.list[ci].holes
    crs.best = crs.list[ci].bestRound
    crs.roundNewBest, crs.restartAsk = nil, nil
    scores = {}
    for k in pairs(realBasket) do realBasket[k] = nil end
    for k in pairs(catchBaseLogged) do catchBaseLogged[k] = nil end
    for i = 1, #course do
        local r = obj.results[crs.partId("basket", ci, i, 1)]
        realBasket[i] = (r and r.ok == true) or nil
    end
    saveCourse()
    objAskNow = true
    startHole(1)
    vise.log(string.format("Disc golf: courses: now on %s (%d of %d), %d hole(s)", crs.list[ci].name, ci, #crs.list,
        #course))
end

-- The phone's Start button: a new round on course ci at hole 1. When hole 1's tee is far away (over 250 m), a map
-- waypoint goes on it: HUD::_SET_NEW_WAYPOINT_AT_COORD "f32,f32,f32,i32->" (unpacked floats; VISE
-- scripts/lib/vise_helpers.luau set_new_waypoint_at_coord, flags 0). Not yet tried in this mod.
function crs.start(ci)
    crs.on, crs.teeSeen = true, {}
    vise.storage.set("round_on", true)
    crs.switch(ci)
    local c, t = crs.list[ci], course[1] and course[1].tee
    crs.startMsg, crs.startUntil = "Round started. Hole 1.", clock + 3
    if t and crs.me and flat(crs.me, t) > 250 then
        local _, e = call("HUD::_SET_NEW_WAYPOINT_AT_COORD", "f32,f32,f32,i32->", t.x, t.y, t.z, 0)
        vise.log(string.format("Disc golf: courses: %s hole 1 tee is %.0f m away; map waypoint %s", c.name,
            flat(crs.me, t), e and ("FAILED: " .. tostring(e)) or "set"))
        crs.startMsg = e and "Round started. Hole 1 tee isn't marked." or "Round started. Hole 1 tee is on your map."
    end
    vise.log("Disc golf: courses: round started on " .. c.name .. " from the phone")
end

-- Mike, 14:11: "Finish my round" takes everything off the screen and the bag off his back until he starts a
-- round again. Baskets and tee pads stay standing, like a real park. Off: markers, map pins, putt meter, bag,
-- our keys (F5, End, F6, PgUp/PgDn, F7, F11, F12, Home, Delete, D-pad left), our flights and scoring. On: the
-- phone app and the editor (F1).
crs.on = vise.storage.get("round_on") == true
function crs.finish()
    crs.on = false
    vise.storage.set("round_on", false)
    crs.restartAsk = nil
    removeBlip()
    crs.unmarkDisc("round finished")
    segments, crs.pinText, crs.teeText = {}, nil, nil
    if fly.P then fly.P.on = false end
    if fly.bag.down then fly.bag.remove("round finished") end
    crs.startMsg, crs.startUntil = "Round finished.", clock + 3
    vise.log("Disc golf: round finished from the phone; screen cleared, bag off")
end

---------------------------------------------------------------- aim check (throws to the left?)
-- Mike, 2026-12-13 17:48: "The discs are thrown to the left of where the aiming reticle is." This script
-- never touches a disc in flight (it only stops it on a catch), so this measures the game's own throw.
-- While the disc is in your hand it reads the gameplay camera each tick. At release it casts a ray from
-- the camera along its centre line (the same ray F5 look-at uses), which is where the reticle points if
-- the reticle sits at the screen centre. Then it logs:
--   launch: the direction of the disc's first 3 m of flight vs the direction to the reticle point
--   landing: how far left or right of the reticle line the disc came down
-- Angles: positive = left of the reticle. GTA headings turn left as they grow (forward = -sin h, cos h).
local aimCam = nil
local aim = nil

local function headingOf(dx, dy) return math.deg(math.atan2(-dx, dy)) end
local function wrap180(a)
    a = a % 360
    if a > 180 then a -= 360 end
    return a
end

aimWatch = function(ped)
    local cx, cy, cz = call("CAMERA::GET_GAMEPLAY_CAM_COORD", "->v3")
    local rx, _, rz = call("CAMERA::GET_GAMEPLAY_CAM_ROT", "i32->v3", 2)
    if cx == nil or rx == nil or rz == nil then return end
    local deg = math.abs(rx) > 6.3 or math.abs(rz) > 6.3
    aimCam = { x = cx, y = cy, z = cz,
        rx = deg and math.rad(rx) or rx, rz = deg and math.rad(rz) or rz, raw = rz, deg = deg, at = clock }
end

aimRelease = function(ped)
    aim = nil
    local c = aimCam
    aimCam = nil
    if c == nil or clock - c.at > 0.5 then
        vise.log("Disc golf: aim check: no camera reading from just before the throw; skipped")
        return
    end
    local okR, r = pcall(castRay, c.x, c.y, c.z, c.rx, c.rz, ped)
    if not okR then
        vise.log("Disc golf: aim check: the reticle ray failed: " .. tostring(r))
        r = nil
    end
    local fx, fy = -math.sin(c.rz), math.cos(c.rz)
    local ax, ay, adist
    if r then
        ax, ay, adist = r.x, r.y, r.dist
    else
        ax, ay, adist = c.x + fx * 150, c.y + fy * 150, 150
    end
    local ph = call("ENTITY::GET_ENTITY_HEADING", "h->f32", ped)
    aim = { cam = c, ax = ax, ay = ay, p1 = nil, launched = false, steered = false, steerTicks = 0 }
    vise.log(string.format("Disc golf: aim check: at release the camera faces heading %.1f deg (game gave %.3f, "
        .. "read as %s), tilt %.1f deg; the reticle ray %s %.1f m away at (%.2f, %.2f); your heading reads %s",
        headingOf(fx, fy), c.raw, c.deg and "degrees" or "radians", math.deg(c.rx),
        r and "hits" or "hits nothing, so using a point", adist, ax, ay, tostring(ph)))
end

-- Steer: Mike, 2026-12-14 00:57: "It should go to the reticle". The 00:44 log showed the game throws the
-- disc along the camera's heading (within 0 to 5 deg) from the hand, about 0.7 to 1 m left of the camera,
-- so close targets are missed to the left. Once the disc is flying (2 m/s or more across the ground),
-- this turns its velocity, once, so it heads from where it is to the spot under the reticle. Speed and
-- the up/down part are kept as the game threw them. Turns over 30 deg are skipped (reticle behind you or
-- right at your feet). ENTITY::GET_ENTITY_VELOCITY 0x27306B56B7FA2D4E (h,i32->v3, -1 = whole object) and
-- SET_ENTITY_VELOCITY 0x91692E90E3664484 (h,v3->): docs/natives-verified-1.0.2.1.md lines 109 and 126.
local STEER_MAX = 30

-- Distance. Mike, 2026-12-14 03:11: "I'd like it to top off at around 350' on flat ground." Left alone the
-- game's disc drops fast: the longest landing in any log was 39.1 m (vise.log 01:41, released at 27.6 m/s
-- across, 2.4 up). What the logs show about power: release speed runs from 16 to 29.1 m/s, and the faster
-- ones also go up more (27.6 m/s: 2.4 up, 25.2: 1.7, 16.0: 0.8, all with the camera level), which fits
-- Mike's "with more power, they go higher". So release speed is read as power here.
-- How it flies: from the steer on, the script flies the disc along a disc-like path. It keeps the release
-- speed and slows down along the way, climbs, then comes down, and lands where it's aimed:
--   furthest it can go = 107 m (350 ft) x power, power = (release speed - 12) / (29 - 12), 0 to 1
--   it aims for the reticle spot, or that furthest distance if the reticle is further or hits nothing
--   under 25 m the game flies it as before, so putts and short throws don't change
-- Gravity is off while the script flies it (ENTITY::SET_ENTITY_HAS_GRAVITY, line 120) and back on the moment it
-- touches the ground, hits something (ends up over 2.5 m from where it should be), or the path ends. The
-- game takes it from there (skids and rolls). The 12 and 29, the climb and the times are first guesses,
-- to tune from the "distance:" lines in vise.log.
-- (one table, so the script stays under Luau's 200 locals)
fly.MAX, fly.MIN, fly.S0, fly.S1 = 108, 25, 12, 28.5
-- Which of DISCS you throw (remembered). "disc_pick" since the bag (7 discs); the older "disc_type" was
-- 1 putter, 2 midrange, 3 driver, so it maps to the straight ones.
fly.di = tonumber(vise.storage.get("disc_pick"))
    or ({ 1, 3, 6 })[tonumber(vise.storage.get("disc_type")) or 3] or 6
if DISCS[fly.di] == nil then fly.di = 6 end

-- Colour: OBJECT::SET_OBJECT_TINT_INDEX 0xACDB2FCC68E25FFA (h,i32->, "corroborated") and GET_OBJECT_TINT_INDEX
-- 0x04745BDC452B1AF1 (h->i32, "model-verified"): docs/re-shards/sweep-veh-obj-systems-1.0.2.1.md lines 654, 639.
-- Not tried on this disc before; the log says what the game read back.
fly.tintLogged = {}
fly.tint = function(e, why)
    if e == nil or not vise.native.handle_valid(e) then return end
    local d = DISCS[fly.di]
    local _, err = call("0xACDB2FCC68E25FFA", "h,i32->", e, d.tint)
    local key = why .. d.name
    if not fly.tintLogged[key] then
        fly.tintLogged[key] = true
        vise.log(string.format("Disc golf: discs: %s colour %d on the %s: %s; the game reads back %s", d.name, d.tint, why,
            err and ("FAILED " .. tostring(err)) or "ok", tostring(call("0x04745BDC452B1AF1", "h->i32", e))))
    end
end

fly.nextDisc = function()
    fly.setDisc(fly.di % #DISCS + 1, "F7")
end

fly.setDisc = function(i, why)
    fly.di = i
    vise.storage.set("disc_pick", fly.di)
    local d = DISCS[fly.di]
    if inHand and disc then
        fly.tinted = tostring(fly.di) .. disc
        fly.tint(disc, "disc in your hand")
    end
    say(string.format("%s, %s (%d | %d | %d | %d)", d.title or d.name, string.lower(d.name), d.speed, d.glide, d.turn, d.fade), 4)
    vise.log(string.format("Disc golf: discs: now throwing the %s (%d | %d | %d | %d), reach %d m, colour %d (%s)",
        d.name, d.speed, d.glide, d.turn, d.fade, d.reach, d.tint, why))
end

---------------------------------------------------------------- the bag (D-pad left alone, or Left arrow)
-- Mike, 2026-12-14 15:18: "set the bag on the ground and activate it, which would bring up a disc selector".
-- Animations Mike picked after trying them in the VISE menu (15:32, 15:43, 15:57): set down = squat_ground,
-- open = squat_ground (squat_browse_toolbox never played, so Mike picked this at 15:43),
-- pick up = carry_pickup_golfclub_ground. Hashes from vise-menu's scenario_catalog.hpp.
-- Started the way vise-menu plays a scenario (trainer.cpp ~12215): CLEAR_PED_TASKS_IMMEDIATELY 0x834CDF67555CB075
-- (h,b,b->), then TASK_START_SCENARIO_IN_PLACE_HASH 0xEDD6EAB0ADB4ABC9 (h,u32,i32,b,u32,f32,b->) with
-- (ped, scenario, -1, true, 0, heading, false). Stopped with CLEAR_PED_TASKS 0xE9500D321E10C3ED (h,b,b->,
-- docs/natives-verified-1.0.2.1.md line 303). Whether it played: IS_PED_USING_ANY_SCENARIO 0x7F07AEBCA854B5CF
-- (docs/re-deep/outfits-and-peds-tasks-1.0.2.1.md line 56; its h->b signature is not in the docs, untested).
-- While the bag is open, game controls are switched off each tick the way vise-menu does for its own menu
-- (trainer.cpp ~1280): PAD::DISABLE_CONTROL_ACTION 0xF863094301664992 (i32,u32,b->), groups 0 and 2.
-- The bag on the ground is the gaming backpack prop Mike picked (16:17); it was the trash can stand-in until bag-8,
-- when bag-8 let him try 7 real bag props on the ground.
-- (inside do ... end, so the script stays under Luau's 200 locals; the tick and the HUD reach it as fly.bag)
do
local bag = {
    MODEL = "0x28461109CD2F77E4", SCALE = 0.5, NEAR = 2.0, FAR = 60,
    -- Set down was carry_putdown_proteinshaker_ground (0x37C37477) until 15:57: the drink showed in his hand. Mike:
    -- "just make him crouch the first time you press d pad left and warp the bag to the ground".
    PUTDOWN = { hash = 0x42ABB12B, name = "set down (squat_ground)" },
    -- squat_browse_toolbox (0x14EF9BBA) never played (vise.log and Mike's screenshot, 15:41); Mike picked Squat: Ground (15:43)
    BROWSE = { hash = 0x42ABB12B, name = "open (squat_ground)" },
    PICKUP = { hash = 0xD1BED355, name = "pick up (carry_pickup_golfclub_ground)" },
    -- seconds: when the bag appears / goes, and when the animation is stopped (first guesses)
    SPAWN_AT = 0.9, GONE_AT = 1.0, STOP_AT = 2.0,
    down = false, x = 0, y = 0, z = 0, open = false, sel = 1, job = nil, anim = nil, ctlLogged = false,
    CONTROLS = { "INPUT_GAME_MENU_UP", "INPUT_GAME_MENU_DOWN", "INPUT_GAME_MENU_LEFT", "INPUT_GAME_MENU_RIGHT",
        "INPUT_GAME_MENU_ACCEPT", "INPUT_GAME_MENU_CANCEL", "INPUT_GAME_MENU_OPTION", "INPUT_GAME_MENU_TAB_LEFT",
        "INPUT_GAME_MENU_TAB_RIGHT", "INPUT_FRONTEND_UP", "INPUT_FRONTEND_DOWN", "INPUT_FRONTEND_LEFT",
        "INPUT_FRONTEND_RIGHT", "INPUT_FRONTEND_ACCEPT", "INPUT_FRONTEND_CANCEL", "INPUT_FRONTEND_X", "INPUT_FRONTEND_Y",
        "INPUT_PHONE", "INPUT_CELLPHONE_CANCEL", "INPUT_HUD_SPECIAL", "INPUT_SPECIAL_ABILITY", "INPUT_JUMP",
        "INPUT_SPRINT", "INPUT_ENTER", "INPUT_VEH_EXIT", "INPUT_ATTACK", "INPUT_AIM", "INPUT_MELEE_ATTACK_LIGHT",
        "INPUT_MELEE_ATTACK_HEAVY", "INPUT_RELOAD", "INPUT_OPEN_WHEEL_MENU", "INPUT_CONTEXT", "INPUT_CONTEXT_Y",
        "INPUT_COVER", "INPUT_DUCK" },
}
bag.ctl = {}
for i, n in ipairs(bag.CONTROLS) do bag.ctl[i] = vise.joaat(n) end
-- A bag left by an earlier load of this script (a reload keeps objects) is taken away; this load starts with it on your back.
vise.events.emit("discgolf:obj_delete", { id = "bag" })

-- Real bag props to try in place of the trash can (Mike, 16:02: "we just need the bag on the ground instead of the
-- trash can"). Names from Mike's vicerpf find (bags.txt, 16:06). Codes = vise.mm3_64 of the lowercase name, the
-- same 64-bit name hash that gives the basket's 0x6EFFD188BE34A35C (vise-skate gen_skate_board_models.py name64).
-- All seven are .zft fragment models; whether the spawner makes fragments is not tested yet, so each spawn is logged
-- and a failure shows in vise.log as "could not be spawned". Scale 1 (real size) for all, a first guess.
bag.LOOKS = {
    { name = "prop_am_backpack_01a", label = "backpack 1", model = "0x73CF13E2CFB27510", scale = 1 },
    { name = "prop_am_backpack_01b", label = "backpack 2", model = "0xDD8AE069395A9438", scale = 1 },
    { name = "prop_am_con_bag_player_rucksack_gym_01a", label = "gym rucksack", model = "0xAB9287D90EF89E24", scale = 1 },
    { name = "prop_am_bag_player_duffle_gym_02a", label = "gym duffle", model = "0xEA4BEE3A1CE77FE8", scale = 1 },
    { name = "prop_am_con_bag_player_rucksack_01a", label = "rucksack", model = "0x57147A01FDD70491", scale = 1 },
    { name = "prop_am_cs_gamingbackpack_01a", label = "gaming backpack", model = "0x2E8D0CF2136C8310", scale = 1 },
    { name = "prop_am_golf_bag_01a", label = "golf bag", model = "0x53E41C5A973A6128", scale = 1 },
    { name = "trash can stand-in", label = "trash can (old stand-in)", model = "0x28461109CD2F77E4", scale = 0.5 },
}
for i = 1, #bag.LOOKS do vise.events.emit("discgolf:obj_delete", { id = "bag_" .. i }) end
-- Mike picked look 6, the gaming backpack, turned the other way round (16:17: "Definitely option 6, but can we
-- have it facing the opposite direction?"). The list above stays only so old bags from bag-8 get cleared at load.
bag.look = 6
bag.MODEL, bag.SCALE, bag.id = bag.LOOKS[6].model, bag.LOOKS[6].scale, "bag_6"
-- Turn in RADIANS: headings here are radians (vise.log: tee asked 3.749, bag 2.96). bag-9 added 180 as if degrees,
-- the spawner got 181.37 and set 0, so the bag only turned ~80 degrees (Mike, 16:20: "rotated 90 degrees, so rotate
-- it another 90"). Half a turn from the way he faces is what he asked for at 16:17.
-- Mike, 16:28: "The straps should face directly away from him." In bag-8 the bag had his own heading and he asked
-- for "the opposite direction" (16:17), so it gets his heading plus half a turn. bag-10 never ran (over VISE's
-- size limit), so this is its first test.
bag.TURN = math.pi
bag.spawnLook = function()
    local lk = bag.LOOKS[bag.look]
    vise.events.emit("discgolf:obj_spawn", {
        id = bag.id, model = bag.MODEL, x = bag.x, y = bag.y, z = bag.z, heading = ((bag.h or 0) + bag.TURN) % (2 * math.pi),
        pitch = 0, roll = 0, z_is_top = false, z_is_bottom = true,
        scale = bag.SCALE, ground = false, freeze = true, dynamic = false,
    })
    vise.log(string.format("Disc golf: bag: asked for the %s (%s, model %s at x%.2f), heading %.3f (you face %.3f, half a turn)",
        lk.label, lk.name, bag.MODEL, bag.SCALE, ((bag.h or 0) + bag.TURN) % (2 * math.pi), bag.h or 0))
end

bag.errText = function(e)
    return e and ("FAILED " .. tostring(e)) or "ok"
end

bag.play = function(ped, a)
    local _, e1 = call("0x834CDF67555CB075", "h,b,b->", ped, false, false)
    local hdg = call("ENTITY::GET_ENTITY_HEADING", "h->f32", ped) or 0
    local _, e2 = call("0xEDD6EAB0ADB4ABC9", "h,u32,i32,b,u32,f32,b->", ped, a.hash, -1, true, 0, hdg, false)
    bag.anim = { a = a, at = clock, checks = { 0.5, 1.5 } }
    vise.log(string.format("Disc golf: bag: asked for the %s animation (scenario 0x%08X, heading %.2f): clear tasks %s, "
        .. "start scenario %s", a.name, a.hash, hdg, bag.errText(e1), bag.errText(e2)))
end

bag.stop = function(ped, why)
    local _, e = call("0xE9500D321E10C3ED", "h,b,b->", ped, false, false)
    vise.log(string.format("Disc golf: bag: animation stopped (%s): %s", why, bag.errText(e)))
    bag.anim = nil
end

bag.close = function(ped, why)
    if not bag.open then return end
    bag.open = false
    vise.log("Disc golf: bag: closed (" .. why .. ")")
    bag.stop(ped, "bag closed")
    if bag.stow then bag.handDisc(ped) end -- you had a disc when you opened it: it comes back out
end

-- A disc in your hand when you open the bag goes into it (Mike, 15:49: opening the bag made him drop it;
-- "make it disappear (so it looks like it goes back in the bag)"). It stays in his hand, hidden, from
-- bag.HIDE_AT s after the squat starts. If the game takes it out of his hand anyway (it did in vise.log, 15:49:
-- the disc left his hand at 0.4 m/s and counted as throw 8), the tick calls bag.stowDrop: no throw is counted,
-- and the dropped disc is hidden, frozen and without collision where it fell.
bag.HIDE_AT = 0.8
bag.stowDrop = function(e)
    local st = bag.stow
    if st == nil or st.e ~= e then return false end
    st.dropped = true
    call(fly.VIS, "h,b->", e, false)
    call(fly.COLL, "h,b,b,b->", e, false, false, false)
    call(FREEZE, "h,b->", e, true)
    vise.log(string.format("Disc golf: bag: the disc left his hand %.2f s after the bag opened; hidden where it fell, "
        .. "not counted as a throw", clock - st.at))
    return true
end

-- Puts the Wheee Disc in your hand (the one you put in the bag if he still holds it, else the same two steps
-- as F11). The held disc gets the chosen disc's colour once the script sees it in your hand.
bag.handDisc = function(ped)
    local st = bag.stow
    bag.stow = nil
    if st and not st.dropped and vise.native.handle_valid(st.e) then
        local _, e = call(fly.VIS, "h,b->", st.e, true)
        vise.log("Disc golf: bag: showing the disc he kept in his hand again: " .. bag.errText(e))
    end
    local name = DISCS[fly.di].title
    if equipDisc(ped) then
        say(name .. " in your hand.", 4)
    elseif spawnerVersion and spawnerVersion >= "0.5.0" then
        giveAskedAt = clock
        vise.log("Disc golf: bag: no Wheee Disc, asking the spawner plugin to give you one")
        vise.events.emit("discgolf:give_item", { item = string.format("0x%08X", DISC_WEAPON) })
        say("Getting you the " .. name .. "...", 4)
    else
        vise.log("Disc golf: bag: no Wheee Disc and the plugin can't give one (version " .. tostring(spawnerVersion) .. ")")
        say(name .. " picked, but you have no Wheee Disc. Press F11 for one.", 6)
    end
end

bag.take = function(ped)
    if bag.sel == #DISCS + 2 then
        bag.close(ped, "Exit")
        return
    end
    bag.open = false
    if bag.sel <= #DISCS then
        fly.setDisc(bag.sel, "bag")
        vise.log("Disc golf: bag: took the " .. DISCS[bag.sel].name)
        bag.stop(ped, "disc taken")
        bag.handDisc(ped) -- Mike, 15:41: taking one didn't put it in his hand
        return
    end
    -- last row: pick the bag up. Mike, 20:13: it should snap straight onto his back; the pick up animation made
    -- him stand up and then crouch again, which was redundant. So no animation: he stands up from the squat, the
    -- bag on the ground goes, and the worn bag comes on (own.step asks for it once the bag isn't down).
    bag.stop(ped, "bag picked up")
    bag.pickUp(ped, "list")
end

-- Straight onto his back, no animation (Mike, 20:13 and 20:15). From the list's last row, or A / Enter while
-- standing next to the bag with the list shut.
bag.pickUp = function(ped, from)
    vise.log("Disc golf: bag: picked up (" .. from .. "), straight onto your back")
    bag.open, bag.near = false, false
    bag.remove("picked up")
    if not fly.own.worn then fly.own.worn = true; fly.own.save() end
    say("Bag on your back.", 3)
    if bag.stow then bag.handDisc(ped) end -- you had a disc when you opened it: it comes back out
end

bag.putDown = function(ped, pos)
    local onFoot, footErr = call("0x4C80A64DFE011982", "h->b", ped) -- PED::IS_PED_ON_FOOT (natives-verified line 282)
    if footErr then vise.log("Disc golf: bag: on-foot check FAILED: " .. tostring(footErr)) end
    if onFoot == false then
        say("Get out first, then set the bag down.", 4)
        return
    end
    local fx, fy = call("ENTITY::GET_ENTITY_FORWARD_VECTOR", "h->v3", ped)
    fx, fy = fx or 0, fy or 1
    bag.x, bag.y = pos.x + fx * 0.7, pos.y + fy * 0.7
    bag.z = groundAt(bag.x, bag.y, pos.z + 2) or (pos.z - 1)
    bag.h = call("ENTITY::GET_ENTITY_HEADING", "h->f32", ped) or 0
    bag.down = true
    vise.log(string.format("Disc golf: bag: setting it down at %.2f, %.2f, ground %.2f (you at z %.2f)",
        bag.x, bag.y, bag.z, pos.z))
    -- Mike, 15:59: "let's just have the disc selection come up when setting it down. Have him stay crouched for
    -- it." So setting it down also opens it: he squats, the bag appears at bag.SPAWN_AT, and the list is up at once.
    -- A disc in his hand goes in the bag as when opening it (vise.log 15:59: the game takes it out of his hand
    -- about 0.25 s into the squat every time; it's hidden there and he gets a disc back when the bag closes).
    -- (The shaker ground check, bag.scanStart, isn't needed now there's no shaker.)
    bag.openIt(ped, bag.PUTDOWN)
    bag.job = { kind = "putdown", at = clock, spawned = false }
end

-- The protein shaker the set down animation leaves on the ground (Mike, 15:49: "It did spawn a new protein
-- shaker"). Its model code isn't known, so it's found by rays straight down (the F5 look-at's ray,
-- START_EXPENSIVE_SYNCHRONOUS_SHAPE_TEST_LOS_PROBE) every 4 cm over the ground in front of him, once as the
-- set down starts (before the shaker is put down; while he holds it, it is higher than the rays start) and once
-- after it ends. An object found only the second time, low on the ground, not our bag and not a disc, is hidden
-- (SET_ENTITY_VISIBLE false, collision off). vise.log names its model, so it can be looked for directly later.
bag.SCAN_STEP, bag.SCAN_PER_TICK = 0.04, 60
bag.scanStart = function(pos, fx, fy, gz, phase)
    bag.scan = { x = pos.x, y = pos.y, fx = fx, fy = fy, gz = gz, phase = phase, i = 0, before = {}, after = false,
        seen = {}, hidden = 0 }
end
bag.scanStep = function(ped)
    local sc = bag.scan
    if sc == nil then return end
    if sc.phase == "wait" then
        if not sc.after then return end
        sc.phase, sc.i = "after", 0
    end
    local nf = math.floor(1.2 / bag.SCAN_STEP) + 1   -- 0 to 1.2 m in front
    local ns = math.floor(1.4 / bag.SCAN_STEP) + 1   -- 0.7 m each side
    local total = nf * ns
    local bagH = obj.results[bag.id] and obj.results[bag.id].ok and fly.handle(obj.results[bag.id].handle) or nil
    for _ = 1, bag.SCAN_PER_TICK do
        if sc.i >= total then
            if sc.phase == "before" then
                local n = 0
                for _ in pairs(sc.before) do n += 1 end
                vise.log(string.format("Disc golf: bag: ground check before the set down: %d object(s) already there", n))
                sc.phase = "wait"
            else
                vise.log(string.format("Disc golf: bag: ground check after the set down: hid %d new object(s)", sc.hidden))
                bag.scan = nil
            end
            return
        end
        local a = (sc.i % nf) * bag.SCAN_STEP
        local b = math.floor(sc.i / nf) * bag.SCAN_STEP - 0.7
        sc.i += 1
        local x = sc.x + sc.fx * a + sc.fy * b
        local y = sc.y + sc.fy * a - sc.fx * b
        local hnd = call("SHAPETEST::START_EXPENSIVE_SYNCHRONOUS_SHAPE_TEST_LOS_PROBE", "v3,v3,i32,h,i32->i32",
            x, y, sc.gz + 0.6, x, y, sc.gz - 0.15, -1, ped, 4)
        if hnd and hnd ~= 0 then
            for _, bf in ipairs({ rayHit, rayPos, rayNormal, rayEnt }) do buffer.fill(bf, 0, 0) end
            local status = call("SHAPETEST::GET_SHAPE_TEST_RESULT", "i32,buf,buf,buf,buf,b->i32",
                hnd, rayHit, rayPos, rayNormal, rayEnt, false)
            local empty = buffer.readu32(rayEnt, 0) == 0 and buffer.readu32(rayEnt, 4) == 0
                and buffer.readu32(rayEnt, 8) == 0 and buffer.readu32(rayEnt, 12) == 0
            if status == 2 and buffer.readi32(rayHit, 0) ~= 0 and not empty then
                local ent = buffer.readstring(rayEnt, 0, 16)
                local hz = buffer.readf32(rayPos, 8)
                if sc.phase == "before" then
                    sc.before[ent] = true
                elseif not sc.before[ent] and not sc.seen[ent] and ent ~= bagH then
                    sc.seen[ent] = true
                    local model = call("ENTITY::GET_ENTITY_MODEL", "h->u64", ent)
                    if model ~= DISC_MODEL and model ~= bag.MODEL and hz <= sc.gz + 0.4 then
                        local _, e1 = call(fly.VIS, "h,b->", ent, false)
                        local _, e2 = call(fly.COLL, "h,b,b,b->", ent, false, false, false)
                        sc.hidden += 1
                        vise.log(string.format("Disc golf: bag: hid a new object on the ground (model %s, top %.2f m up, "
                            .. "%.2f m in front, %.2f m to the side), likely the protein shaker: hide %s, collision off %s",
                            tostring(model), hz - sc.gz, a, b, bag.errText(e1), bag.errText(e2)))
                    else
                        vise.log(string.format("Disc golf: bag: left a new object alone (model %s, top %.2f m up)",
                            tostring(model), hz - sc.gz))
                    end
                end
            end
        end
    end
end

-- Opens the list and plays the squat (anim a).
-- The list shows bag.SHOW_AT s after the squat starts, once he's down (Mike, 16:02: it "popping up before he's
-- actually crouched down" felt jarring). 1.0 s was still early; Mike, 16:04: "make it 3 seconds".
-- Mike, 14:35: from D-pad left to the menu was too long; "let's at least bring up the disc menu quicker". 1.0 s.
bag.SHOW_AT, bag.QUEUE = 1.0, 8
bag.openIt = function(ped, a)
    bag.open = true
    bag.openAt = clock
    bag.sel = fly.di
    if inHand and disc then
        bag.stow = { e = disc, at = clock, hidden = false, dropped = false }
        vise.log("Disc golf: bag: opened with a disc in his hand; it goes in the bag")
    end
    bag.play(ped, a)
end

bag.remove = function(why)
    vise.events.emit("discgolf:obj_delete", { id = bag.id })
    obj.results[bag.id] = nil
    bag.down = false
    vise.log("Disc golf: bag: taken off the ground (" .. why .. ")")
end

-- Disc pictures, second way. In bag-9 vise.ui.draw_image said false for all 7 files (vise.log 16:20), with no
-- reason given (it only answers true/false). So the same pictures (Mike's art at 64 x 64, RGBA, straight alpha) are
-- also kept here as text and handed to a live canvas (vise.ui.canvas_create/update/draw, VISE 0.4.0 changelog,
-- vise.d.luau 7468-7489: 1..1024 a side, up to 16, drawn from a UI callback). One picture is built per tick
-- while the bag is open. The files are still tried first; vise.log says which way each picture got drawn.
bag.PIX = nil -- loaded on first use from scripts\lib\discgolf_pictures.luau (kept out of this file: VISE won't load
-- a script over 262144 bytes, vise.log 16:28, which is why bag-10 never ran)
bag.B64 = {}
do
    local abc = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
    for i = 1, 64 do bag.B64[string.byte(abc, i)] = i - 1 end
end
bag.canvas = {}
bag.buildPics = function()
    for i = 1, #DISCS do
        local dd = DISCS[i]
        if bag.canvas[i] == nil then
            bag.canvas[i] = false
            if bag.PIX == nil then
                local okR, mod = pcall(require, "discgolf_pictures")
                bag.PIX = (okR and type(mod) == "table") and mod or false
                vise.log("Disc golf: bag: picture copies (lib\\discgolf_pictures.luau): "
                    .. (bag.PIX and "loaded" or ("FAILED " .. tostring(mod))))
            end
            local txt = bag.PIX and bag.PIX[dd.icon]
            if type(vise.ui.canvas_create) ~= "function" or not txt then
                vise.log("Disc golf: bag: no canvas for " .. dd.icon .. " (" .. (txt and "this VISE has no canvas_create" or "no picture data") .. ")")
                return
            end
            local n = #txt
            local out = buffer.create(n // 4 * 3)
            local o, map = 0, bag.B64
            for k = 1, n, 4 do
                local a, b, c, d = string.byte(txt, k, k + 3)
                local v = map[a] * 262144 + map[b] * 4096 + (map[c] or 0) * 64 + (map[d] or 0)
                buffer.writeu8(out, o, v // 65536); o += 1
                if d ~= 61 or c ~= 61 then
                    if c ~= 61 then buffer.writeu8(out, o, (v // 256) % 256); o += 1 end
                    if d ~= 61 then buffer.writeu8(out, o, v % 256); o += 1 end
                end
            end
            local okC, id = pcall(vise.ui.canvas_create, 64, 64)
            if not okC or not id then
                vise.log("Disc golf: bag: canvas for " .. dd.icon .. " could not be made (" .. tostring(id) .. ")")
                return
            end
            local okU, upd = pcall(vise.ui.canvas_update, id, out, 256)
            vise.log(string.format("Disc golf: bag: canvas %s made (%d bytes): update %s", dd.icon, o,
                okU and tostring(upd) or ("FAILED " .. tostring(upd))))
            if okU and upd then bag.canvas[i] = id end
            return -- one a tick
        end
    end
end

bag.step = function(dt, ped, pos, inEditor)
    bag.near = false
    if bag.open and not bag.picsDone then
        local okB, eB = pcall(bag.buildPics)
        if not okB then
            bag.picsDone = true
            vise.log("Disc golf: bag: making the picture copies FAILED: " .. tostring(eB))
        end
    end
    bag.scanStep(ped)
    local st = bag.stow
    if st and not st.keep and not st.hidden and not st.dropped and clock - st.at >= bag.HIDE_AT then
        st.hidden = true
        local _, e = call(fly.VIS, "h,b->", st.e, false)
        vise.log(string.format("Disc golf: bag: hid the disc in his hand %.1f s after opening (it goes in the bag): %s",
            clock - st.at, bag.errText(e)))
    end
    -- animation check: is the game playing it?
    local an = bag.anim
    if an and #an.checks > 0 and clock - an.at >= an.checks[1] then
        local t = table.remove(an.checks, 1)
        local using, err = call("0x7F07AEBCA854B5CF", "h->b", ped)
        vise.log(string.format("Disc golf: bag: %.1f s after asking for the %s animation, IS_PED_USING_ANY_SCENARIO "
            .. "says %s%s", t, an.a.name, tostring(using), err and (" (FAILED " .. tostring(err) .. ")") or ""))
    end
    -- set down / pick up in progress
    local job = bag.job
    if job then
        local t = clock - job.at
        if job.kind == "putdown" and not job.spawned and t >= bag.SPAWN_AT then
            job.spawned = true
            bag.spawnLook()
            bag.job = nil -- he stays squatting while the list is up
        elseif job.kind == "pickup" and not job.gone and t >= bag.GONE_AT then
            job.gone = true
            bag.remove("picked up")
            if not fly.own.worn then fly.own.worn = true; fly.own.save() end
            say("Bag on your back.", 3)
        end
        if t >= bag.STOP_AT then
            bag.job = nil
            bag.stop(ped, job.kind .. " done")
            if job.kind == "pickup" and job.handBack then bag.handDisc(ped) end
        end
        if job.kind == "pickup" then return end
    end
    if inEditor or ed.on or not crs.on then
        if bag.open then bag.close(ped, "editor opened or round finished") end
        return
    end
    local d = bag.down and flat(pos, bag) or nil
    if d and d > bag.FAR then
        if bag.open then bag.close(ped, "too far") end
        bag.remove(string.format("you are %.0f m away", d))
        say("You left your bag behind, so it's back on your back.", 5)
        return
    end
    if bag.open then
        -- keep the game from acting on the buttons we use (once per tick, as vise-menu does)
        for _, g in ipairs({ 0, 2 }) do
            for _, c in ipairs(bag.ctl) do
                local _, e = call("0xF863094301664992", "i32,u32,b->", g, c, true)
                if e and not bag.ctlLogged then
                    bag.ctlLogged = true
                    vise.log("Disc golf: bag: switching off a game control FAILED: " .. tostring(e))
                end
            end
        end
        local rows = #DISCS + 2 -- the discs, "Pick up the bag", "Exit"
        if clock - (bag.openAt or 0) < bag.SHOW_AT then
            -- still squatting down: the list isn't up yet, so no picking
        elseif (vise.input.just_pressed("UP") or vise.input.pad_just_pressed("DPAD_UP")) and not phoneIsOpen() then
            bag.sel = (bag.sel - 2) % rows + 1
        elseif (vise.input.just_pressed("DOWN") or vise.input.pad_just_pressed("DPAD_DOWN")) and not phoneIsOpen() then
            bag.sel = bag.sel % rows + 1
        elseif vise.input.just_pressed("RETURN") or vise.input.pad_just_pressed("A") then
            bag.take(ped)
        elseif vise.input.just_pressed("BACKSPACE") -- B is the game's crouch, so B no longer closes (Mike, 16:27)
            or ((vise.input.just_pressed("LEFT") or vise.input.pad_just_pressed("DPAD_LEFT")) and not phoneIsOpen()) then
            bag.close(ped, "closed it")
        elseif d and d > bag.NEAR + 1 then
            bag.close(ped, string.format("walked away, %.1f m", d))
        end
        return
    end
    -- Mike, 20:15: a "Pick up bag" prompt next to the bag; A (Enter on the keyboard, which vise-mnk also sends as A)
    -- snaps it onto his back without opening the list. Jump and sprint are switched off while the prompt shows
    -- (same DISABLE_CONTROL_ACTION call as the open list uses), only within bag.NEAR m of the bag.
    if bag.down and d and d <= bag.NEAR and not flying and not phoneIsOpen() then
        bag.near = true
        -- Mike, 20:31: pressing A to pick it up also made him jump, so A is the game's jump here: jump is
        -- switched off too while the prompt shows (sprint stays off as well).
        bag.NEAR_CTL = bag.NEAR_CTL or { vise.joaat("INPUT_JUMP"), vise.joaat("INPUT_SPRINT") }
        for _, g in ipairs({ 0, 2 }) do
            for _, c in ipairs(bag.NEAR_CTL) do
                local _, e = call("0xF863094301664992", "i32,u32,b->", g, c, true)
                if e and not bag.nearCtlLogged then
                    bag.nearCtlLogged = true
                    vise.log("Disc golf: bag: switching off jump / sprint next to the bag FAILED: " .. tostring(e))
                end
            end
        end
        if vise.input.just_pressed("RETURN") or vise.input.pad_just_pressed("A") then
            bag.pickUp(ped, "A / Enter next to it")
            return
        end
    end
    local hit = vise.input.just_pressed("LEFT")
        or (vise.input.pad_just_pressed("DPAD_LEFT") and not vise.input.pad_is_down("LB"))
    if bag.queued and not flying and not hit then
        local late = clock - bag.queued > bag.QUEUE
        bag.queued = nil
        if late or bag.down or phoneIsOpen() then return end
        vise.log("Disc golf: bag: the disc landed, so the D-pad left press from during the flight goes ahead")
        hit = true
    end
    if not hit or phoneIsOpen() then return end
    vise.log(string.format("Disc golf: bag: D-pad left / Left arrow pressed (bag %s%s)",
        bag.down and "on the ground" or "on your back", d and string.format(", %.1f m away", d) or ""))
    if flying then
        -- Mike, 14:35 video: this press got "Wait until the disc lands" and he had to press again after it landed.
        -- Now the press is kept and the bag goes down as soon as it lands (within bag.QUEUE s).
        bag.queued = clock
        say("Your bag goes down when the disc lands.", 3)
    elseif not bag.down and not fly.own.owned then
        say(string.format("Buy the Disc Golf Bag in the Disc Golf phone app first ($%d).", BAG_PRICE), 5)
    elseif not bag.down and not fly.own.worn then
        say("Your bag is put away. Wear it from the Disc Golf phone app.", 5)
    elseif not bag.down then
        bag.putDown(ped, pos)
    elseif d <= bag.NEAR then
        bag.openIt(ped, bag.BROWSE)
    else
        say(string.format("Your bag is %.0f m away. Walk up to it to open it.", d), 4)
    end
end

-- The open bag: a list on the right of the screen.
bag.draw = function()
    local W, H = view.w, view.h
    if bag.near and not bag.open then
        local t = "A / Enter: Pick up bag      D-pad left: open bag"
        local pw = 760
        vise.ui.draw_rect((W - pw) * 0.5, H * 0.80, pw, 56, 0, 0, 0, 0.7, 10)
        vise.ui.draw_text((W - pw) * 0.5 + 28, H * 0.80 + 14, t, 1, 0.85, 0.2, 1)
        return
    end
    if not bag.open or clock - (bag.openAt or 0) < bag.SHOW_AT then return end
    -- Disc rows carry Mike's pictures (Gemini art, 16:14) from Vodka\scripts\discgolf\discs\<icon>.png, drawn with
    -- vise.ui.draw_image (VISE 0.3.2 changelog: path relative to the scripts folder, PNG/JPEG/BMP/GIF). Headings
    -- Putters / Mid Range / Drivers go above the first disc of each kind (Mike, 16:08). If a picture can't be drawn,
    -- a round patch in the disc's colour stands in and vise.log says so once.
    local discH, rowH, headH, w, pic = 64, 44, 36, 760, 56
    local HEADS = { [1] = "Putters", [2] = "Mid Range", [5] = "Drivers" }
    local h = 70 + #DISCS * discH + 2 * rowH + 3 * headH + 50
    local x, y = W - w - 80, math.max(20, (H - h) * 0.5)
    vise.ui.draw_rect(x, y, w, h, 0, 0, 0, 0.75, 10)
    vise.ui.draw_text(x + 24, y + 18, "Disc Golf Bag", 1, 0.85, 0.2, 1)
    local ry = y + 60
    for i = 1, #DISCS + 2 do
        if HEADS[i] and i <= #DISCS then
            vise.ui.draw_text(x + 24, ry + 8, HEADS[i], 1, 0.85, 0.2, 1)
            ry = ry + headH
        end
        local rh = i <= #DISCS and discH or rowH
        if i == bag.sel then vise.ui.draw_rect(x + 12, ry, w - 24, rh - 4, 1, 0.85, 0.2, 0.25, 6) end
        if i <= #DISCS then
            local dd = DISCS[i]
            local px, py = x + 28, ry + (rh - 4 - pic) * 0.5
            bag.how = bag.how or {}
            bag.tries = bag.tries or {}
            local how = nil
            if (bag.tries[i] or 0) < 5 then
                -- the files: tried a few frames only, a failed load isn't cached by VISE and would retry every frame
                bag.tries[i] = (bag.tries[i] or 0) + 1
                local okI, drawn = pcall(vise.ui.draw_image, "discgolf/discs/" .. dd.icon .. ".png", px, py, pic, pic, 1, 1, 1, 1)
                if okI and drawn then
                    bag.tries[i] = 0
                    how = "the picture file"
                elseif bag.tries[i] == 5 then
                    vise.log("Disc golf: bag: picture discgolf/discs/" .. dd.icon .. ".png could not be drawn ("
                        .. (okI and "draw_image said false" or ("FAILED " .. tostring(drawn))) .. "); using the copy kept in the script")
                end
            end
            if not how and bag.canvas[i] then
                local okD, drawnC = pcall(vise.ui.canvas_draw, bag.canvas[i], px, py, pic, pic, 1, 1, 1, 1)
                if okD and drawnC then how = "the copy kept in the script" end
            end
            if not how then
                local c = dd.rgb
                vise.ui.draw_rect(px, py, pic, pic, c[1], c[2], c[3], 1, pic * 0.5)
                how = "a plain circle"
            end
            if bag.how[i] ~= how then
                bag.how[i] = how
                vise.log("Disc golf: bag: " .. dd.icon .. " is drawn with " .. how)
            end
            if i == 1 and not bag.iconTested then
                -- one check that tells a path problem from a draw_image problem: the phone icon file is known to
                -- be there (vise.log: game ui picture loaded ...\Vodka\scripts\discgolf\icon.png)
                bag.iconTested = true
                local okT, t = pcall(vise.ui.draw_image, "discgolf/icon.png", -200, -200, 4, 4, 1, 1, 1, 0)
                vise.log("Disc golf: bag: draw_image test with discgolf/icon.png: " .. (okT and tostring(t) or ("FAILED " .. tostring(t))))
            end
            local label = dd.title or dd.name
            if i == fly.di then label = label .. "   (in hand)" end
            vise.ui.draw_text(px + pic + 18, ry + 6, label, 1, 1, 1, 1)
            vise.ui.draw_text(px + pic + 18, ry + 32, string.format("%s   %d | %d | %d | %d", dd.name, dd.speed,
                dd.glide, dd.turn, dd.fade), 0.62, 0.66, 0.74, 1)
        elseif i == #DISCS + 1 then
            vise.ui.draw_text(x + 28, ry + 8, "Pick up bag", 1, 1, 1, 1)
        else
            vise.ui.draw_text(x + 28, ry + 8, "Exit", 1, 1, 1, 1)
        end
        ry = ry + rh
    end
    vise.ui.draw_text(x + 24, y + h - 40, "Up / Down   A or Enter: choose   D-pad left or Backspace: close", 0.62, 0.66, 0.74, 1)
end
fly.bag = bag
end

-- The Disc Golf Bag as our own item (Mike, 16:35: "a disc golf bag in name, but look and act like the normal
-- backpack", "needing to be purchased"; 16:44: he owns no backpack, the game's wardrobe has none we can use, VISE's
-- wardrobe list has only two Parachute Bags under Bags; 16:49: "Using the phone is a good solution"; price $500
-- "because it comes with all the discs"). Bought in the Disc Golf phone app with game cash; whether he owns it and
-- wears it is kept in his story save (vise.gameui.save_get / save_set, luau-cookbook.md "Data in the Player's Saves").
-- Cash: VISE::_ADD_CASH "u32,i64->i64", wallet bucket 0x96F2DE61, negative takes money, returns the new balance or
-- -1 (luau-cookbook.md "Money"). Worn: the same gaming backpack prop as on the ground, stuck to his back with
-- ENTITY::ATTACH_ENTITY_TO_ENTITY 0x54F86920946442C7 (vise-menu natives.hpp line 963: 14 cells, rotation in
-- RADIANS; trainer.cpp line 16365 attaches to bone 0, his body centre, which is what's used here). A spine bone is
-- looked up by name only to log it (GET_ENTITY_BONE_INDEX_BY_NAME 0x3893EDB145357016, signature not verified);
-- set own.BONE = "spine" to try it. Where the bag sits is own.OFF; vise.log says what was used and where it ended up.
do
local own = {
    NAME = "Disc Golf Mod", WALLET = 0x96F2DE61, BACK_ID = "bag_back",
    -- Bank account bucket (luau-cookbook.md "Money": PATHSET_PLAYER_CURRENCY_BANK). Mike, 17:04: $451 cash and
    -- $66,966 in the bank; 17:05: the app pays from the bank only, never cash.
    BANK = 0x545AA73A, msg = nil, msgUntil = 0,
    BONE = "centre", -- "centre" (bone 0, tested in VISE's menu) or "spine" (untested)
    -- y: metres behind his middle (minus = behind); top: where the TOP of the bag sits above the ground;
    -- turn: radians (same half turn as on the ground, straps toward him).
    -- Tuned from Mike's side shots and vise.log, 2026-12-14 17:09 to 17:19: the attach point is the model's origin
    -- (near the bag top); up is metres above his entity point; x +0.03 cancels bone 0 sitting left of his middle.
    OFF = { x = 0.03, y = -0.07, up = 0.49, turn = math.pi },
    MODEL_TOP = 0.094, -- top of the model above its origin (spawner size line above)
    owned = false, worn = true, gen = nil, storyOk = nil, asked = nil, hex = nil, attachedAt = nil, checkAt = 0,
    bonesLogged = false, pressLogged = 0,
}
vise.events.emit("discgolf:obj_delete", { id = own.BACK_ID })

function own.decode(s)
    s = type(s) == "string" and s or ""
    own.owned = string.find(s, "owned=1", 1, true) ~= nil
    own.worn = string.find(s, "worn=0", 1, true) == nil
end

function own.save()
    local s = string.format("owned=%d;worn=%d", own.owned and 1 or 0, own.worn and 1 or 0)
    vise.storage.set("disc_golf_bag", s)
    if own.storyOk then
        local ok, done, why = pcall(vise.gameui.save_set, own.NAME, own.gen, s)
        vise.log(string.format("Disc golf: bag: kept in your story save (%s): %s %s", s, tostring(ok and done),
            tostring(why or "")))
    else
        vise.log("Disc golf: bag: story save not available, kept in the script's own storage only (" .. s .. ")")
    end
end

-- Reads the story save each tick; a load (new generation) brings its own answer.
function own.sync()
    local g = vise.gameui
    local ok, gen, payload, why = false, nil, nil, nil
    if type(g) == "table" and type(g.save_get) == "function" then ok, gen, payload, why = pcall(g.save_get, own.NAME) end
    if ok and type(gen) == "number" then
        if gen ~= own.gen then
            own.gen, own.storyOk = gen, why ~= "not_read"
            if payload == nil and why ~= "not_read" then
                own.decode(nil)
            else
                own.decode(payload or vise.storage.get("disc_golf_bag"))
            end
            vise.log(string.format("Disc golf: bag: story save %d read: owned %s, worn %s (%s)", gen,
                tostring(own.owned), tostring(own.worn), tostring(payload or why or "nothing saved yet")))
        end
    elseif own.storyOk == nil then
        own.storyOk = false
        own.decode(vise.storage.get("disc_golf_bag"))
        vise.log("Disc golf: bag: story save not available (" .. tostring(gen) .. " " .. tostring(payload)
            .. "), using the script's own storage: owned " .. tostring(own.owned))
    end
end

function own.cash(delta, bucket)
    local okR, has = pcall(vise.native.resolve, "VISE::_ADD_CASH")
    if okR and not has then return nil, "VISE::_ADD_CASH isn't there" end
    local bal, err = call("VISE::_ADD_CASH", "u32,i64->i64", bucket or own.WALLET, delta)
    if err then return nil, tostring(err) end
    if type(bal) ~= "number" or bal < 0 then return nil, "wallet not ready (" .. tostring(bal) .. ")" end
    return bal
end

-- A message shown on the phone card's bag line for a few seconds as well as on screen.
function own.tell(text, seconds, short)
    own.msg, own.msgUntil = short or text, clock + (seconds or 6)
    say(text, seconds or 6)
end

function own.cardText()
    if own.msg and clock < own.msgUntil then return own.msg end
    if not own.owned then return string.format("X / Enter: buy Disc Golf Bag $%d", BAG_PRICE) end
    if fly.bag.down then return "Disc Golf Bag: on the ground" end
    if not crs.on then return "Bag goes on when you start a round" end
    return own.worn and "X / Enter: put bag away" or "X / Enter: wear bag"
end

function own.press()
    vise.log("Disc golf: bag: phone app button pressed (" .. own.cardText() .. ")")
    if not own.owned then
        -- Bank only (Mike, 17:05: "If it's only purchasable through the app, it should only use the money in the
        -- bank, not cash.")
        local bank, whyB = own.cash(0, own.BANK)
        vise.log(string.format("Disc golf: bag: buying: bank %s %s", tostring(bank), tostring(whyB or "")))
        if not bank then
            own.tell("Not bought: couldn't read your bank balance (" .. tostring(whyB) .. "). Send me vise.log.", 8,
                "Not bought: bank not readable")
            return
        end
        if bank < BAG_PRICE then
            own.tell(string.format("Not bought: not enough in your bank. The bag is $%d; your bank has $%d.",
                BAG_PRICE, bank), 8, "Not bought: not enough in bank")
            return
        end
        local from, fromName, before = own.BANK, "bank", bank
        local after, why2 = own.cash(-BAG_PRICE, from)
        vise.log(string.format("Disc golf: bag: paid $%d from %s: $%d -> %s %s", BAG_PRICE, fromName, before,
            tostring(after), tostring(why2 or "")))
        if not after or after ~= before - BAG_PRICE then
            own.tell("Not bought: paying didn't work (" .. tostring(why2 or after) .. "). Send me vise.log.", 8, "Not bought: paying failed")
            if after and after < before then
                vise.log("Disc golf: bag: money did go down, so the bag counts as bought")
            else
                return
            end
        end
        own.owned, own.worn = true, true
        own.save()
        own.tell(string.format("Bought: Disc Golf Bag with all 7 discs, $%d from your %s. It's on your back.",
            BAG_PRICE, fromName), 6, string.format("Bought! $%d from your %s", BAG_PRICE, fromName))
    elseif fly.bag.down then
        say("Your bag is on the ground. Pick it up first.", 4)
    elseif not crs.on then
        say("Start a round and the bag goes on your back.", 4)
    else
        own.worn = not own.worn
        own.save()
        say(own.worn and "Bag on your back." or "Bag put away.", 3)
    end
end

function own.handle(hex)
    if type(hex) ~= "string" or #hex ~= 32 then return nil end
    local bytes = {}
    for i = 1, 32, 2 do
        local v = tonumber(string.sub(hex, i, i + 1), 16)
        if v == nil then return nil end
        bytes[#bytes + 1] = string.char(v)
    end
    return table.concat(bytes)
end

function own.bone(ped)
    if not own.bonesLogged then
        own.bonesLogged = true
        for _, n in ipairs({ "SKEL_Spine3", "SKEL_Spine2", "SKEL_Spine1" }) do
            local i, e = call("ENTITY::GET_ENTITY_BONE_INDEX_BY_NAME", "h,str->i32", ped, n)
            vise.log(string.format("Disc golf: bag: bone %s = %s%s", n, tostring(i), e and (" (FAILED " .. tostring(e) .. ")") or ""))
            if own.spine == nil and type(i) == "number" and i > 0 then own.spine = i end
        end
    end
    if own.BONE == "spine" and own.spine then return own.spine, "spine" end
    return 0, "body centre"
end

function own.attach(ped, pos, h)
    call("0xF6BAC47309907DF6", "h,b,b,b->", h, false, false, false) -- SET_ENTITY_COLLISION off (natives-verified)
    local ground = groundAt(pos.x, pos.y, pos.z + 1.5)
    local up = own.OFF.up
    local bone, bname = own.bone(ped)
    local _, e = call("ENTITY::ATTACH_ENTITY_TO_ENTITY", "h,h,i32,v3,v3,b,b,b,b,i32->", h, ped, bone,
        own.OFF.x, own.OFF.y, up, 0, 0, own.OFF.turn, false, false, false, false, 2)
    local on = call("ENTITY::IS_ENTITY_ATTACHED", "h->b", h)
    vise.log(string.format("Disc golf: bag: on your back: attach to %s (bone %d) at %.2f, %.2f, %.2f (you at z %.2f, "
        .. "ground %s): %s, attached now %s", bname, bone, own.OFF.x, own.OFF.y, up, pos.z, tostring(ground),
        e and ("FAILED " .. tostring(e)) or "ok", tostring(on)))
    own.measureAt = clock + 1
end

-- One check after attaching, so the log says where the bag really ended up, in his own terms:
-- GET_OFFSET_FROM_ENTITY_GIVEN_WORLD_COORDS 0xD3651963B68394E5 "h,v3->v3" (re-shards/sweep-ped-entity-player
-- line 1044, verified-high) turns the bag's world spot into right (+x) / forward (+y) / up (+z) from him.
-- PED::GET_PED_BONE_INDEX 0x41A551CEC0BD72F7 "h,i32->i32" (same file line 283, corroborated) is tried with 24818,
-- SKEL_Spine3's number in GTA V (not verified for VI), only to log it; the bag stays on bone 0.
function own.measure(ped, h)
    own.measureAt = nil
    local bx, by, bz = call("ENTITY::GET_ENTITY_COORDS", "h,b->v3", h, false)
    if type(bx) == "number" then
        local rx, fy, uz = call("ENTITY::GET_OFFSET_FROM_ENTITY_GIVEN_WORLD_COORDS", "h,v3->v3", ped, bx, by, bz)
        local gnd = groundAt(bx, by, bz + 0.5)
        vise.log(string.format("Disc golf: bag: on your back it is %s right, %s forward, %s up from your middle; "
            .. "bag top %s m above the ground", tostring(rx), tostring(fy), tostring(uz),
            gnd and string.format("%.2f", bz + own.MODEL_TOP - gnd) or "unknown"))
    end
    local hb = call("ENTITY::GET_ENTITY_HEADING", "h->f32", h)
    local hp = call("ENTITY::GET_ENTITY_HEADING", "h->f32", ped)
    if type(hb) == "number" and type(hp) == "number" then
        vise.log(string.format("Disc golf: bag: bag heading %.3f, yours %.3f, difference %.3f (half a turn = 3.142 "
            .. "means straps toward your back)", hb, hp, (hb - hp) % (2 * math.pi)))
    end
    if not own.boneNumLogged then
        own.boneNumLogged = true
        local i, e = call("PED::GET_PED_BONE_INDEX", "h,i32->i32", ped, 24818)
        vise.log(string.format("Disc golf: bag: GET_PED_BONE_INDEX(24818, GTA V's SKEL_Spine3) = %s%s", tostring(i),
            e and (" (FAILED " .. tostring(e) .. ")") or ""))
    end
end

function own.step(ped, pos)
    own.sync()
    if (vise.input.just_pressed("RETURN") or vise.input.pad_just_pressed("X")) and appOpen and phoneIsOpen()
        and (crs.page or 1) == 1 then
        own.press()
    end
    local job = fly.bag.job
    local want = crs.on and own.owned and own.worn and not fly.bag.down
        and not (job and job.kind == "pickup" and not job.gone)
    if want and not own.asked then
        own.asked, own.hex = clock, nil
        vise.events.emit("discgolf:obj_spawn", {
            id = own.BACK_ID, model = fly.bag.MODEL, x = pos.x, y = pos.y, z = pos.z + 3, heading = 0,
            pitch = 0, roll = 0, z_is_top = false, z_is_bottom = true, scale = fly.bag.SCALE,
            ground = false, freeze = false, dynamic = false,
        })
        vise.log("Disc golf: bag: asked for the bag on your back")
    elseif not want and own.asked then
        own.asked, own.hex = nil, nil
        vise.events.emit("discgolf:obj_delete", { id = own.BACK_ID })
        obj.results[own.BACK_ID] = nil
        vise.log("Disc golf: bag: bag taken off your back")
    end
    if not own.asked then return end
    local r = obj.results[own.BACK_ID]
    if r and r.ok == false and clock - own.asked > 2 then
        vise.log("Disc golf: bag: the bag on your back couldn't be spawned: " .. tostring(r.reason))
        own.asked = clock + 30 -- don't ask again at once
        return
    end
    if not (r and r.ok and type(r.handle) == "string") then return end
    local h = own.handle(r.handle)
    if not h then return end
    if own.hex ~= r.handle then
        own.hex = r.handle
        own.attach(ped, pos, h)
        own.checkAt = clock + 2
    elseif own.measureAt and clock >= own.measureAt then
        own.measureAt = nil
        local ok, err = pcall(own.measure, ped, h)
        if not ok then vise.log("Disc golf: bag: measuring the bag on your back failed: " .. tostring(err)) end
    elseif clock >= own.checkAt then
        own.checkAt = clock + 2
        local alive = call("ENTITY::DOES_ENTITY_EXIST", "h->b", h)
        if alive == false then
            vise.log("Disc golf: bag: the bag on your back is gone; asking for it again")
            own.asked, own.hex = nil, nil
            obj.results[own.BACK_ID] = nil
        elseif call("ENTITY::IS_ENTITY_ATTACHED", "h->b", h) == false then
            own.attach(ped, pos, h)
        end
    end
end

fly.own = own
end

fly.pos = function(f, t)
    local tau = math.clamp(t / f.T, 0, 1)
    local along = (f.u0 / f.k) * math.log(1 + f.k * t)
    local speed = f.u0 / (1 + f.k * t)
    local z = f.z0 + (f.zEnd - f.z0) * tau * tau + 4 * f.A * tau * (1 - tau)
    local vz = (2 * (f.zEnd - f.z0) * tau + 4 * f.A * (1 - 2 * tau)) / f.T
    -- Sideways (left of the throw line, + = left), right-handed backhand. Mike, 16:31: turn (negative) = how far it
    -- goes right, more negative = further right; fade (positive) = how far it comes back left at the end;
    -- understable = more right with a slight fade back, overstable = more left. Turn builds up over the first
    -- three quarters of the flight and stays (it used to swing back to the line by landing, so understable discs
    -- landed left); fade comes in at the end. Mike, 16:37: understable should go more to the right, so turn doubled
    -- from 0.035 to 0.07 (fade and overstable discs unchanged). At full power, landing offset = R * (0.07 * turn + 0.025 * fade).
    local tt = math.clamp(tau / 0.75, 0, 1)
    local lat = f.R * (0.07 * f.turn * tt * tt * (3 - 2 * tt) + 0.025 * f.fade * tau * tau * tau * tau) * f.side
    return f.x0 + f.dx * along - f.dy * lat, f.y0 + f.dy * along + f.dx * lat, z, f.dx * speed, f.dy * speed, vz
end

-- What the tests showed. 1 (vise.log 2026-12-14 03:22): setting the thrown disc's speed each tick didn't hold.
-- 2 (13:11) and 3 (13:19): setting its place each tick reads back right (0.00 m off), but the game keeps its own
-- throw going underneath: about 3.7 s in, the disc snaps back to where the game's throw lands (30 to 38 m), and
-- Mike saw it fly the usual distance and then jump to where it should have landed. None of the three ways tried
-- (place then speed; still it first; end the throw the way F11 does) changed that.
-- So now (Mike's idea, 13:12): the game's disc is hidden for the flight, and our own disc flies the path. Ours
-- is a plain disc object (same model) the spawner plugin makes, frozen, collision off, kept hidden until a long
-- throw. When ours comes down, the game's disc is put on that spot the way F11 does (that sticks, and you can pick
-- it up), held there like the tray disc, and shown once it has stayed put for 0.3 s; ours is hidden again.
--   ENTITY::SET_ENTITY_VISIBLE 0x37B27ED0E86B4B03 (h,b->), SET_ENTITY_ALPHA 0xE2618458F20896D4 (h,i32,b->),
--   RESET_ENTITY_ALPHA 0xB88626548BB4610B (h->), IS_ENTITY_VISIBLE 0x805BFB3500369134 (h->b):
--   docs/natives-verified-1.0.2.1.md lines 127, 112, 111, 110.
-- Hits are found with a ray along each tick's step (SHAPETEST::START_EXPENSIVE_SYNCHRONOUS_SHAPE_TEST_LOS_PROBE,
-- as the F5 look-at uses). On the ground it skids a little, then rests.
fly.VIS, fly.ALPHA, fly.ALPHA_RESET, fly.IS_VIS = "0x37B27ED0E86B4B03", "0xE2618458F20896D4", "0xB88626548BB4610B",
    "0x805BFB3500369134"
fly.COLL = "0xF6BAC47309907DF6" -- ENTITY::SET_ENTITY_COLLISION (h,b,b,b->), as for the baskets

-- 32 hex characters from the plugin -> the 16 handle bytes
fly.handle = function(hex)
    if type(hex) ~= "string" or #hex ~= 32 then return nil end
    local bytes = {}
    for k = 1, 32, 2 do
        local v = tonumber(string.sub(hex, k, k + 1), 16)
        if v == nil then return nil end
        bytes[#bytes + 1] = string.char(v)
    end
    return table.concat(bytes)
end

fly.proxyOk = function()
    local h = fly.ph
    return h ~= nil and vise.native.handle_valid(h) and call("ENTITY::DOES_ENTITY_EXIST", "h->b", h) == true
end

-- Asks the plugin for our flight disc (while you hold a disc, so it's ready by the throw). 40 m above you,
-- frozen; it's hidden as soon as it exists.
fly.ensureProxy = function(pos)
    if fly.proxyOk() then return end
    if fly.askedAt and clock - fly.askedAt < 10 then return end
    fly.askedAt = clock
    vise.events.emit("discgolf:obj_spawn", {
        id = "flight_disc", model = DISC_MODEL, x = pos.x, y = pos.y, z = pos.z + 40, heading = 0,
        scale = 1, ground = false, freeze = true, dynamic = false,
    })
    vise.log("Disc golf: distance: asked the spawner for the flight disc")
end

-- The plugin's answer for the flight disc.
fly.onResult = function(p)
    if not p.ok then
        vise.log("Disc golf: distance: the flight disc couldn't be made: " .. tostring(p.reason))
        return
    end
    fly.ph = fly.handle(p.handle)
    if fly.ph == nil then return end
    call(fly.COLL, "h,b,b,b->", fly.ph, false, false, false)
    if not fly.inUse then call(fly.VIS, "h,b->", fly.ph, false) end
    vise.log(string.format("Disc golf: distance: flight disc ready (hidden: %s)",
        tostring(call(fly.IS_VIS, "h->b", fly.ph) == false)))
end

fly.hideProxy = function()
    fly.inUse = false
    if fly.proxyOk() then call(fly.VIS, "h,b->", fly.ph, false) end
end

-- Shows the game's disc again (and hides ours) if it's hidden.
fly.unhide = function(why)
    local e = fly.hidden
    if e == nil then return end
    fly.hidden = nil
    if vise.native.handle_valid(e) then
        call(fly.VIS, "h,b->", e, true)
        call(fly.ALPHA_RESET, "h->", e)
    end
    fly.hideProxy()
    vise.log(string.format("Disc golf: distance: your disc shown again (%s); visible = %s", why,
        tostring(call(fly.IS_VIS, "h->b", e))))
end

-- Stops a long throw's flight now (F11 mid-flight) and shows your disc.
fly.cancel = function(why)
    if aim then aim.fly = nil end
    fly.unhide(why)
end

fly.probe = function(ax, ay, az, bx, by, bz)
    local handle = vise.native.call("SHAPETEST::START_EXPENSIVE_SYNCHRONOUS_SHAPE_TEST_LOS_PROBE",
        "v3,v3,i32,h,i32->i32", ax, ay, az, bx, by, bz, -1, fly.ph, 4)
    if handle == nil or handle == 0 then return nil end
    for _, b in ipairs({ rayHit, rayPos, rayNormal, rayEnt }) do buffer.fill(b, 0, 0) end
    local status = vise.native.call("SHAPETEST::GET_SHAPE_TEST_RESULT", "i32,buf,buf,buf,buf,b->i32",
        handle, rayHit, rayPos, rayNormal, rayEnt, false)
    if status ~= 2 or buffer.readi32(rayHit, 0) == 0 then return nil end
    local ent = buffer.readstring(rayEnt, 0, 16)
    if disc and ent == disc then return nil end -- the game's own (hidden) disc
    local empty = buffer.readu32(rayEnt, 0) == 0 and buffer.readu32(rayEnt, 4) == 0
    return { x = buffer.readf32(rayPos, 0), y = buffer.readf32(rayPos, 4), z = buffer.readf32(rayPos, 8),
        nz = buffer.readf32(rayNormal, 8), map = empty }
end

-- Puts our flight disc at (x, y, z), flat, facing the way it flies.
fly.put = function(f, x, y, z)
    local _, err = call("ENTITY::SET_ENTITY_COORDS", "h,v3,b,b,b,b,f32->", fly.ph, x, y, z, false, false, false, false, 0)
    call("ENTITY::SET_ENTITY_ROTATION", "h,v3,i32,b->", fly.ph, 0, 0, f.h, 2, true)
    if err and not f.errLogged then
        f.errLogged = true
        vise.log("Disc golf: distance: moving the flight disc failed: " .. tostring(err))
    end
end

-- Rests the game's disc on the ground at (x, y, z), flat, held still (gravity off, put back if pushed), as the
-- tray does. It stays hidden, with our disc showing on the spot, until it has stayed put for 0.3 s.
fly.restAt = function(why, x, y, z)
    local f = aim.fly
    aim.fly = nil
    local g = groundAt(x, y, z + 1)
    if g then z = g + 0.01 end
    fly.put(f, x, y, z)
    call(GRAVITY, "h,b->", disc, false)
    call("ENTITY::SET_ENTITY_VELOCITY", "h,v3->", disc, 0, 0, 0)
    call("0x6C024422F1CAC1EA", "h,v3->", disc, 0, 0, 0)
    call("ENTITY::SET_ENTITY_COORDS", "h,v3,b,b,b,b,f32->", disc, x, y, z, false, false, false, false, 0)
    call("ENTITY::SET_ENTITY_ROTATION", "h,v3,i32,b->", disc, 0, 0, f.h, 2, true)
    fly.rest = { e = disc, x = x, y = y, z = z, h = f.h, at = clock, fixes = 0, hlog = 0, showAt = clock + 0.3 }
    local d = math.sqrt((x - f.x0) ^ 2 + (y - f.y0) ^ 2)
    vise.log(string.format("Disc golf: distance: %s after %.1f s; it rests %.1f m (%.0f ft) out (aimed for %.1f m)",
        why, clock - f.t0, d, d * 3.281, f.R))
end

-- Each tick: keep the resting disc where it was put (not while it's in your hand), and show it once it stays.
fly.hold = function(ped, pos)
    local r = fly.rest
    if r == nil then return end
    if r.e ~= disc or not vise.native.handle_valid(r.e) then
        fly.rest = nil
        fly.unhide("the disc changed")
        return
    end
    local qx, qy, qz = call("ENTITY::GET_ENTITY_COORDS", "h,b->v3", r.e, false)
    local vx, vy, vz = call("ENTITY::GET_ENTITY_VELOCITY", "h,i32->v3", r.e, -1)
    local off = qx and math.sqrt((qx - r.x) ^ 2 + (qy - r.y) ^ 2 + (qz - r.z) ^ 2) or 0
    local sp = vx and math.sqrt(vx * vx + vy * vy + vz * vz) or 0
    if r.water and clock - r.at > 1 then
        r.water = nil
        vise.log(string.format("Disc golf: water: 1 s on, the disc is %.2f m from where it was put on land", off))
    end
    local reach = flat(pos, r) < 1.3
    local moved = reach and (off > 0.6 or sp > 4) or (not reach and (off > 0.02 or sp > 0.05))
    if moved and call("PED::_GET_CURRENTLY_HELD_ENTITY", "h->h", ped) ~= r.e then
        r.fixes += 1
        if fly.hidden then r.showAt = clock + 0.3 end
        if r.hlog < 8 then
            r.hlog += 1
            vise.log(string.format("Disc golf: distance: holding the landed disc (%.2f s after): it had moved %.2f m "
                .. "and was moving %.2f m/s; put back", clock - r.at, off, sp))
        end
        call("ENTITY::SET_ENTITY_COORDS", "h,v3,b,b,b,b,f32->", r.e, r.x, r.y, r.z, false, false, false, false, 0)
        call("ENTITY::SET_ENTITY_ROTATION", "h,v3,i32,b->", r.e, 0, 0, r.h, 2, true)
        call("ENTITY::SET_ENTITY_VELOCITY", "h,v3->", r.e, 0, 0, 0)
        call("0x6C024422F1CAC1EA", "h,v3->", r.e, 0, 0, 0)
    end
    if fly.hidden and (clock >= r.showAt or clock - r.at > 3) then
        fly.unhide(string.format("swapped in on the landing spot %.1f s after it came down", clock - r.at))
    end
end

-- Ends the hold (picked up, F11, or a new throw): gravity back on.
fly.release = function(why)
    local r = fly.rest
    if r == nil then return end
    fly.rest = nil
    call(GRAVITY, "h,b->", r.e, true)
    fly.unhide(why)
    vise.log(string.format("Disc golf: distance: landed disc %s (%.0f s after it landed; the hold put it back %d time(s))",
        why, clock - r.at, r.fixes))
end

-- Each tick of a long throw: our disc along the path. Afterwards `now` is where our disc is, so the catch check
-- and the landing check follow our disc, not the hidden one.
fly.tick = function(now)
    local f = aim.fly
    if disc == nil or caughtDisc == disc then
        aim.fly = nil
        return
    end
    if not fly.proxyOk() then
        aim.fly = nil
        fly.unhide("the flight disc is gone")
        vise.log("Disc golf: distance: the flight disc vanished mid-flight; the game has the throw")
        return
    end

    if f.skid then
        local k = f.skid
        local t = math.min(clock - k.t0, k.dur)
        local along = k.u * t - k.u * t * t / (2 * k.dur)
        local x, y = k.x + f.dx * along, k.y + f.dy * along
        local g = groundAt(x, y, k.z + 1) or k.z
        local hit = fly.probe(f.last.x, f.last.y, f.last.z + 0.15, x, y, g + 0.16)
        if hit and hit.nz < 0.6 then
            fly.restAt("skidded into something", f.last.x, f.last.y, f.last.z)
            return
        end
        if t >= k.dur then
            fly.restAt("skidded to a stop", x, y, g)
            return
        end
        fly.put(f, x, y, g + 0.01)
        f.last = { x = x, y = y, z = g + 0.01 }
        now.x, now.y, now.z = x, y, g + 0.01
        return
    end

    local t = clock - f.t0
    local px, py, pz, vx, vy, vz = fly.pos(f, math.min(t, f.T))
    if t > f.T then
        -- past the end of the path and still in the air (ground lower than at the start): keep going, falling
        local e = t - f.T
        px, py, pz = px + vx * e, py + vy * e, pz + vz * e - 4.9 * e * e
        vz -= 9.8 * e
    end
    local from = f.last or { x = f.x0, y = f.y0, z = f.z0 }
    if t > 0.1 then
        local hit = fly.probe(from.x, from.y, from.z, px, py, pz)
        if hit then
            if hit.nz > 0.6 then
                -- the ground: skid on along it, slowing to a stop (a third of its speed, over 0.6 s, about 2 m)
                local u = 0.35 * math.sqrt(vx * vx + vy * vy)
                f.skid = { x = hit.x, y = hit.y, z = hit.z, u = u, t0 = clock, dur = 0.6 }
                f.last = { x = hit.x, y = hit.y, z = hit.z + 0.01 }
                fly.put(f, hit.x, hit.y, hit.z + 0.01)
                now.x, now.y, now.z = hit.x, hit.y, hit.z + 0.01
                vise.log(string.format("Disc golf: distance: touched down (%s) after %.1f s, %.1f m out",
                    hit.map and "the map" or "an object", t, math.sqrt((hit.x - f.x0) ^ 2 + (hit.y - f.y0) ^ 2)))
            else
                -- a wall, tree or post: it drops at its foot, just short of the hit
                fly.restAt(string.format("hit %s side on", hit.map and "part of the map" or "an object"),
                    hit.x - f.dx * 0.3, hit.y - f.dy * 0.3, hit.z)
            end
            return
        end
    end
    if t > f.T + 4 then
        fly.restAt("fell for 4 s past its path", px, py, pz)
        return
    end
    fly.put(f, px, py, pz)
    f.last = { x = px, y = py, z = pz }
    now.x, now.y, now.z = px, py, pz
    f.ticks += 1
    if f.ticks <= 3 or (f.logs < 8 and t >= f.nextLog) then
        if f.ticks > 3 then
            f.logs += 1
            f.nextLog += f.T / 6
        end
        local bx, by, bz = call("ENTITY::GET_ENTITY_COORDS", "h,b->v3", fly.ph, false)
        vise.log(string.format("Disc golf: distance: %.2f s: flight disc %.1f m out, %.1f m up, %.1f m/s across "
            .. "(reads back %.2f m off)", t, math.sqrt((px - f.x0) ^ 2 + (py - f.y0) ^ 2), pz - f.zEnd,
            math.sqrt(vx * vx + vy * vy), bx and math.sqrt((bx - px) ^ 2 + (by - py) ^ 2 + (bz - pz) ^ 2) or -1))
    end
end

-- Swap: our flight disc on at the release point, the game's disc hidden.
fly.go = function(now)
    fly.inUse = true
    fly.put(aim.fly, now.x, now.y, now.z)
    call(fly.VIS, "h,b->", fly.ph, true)
    call(fly.VIS, "h,b->", disc, false)
    call(fly.ALPHA, "h,i32,b->", disc, 0, false)
    fly.hidden = disc
    fly.tint(fly.ph, "flight disc")
end

fly.start = function(now, vx, vy, vz, dirx, diry)
    local across = math.sqrt(vx * vx + vy * vy)
    local s3 = math.sqrt(across * across + vz * vz)
    local power = math.clamp((s3 - fly.S0) / (fly.S1 - fly.S0), 0, 1)
    local d = DISCS[fly.di]
    local reach = d.reach * power
    local toAim = math.sqrt((aim.ax - now.x) ^ 2 + (aim.ay - now.y) ^ 2)
    local R = math.min(toAim, reach)
    if R < fly.MIN then
        vise.log(string.format("Disc golf: distance: power %.0f%% (%.1f m/s), reach %.0f m, reticle %.1f m away; "
            .. "under %d m, so the game flies it", power * 100, s3, reach, toAim, fly.MIN))
        return
    end
    if not fly.proxyOk() then
        vise.log("Disc golf: distance: the flight disc isn't ready yet, so the game flies this one")
        return
    end
    -- Glide no longer changes the flight (Mike, 16:31: "we can ignore this number for the game"); every disc gets
    -- what glide 5 gave (flight time x1.05, climb x1.10), which the tested mids and drivers already had.
    local T = (1.5 + 3.0 * R / fly.MAX) * 1.05
    local u0 = math.max(1.15 * R / T, math.min(across, 2 * R / T))
    -- slowdown k so the path covers R in T: (u0 / k) ln(1 + k T) = R
    local lo, hi = 1e-4, 50
    for _ = 1, 60 do
        local mid = (lo + hi) / 2
        if (u0 / mid) * math.log(1 + mid * T) > R then lo = mid else hi = mid end
    end
    local g0 = groundAt(now.x, now.y, now.z + 1) or (now.z - 1.4)
    aim.fly = { x0 = now.x, y0 = now.y, z0 = now.z, zEnd = g0, dx = dirx, dy = diry, u0 = u0, k = (lo + hi) / 2,
        T = T, A = (1 + 9 * R / fly.MAX) * 1.10, R = R, t0 = clock, logs = 0, nextLog = 0, last = nil,
        ticks = 0, turn = d.turn * power, fade = d.fade, side = DISCS.flip and -1 or 1,
        h = math.atan2(-dirx, diry) }
    fly.go(now)
    vise.log(string.format("Disc golf: distance: %s, power %.0f%% (%.1f m/s: %.1f across, %.1f up), reach %.0f m (%.0f ft), "
        .. "reticle %.1f m away, so aiming for %.1f m (%.0f ft) over %.1f s, climbing %.1f m. Swapped to the flight "
        .. "disc: yours visible = %s, flight disc visible = %s", d.name, power * 100, s3, across, vz, reach, reach * 3.281,
        toAim, R, R * 3.281, T, aim.fly.A, tostring(call(fly.IS_VIS, "h->b", disc)),
        tostring(call(fly.IS_VIS, "h->b", fly.ph))))
end


---------------------------------------------------------------- putt meter
-- Mike, 2026-12-14 03:12: putting as a timing thing like the game's basketball shot, usable inside Circle 2 (20 m,
-- 66 ft) and harder there than inside Circle 1 (10 m, 33 ft). 14:26, how the game's basketball reticle works: a white
-- ring on the hoop that gets smaller the further away you are, and a pink ring that moves toward the middle while you
-- hold the shoot button; and "the further away you are, the faster that ring moves. Can we do both?" The disc doesn't
-- get the game's reticle (Mike's test 14:23), so this one is drawn by the script, the same look:
--   when: the putter in your hand, a basket within 20 m, aiming (LT or right mouse button) with the basket near the
--         middle of the screen
--   white ring on the chains: smaller the further away (fraction of the pink ring's start size = 4 / distance in m,
--         0.18 to 0.75)
--   pink ring: starts big when you press the throw button (RT or left mouse button) and shrinks to the middle, faster
--         the further away (whole way in 1.5 s close up, 1.1 s at 10 m, 0.6 s at 20 m)
--   timing: what counts is the pink ring at the moment you let go of the throw button (or when the disc leaves your
--         hand, if that comes first). On the white ring = right into the chains. Early (pink still bigger) = high and
--         long, late (pink smaller) = low and short, plus some left or right. The good window is about +-0.2 s close
--         up, +-0.15 s at 10 m and +-0.07 s at 20 m.
-- The putt then flies our own flight disc (as long throws do) at the chains or the miss point, and the usual catch
-- check scores it. The speed numbers are first guesses, to tune from the "putt:" lines in vise.log.
fly.P = { on = false }
fly.PUTT_MAX = 20
fly.puttWhite = function(dist) return math.clamp(4.0 / math.max(dist, 0.1), 0.18, 0.75) end
fly.puttTime = function(dist) return math.clamp(1.7 - 0.045 * dist, 0.8, 1.5) end
-- Mike, 14:33: "The closer you are, the white circle to "hit" should be thicker. The further away, the thinner it
-- should get and it should need to hit that circle in order to make it." So the white ring is now a band, and the
-- band is the window: half its thickness, in ring size, is 0.13 at 5 m, 0.105 at 10 m, 0.05 at 20 m (with the
-- pink ring's speed that's about +-0.2 s, +-0.13 s and +-0.04 s). Pink ring inside the band = in the chains;
-- outside it = a miss, over the top if early, under the basket if late.
-- Mike, 14:38: "As you get further away, the "hit" band should get smaller as well. It's a bit too easy to make
-- long putts still." Circle 1 (up to 10 m) stays forgiving: 0.15 at 3 m down to 0.09 at 10 m. Past 10 m it narrows
-- fast to 0.025 from about 19 m (62 ft). With the pink ring's speed that's about +-0.22 s at 3 m, +-0.11 s at
-- 10 m, +-0.06 s at 15 m and +-0.02 s at 20 m.
fly.puttBand = function(dist)
    if dist <= 10 then return math.clamp(0.15 - (dist - 3) * 0.06 / 7, 0.09, 0.15) end
    return math.clamp(0.09 - (dist - 10) * 0.0075, 0.025, 0.09)
end

-- Each tick while a disc is in your hand.
fly.puttTick = function(ped, pos)
    local P = fly.P
    local aiming = vise.input.pad_is_down("LT") or vise.input.is_down("RMB")
    local shoot = vise.input.pad_is_down("RT") or vise.input.is_down("LMB")
    local was = P.shootDown
    P.shootDown = shoot
    P.on = false
    if DISCS[fly.di].name ~= "Putter" or not aiming then
        if P.t0 and not shoot then P.t0, P.rel = nil, nil end
        return
    end
    -- the nearest basket within 20 m, this hole's first
    local bi, bb, bd = nil, nil, fly.PUTT_MAX
    for i, hh in ipairs(course) do
        local hb = hh.basket
        if hb then
            local d = flat(pos, hb)
            if d < bd or (i == holeIdx and d < fly.PUTT_MAX) then bi, bb, bd = i, hb, d end
        end
    end
    if bb == nil then
        P.t0, P.rel = nil, nil
        return
    end
    local cz = catchBase(bi, bb) + (CATCH_LOW + CATCH_HIGH) / 2
    local sp = project(bb.x, bb.y, cz)
    if sp == nil or math.abs(sp[1] - 0.5) > 0.15 or math.abs(sp[2] - 0.5) > 0.25 then
        if P.t0 and not shoot then P.t0, P.rel = nil, nil end
        return
    end
    P.on, P.sx, P.sy, P.i, P.b, P.cz, P.d, P.at = true, sp[1], sp[2], bi, bb, cz, bd, clock
    P.white, P.T, P.band = fly.puttWhite(bd), fly.puttTime(bd), fly.puttBand(bd)
    if shoot and not was then
        P.t0, P.rel = clock, nil
        vise.log(string.format("Disc golf: putt: throw button down %.1f m (%.0f ft) from hole %d's basket; white ring "
            .. "%.2f, pink ring takes %.2f s to close", bd, bd * 3.281, bi, P.white, P.T))
    elseif was and not shoot and P.t0 and P.rel == nil then
        P.rel = clock
        vise.log(string.format("Disc golf: putt: throw button up after %.2f s", clock - P.t0))
    end
    P.pink = P.t0 and math.max(0, 1 - ((P.rel or clock) - P.t0) / P.T) or 1
end

-- When the disc leaves your hand: scores the timing and marks this throw as a putt.
fly.puttRelease = function()
    local P = fly.P
    P.on, fly.pw = false, nil
    if aim == nil or P.t0 == nil or P.b == nil then return end
    local at = P.rel or clock
    if clock - at > 1.0 then
        P.t0, P.rel = nil, nil
        return
    end
    local pink = math.max(0, 1 - (at - P.t0) / P.T)
    local tol = fly.puttBand(P.d) -- half the band's thickness, in ring size
    local err = pink - P.white -- + early, - late
    local q = math.abs(err) / tol
    local side = math.random() < 0.5 and -1 or 1
    local base = catchBase(P.i, P.b)
    local cz, lat
    if q <= 1 then
        -- in the band: into the chains, a little off the middle the further off you were
        cz, lat = P.cz + (err >= 0 and 0.12 or -0.12) * q, side * 0.15 * q * math.random()
    elseif err > 0 then
        -- early: over the top band
        cz, lat = base + CATCH_HIGH + 0.25 + 0.3 * (q - 1), side * math.min(1.2, 0.2 + 0.3 * (q - 1)) * math.random()
    else
        -- late: under the tray, it comes down short
        cz, lat = base + 0.15, side * math.min(1.2, 0.2 + 0.3 * (q - 1)) * math.random()
    end
    aim.putt = { b = P.b, i = P.i, cz = cz, lat = lat, q = q, d = P.d }
    local word = q <= 0.35 and "Perfect" or q <= 1 and "Good" or (err > 0 and "Early" or "Late")
    fly.pw = word -- Mike, 15:43: said once the disc is in the basket (or has landed), not at release
    vise.log(string.format("Disc golf: putt: let go %.2f s after the button went down (disc left the hand %.2f s after "
        .. "the button came up%s); pink ring %.2f, white band %.2f +- " .. string.format("%.3f", tol)
        .. ", off by %.2f = %.1f half-bands (%s); aiming %.2f m %s and "
        .. "%.2f m %s of the chain middle", at - P.t0, clock - at, P.rel and "" or ", never came up", pink, P.white,
        err, q, word, math.abs(aim.putt.lat), aim.putt.lat >= 0 and "left" or "right",
        math.abs(aim.putt.cz - P.cz), aim.putt.cz >= P.cz and "above" or "below"))
    P.t0, P.rel = nil, nil
end

-- The putt's flight: from the release point to the chains (or the miss point), low and flat, then on past it.
fly.startPutt = function(now)
    local pt = aim.putt
    if not fly.proxyOk() then
        vise.log("Disc golf: putt: the flight disc isn't ready yet, so the game flies this one")
        return
    end
    local dx, dy = pt.b.x - now.x, pt.b.y - now.y
    local dl = math.sqrt(dx * dx + dy * dy)
    if dl < 0.5 then return end
    dx, dy = dx / dl, dy / dl
    -- the miss point: sideways from the pole (+ = left of the line)
    local tx, ty = pt.b.x - dy * pt.lat, pt.b.y + dx * pt.lat
    local ex, ey = tx - now.x, ty - now.y
    local R = math.sqrt(ex * ex + ey * ey)
    ex, ey = ex / R, ey / R
    local T = 0.35 + R / 14
    local u0 = 1.3 * R / T
    local lo, hi = 1e-4, 50
    for _ = 1, 60 do
        local mid = (lo + hi) / 2
        if (u0 / mid) * math.log(1 + mid * T) > R then lo = mid else hi = mid end
    end
    aim.fly = { x0 = now.x, y0 = now.y, z0 = now.z, zEnd = pt.cz, dx = ex, dy = ey, u0 = u0, k = (lo + hi) / 2,
        T = T, A = 0.15 + 0.03 * R, R = R, t0 = clock, logs = 0, nextLog = 0, last = nil, ticks = 0, turn = 0,
        fade = 0, side = 1, h = math.atan2(-ex, ey), putt = true }
    fly.go(now)
    vise.log(string.format("Disc golf: putt: flying %.1f m to %.2f m %s of the pole, %.2f m up from its foot, over %.2f s",
        R, math.abs(pt.lat), pt.lat >= 0 and "left" or "right", pt.cz - catchBase(pt.i, pt.b), T))
end

-- Drawn on the HUD while the putt reticle is up.
fly.circle = function(cx, cy, r, c, th)
    local n = 40
    local px, py = cx + r, cy
    for k = 1, n do
        local a = k / n * math.pi * 2
        local qx, qy = cx + math.cos(a) * r, cy + math.sin(a) * r
        vise.ui.draw_line(px, py, qx, qy, c[1], c[2], c[3], c[4], th)
        px, py = qx, qy
    end
end
fly.drawPutt = function()
    local P = fly.P
    if not P.on or P.sx == nil or P.at == nil or clock - P.at > 0.2 then return end
    local cx, cy = P.sx * view.w, P.sy * view.h
    local R0 = view.h * 0.07
    -- the white band (the window): thin rings side by side, 2 px apart, from its inner to its outer edge
    local inner, outer = R0 * (P.white - (P.band or 0.025)), R0 * (P.white + (P.band or 0.025))
    local r = inner
    while r <= outer do
        fly.circle(cx, cy, r, { 1, 1, 1, 0.55 }, 2)
        r += 2
    end
    fly.circle(cx, cy, inner, { 1, 1, 1, 0.95 }, 1)
    fly.circle(cx, cy, outer, { 1, 1, 1, 0.95 }, 1)
    fly.circle(cx, cy, math.max(4, R0 * (P.pink or 1)), { 0.91, 0.47, 0.67, 1 }, 4)
    vise.ui.draw_rect(cx - 3, cy - 3, 6, 6, 1, 1, 1, 1, 3)
end

local function aimSteer(now)
    aim.steerTicks += 1
    local vx, vy, vz = call("0x27306B56B7FA2D4E", "h,i32->v3", disc, -1)
    if vx == nil then
        if aim.steerTicks > 10 then
            aim.steered = true
            vise.log("Disc golf: steer: couldn't read the disc's speed; left as thrown")
        end
        return false
    end
    local speed = math.sqrt(vx * vx + vy * vy)
    if speed < 2 then
        if aim.steerTicks > 10 then
            aim.steered = true
            vise.log(string.format("Disc golf: steer: disc never got going (%.1f m/s); left as thrown", speed))
        end
        return false
    end
    aim.steered = true
    local dx, dy = aim.ax - now.x, aim.ay - now.y
    local cur = headingOf(vx, vy)
    if dx * dx + dy * dy < 1 then
        vise.log("Disc golf: steer: the reticle spot is under 1 m from the disc; left as thrown")
        return true
    end
    local want = headingOf(dx, dy)
    local turn = wrap180(want - cur)
    if math.abs(turn) > STEER_MAX then
        vise.log(string.format("Disc golf: steer: would need %.1f deg (over %d); left as thrown", turn, STEER_MAX))
        return true
    end
    local r = math.rad(want)
    local _, err = call("0x91692E90E3664484", "h,v3->", disc, -math.sin(r) * speed, math.cos(r) * speed, vz)
    if not err then
        if aim.putt then fly.startPutt(now) else fly.start(now, vx, vy, vz, -math.sin(r), math.cos(r)) end
    end
    vise.log(string.format("Disc golf: steer: turned the throw %.1f deg %s toward the reticle (%.1f m/s across, "
        .. "%.1f up; %.1f m to the reticle spot)%s", math.abs(turn), turn >= 0 and "left" or "right", speed, vz,
        math.sqrt(dx * dx + dy * dy), err and (" FAILED: " .. tostring(err)) or ""))
    return true
end

aimFlight = function(now)
    if aim == nil then return end
    if aim.fly then fly.tick(now) end
    if aim == nil or aim.launched then return end
    if not aim.steered then
        -- the launch check below starts from where the disc was steered
        if aimSteer(now) then aim.p1 = now end
        return
    end
    if aim.p1 == nil then
        aim.p1 = now
        return
    end
    local dx, dy = now.x - aim.p1.x, now.y - aim.p1.y
    if dx * dx + dy * dy < 9 then return end
    aim.launched = true
    local launch = headingOf(dx, dy)
    local toAim = headingOf(aim.ax - aim.p1.x, aim.ay - aim.p1.y)
    local camH = headingOf(-math.sin(aim.cam.rz), math.cos(aim.cam.rz))
    local off, offCam = wrap180(launch - toAim), wrap180(launch - camH)
    vise.log(string.format("Disc golf: aim check: launch (first 3 m) went heading %.1f deg; the reticle point is "
        .. "heading %.1f deg from where the disc left your hand, so it left %.1f deg %s of the reticle "
        .. "(%.1f deg %s of where the camera faces)",
        launch, toAim, math.abs(off), off >= 0 and "LEFT" or "RIGHT",
        math.abs(offCam), offCam >= 0 and "left" or "right"))
end

aimLanded = function(now, how)
    if aim == nil or aim.p1 == nil then
        aim = nil
        return
    end
    local sx, sy = aim.p1.x, aim.p1.y
    local ux, uy = aim.ax - sx, aim.ay - sy
    local ul = math.sqrt(ux * ux + uy * uy)
    if ul < 0.5 then
        aim = nil
        return
    end
    ux, uy = ux / ul, uy / ul
    local vx, vy = now.x - sx, now.y - sy
    local along = ux * vx + uy * vy
    local side = ux * vy - uy * vx
    vise.log(string.format("Disc golf: aim check: %s %.1f m down the reticle line and %.2f m %s of it "
        .. "(%.1f deg %s over the whole flight)",
        how, along, math.abs(side), side >= 0 and "LEFT" or "RIGHT",
        math.abs(math.deg(math.atan2(side, along))), side >= 0 and "left" or "right"))
    aim = nil
end

-- Closest pass of each throw to the pole, so a missed catch can be explained from vise.log.
local pass = nil

-- Water (Mike, 03:04): a disc that goes in the water costs a stroke and comes back to land 1 m back from where
-- it went in. WATER::GET_WATER_HEIGHT 0xD77EC09603574DC0 (packed Vector3, f32* out -> BOOL; docs/re-deep/
-- weather-time-water-1.0.2.1.md line 279, "live") gives the water surface; not yet tried in game, so the first
-- call is logged. A spot is wet when the ground there (groundAt) is under that surface. The path is kept every
-- 1 m while the disc flies; where it went in is found between the last dry point and the next one.
crs.wbuf, crs.wt = buffer.create(4), {}
function crs.waterAt(x, y, z)
    buffer.writef32(crs.wbuf, 0, 0)
    local ok, found = pcall(vise.native.call, "WATER::GET_WATER_HEIGHT", "v3,buf->b", x, y, z, crs.wbuf)
    if not crs.wLogged then
        crs.wLogged = true
        vise.log(string.format("Disc golf: water probe at (%.1f, %.1f): ok=%s found=%s surface=%.2f", x, y,
            tostring(ok), tostring(found), buffer.readf32(crs.wbuf, 0)))
    end
    if ok and found then return buffer.readf32(crs.wbuf, 0) end
    return nil
end
function crs.wet(x, y, z)
    local w = crs.waterAt(x, y, z + 3)
    if w == nil then return false end
    local g = groundAt(x, y, z + 3)
    return g == nil or g < w - 0.05
end
-- Each flying tick: keeps the path; when the disc is at or under the water surface over wet ground, returns the
-- spot to put it (dry, 1 m back from the edge along its path), else nil.
function crs.water(now)
    local t = crs.wt
    local last = t[#t]
    if (last == nil or flat(now, last) >= 1) and #t < 600 then table.insert(t, { x = now.x, y = now.y, z = now.z }) end
    local w = crs.waterAt(now.x, now.y, now.z + 3)
    if w == nil or now.z > w + 0.02 or not crs.wet(now.x, now.y, now.z) then return nil end
    local wetP, dry = now, nil
    for i = #t, math.max(1, #t - 80), -1 do
        if not crs.wet(t[i].x, t[i].y, t[i].z) then dry = t[i] break end
        wetP = t[i]
    end
    dry = dry or throwFrom or t[1]
    if dry == nil then return nil end
    for _ = 1, 6 do -- the edge, between the last dry point and the first wet one
        local m = { x = (dry.x + wetP.x) / 2, y = (dry.y + wetP.y) / 2, z = (dry.z + wetP.z) / 2 }
        if crs.wet(m.x, m.y, m.z) then wetP = m else dry = m end
    end
    local bx, by = dry.x - wetP.x, dry.y - wetP.y
    local l = math.sqrt(bx * bx + by * by)
    if l < 1e-3 then bx, by, l = 0, 1, 1 end
    bx, by = bx / l, by / l
    local sx, sy, back = dry.x + bx, dry.y + by, 1
    while back < 6 and crs.wet(sx, sy, dry.z) do sx, sy, back = sx + bx, sy + by, back + 1 end
    local gz = groundAt(sx, sy, dry.z + 5) or dry.z
    vise.log(string.format("Disc golf: in the water at (%.2f, %.2f, %.2f), surface %.2f; went in near (%.2f, %.2f); "
        .. "put back %d m from there at (%.2f, %.2f, %.2f)", now.x, now.y, now.z, w, dry.x, dry.y, back, sx, sy, gz))
    return { x = sx, y = sy, z = gz + 0.02 }
end

vise.on_tick(function(dt)
    if not vise.native.available() then return end
    clock += dt

    local ped = call("PLAYER::PLAYER_PED_ID", "->h")
    if not ped or not vise.native.handle_valid(ped) then return end
    local okM, errM = pcall(crs.bigDraw)
    if not okM and not crs.bigErr then crs.bigErr = true; vise.log("Disc golf: big message failed: " .. tostring(errM)) end
    local px, py, pz = call("ENTITY::GET_ENTITY_COORDS", "h,b->v3", ped, false)
    if px == nil then return end
    local pos = { x = px, y = py, z = pz }
    crs.me = pos -- for the phone's Courses page (distances)
    if dt < 0.25 and not streamReady() then
        local okF, fadedIn = pcall(vise.native.call, "CAMERA::IS_SCREEN_FADED_IN", "->b")
        if not okF then
            if not fadeLogged then
                fadeLogged = true
                vise.log("Disc golf: screen fade check failed (" .. tostring(fadedIn) .. "); counting time anyway")
            end
            fadedIn = true
        elseif fadedIn and not fadeLogged then
            fadeLogged = true
            vise.log(string.format("Disc golf: screen faded in %.0f s after the script started; the basket "
                .. "wait (%d s) starts now", clock, STREAM_WAIT))
        end
        if fadedIn then worldTime += dt end
    end
    if streamReady() and not streamReadyLogged then
        streamReadyLogged = true
        vise.log(string.format("Disc golf: in the world %d s; our basket model can be asked for now. If vise.log "
            .. "shows [stream:skipped_loaded] for mint_skateboards_dsp_01a.zdr, the basket will look like "
            .. "skateboards until you restart the game.", STREAM_WAIT))
    end
    mapPlayer = pos
    if appOpen then crs.meH = call("ENTITY::GET_ENTITY_HEADING", "h->f32", ped) end
    local okO, errO = pcall(objectsStep, pos)
    if not okO and not obj.errLogged then
        obj.errLogged = true
        vise.log("Disc golf: real objects step failed: " .. tostring(errO))
    end

    -- Phone app tile and scorecard
    local g = vise.gameui
    if not appTried and type(g) == "table" and type(g.phone) == "table" then
        local okA, avail = pcall(g.available)
        if okA and avail then
            appTried = true
            -- Mike, 15:33: our tile was square, the others round: icon_round.png is his icon cut to a circle.
            local okK, key, kerr = pcall(g.picture_load, "discgolf/icon_round.png")
            if not (okK and type(key) == "string") then okK, key, kerr = pcall(g.picture_load, "discgolf/icon.png") end
            vise.log("Disc golf: phone icon load " .. tostring(okK) .. " " .. tostring(key) .. " " .. tostring(kerr))
            if okK and type(key) == "string" then
                local okT, id, terr = pcall(g.phone.app_add, "discgolf", "Disc Golf", key)
                vise.log("Disc golf: phone tile add " .. tostring(okT) .. " " .. tostring(id) .. " " .. tostring(terr))
                if okT and type(id) == "number" then appId = id end
            end
        end
    end
    local phoneOut = phoneIsOpen()
    -- Mike, 17:48: the second time he opened the app nothing happened. Log what the script sees so his
    -- vise.log shows why: phone out / away, each poll that is not a plain "nothing", and every A / Enter
    -- press while the phone is out and our card is shut (with what the poll said that frame).
    crs.ph = crs.ph or { out = false, n = 0, kinds = {} }
    if phoneOut ~= crs.ph.out then
        crs.ph.out = phoneOut
        -- Mike, 20:32: the app only showed the first time. His log: after the phone was put away and
        -- taken out again our surface went onto an object that reads -1 (no screen), so we kept the old
        -- phone. The game makes a new phone each time it comes out, so look for it again every time.
        phoneEnt, faceTries = nil, 0
        crs.ph.refinds = 0
        vise.log(string.format("Disc golf: phone %s (card %s, tile id %s)", phoneOut and "taken out" or "put away",
            appOpen and "open" or "shut", tostring(appId)))
    end
    local pollSaid = "not asked"
    if phoneOut and appOpen and not screenLive then
        phoneTrack(ped)
    else
        faceQuad = nil
    end
    if appId ~= nil and phoneOut then
        local okP, opened = pcall(g.phone.app_poll, appId)
        pollSaid = tostring(okP) .. " " .. tostring(opened)
        if okP and opened == appId then
            appOpen = true
            vise.log("Disc golf: phone tile opened" .. (crs.ph.opens and string.format(" (time %d)", crs.ph.opens + 1) or ""))
            crs.ph.opens = (crs.ph.opens or 0) + 1
        elseif not okP or (opened ~= nil and opened ~= false) then
            local kind = (okP and "returned " or "error ") .. tostring(opened)
            if not crs.ph.kinds[kind] then
                crs.ph.kinds[kind] = true
                vise.log("Disc golf: phone tile poll " .. kind)
            end
        end
    end
    if phoneOut and not appOpen and crs.ph.n < 40
        and (vise.input.pad_just_pressed("A") or vise.input.just_pressed("RETURN")) then
        crs.ph.n += 1
        vise.log("Disc golf: A / Enter pressed with the phone out and our card shut; tile poll said " .. pollSaid
            .. ". If the cursor is on Disc Golf, the game did not pass this press to us.")
    end
    if phoneOut and vise.input.just_pressed("F8") then appOpen = not appOpen end
    if not phoneOut and appOpen then
        appOpen = false
        vise.log("Disc golf: card closed (phone put away)")
    end
    if appOpen and (vise.input.just_pressed("BACKSPACE") or vise.input.pad_just_pressed("B")) then
        appOpen = false
        vise.log("Disc golf: card closed (Backspace / B)")
    end
    -- The game's own actions on D-pad left / right, switched off while our app is open (Mike, 21:51). Names are
    -- GTA V's (as VISE's own menus use them, vise-console plugin.cpp); which ones GTA VI has is not known, so the
    -- first few D-pad presses with the phone out log which of them the game saw (PAD::IS_CONTROL_JUST_PRESSED
    -- 0xE224B6D0A7FBE8EF i32,u32->b, re-shards/hud-ui-camera-1.0.2.1.md line 257), checked before switching off.
    -- The phone's own left / right stay on while our app is shut, so the home screen can still be moved around.
    if phoneOut then
        if not crs.dpadCtl then
            crs.dpadCtl = {}
            for _, n in ipairs({ "INPUT_CELLPHONE_LEFT", "INPUT_CELLPHONE_RIGHT", "INPUT_FRONTEND_LEFT",
                "INPUT_FRONTEND_RIGHT", "INPUT_GAME_MENU_LEFT", "INPUT_GAME_MENU_RIGHT", "INPUT_SELECT_WEAPON",
                "INPUT_DETONATE", "INPUT_VEH_HEADLIGHT", "INPUT_VEH_NEXT_RADIO", "INPUT_VEH_PREV_RADIO",
                "INPUT_SELECT_NEXT_WEAPON", "INPUT_SELECT_PREV_WEAPON", "INPUT_CHARACTER_WHEEL",
                -- up / down too: the Courses page picks a course with them (Mike, 22:00)
                "INPUT_CELLPHONE_UP", "INPUT_CELLPHONE_DOWN", "INPUT_FRONTEND_UP", "INPUT_FRONTEND_DOWN",
                "INPUT_GAME_MENU_UP", "INPUT_GAME_MENU_DOWN", "INPUT_CELLPHONE_SCROLL_FORWARD",
                "INPUT_CELLPHONE_SCROLL_BACKWARD" }) do
                table.insert(crs.dpadCtl, { n, vise.joaat(n) })
            end
        end
        local lr = vise.input.just_pressed("LEFT") or vise.input.just_pressed("RIGHT")
            or vise.input.pad_just_pressed("DPAD_LEFT") or vise.input.pad_just_pressed("DPAD_RIGHT")
            or vise.input.pad_just_pressed("DPAD_UP") or vise.input.pad_just_pressed("DPAD_DOWN")
        if lr and (crs.dpadLogs or 0) < 12 then
            crs.dpadLogs = (crs.dpadLogs or 0) + 1
            local seen = {}
            for _, c in ipairs(crs.dpadCtl) do
                for _, gp in ipairs({ 0, 2 }) do
                    local on = call("0xE224B6D0A7FBE8EF", "i32,u32->b", gp, c[2])
                    if on == true then table.insert(seen, c[1] .. " (group " .. gp .. ")"); break end
                end
            end
            vise.log("Disc golf: D-pad press with the phone out (app " .. (appOpen and "open" or "shut")
                .. "); the game saw: " .. (#seen > 0 and table.concat(seen, ", ") or "none of the known names"))
        end
        if appOpen then
            for _, c in ipairs(crs.dpadCtl) do
                for _, gp in ipairs({ 0, 2 }) do
                    local _, e = call("0xF863094301664992", "i32,u32,b->", gp, c[2], true)
                    if e and not crs.dpadOffErr then
                        crs.dpadOffErr = true
                        vise.log("Disc golf: switching off the game's D-pad left / right FAILED: " .. tostring(e))
                    end
                end
            end
        end
    end
    if appOpen then
        local dir = (vise.input.just_pressed("RIGHT") or vise.input.pad_just_pressed("DPAD_RIGHT")) and 1
            or ((vise.input.just_pressed("LEFT") or vise.input.pad_just_pressed("DPAD_LEFT")) and -1 or 0)
        if dir ~= 0 then
            crs.page = ((crs.page or 1) - 1 + dir) % 4 + 1
            vise.log("Disc golf: phone page " .. crs.page .. " (" .. (dir > 0 and "right" or "left") .. ")")
        end
        -- Courses page: up / down pick a course, X / Enter starts a round on it at hole 1.
        if crs.page == 2 and #crs.list > 0 then
            crs.csel = math.clamp(crs.csel or crs.idx, 1, #crs.list)
            local ud = (vise.input.just_pressed("DOWN") or vise.input.pad_just_pressed("DPAD_DOWN")) and 1
                or ((vise.input.just_pressed("UP") or vise.input.pad_just_pressed("DPAD_UP")) and -1 or 0)
            if ud ~= 0 then crs.csel = (crs.csel - 1 + ud) % #crs.list + 1 end
            if vise.input.just_pressed("RETURN") or vise.input.pad_just_pressed("X") then crs.start(crs.csel) end
        end
        -- Scorecard page: X / Enter starts a round, or finishes it (twice within 4 s, once if all holes are played).
        if crs.page == 3 and (vise.input.just_pressed("RETURN") or vise.input.pad_just_pressed("X")) then
            local _, played = roundTotals()
            if not crs.on then
                crs.start(crs.idx)
            elseif played >= #course or (crs.restartAsk and clock - crs.restartAsk < 4) then
                crs.finish()
            else
                crs.restartAsk = clock
            end
        end
    end
    if appOpen then
        -- Line the card up with the phone: numpad 8/2/4/6 move it, 7/9 width, 1/3 height, 5 resets.
        local step = 0.12 * dt
        local r = phoneRect
        local nx, ny, nw, nh = r.x, r.y, r.w, r.h
        if vise.input.is_down("NUMPAD8") then ny -= step end
        if vise.input.is_down("NUMPAD2") then ny += step end
        if vise.input.is_down("NUMPAD4") then nx -= step end
        if vise.input.is_down("NUMPAD6") then nx += step end
        if vise.input.is_down("NUMPAD7") then nw -= step end
        if vise.input.is_down("NUMPAD9") then nw += step end
        if vise.input.is_down("NUMPAD1") then nh -= step end
        if vise.input.is_down("NUMPAD3") then nh += step end
        if vise.input.just_pressed("NUMPAD5") then
            nx, ny, nw, nh = DEFAULT_PHONE_RECT.x, DEFAULT_PHONE_RECT.y, DEFAULT_PHONE_RECT.w, DEFAULT_PHONE_RECT.h
        end
        if nx ~= r.x or ny ~= r.y or nw ~= r.w or nh ~= r.h then
            phoneRect = { x = math.clamp(nx, 0, 0.95), y = math.clamp(ny, 0, 0.95),
                w = math.clamp(nw, 0.08, 0.6), h = math.clamp(nh, 0.2, 0.95) }
            rectChangedAt = clock
        end
    end
    if screenStep then
        local okS, errS = pcall(screenStep, ped, phoneOut)
        if not okS then
            screenLive = false
            vise.log("Disc golf: phone screen error " .. tostring(errS))
        end
    end
    if rectChangedAt and clock - rectChangedAt > 1 then
        rectChangedAt = nil
        vise.storage.set("phone_rect", phoneRect)
        vise.log(string.format("Disc golf: phone card at x=%.3f y=%.3f w=%.3f h=%.3f", phoneRect.x, phoneRect.y, phoneRect.w, phoneRect.h))
    end

    -- Top-down course editor
    if ed.wantClose then
        ed.wantClose = false
        if ed.on then editorExit(ped, nil) end
    end
    local okE, inEditor = pcall(editorStep, dt, ped, pos)
    if not okE then
        vise.log("Disc golf: editor error " .. tostring(inEditor))
        if ed.on then pcall(editorExit, ped, nil) end
        inEditor = false
    end
    local okBag, errBag = pcall(fly.bag.step, dt, ped, pos, inEditor)
    if not okBag and not fly.bag.errLogged then
        fly.bag.errLogged = true
        vise.log("Disc golf: bag: step failed: " .. tostring(errBag))
    end
    local okOwn, errOwn = pcall(fly.own.step, ped, pos)
    if not okOwn and not fly.own.errLogged then
        fly.own.errLogged = true
        vise.log("Disc golf: bag: Disc Golf Bag step failed: " .. tostring(errOwn))
    end
    if inEditor then
        syncBlip()
        local ecx, ecy, ecz = call("CAMERA::GET_FINAL_RENDERED_CAM_COORD", "->v3")
        buildBasket(ecx and { x = ecx, y = ecy, z = ecz } or pos, true)
        return
    end
    if not crs.on then -- no round going: nothing of ours on screen (Mike, 14:11)
        if blipId then removeBlip() end
        segments, crs.pinText, crs.teeText = {}, nil, nil
        return
    end

    -- What am I looking at? F5 casts a ray from the camera and names what it hits.
    if vise.input.just_pressed("F5") then
        local okI, errI = pcall(identifyAimed, ped)
        if not okI then say("Look-at check failed: " .. tostring(errI), 6) end
    end

    -- Course building
    if pressed("END", "DPAD_UP") and not phoneIsOpen() then
        hole().tee = { x = pos.x, y = pos.y, z = pos.z,
            heading = call("ENTITY::GET_ENTITY_HEADING", "h->f32", ped) or 0 }
        objAskNow = true
        saveCourse()
        startHole(holeIdx)
        say(string.format("Tee for hole %d set.", holeIdx))
    end
    if pressed("F6", "DPAD_DOWN") and not phoneIsOpen() then
        -- On the ground under you (your position is not your feet), like the editor's G.
        local gz = groundAt(pos.x, pos.y, pos.z + 2)
        hole().basket = { x = pos.x, y = pos.y, z = gz or pos.z }
        vise.log(string.format("Disc golf: F6 basket for hole %d at %.2f, %.2f, ground %s (you at z %.2f)",
            holeIdx, pos.x, pos.y, gz and string.format("%.2f", gz) or "not found", pos.z))
        hole().best = nil
        hole().plays, hole().total = 0, 0
        objAskNow = true
        saveCourse()
        startHole(holeIdx)
        say(string.format("Basket for hole %d set.", holeIdx))
    end
    if pressed("PAGEDOWN", "DPAD_RIGHT") and not phoneIsOpen() then
        if holeIdx == #course then
            table.insert(course, { tee = nil, basket = nil, best = nil })
            saveCourse()
        end
        startHole(holeIdx + 1)
        say(string.format("Hole %d of %d.", holeIdx, #course))
    end
    if pressed("PAGEUP", "DPAD_LEFT") and holeIdx > 1 and not phoneIsOpen() then
        startHole(holeIdx - 1)
        say(string.format("Hole %d of %d.", holeIdx, #course))
    end
    if pressed("F12", "Y") then
        scores = {}
        startHole(1)
        say("New round. Hole 1.")
    end
    if pressed("HOME", "B") then
        local _, err = call("ENTITY::SET_ENTITY_COORDS", "h,v3,b,b,b,b,f32->", ped,
            discSpot.x, discSpot.y, discSpot.z + 1.0, false, false, false, false, 0)
        if err then
            vise.log("Disc golf: travel failed: " .. tostring(err))
            say("Couldn't move you there. Send me vise.log.")
        else
            say("You're where the disc was last seen.")
        end
        return
    end
    if pressed("F7", "A") then fly.nextDisc() end
    if pressed("DELETE", "BACK") then
        if obj.delAsk and clock - obj.delAsk < 4 then
            obj.delAsk = nil
            obj.deleteHole()
        else
            obj.delAsk = clock
            say(string.format("Delete hole %d? Press Delete (or LB + Back) again to confirm.", holeIdx), 4)
        end
    end
    if pressed("F11", "X") and fetch == nil then
        fetch = { phase = "look", waited = 0 }
    end
    runFetch(dt, ped, pos)

    if holeAdvanceAt and clock >= holeAdvanceAt then
        holeAdvanceAt = nil
        local n = nextUnplayed()
        if n then startHole(n) end
    end

    syncBlip()
    local cx, cy, cz = call("CAMERA::GET_FINAL_RENDERED_CAM_COORD", "->v3")
    buildBasket(cx and { x = cx, y = cy, z = cz } or pos)
    -- Ears for the chain sound: the camera (vise.audio.listener, heading in radians, as the cookbook shows).
    if cx and vise.audio and vise.audio.listener then
        local _, _, ch = call("CAMERA::GET_FINAL_RENDERED_CAM_ROT", "i32->v3", 2)
        if ch then pcall(vise.audio.listener, cx, cy, cz, ch) end
    end
    -- Hold the caught disc in the tray: if it has moved or is moving, put it back and still it.
    if caughtDisc and tray.rest then
        local r = tray.rest
        local qx, qy, qz = call("ENTITY::GET_ENTITY_COORDS", "h,b->v3", caughtDisc, false)
        local vx, vy, vz = call("ENTITY::GET_ENTITY_VELOCITY", "h,i32->v3", caughtDisc, -1)
        local off = qx and math.sqrt((qx - r.x) ^ 2 + (qy - r.y) ^ 2 + (qz - r.z) ^ 2) or 0
        local sp = vx and math.sqrt(vx * vx + vy * vy + vz * vz) or 0
        -- Within reach, let small moves be: that may be your hand taking it. Only a throw-speed push (the
        -- calm-drop log read 12 to 14 m/s) or a big jump gets put back then. And never once it's in your hand.
        local reach = flat(pos, r) < 1.3
        local heldNow = call("PED::_GET_CURRENTLY_HELD_ENTITY", "h->h", ped)
        local moved = reach and (off > 0.6 or sp > 4) or (not reach and (off > 0.02 or sp > 0.05))
        if moved and heldNow ~= caughtDisc then
            tray.fixes += 1
            if tray.hlog < 8 then
                tray.hlog += 1
                vise.log(string.format("Disc golf: holding the disc in the tray (%.2f s after the catch): it had moved "
                    .. "%.2f m and was moving %.2f m/s (%.2f, %.2f, %.2f); put back", clock - caughtAt, off, sp,
                    vx or 0, vy or 0, vz or 0))
            end
            call("ENTITY::SET_ENTITY_COORDS", "h,v3,b,b,b,b,f32->", caughtDisc, r.x, r.y, r.z, false, false, false, false, 0)
            call("ENTITY::SET_ENTITY_ROTATION", "h,v3,i32,b->", caughtDisc, tray.tilt, 0, r.h, 2, true)
            call("ENTITY::SET_ENTITY_VELOCITY", "h,v3->", caughtDisc, 0, 0, 0)
            call("0x6C024422F1CAC1EA", "h,v3->", caughtDisc, 0, 0, 0)
        end
    end

    fly.hold(ped, pos)

    local h = hole()
    local b = h.basket

    -- A caught disc rests in the tray, held still (real freeze), until you walk up (Mike, 2026-12-14 00:57:
    -- "I would rather be able to pick it up out of the basket"; the old pop-out put it inside the rack's
    -- wall collision and it sometimes flew away; that collision is off now). F11 still brings it.
    -- Fallback: stand by the basket tray.wait s without picking the disc out, and it drops out onto the ground
    -- beside you, where picking it up works like any other throw. Why a fallback: before the tilted rest, the game said "you can pick it up" every
    -- second Mike stood next to the tray disc (_CAN_PED_PICK_UP_ENTITY true, carriable state 0, 0.49 m away,
    -- vise.log 2026-12-14 01:43), yet picking it up worked only twice (01:07 hole 2, 01:41), and failed at the
    -- very same tray spot where it once worked (z 3.52 at hole 2, 01:07 vs 01:29). We couldn't find what
    -- differs, so this skips it. Picking a disc up off the ground after F11 moved it is what he does all the time.
    -- Nothing solid is under it: the basket's collision is off, so the disc lands on the real ground.
    if tray.disc and clock < tray.settle and not inHand then
        local vx, vy, vz = call("ENTITY::GET_ENTITY_VELOCITY", "h,i32->v3", tray.disc, -1)
        local sp = vx and math.sqrt(vx * vx + vy * vy + vz * vz) or 0
        if vx and tray.vlog < 8 and (tray.vlog < 3 or sp > 0.5) then
            tray.vlog += 1
            vise.log(string.format("Disc golf: settling the dropped disc (%.2f s after the drop): it was moving %.2f m/s "
                .. "(%.2f, %.2f, %.2f); set still again", clock - tray.at, sp, vx, vy, vz))
        end
        call("ENTITY::SET_ENTITY_VELOCITY", "h,v3->", tray.disc, 0, 0, sp > 0.5 and 0 or (vz or 0))
        call("0x6C024422F1CAC1EA", "h,v3->", tray.disc, 0, 0, 0)
    end
    if tray.spot and tray.disc and clock - tray.at >= 1.5 then
        local qx, qy, qz = call("ENTITY::GET_ENTITY_COORDS", "h,b->v3", tray.disc, false)
        if qx then
            vise.log(string.format("Disc golf: 1.5 s after the drop the disc is %.2f m from where it was put (%.2f m lower)",
                math.sqrt((qx - tray.spot.x) ^ 2 + (qy - tray.spot.y) ^ 2), tray.spot.z - qz))
        end
        tray.spot = nil
    end
    if caughtDisc and caughtBasket and flat(pos, caughtBasket) < DROP_R then
        if tray.near == 0 then
            vise.log(string.format("Disc golf: you're by the basket with the disc in it (%.2f m from the pole); pick it "
                .. "out (F11 brings it to you if you can't)", flat(pos, caughtBasket)))
        end
        tray.near += dt
    end
    if tray.dropOn and caughtDisc and caughtBasket and tray.near >= tray.wait then
        local cb, obj = caughtBasket, caughtDisc
        local ux, uy = pos.x - cb.x, pos.y - cb.y
        local ul = math.sqrt(ux * ux + uy * uy)
        if ul > 0.05 then
            ux, uy = ux / ul, uy / ul
        else
            local fx, fy = call("ENTITY::GET_ENTITY_FORWARD_VECTOR", "h->v3", ped)
            ux, uy = -(fx or 0), -(fy or 1)
        end
        -- To your side: (uy, -ux) is square to the pole-to-you line.
        local sx, sy = pos.x + uy * DROP_SIDE, pos.y - ux * DROP_SIDE
        -- Just above the real ground there (MISC::GET_GROUND_Z_AND_NORMAL_FOR_3D_COORD, the editor's probe),
        -- so it doesn't start inside a slope. With no ground found, 0.3 m above your middle, as F11 does.
        local gz = groundAt(sx, sy, pos.z + 2)
        local sz = gz and (gz + 0.1) or (pos.z + 0.3)
        -- Flat again (it leaned in the tray), still and not spinning. The last drop flew 15.16 m in 1.5 s
        -- with nobody near it (vise.log 2026-12-14 02:07), so something gives it a push once it's let go.
        -- ENTITY::SET_ENTITY_ANGULAR_VELOCITY 0x6C024422F1CAC1EA (h,v3->, docs/natives-verified-1.0.2.1.md
        -- line 113). For the next 1.5 s every tick reads its speed (logged) and sets it still again.
        call("ENTITY::SET_ENTITY_ROTATION", "h,v3,i32,b->", obj, 0, 0, 0, 2, true)
        local _, err = call("ENTITY::SET_ENTITY_COORDS", "h,v3,b,b,b,b,f32->", obj, sx, sy, sz, false, false, false, false, 0)
        call("ENTITY::SET_ENTITY_VELOCITY", "h,v3->", obj, 0, 0, 0)
        call("0x6C024422F1CAC1EA", "h,v3->", obj, 0, 0, 0)
        call(FREEZE, "h,b->", obj, false)
        call(GRAVITY, "h,b->", obj, true)
        call("ENTITY::SET_ENTITY_VELOCITY", "h,v3->", obj, 0, 0, 0)
        call("0x6C024422F1CAC1EA", "h,v3->", obj, 0, 0, 0)
        tray.settle, tray.vlog = clock + 1.5, 0
        caughtDisc, caughtBasket = nil, nil
        disc, tray.disc, tray.at = obj, obj, clock
        tray.spot = { x = sx, y = sy, z = sz }
        vise.log(string.format("Disc golf: not picked out after %d s by the basket (now %.2f m from the pole); the disc drops out "
            .. "%.2f m to your side, %.2f m from the pole, at (%.2f, %.2f, %.2f) (ground %s)%s", tray.wait, ul, DROP_SIDE,
            math.sqrt((sx - cb.x) ^ 2 + (sy - cb.y) ^ 2), sx, sy, sz, gz and string.format("%.2f", gz) or "not found",
            err and (", moving it failed: " .. tostring(err)) or ""))
        -- What's in his hand right now (WEAPON::GET_SELECTED_PED_WEAPON, verified). After the 01:43 reload it
        -- read 0x362C337E, which is the Girardi ES9 pistol (docs/re-shards/combat-weapons-law-1.0.2.1.md
        -- line 127), not empty hands (0). Logged in case holding a gun stops a pick-up.
        local w = call("WEAPON::GET_SELECTED_PED_WEAPON", "h->u32", ped)
        vise.log(string.format("Disc golf: in your hand as the disc drops: 0x%08X%s", w or 0,
            (w == 0x362C337E) and " (Girardi ES9 pistol)" or (w == 0 and " (empty hands)" or "")))
        say("The disc dropped out of the basket, right beside you. Pick it up.", 4)
    end
    -- What the game says about the disc in the basket while you're close, once a second (read only):
    -- ENTITY::GET_CARRIABLE_ENTITY_STATE (h->u32, corroborated; a thrown disc on the ground read 3) and
    -- PED::_CAN_PED_PICK_UP_ENTITY 0xFA97E4101A5D2F1E (h,h->b; name matched with high confidence, not
    -- disassembly-verified). Plus how close you got, so a failed pick-up can be told from being too far.
    -- The same for a disc lying on the ground, where picking up is known to work, to compare.
    local watch = caughtDisc or ((not inHand and not flying) and disc or nil)
    local where = caughtDisc and "in the basket" or "on the ground"
    if watch ~= caughtWatch then caughtWatch, caughtClosest, caughtDiagN = watch, math.huge, 0 end
    if watch and caughtDiagN < 20 then
        local dx, dy, dz = call("ENTITY::GET_ENTITY_COORDS", "h,b->v3", watch, false)
        if dx and flat(pos, { x = dx, y = dy }) < 2.5 then
            local d = math.sqrt((dx - pos.x) ^ 2 + (dy - pos.y) ^ 2 + (dz - pos.z) ^ 2)
            if d < caughtClosest then caughtClosest = d end
            if clock - caughtDiagAt >= 1.0 then
                caughtDiagAt = clock
                caughtDiagN += 1
                local st = call("ENTITY::GET_CARRIABLE_ENTITY_STATE", "h->u32", watch)
                local can = call("0xFA97E4101A5D2F1E", "h,h->b", ped, watch)
                vise.log(string.format("Disc golf: pick-up check (disc %s): you're %.2f m from it (%.2f across, disc %.2f m "
                    .. "%s you; closest so far %.2f m); carriable state %s; game says you can pick it up: %s",
                    where, d, math.sqrt((dx - pos.x) ^ 2 + (dy - pos.y) ^ 2), math.abs(dz - pos.z),
                    dz >= pos.z and "above" or "below", caughtClosest, tostring(st), tostring(can)))
            end
        end
    end

    if b and not flying then toBasket = flat(pos, b) end

    if not probeBaseLogged then
        probeBaseLogged = true
        probePed("empty hands (to compare)", ped)
    end

    -- Disc in hand?
    local held = call("PED::_GET_CURRENTLY_HELD_ENTITY", "h->h", ped)
    if held and vise.native.handle_valid(held) then
        local model = call("ENTITY::GET_ENTITY_MODEL", "h->u64", held)
        if model == DISC_MODEL then
            if crs.adv then crs.adv = nil; holeAdvanceAt = clock; say("Next hole marked on the map.", 4) end
            if caughtDisc and held == caughtDisc then
                vise.log(string.format("Disc golf: picked it up out of the basket (%.0f s after the catch)", clock - caughtAt))
                call(FREEZE, "h,b->", held, false)
                call(GRAVITY, "h,b->", held, true)
                vise.log(string.format("Disc golf: (the hold put it back %d time(s) while it was in the tray)", tray.fixes))
                caughtDisc, caughtBasket, tray.rest = nil, nil, nil
            end
            if fly.rest and held == fly.rest.e then fly.release("picked up") end
            if tray.disc and held == tray.disc then
                vise.log(string.format("Disc golf: picked up the disc that dropped out of the basket (%.0f s after it dropped)",
                    clock - tray.at))
                tray.disc = nil
            end
            if disc ~= held then
                -- A new disc: ask the game to keep it around for this session.
                vise.log(string.format("Disc golf: new disc in hand; keeping it (a spare was %s)",
                    spareAskedAt and string.format("made %.0f s ago", clock - spareAskedAt) or "not made this session"))
                probePed("disc in hand", ped)
                probeDisc("disc in hand", held)
                local okm, errm = pcall(vise.native.call, "ENTITY::SET_ENTITY_AS_MISSION_ENTITY", "h,b,b->", held, true, true)
                vise.log("Disc golf: keep disc ok=" .. tostring(okm) .. " " .. tostring(errm))
            end
            disc, inHand, flying = held, true, false
            if crs.discBlip then crs.unmarkDisc("disc picked up") end
            fly.ensureProxy(pos)
            if fly.tinted ~= tostring(fly.di) .. disc then
                fly.tinted = tostring(fly.di) .. disc
                fly.tint(disc, "disc in your hand")
            end
            throwFrom = pos
            aimWatch(ped)
            fly.puttTick(ped, pos)
            if clock - discSpotSavedAt > 5 then
                discSpotSavedAt = clock
                discSpot = { x = pos.x, y = pos.y, z = pos.z }
                vise.storage.set("disc_spot", discSpot)
            end
            return
        end
    end

    if inHand and disc and fly.bag.stowDrop(disc) then
        -- it left his hand because he opened the bag: not a throw (see bag.stowDrop)
        inHand, flying, disc = false, false, nil
        return
    end
    if inHand and disc then
        inHand, flying = false, true
        lastDiscPos, stillTime = nil, 0
        if b and not holeDone then throws += 1 end
        crs.wt = {}
        pass = { d = math.huge, h = 0, near = 0 }
        aimRelease(ped)
        fly.puttRelease()
    end

    if not (flying and disc) then return end

    local x, y, z = call("ENTITY::GET_ENTITY_COORDS", "h,b->v3", disc, false)
    if x == nil then
        flying = false
        return
    end
    local now = { x = x, y = y, z = z }
    if b then toBasket = flat(now, b) end
    aimFlight(now)
    local wsp = caughtDisc ~= disc and crs.water(now)
    if wsp then
        if aim then
            aim.fly = aim.fly or { h = 0, x0 = wsp.x, y0 = wsp.y, R = 0, t0 = clock }
            fly.restAt("went in the water", wsp.x, wsp.y, wsp.z)
        else
            -- Mike, 15:33: "says it's back on land, but it's not". Now held there as a long throw's landing is
            -- (gravity off, put back if it moves), and its spot is read back after 1 s for the log.
            call(GRAVITY, "h,b->", disc, false)
            call("ENTITY::SET_ENTITY_VELOCITY", "h,v3->", disc, 0, 0, 0)
            call("ENTITY::SET_ENTITY_COORDS", "h,v3,b,b,b,b,f32->", disc, wsp.x, wsp.y, wsp.z, false, false, false, false, 0)
            fly.rest = { e = disc, x = wsp.x, y = wsp.y, z = wsp.z, h = 0, at = clock, fixes = 0, hlog = 0, showAt = clock }
        end
        fly.rest.water = true
        flying, lastDiscPos, pass, crs.wt = false, nil, nil, {}
        local scored = b and not holeDone
        if scored then throws += 1 end
        lastDist = throwFrom and flat(wsp, throwFrom) or nil
        discSpot = wsp
        vise.storage.set("disc_spot", discSpot)
        crs.markDisc(wsp)
        aimLanded(wsp, "in the water")
        vise.log(string.format("Disc golf: hole %d: water, %s; throws now %d", holeIdx,
            scored and "1 penalty stroke" or "not scored", throws))
        say(scored and "In the water: 1 penalty stroke. Your disc is back on land." or "In the water. Your disc is back on land.", 5)
        return
    end

    -- Which basket to check: the one the disc is nearest (within 3 m), any hole, else this hole's.
    -- Mike, 2026-12-14 00:44: after the hole 1 catch, every throw "just goes through the basket". The log
    -- showed those throws aimed at hole 1's basket while the course had moved on to hole 2, so only hole
    -- 2's basket (7 to 10 m away) was being checked. Now any basket catches. A catch in a basket that
    -- isn't the hole you're on is practice: the disc is held, nothing is scored.
    local cb, ci = nil, nil
    if lastDiscPos then
        local best = 3.0
        for i, hh in ipairs(course) do
            local hb = hh.basket
            if hb then
                local d = flat(now, hb)
                if d < best then cb, ci, best = hb, i, d end
            end
        end
    end
    if cb == nil and b and not holeDone then cb, ci = b, holeIdx end
    local practice = ci ~= nil and (ci ~= holeIdx or holeDone)
    if cb and lastDiscPos and throws > 0 then
        local b = cb
        local bz = catchBase(ci, b)
        local ax, ay = lastDiscPos.x - b.x, lastDiscPos.y - b.y
        local vx, vy = now.x - lastDiscPos.x, now.y - lastDiscPos.y
        local len2 = vx * vx + vy * vy
        local t = 0
        if len2 > 1e-6 then t = math.clamp(-(ax * vx + ay * vy) / len2, 0, 1) end
        local cxp, cyp = ax + vx * t, ay + vy * t
        local hz = lastDiscPos.z + (now.z - lastDiscPos.z) * t - bz
        local dpole = math.sqrt(cxp * cxp + cyp * cyp)
        if pass then
            if dpole < pass.d then pass.d, pass.h, pass.i = dpole, hz, ci end
            if dpole < 1.5 and pass.near < 12 then
                pass.near += 1
                vise.log(string.format("Disc golf: near hole %d's basket%s: %.2f m from the pole, %.2f m up (this tick "
                    .. "moved %.2f m; catch needs under %.2f m from the pole and %.2f to %.2f m up)",
                    ci, practice and " (practice)" or "", dpole, hz, math.sqrt(len2), CATCH_R, CATCH_LOW, CATCH_HIGH))
            end
        end
        -- Not when the disc jumped (over 5 m in a tick: the hidden disc being put on the landing spot, vise.log
        -- 2026-12-14 13:41 "moved 72.23 m" right through hole 1's pole) or while it rests on its landing spot.
        if dpole < CATCH_R and hz > CATCH_LOW and hz < CATCH_HIGH and len2 < 25 and fly.rest == nil then
            -- Rest it in the tray off the pole, on the side it came in from, so you can reach it.
            local ix, iy = lastDiscPos.x - b.x, lastDiscPos.y - b.y
            local il = math.sqrt(ix * ix + iy * iy)
            if il > 1e-3 then ix, iy = ix / il, iy / il else ix, iy = 0, 0 end
            if il <= 1e-3 then ix, iy = 0, 1 end
            local rx, ry = b.x + ix * TRAY_OFF, b.y + iy * TRAY_OFF
            local rz = bz + TRAY_LOW + 0.136 * math.sin(tray.tilt) + 0.005
            if aim and aim.fly then aim.fly = nil end
            fly.unhide("caught")
            local cvx, cvy, cvz = call("ENTITY::GET_ENTITY_VELOCITY", "h,i32->v3", disc, -1)
            vise.log(string.format("Disc golf: disc speed at the catch: (%.2f, %.2f, %.2f) m/s", cvx or 0, cvy or 0, cvz or 0))
            call("ENTITY::SET_ENTITY_VELOCITY", "h,v3->", disc, 0, 0, 0)
            call("0x6C024422F1CAC1EA", "h,v3->", disc, 0, 0, 0)
            call("ENTITY::SET_ENTITY_COORDS", "h,v3,b,b,b,b,f32->", disc, rx, ry, rz, false, false, false, false, 0)
            -- Tilt it, leaning across the tray. ENTITY::SET_ENTITY_ROTATION 0x0121BBE16337CEB2 (h,v3,i32,b->,
            -- docs/natives-verified-1.0.2.1.md line 125) with order 2, (pitch, roll, heading) in radians, as the
            -- spawner plugin does for the tee pad (its log read back pitch 1.571 for an asked 1.569).
            -- Heading faces it out from the pole: forward = (-sin h, cos h).
            call("ENTITY::SET_ENTITY_ROTATION", "h,v3,i32,b->", disc, tray.tilt, 0, math.atan2(-ix, iy), 2, true)
            -- Not frozen any more. Freezing kept the throw going inside the game: the calm-drop test (vise.log
            -- 2026-12-14 02:20) read (0.43, 14.93, 0.31) m/s at the catch, and once let go the disc moved at
            -- 13.99, 13.35 ... 12.35 m/s along +y every tick however often it was set still, and flew 15 m. So
            -- the game still counted it as thrown, which would also be why you couldn't pick it up. F11 during
            -- a throw sets the disc still WITHOUT freezing it, and that disc stayed put and could be picked up
            -- (logs 01:43, 02:01). So the same here: gravity off, still, and the hold below puts it back in
            -- the tray each tick if anything moves it.
            call(GRAVITY, "h,b->", disc, false)
            call("ENTITY::SET_ENTITY_VELOCITY", "h,v3->", disc, 0, 0, 0)
            call("0x6C024422F1CAC1EA", "h,v3->", disc, 0, 0, 0)
            tray.rest, tray.fixes, tray.hlog = { x = rx, y = ry, z = rz, h = math.atan2(-ix, iy) }, 0, 0
            -- Chains (Mike's own sound, Vodka\scripts\chains.wav), from the basket. vise.audio.play_at per
            -- docs/luau-cookbook.md "Sounds at a place in the world"; if this VISE build lacks it, nothing plays.
            local okS, sid = pcall(function() return vise.audio.play_at("chains.wav", b.x, b.y, bz + 1.0, { near = 3, far = 40 }) end)
            vise.log("Disc golf: chain sound: " .. (okS and (sid ~= nil and "playing" or "didn't play (file missing or no sound device)")
                or ("not available: " .. tostring(sid))))
            local gp, gr, gh = call("ENTITY::GET_ENTITY_ROTATION", "h,i32->v3", disc, 2)
            vise.log(string.format("Disc golf: tray tilt: asked pitch %.3f heading %.3f, got pitch %s roll %s heading %s",
                tray.tilt, math.atan2(-ix, iy), tostring(gp), tostring(gr), tostring(gh)))
            tray.near = 0
            caughtDisc, caughtBasket, caughtAt = disc, { x = b.x, y = b.y, z = b.z, base = bz }, clock
            caughtClosest, caughtDiagAt, caughtDiagN = math.huge, 0, 0
            vise.log("Disc golf: in the tray: carriable state " .. tostring(call("ENTITY::GET_CARRIABLE_ENTITY_STATE", "h->u32", disc)))
            vise.log(string.format("Disc golf: disc rests in the tray %.2f m off the pole at (%.2f, %.2f, %.2f)",
                TRAY_OFF, rx, ry, rz))
            aimLanded(now, "caught")
            crs.unmarkDisc("caught in a basket")
            flying = false
            if practice then
                lastDiscPos, pass = nil, nil
                vise.log(string.format("Disc golf: practice catch in hole %d's basket at %.2f m from the pole, %.2f m up "
                    .. "(you're on hole %d%s; not scored)", ci, dpole, hz, holeIdx, holeDone and ", done" or ""))
                say(string.format("In hole %d's basket (practice, not scored). You're on hole %d.", ci, holeIdx), 5)
                return
            end
            lastDist = throwFrom and flat(b, throwFrom) or nil
            vise.log(string.format("Disc golf: caught at %.2f m from the pole, %.2f m up", math.sqrt(cxp * cxp + cyp * cyp), hz))
            finishHole()
            crs.adv = nextUnplayed() ~= nil -- Mike, 15:44: next hole once he has the disc back in hand
            return
        end
    end

    if lastDiscPos then
        local dx, dy, dz = now.x - lastDiscPos.x, now.y - lastDiscPos.y, now.z - lastDiscPos.z
        local speed = math.sqrt(dx * dx + dy * dy + dz * dz) / math.max(dt, 1e-3)
        if speed < 0.3 then stillTime += dt else stillTime = 0 end
    end
    lastDiscPos = now
    if stillTime > 1.0 then
        flying = false
        lastDist = throwFrom and flat(now, throwFrom) or nil
        discSpot = { x = now.x, y = now.y, z = now.z }
        vise.storage.set("disc_spot", discSpot)
        vise.log(string.format("Disc golf: hole %d throw %d landed at (%.2f, %.2f, %.2f), %.1f m",
            holeIdx, throws, now.x, now.y, now.z, lastDist or 0))
        aimLanded(now, "landed")
        if fly.pw then say(fly.pw, 2); fly.pw = nil end
        crs.markDisc(now)
        caughtClosest, caughtDiagN = math.huge, 0
        local pb = pass and pass.i and course[pass.i] and course[pass.i].basket
        if pb and pass.d < math.huge then
            vise.log(string.format("Disc golf: hole %d throw %d closest pass to hole %d's basket: %.2f m from the pole, "
                .. "%.2f m up (catch needs under %.2f m and %.2f to %.2f m up); landed %.2f m from that pole, %.2f m up",
                holeIdx, throws, pass.i, pass.d, pass.h, CATCH_R, CATCH_LOW, CATCH_HIGH, flat(now, pb),
                now.z - catchBase(pass.i, pb)))
        end
        pass = nil
        probePed("after the throw", ped)
        probeDisc("disc on the ground", disc)
    end
end)

---------------------------------------------------------------- HUD

local hudErrLogged = {}
local hudOkLogged = false
local function hudLog(key, err)
    if not hudErrLogged[key] then
        hudErrLogged[key] = true
        vise.log("Disc golf: HUD " .. key .. " error: " .. tostring(err))
    end
end

local function drawScorecard()
    local h = course[holeIdx]
    local total, played = roundTotals()
    local lines = {}
    local head = string.format("DISC GOLF   Hole %d of %d   Par %d", holeIdx, #course, crs.par(holeIdx))
    table.insert(lines, head)
    if h.tee == nil or h.basket == nil then
        if h.tee == nil then table.insert(lines, "End / LB+Up: tee here") end
        if h.basket == nil then table.insert(lines, "F6 / LB+Down: basket here") end
        table.insert(lines, "PgDn / LB+Right: next hole")
    else
        table.insert(lines, string.format("Throws: %d%s", throws, h.best and ("   Best: " .. h.best) or ""))
        table.insert(lines, "Last throw: " .. (lastDist and string.format("%.1f m", lastDist) or "-"))
        table.insert(lines, "To basket: " .. (toBasket and string.format("%.1f m", toBasket) or "-"))
        if played > 0 then
            local diff = total - select(3, roundTotals())
            table.insert(lines, string.format("Round: %d (%s%d)%s", total, diff >= 0 and "+" or "", diff,
                crs.best and ("   Best round: " .. crs.best) or ""))
        end
    end
    if message ~= nil and clock < messageUntil then
        table.insert(lines, message)
    end

    local x, y, lineH = 40, 40, 30
    pcall(vise.ui.draw_rect, x - 12, y - 10, 470, #lines * lineH + 16, 0, 0, 0, 0.55)
    for i, line in ipairs(lines) do
        local isMsg = message ~= nil and clock < messageUntil and i == #lines
        if isMsg then
            pcall(vise.ui.draw_text, x, y + (i - 1) * lineH, line, 1, 0.85, 0.2, 1)
        else
            pcall(vise.ui.draw_text, x, y + (i - 1) * lineH, line, 1, 1, 1, 1)
        end
    end
    if not hudOkLogged then
        hudOkLogged = true
        vise.log(string.format("Disc golf: scorecard drawn (%d lines)", #lines))
    end
end

local function drawBasket()
    for _, s in ipairs(segments) do
        local x1, y1, x2, y2 = s[1], s[2], s[3], s[4]
        if x1 <= 1.5 and y1 <= 1.5 then
            x1, y1, x2, y2 = x1 * view.w, y1 * view.h, x2 * view.w, y2 * view.h
        end
        local c = s[5]
        pcall(vise.ui.draw_line, x1, y1, x2, y2, c[1], c[2], c[3], c[4], s[6])
    end
    for _, pn in ipairs({ crs.pinText or false, crs.teeText or false }) do
        if pn then
            local x, y = pn[1] * view.w, pn[2] * view.h
            local okM, tw = pcall(vise.ui.measure_text, pn[3])
            tw = (okM and type(tw) == "number") and tw or 8 * #pn[3]
            x, y = x - tw / 2, y - 8
            pcall(vise.ui.draw_text, x + 1, y + 1, pn[3], 0, 0, 0, 0.8) -- shadow, no box (Mike, 03:01)
            pcall(vise.ui.draw_text, x, y, pn[3], 1, 1, 1, 1)
        end
    end

end

-- Full scorecard on the in-game phone screen, shown while the phone is out.

-- Phone scorecard, laid out like a disc golf scoring app: header, hole and
-- distance, par, average and best, an overhead map, the player's score and hole tabs.
local FT = 3.28084
local ORANGE = { 0.98, 0.38, 0.10 }
local BLUE = { 0.35, 0.60, 1.00 }

-- Drawing goes through XF when the card is warped onto the tilted phone: card units
-- (0..LW across, 0..LH down) map to the four corners of the phone's screen.
local XF = nil      -- function(u, v) -> screen x, y, or nil when drawing flat
local clip = nil    -- { x, y, w, h } in card units while warped

-- ---- The phone's own screen ----
-- The card is painted into a surface of our own that the phone shows in place of its screen
-- (the game's script sprites with a render id). Card units are scaled by SK into surface pixels.
local SW, SH = 690, 1206                  -- surface size in pixels
local CARD_W = 496                        -- card width in card units on the surface
local CARD_H = math.floor(CARD_W * SH / SW)
local SK = SW / CARD_W
local FONT_PX = 20                        -- card text size in card units
local BOX_DICT, BOX_TEX = "0xFEE7DFDA875924C4", -2113433239
local SCREEN = false                      -- drawing into the surface right now
local atlas, glyphs = nil, nil            -- the game's font picture (vise.gameui.game_atlas)
local atlasTex, atlasTries, atlasNext = 0, 0, 0
local rt, rtWas, rtEnt = -1, -1, nil

local function i32(n)
    n = n % 4294967296
    if n >= 2147483648 then n -= 4294967296 end
    return n
end

local function spr(dict, tex, px, py, pw, ph, c, a, u1, v1, u2, v2, heading)
    crs.sprN = (crs.sprN or 0) + 1
    call("GRAPHICS::_DRAW_SCRIPT_SPRITE_WITH_UV", "u64,i32,f32,f32,f32,f32,f32,i32,i32,i32,i32,f32,f32,f32,f32->",
        dict, tex, (px + pw / 2) * SK / SW, (py + ph / 2) * SK / SH, pw * SK / SW, ph * SK / SH, heading or 0,
        math.floor(c[1] * 255), math.floor(c[2] * 255), math.floor(c[3] * 255), math.floor((a or 1) * 255),
        u1 or 0, v1 or 0, u2 or 1, v2 or 1)
end

local function sBox(x, y, w, h, c, a)
    spr(BOX_DICT, BOX_TEX, x, y, w, h, c, a)
end

local function sShape(name, cx, cy, r, c, a)
    local sh = atlas and atlas.shapes and atlas.shapes[name]
    if not sh then return false end
    spr(atlas.key, atlasTex, cx - r, cy - r, r * 2, r * 2, c, a,
        sh[1] / atlas.width, sh[2] / atlas.height, (sh[1] + sh[3]) / atlas.width, (sh[2] + sh[4]) / atlas.height)
    return true
end

local function loadAtlas()
    if atlas or atlasTries > 40 then return end
    if clock < atlasNext then return end
    atlasNext = clock + 1
    atlasTries += 1
    local g = vise.gameui
    if type(g) ~= "table" or type(g.game_atlas) ~= "function" then atlasTries = 99 return end
    local ok, a, why = pcall(g.game_atlas)
    if not ok or type(a) ~= "table" then
        if atlasTries == 1 or atlasTries == 40 then vise.log("Disc golf: font picture not ready: " .. tostring(why or a)) end
        return
    end
    -- Plain font, the larger size, for crisp scaling.
    local pick = nil
    for _, f in ipairs(a.fonts) do
        if f.face == "plain" and (pick == nil or f.size > pick.size) then pick = f end
    end
    pick = pick or a.fonts[1]
    if not pick then return end
    local byCode = {}
    local gl = pick.glyphs
    for i = 1, #gl, 7 do
        byCode[gl[i]] = { gl[i + 1], gl[i + 2], gl[i + 3], gl[i + 4], gl[i + 5], gl[i + 6] }
    end
    glyphs = { size = pick.size, g = byCode }
    -- The atlas also holds the game's bold, condensed and heavy faces (VISE kit_atlas.cpp: gta_art_deco_bold,
    -- _condensed_bold, _condensed_heavy). The phone pages use them by name; plain stays the default.
    crs.faces = { plain = glyphs }
    for _, f in ipairs(a.fonts) do
        local cur = crs.faces[f.face]
        if f.face ~= "plain" and (cur == nil or f.size > cur.size) then
            local bc = {}
            local fg = f.glyphs
            for i = 1, #fg, 7 do bc[fg[i]] = { fg[i + 1], fg[i + 2], fg[i + 3], fg[i + 4], fg[i + 5], fg[i + 6] } end
            crs.faces[f.face] = { size = f.size, g = bc }
        end
    end
    local names = {}
    for n in pairs(crs.faces) do table.insert(names, n) end
    table.sort(names)
    vise.log("Disc golf: phone font faces: " .. table.concat(names, ", "))
    atlasTex = i32(a.hash or vise.joaat(a.name))
    atlas = a
    vise.log("Disc golf: phone font ready (" .. tostring(pick.face) .. " " .. tostring(pick.size) .. ")")
end

local function sMeasure(t)
    if not glyphs then return #t * 11 end
    local fg = (crs.faces and crs.fface and crs.faces[crs.fface]) or glyphs
    local k, wsum = (crs.fpx or FONT_PX) / fg.size, 0
    for i = 1, #t do
        local gl = fg.g[string.byte(t, i)]
        if gl then wsum += gl[6] * k end
    end
    return wsum
end

local function sText(x, y, t, c, a)
    if not glyphs then return end
    local fg = (crs.faces and crs.fface and crs.faces[crs.fface]) or glyphs
    local k = (crs.fpx or FONT_PX) / fg.size
    for i = 1, #t do
        local b = string.byte(t, i)
        local gl = fg.g[b]
        if gl then
            if b ~= 32 and gl[3] > 0 then
                spr(atlas.key, atlasTex, x + gl[5] * k, y - 4, gl[3] * k, gl[4] * k, c, a,
                    gl[1] / atlas.width, gl[2] / atlas.height, (gl[1] + gl[3]) / atlas.width, (gl[2] + gl[4]) / atlas.height)
            end
            x += gl[6] * k
        end
    end
end

-- Mike, 15:33: messages bigger, in the middle of the screen, in the app's font: the game's bold face from its
-- font picture, drawn as script sprites on the screen (render id 1) from on_tick. Until the font picture is
-- ready the old small text at the bottom stays.
crs.bigDraw = function()
    loadAtlas()
    if not (message and clock < messageUntil and atlas) or ed.on then return end
    local fg = crs.faces and crs.faces.bold or glyphs
    local vw, vh = view.w, view.h
    local px = vh * 0.034
    local k = px / fg.size
    local function wOf(t)
        local w = 0
        for i = 1, #t do local gl = fg.g[string.byte(t, i)]; if gl then w += gl[6] * k end end
        return w
    end
    local lines, cur = {}, ""
    for word in string.gmatch(message, "%S+") do
        local t = cur == "" and word or cur .. " " .. word
        if cur ~= "" and wOf(t) > vw * 0.6 then table.insert(lines, cur); cur = word else cur = t end
    end
    table.insert(lines, cur)
    local lh = px * 1.3
    local y0 = vh * 0.42 - #lines * lh / 2
    local function sp(d, t, x, y, w, h, c, a, u1, v1, u2, v2)
        call("GRAPHICS::_DRAW_SCRIPT_SPRITE_WITH_UV", "u64,i32,f32,f32,f32,f32,f32,i32,i32,i32,i32,f32,f32,f32,f32->",
            d, t, (x + w / 2) / vw, (y + h / 2) / vh, w / vw, h / vh, 0, c, c, c, a, u1 or 0, v1 or 0, u2 or 1, v2 or 1)
    end
    -- Mike, 15:42: no black box. A dark outline (4 copies offset, then white on top) keeps it readable.
    local o = px * 0.06
    for pass = 1, 5 do
    local ox, oy, c = pass < 5 and (pass % 2 * 2 - 1) * o or 0, pass < 5 and (pass > 2 and o or -o) or 0, pass < 5 and 0 or 255
    for i, l in ipairs(lines) do
        local x, y = vw / 2 - wOf(l) / 2 + ox, y0 + (i - 1) * lh + oy
        for j = 1, #l do
            local gl = fg.g[string.byte(l, j)]
            if gl then
                if gl[3] > 0 then
                    sp(atlas.key, atlasTex, x + gl[5] * k, y, gl[3] * k, gl[4] * k, c, pass < 5 and 220 or 255,
                        gl[1] / atlas.width, gl[2] / atlas.height, (gl[1] + gl[3]) / atlas.width, (gl[2] + gl[4]) / atlas.height)
                end
                x += gl[6] * k
            end
        end
    end
    end
    if not crs.bigOn then vise.log("Disc golf: messages now drawn big in the middle of the screen (game font, bold, outlined, no box)") end
    crs.bigOn = true
end

local function sLine(x1, y1, x2, y2, c, a, th)
    th = th or 2
    if math.abs(y1 - y2) < 0.01 then
        sBox(math.min(x1, x2), y1 - th / 2, math.abs(x2 - x1), th, c, a)
    elseif math.abs(x1 - x2) < 0.01 then
        sBox(x1 - th / 2, math.min(y1, y2), th, math.abs(y2 - y1), c, a)
    else
        -- Slanted: a row of small squares (the game's sprite rotation came out skewed on the surface).
        local len = math.sqrt((x2 - x1) ^ 2 + (y2 - y1) ^ 2)
        local n = math.clamp(math.ceil(len / (th * 1.2)), 1, 60)
        for i = 0, n do
            local t = i / n
            sBox(x1 + (x2 - x1) * t - th / 2, y1 + (y2 - y1) * t - th / 2, th, th, c, a)
        end
    end
end

local function setWarp(q, vw, vh)
    local x0, y0, x1, y1 = q[1] * vw, q[2] * vh, q[3] * vw, q[4] * vh
    local x2, y2, x3, y3 = q[5] * vw, q[6] * vh, q[7] * vw, q[8] * vh
    local LW = (math.sqrt((x1 - x0) ^ 2 + (y1 - y0) ^ 2) + math.sqrt((x2 - x3) ^ 2 + (y2 - y3) ^ 2)) / 2
    local LH = (math.sqrt((x3 - x0) ^ 2 + (y3 - y0) ^ 2) + math.sqrt((x2 - x1) ^ 2 + (y2 - y1) ^ 2)) / 2
    if LW < 20 or LH < 40 then return nil end
    -- Unit square onto the quad (a projective map).
    local sx, sy = x0 - x1 + x2 - x3, y0 - y1 + y2 - y3
    local a, b, c, d, e, f, g, h
    if math.abs(sx) < 1e-6 and math.abs(sy) < 1e-6 then
        a, b, c, d, e, f, g, h = x1 - x0, x3 - x0, x0, y1 - y0, y3 - y0, y0, 0, 0
    else
        local dx1, dx2, dy1, dy2 = x1 - x2, x3 - x2, y1 - y2, y3 - y2
        local den = dx1 * dy2 - dx2 * dy1
        if math.abs(den) < 1e-6 then return nil end
        g = (sx * dy2 - dx2 * sy) / den
        h = (dx1 * sy - sx * dy1) / den
        a, b, c = x1 - x0 + g * x1, x3 - x0 + h * x3, x0
        d, e, f = y1 - y0 + g * y1, y3 - y0 + h * y3, y0
    end
    XF = function(u, v)
        local s, t = u / LW, v / LH
        local w = g * s + h * t + 1
        return (a * s + b * t + c) / w, (d * s + e * t + f) / w
    end
    return LW, LH
end

local function inClip(x, y)
    return clip == nil or (x >= clip[1] and y >= clip[2] and x <= clip[1] + clip[3] and y <= clip[2] + clip[4])
end

local function setClip(x, y, w, h)
    if XF or SCREEN then clip = { x, y, w, h } else pcall(vise.ui.push_clip_rect, x, y, w, h) end
end
local function clearClip()
    if XF or SCREEN then clip = nil else pcall(vise.ui.pop_clip_rect) end
end

-- Cuts a segment to the clip box; nil when nothing is left.
local function clipSeg(x1, y1, x2, y2)
    if clip == nil then return x1, y1, x2, y2 end
    local t0, t1 = 0, 1
    local dx, dy = x2 - x1, y2 - y1
    local p = { -dx, dx, -dy, dy }
    local q = { x1 - clip[1], clip[1] + clip[3] - x1, y1 - clip[2], clip[2] + clip[4] - y1 }
    for i = 1, 4 do
        if p[i] == 0 then
            if q[i] < 0 then return nil end
        else
            local r = q[i] / p[i]
            if p[i] < 0 then
                if r > t1 then return nil end
                if r > t0 then t0 = r end
            else
                if r < t0 then return nil end
                if r < t1 then t1 = r end
            end
        end
    end
    return x1 + t0 * dx, y1 + t0 * dy, x1 + t1 * dx, y1 + t1 * dy
end

local function rect(x, y, w, h, c, a, round)
    if SCREEN then
        if clip then
            local x2, y2 = math.min(x + w, clip[1] + clip[3]), math.min(y + h, clip[2] + clip[4])
            x, y = math.max(x, clip[1]), math.max(y, clip[2])
            w, h = x2 - x, y2 - y
            if w <= 0 or h <= 0 then return end
        end
        sBox(x, y, w, h, c, a)
        return
    end
    if not XF then
        pcall(vise.ui.draw_rect, x, y, w, h, c[1], c[2], c[3], a or 1, round or 0)
        return
    end
    if clip then
        local x2, y2 = math.min(x + w, clip[1] + clip[3]), math.min(y + h, clip[2] + clip[4])
        x, y = math.max(x, clip[1]), math.max(y, clip[2])
        w, h = x2 - x, y2 - y
        if w <= 0 or h <= 0 then return end
    end
    -- Strips across, each a thick line, so the box follows the slant.
    local n = math.max(1, math.ceil(h / 14))
    local step = h / n
    for i = 0, n - 1 do
        local ym = y + (i + 0.5) * step
        local ax, ay = XF(x, ym)
        local bx, by = XF(x + w, ym)
        local tx, ty = XF(x + w / 2, y + i * step)
        local ux, uy = XF(x + w / 2, y + (i + 1) * step)
        local th = math.sqrt((ux - tx) ^ 2 + (uy - ty) ^ 2) + 0.8
        pcall(vise.ui.draw_line, ax, ay, bx, by, c[1], c[2], c[3], a or 1, th)
    end
end
local function text(x, y, t, c, a)
    if SCREEN then
        if inClip(x, y) then sText(x, y, t, c, a) end
        return
    end
    if XF then
        if not inClip(x, y) then return end
        x, y = XF(x, y)
    end
    pcall(vise.ui.draw_text, x, y, t, c[1], c[2], c[3], a or 1)
end
local function line(x1, y1, x2, y2, c, a, th)
    if SCREEN then
        x1, y1, x2, y2 = clipSeg(x1, y1, x2, y2)
        if x1 then sLine(x1, y1, x2, y2, c, a, th) end
        return
    end
    if XF then
        x1, y1, x2, y2 = clipSeg(x1, y1, x2, y2)
        if x1 == nil then return end
        x1, y1 = XF(x1, y1)
        x2, y2 = XF(x2, y2)
    end
    pcall(vise.ui.draw_line, x1, y1, x2, y2, c[1], c[2], c[3], a or 1, th or 2)
end
local function outline(x, y, w, h, c, a, th)
    if not XF and not SCREEN then
        pcall(vise.ui.draw_rect_outline, x, y, w, h, c[1], c[2], c[3], a or 1, 8, th or 1.5)
        return
    end
    line(x, y, x + w, y, c, a, th)
    line(x + w, y, x + w, y + h, c, a, th)
    line(x + w, y + h, x, y + h, c, a, th)
    line(x, y + h, x, y, c, a, th)
end
local function textWidth(t)
    if SCREEN then return sMeasure(t) end
    local ok, w = pcall(vise.ui.measure_text, t)
    if ok and type(w) == "number" and w > 0 then return w end
    return #t * 11
end
local function dot(cx, cy, r, c, a)
    if SCREEN then
        if not inClip(cx, cy) then return end
        if clip and r > 12 and (cx - r < clip[1] or cy - r < clip[2] or cx + r > clip[1] + clip[3] or cy + r > clip[2] + clip[4]) then return end
        if not sShape("circle", cx, cy, r, c, a) then sBox(cx - r, cy - r, r * 2, r * 2, c, a) end
        return
    end
    if XF then
        if clip and (cx - r < clip[1] or cy - r < clip[2] or cx + r > clip[1] + clip[3] or cy + r > clip[2] + clip[4]) then
            if r > 12 then return end
        end
        if not inClip(cx, cy) then return end
        local sx2, sy2 = XF(cx, cy)
        local ex, ey = XF(cx + r, cy)
        local rr = math.sqrt((ex - sx2) ^ 2 + (ey - sy2) ^ 2)
        pcall(vise.ui.draw_rect, sx2 - rr, sy2 - rr, rr * 2, rr * 2, c[1], c[2], c[3], a or 1, rr)
        return
    end
    rect(cx - r, cy - r, r * 2, r * 2, c, a, r)
end
local function ring(cx, cy, r, c, a, th, dashed)
    if SCREEN then
        -- Dots round the circle: 48 for a solid ring, 24 for a dashed one.
        local n = dashed and 24 or 48
        local d = (th or 2) * 1.5
        for i = 0, n - 1 do
            local ang = i / n * math.pi * 2
            local px, py = cx + math.cos(ang) * r, cy + math.sin(ang) * r
            if inClip(px, py) then sBox(px - d / 2, py - d / 2, d, d, c, a) end
        end
        return
    end
    local n = 32
    for i = 0, n - 1 do
        if not dashed or i % 2 == 0 then
            local a1, a2 = i / n * math.pi * 2, (i + 1) / n * math.pi * 2
            line(cx + math.cos(a1) * r, cy + math.sin(a1) * r, cx + math.cos(a2) * r, cy + math.sin(a2) * r, c, a, th)
        end
    end
end

local WHITE, MUTED, DIM = { 1, 1, 1 }, { 0.62, 0.66, 0.74 }, { 0.35, 0.38, 0.45 }
local BG, PANEL, BORDER = { 0.02, 0.03, 0.06 }, { 0.06, 0.08, 0.12 }, { 0.20, 0.24, 0.32 }

local function drawMap(x, y, w, h, hc)
    rect(x, y, w, h, { 0.10, 0.20, 0.12 }, 1)
    setClip(x, y, w, h)

    local tee, bsk = hc.tee, hc.basket
    local disc = (flying and lastDiscPos) or discSpot
    -- Frame: the tee at the bottom, the basket at the top.
    local pts = {}
    if tee then table.insert(pts, tee) end
    if bsk then table.insert(pts, bsk) end
    if mapPlayer then table.insert(pts, mapPlayer) end
    if #pts == 0 then
        clearClip()
        return
    end
    local ang = 0
    if tee and bsk then
        ang = math.atan2(bsk.x - tee.x, bsk.y - tee.y)
    end
    local cs, sn = math.cos(ang), math.sin(ang)
    local function rot(p)
        local rx = p.x * cs - p.y * sn
        local ry = p.x * sn + p.y * cs
        return rx, ry
    end
    local minx, maxx, miny, maxy = math.huge, -math.huge, math.huge, -math.huge
    for _, p in ipairs(pts) do
        local rx, ry = rot(p)
        minx, maxx = math.min(minx, rx), math.max(maxx, rx)
        miny, maxy = math.min(miny, ry), math.max(maxy, ry)
    end
    local spanX, spanY = math.max(maxx - minx, 20), math.max(maxy - miny, 20)
    local scale = math.min((w - 60) / spanX, (h - 60) / spanY)
    local cx, cy = (minx + maxx) / 2, (miny + maxy) / 2
    local function toMap(p)
        local rx, ry = rot(p)
        return x + w / 2 + (rx - cx) * scale, y + h / 2 - (ry - cy) * scale
    end

    -- Light grid
    for gx = x, x + w, 40 do line(gx, y, gx, y + h, { 1, 1, 1 }, 0.04, 1) end
    for gy = y, y + h, 40 do line(x, gy, x + w, gy, { 1, 1, 1 }, 0.04, 1) end

    if tee and bsk then
        local tx, ty = toMap(tee)
        local bx, by = toMap(bsk)
        line(tx, ty, bx, by, { 0.85, 0.85, 0.85 }, 0.7, 3)
    end
    if bsk then
        local bx, by = toMap(bsk)
        local c1 = 10 * scale -- circle 1: 10 m
        dot(bx, by, c1, { 0.45, 0.85, 0.65 }, 0.35)
        ring(bx, by, c1, WHITE, 0.9, 2, true)
        ring(bx, by, math.max(c1 * 0.45, 6), WHITE, 0.9, 2, false)
        rect(bx - 7, by - 22, 14, 12, WHITE, 1, 3)
        line(bx, by - 10, bx, by, WHITE, 1, 3)
    end
    if tee then
        local tx, ty = toMap(tee)
        rect(tx - 14, ty - 8, 28, 16, { 0.80, 0.80, 0.80 }, 1, 2)
        text(tx - 20, ty + 10, "Tee", WHITE)
    end
    if disc and not (caughtDisc ~= nil) then
        local dx, dy = toMap(disc)
        dot(dx, dy, 6, BLUE, 1)
    end
    if mapPlayer then
        local px, py = toMap(mapPlayer)
        dot(px, py, 9, WHITE, 1)
        dot(px, py, 7, ORANGE, 1)
    end
    clearClip()
end

-- The phone's corners come from the game ~37 times a second, but the card is drawn every
-- frame, so it stepped and shook. Glide toward the latest corners instead, and jump only
-- when the phone moves a lot at once.
local faceSmooth = nil
local SMOOTH = 0.25       -- share of the way to close each frame (higher = snappier, more shake)
local function smoothFace()
    local t = faceQuad
    if t == nil then
        faceSmooth = nil
        return nil
    end
    if faceSmooth == nil then
        faceSmooth = table.clone(t)
        return faceSmooth
    end
    local far = 0
    for i = 1, 8 do
        far = math.max(far, math.abs(t[i] - faceSmooth[i]))
    end
    if far > 0.08 then
        faceSmooth = table.clone(t)
    elseif far > 0.0004 then
        for i = 1, 8 do
            faceSmooth[i] += (t[i] - faceSmooth[i]) * SMOOTH
        end
    end
    return faceSmooth
end

local function drawPhoneCard()
    local x, y, w, h = phoneRect.x * view.w, phoneRect.y * view.h, phoneRect.w * view.w, phoneRect.h * view.h
    XF, clip = nil, nil
    local q = (not SCREEN) and smoothFace() or nil
    if SCREEN then x, y, w, h = 0, 0, CARD_W, CARD_H end
    if q then
        local lw, lh = setWarp(q, view.w, view.h)
        if lw then x, y, w, h = 0, 0, lw, lh end
    end
    if not phoneLogged and not SCREEN then
        phoneLogged = true
        vise.log(string.format("Disc golf: phone scorecard at %.0f, %.0f size %.0f x %.0f", x, y, w, h))
    end
    local hc = course[holeIdx]
    local pad = 14
    -- Pages (Mike, 21:35: shop, course finder, scorecard, map, in that order). Page code: lib\discgolf_phone.luau.
    if crs.pm == nil then
        local okR, mod = pcall(require, "discgolf_phone")
        crs.pm = (okR and type(mod) == "table") and mod or false
        vise.log("Disc golf: phone pages (lib\\discgolf_phone.luau): " .. (crs.pm and "loaded" or ("FAILED " .. tostring(mod))))
    end
    local P = crs.pm
    if P and not crs.pc then
        crs.pc = { rect = rect, text = text, tw = textWidth, dot = dot, outline = outline, spr = spr, i32 = i32, line = line,
            clip = setClip, unclip = clearClip, sprN = function() return crs.sprN or 0 end,
            screen = function() return SCREEN end, font = function(px, face) crs.fpx, crs.fface = px, face end, DISCS = DISCS,
            price = BAG_PRICE, own = fly.own, bag = fly.bag, clock = function() return clock end, crs = crs, ring = ring,
            round = function()
                return { scores = scores, hole = holeIdx, throws = throws, toBasket = toBasket, holes = course, par = crs.par,
                    me = mapPlayer, meH = crs.meH, disc = (flying and lastDiscPos) or (caughtDisc == nil and discSpot) or nil }
            end }
    end
    crs.page = crs.page or (fly.own.owned and 3 or 1)
    if P then
        local c = crs.pc
        if crs.page == 1 then P.shop(c, x, y, w, h)
        elseif crs.page == 2 then P.coursesBg(c, x, y, w, h)
        elseif crs.page == 3 then P.scoreBg(c, x, y, w, h)
        else rect(x, y, w, h, BG, 0.98, 16) end
        local th = P.tabs(c, x, y, w, crs.page)
        if crs.page == 2 then P.courses(c, x, y, w, h) end
        if crs.page == 3 then P.scorecard(c, x, y, w, h) end
        if crs.page == 4 then
            if P.map then P.map(c, x, y, w, h) else drawMap(x, y + th, w, h - th - 44, hc) end
        end
        P.footer(c, x, y, w, h)
        return
    else
        rect(x, y, w, h, BG, 0.98, 16)
    end

    -- Header
    local title = "Disc Golf"
    text(x + (w - textWidth(title)) / 2, y + 12, title, WHITE)
    local sub = string.format("%d hole%s", #course, #course == 1 and "" or "s")
    text(x + (w - textWidth(sub)) / 2, y + 36, sub, MUTED)

    -- Hole, length and par
    local cy = y + 70
    local lenText = "-"
    if hc.tee and hc.basket then lenText = string.format("%d ft", math.floor(flat(hc.tee, hc.basket) * FT + 0.5)) end
    text(x + pad, cy + 8, "Hole " .. holeIdx .. "   " .. lenText, WHITE)
    local parW = 84
    rect(x + w - pad - parW, cy, parW, 38, PANEL, 1, 8)
    outline(x + w - pad - parW, cy, parW, 38, BORDER, 1, 1.5)
    text(x + w - pad - parW + 16, cy + 8, "Par " .. crs.par(holeIdx), BLUE)

    -- Average and best
    cy += 48
    rect(x + pad, cy, w - pad * 2, 38, PANEL, 1, 8)
    outline(x + pad, cy, w - pad * 2, 38, BORDER, 1, 1.5)
    local avg = (hc.plays and hc.plays > 0) and string.format("%.1f", hc.total / hc.plays) or "-"
    text(x + pad + 12, cy + 8, "Avg " .. avg .. "     Best " .. (hc.best and tostring(hc.best) or "-"), WHITE)

    -- Disc Golf Bag: buy it, then wear it or put it away (X or Enter while this card is up)
    local okBt, bt = pcall(fly.own.cardText)
    if okBt and bt and not P then
        cy += 48
        rect(x + pad, cy, w - pad * 2, 38, PANEL, 1, 8)
        outline(x + pad, cy, w - pad * 2, 38, BORDER, 1, 1.5)
        text(x + pad + 12, cy + 8, bt, ORANGE)
    end

    -- Map
    cy += 48
    local tabsH, playerH = 44, 78
    local mapH = (y + h) - cy - playerH - tabsH - 6
    if mapH > 60 then drawMap(x, cy, w, mapH, hc) end
    cy += math.max(mapH, 0)

    -- Player row: round score against par, then this hole's throws
    rect(x, cy, w, playerH, BG, 1)
    local total, _, parPlayed = roundTotals()
    local diff = total - parPlayed
    local diffText = diff == 0 and "E" or ((diff > 0 and "+" or "") .. diff)
    dot(x + pad + 18, cy + 30, 18, { 0.25, 0.28, 0.34 }, 1)
    text(x + pad + 11, cy + 18, "M", WHITE)
    text(x + pad + 46, cy + 8, "Mike", WHITE)
    text(x + pad + 46, cy + 34, string.format("%s (%d)", diffText, total), MUTED)
    local scoreNow = scores[holeIdx] or (throws > 0 and throws or nil)
    local sText = scoreNow and tostring(scoreNow) or "-"
    local col = WHITE
    if scores[holeIdx] then
        local hp = crs.par(holeIdx)
        if scoreNow < hp then col = { 0.45, 1, 0.55 } elseif scoreNow > hp then col = { 1, 0.55, 0.45 } end
    end
    dot(x + w - pad - 22, cy + 30, 22, ORANGE, 1)
    text(x + w - pad - 22 - textWidth(sText) / 2, cy + 18, sText, col)
    local toB = toBasket and string.format("%d ft to basket", math.floor(toBasket * FT + 0.5)) or ""
    text(x + pad + 46, cy + 56, toB, DIM)

    -- Hole tabs
    local ty = y + h - tabsH
    line(x + 8, ty, x + w - 8, ty, BORDER, 1, 1)
    local shown = math.min(#course, 5)
    local first = math.clamp(holeIdx - 2, 1, math.max(1, #course - shown + 1))
    local tabW = (w - 16) / shown
    for i = first, first + shown - 1 do
        local tx = x + 8 + (i - first) * tabW
        local label = tostring(i)
        local c2 = (i == holeIdx) and WHITE or MUTED
        if scores[i] and i ~= holeIdx then c2 = DIM end
        text(tx + (tabW - textWidth(label)) / 2, ty + 10, label, c2)
        if i == holeIdx then rect(tx + 10, ty + tabsH - 8, tabW - 20, 4, ORANGE, 1, 2) end
    end
end

local function rtGiveBack()
    if rt < 0 then return end
    if rtWas > 0 and rtEnt and vise.native.handle_valid(rtEnt) then
        call("GRAPHICS::_UPDATE_RENDER_TARGET_ON_ENTITY", "h,i32,i32->i32", rtEnt, 0, rtWas)
    end
    call("GRAPHICS::_DEALLOCATE_RENDER_TARGET", "i32->", rt)
    vise.log("Disc golf: phone screen given back (ours " .. rt .. ", phone's " .. rtWas .. ")")
    rt, rtWas, rtEnt = -1, -1, nil
end

local screenFails = 0
local rebinds = 0
local screenLogged = false
screenStep = function(ped, phoneOut)
    loadAtlas()
    crs.sprN = 0 -- pictures drawn on the phone screen this frame (the Map page logs it once)
    if not (phoneOut and appOpen and atlas and screenFails < 3) then
        screenLive = false
        rtGiveBack()
        return
    end
    if phoneEnt == nil or not vise.native.handle_valid(phoneEnt) then
        faceTries = 0
        phoneFind(ped)
        if phoneEnt == nil then
            screenLive = false
            return
        end
    end
    if rt < 0 then
        local id = call("GRAPHICS::_ALLOCATE_RENDER_TARGET", "i32,i32,i32,b->i32", SW, SH, 28, false)
        if type(id) ~= "number" or id < 0 then
            screenFails += 1
            vise.log("Disc golf: no surface for the phone screen (" .. tostring(id) .. "); card drawn over it")
            screenLive = false
            return
        end
        rt = id
        vise.log("Disc golf: surface " .. id .. " made for the phone screen")
    end
    -- Put our surface on the phone, and again whenever the phone's own script has put its
    -- screen back (it does that when an app opens).
    local now = call("HUD::_GET_ENTITY_RENDER_TARGET_ID", "h,i32->i32", phoneEnt, 0)
    -- A phone in your hand always has a screen (the first open read 35). -1 means this is not the
    -- phone you are holding, so look again (a few tries each time it comes out).
    if rtEnt ~= phoneEnt and type(now) == "number" and now < 0 and crs.ph and (crs.ph.refinds or 0) < 5 then
        crs.ph.refinds = (crs.ph.refinds or 0) + 1
        vise.log("Disc golf: phone object " .. tostring(phoneEnt) .. " has no screen (-1); looking for the phone again (try " .. crs.ph.refinds .. ")")
        faceTries = 0
        phoneFind(ped)
        screenLive = false
        return
    end
    if rtEnt ~= phoneEnt or (type(now) == "number" and now ~= rt) then
        if type(now) == "number" and now ~= rt and now > 0 then rtWas = now
        elseif rtEnt ~= phoneEnt then rtWas = -1 end
        call("GRAPHICS::_UPDATE_RENDER_TARGET_ON_ENTITY", "h,i32,i32->i32", phoneEnt, 0, rt)
        rebinds += 1
        if rtEnt ~= phoneEnt then vise.log("Disc golf: surface " .. rt .. " put on the phone (it had " .. tostring(now) .. ")") end
        if rtEnt == phoneEnt and (rebinds < 6 or rebinds % 500 == 0) then vise.log("Disc golf: phone screen taken back from the phone (" .. tostring(now) .. ")") end
        rtEnt = phoneEnt
    end
    if crs.pm and crs.pc then
        local okL, eL = pcall(crs.pm.loadStep, crs.pc)
        if not okL and not crs.pmLoadErr then crs.pmLoadErr = true; vise.log("Disc golf: phone pages: picture load FAILED: " .. tostring(eL)) end
    end
    call("TXD::REQUEST_STREAMED_TXD", "u64->", BOX_DICT)
    call("HUD::SET_TEXT_RENDER_ID", "i32->", rt)
    SCREEN = true
    local ok, err = pcall(function()
        sBox(0, 0, CARD_W, CARD_H, BG, 1)
        drawPhoneCard()
    end)
    SCREEN, XF, clip = false, nil, nil
    call("HUD::SET_TEXT_RENDER_ID", "i32->", 1)
    if not ok then
        screenFails += 1
        vise.log("Disc golf: phone screen drawing failed: " .. tostring(err))
        screenLive = false
        rtGiveBack()
        return
    end
    screenLive = true
    if not screenLogged then
        screenLogged = true
        vise.log("Disc golf: scorecard drawn on the phone's own screen")
    end
end

local function drawEditor()
    local W, H = view.w, view.h
    local cx, cy = W / 2, H / 2
    -- tee-to-basket line for this hole
    if ed.link then
        local a, b = ed.link[1], ed.link[2]
        vise.ui.draw_line(a[1] * W, a[2] * H, b[1] * W, b[2] * H, 1, 1, 1, 0.75, 3)
        local mx, my = (a[1] + b[1]) / 2 * W, (a[2] + b[2]) / 2 * H
        local t = string.format("%d ft", math.floor(ed.link[3] * FT + 0.5))
        vise.ui.draw_rect(mx - 46, my - 16, 92, 32, 0, 0, 0, 0.6, 6)
        vise.ui.draw_text(mx - 36, my - 11, t, 1, 1, 1, 1)
    end
    -- every tee and basket
    for _, m in ipairs(ed.marks) do
        local x, y = m[1] * W, m[2] * H
        local a = m[5] and 1 or 0.55
        local s = m[5] and 18 or 12
        if m[3] == "tee" then
            vise.ui.draw_rect(x - s, y - s * 0.6, s * 2, s * 1.2, 0.20, 0.75, 0.35, a, 3)
            vise.ui.draw_text(x - s + 4, y - s * 0.6 - 26, "T" .. m[4], 0.6, 1, 0.7, a)
        else
            vise.ui.draw_rect(x - s, y - s, s * 2, s * 2, 1.0, 0.80, 0.10, a, s)
            vise.ui.draw_text(x - s + 4, y - s - 26, "B" .. m[4], 1, 0.9, 0.5, a)
        end
    end
    -- crosshair
    local col = ed.noGround and { 1, 0.3, 0.3 } or { 1, 1, 1 }
    vise.ui.draw_line(cx - 28, cy, cx - 8, cy, col[1], col[2], col[3], 0.95, 3)
    vise.ui.draw_line(cx + 8, cy, cx + 28, cy, col[1], col[2], col[3], 0.95, 3)
    vise.ui.draw_line(cx, cy - 28, cx, cy - 8, col[1], col[2], col[3], 0.95, 3)
    vise.ui.draw_line(cx, cy + 8, cx, cy + 28, col[1], col[2], col[3], 0.95, 3)
    -- panel
    local hc = course[holeIdx]
    local x, y, w = 40, 40, 680
    -- Mike, 17:48: show how far the basket is from the tee on the hole being edited (feet, like the rest).
    local lenPar = string.format("Tee to basket: %s    Par %d", (hc.tee and hc.basket)
        and string.format("%d ft", math.floor(flat(hc.tee, hc.basket) * FT + 0.5)) or "-", crs.par(holeIdx))
    local lines
    if ed.free then
        local item = PLACE_LIST[ed.pick]
        lines = {
            string.format("FREE CAMERA    Hole %d of %d", holeIdx, #course),
            string.format("Tee: %s    Basket: %s    Aim: %s", hc.tee and "set" or "none",
                hc.basket and "set" or "none", ed.aim and string.format("%.1f m", ed.aim.dist) or "nothing"),
            lenPar .. "    (3 / 4 / 5: par)",
            string.format("Prop: %s  x%.2f", item and item[1] or "?", ed.pickScale),
            "WASD fly   E / Q up / down   arrows look   Shift faster",
            "P place   U undo   R next prop   - / = size   F5 pick",
            "T tee   G basket   Enter stand here   C overhead",
            "Pad: RB place  D-pad up / down prop / undo  RS overhead",
        }
    else
        lines = {
            string.format("COURSE EDITOR    %s    Hole %d of %d", crs.list[crs.idx].name, holeIdx, #course),
            string.format("Tee: %s    Basket: %s    Height: %d m", hc.tee and "set" or "none",
                hc.basket and "set" or "none", math.floor(ed.height + 0.5)),
            ed.noGround and "No ground under the crosshair" or " ",
            lenPar .. "    (3 / 4 / 5 or RB: par)",
            "WASD / stick move   Shift faster   Z / X zoom",
            "T tee here   G basket here   PgUp / PgDn hole",
            "Enter: stand here   F1 / Backspace: close   C free camera",
            "Home next course   N new course (twice)   M map photo",
            "Pad: X tee  Y basket  RT / LT zoom  A stand  B close",
            "Pad: D-pad up / down course  RB par  LS + RS map photo",
        }
    end
    vise.ui.draw_rect(x, y, w, 26 + #lines * 30, 0.04, 0.08, 0.06, 0.82, 10)
    vise.ui.draw_rect(x, y, 6, 26 + #lines * 30, 0.30, 0.80, 0.40, 1, 3)
    for i, t in ipairs(lines) do
        local c = (i == 1) and { 0.6, 1, 0.7 } or ((i == 3 and not ed.free) and { 1, 0.45, 0.45 } or { 0.92, 0.95, 0.92 })
        vise.ui.draw_text(x + 20, y + 12 + (i - 1) * 30, t, c[1], c[2], c[3], 1)
    end
    if message and clock < messageUntil then
        local tw = #message * 13 + 40
        vise.ui.draw_rect(cx - tw / 2, H - 140, tw, 44, 0, 0, 0, 0.7, 8)
        vise.ui.draw_text(cx - tw / 2 + 20, H - 130, message, 1, 1, 1, 1)
    end
end

vise.ui.on_hud(function()
    local ok, w, hgt = pcall(vise.ui.viewport_size)
    if ok and w then view.w, view.h = w, hgt end
    if ed.on and ed.photo then return end
    if ed.on then
        local okE, errE = pcall(drawEditor)
        if not okE then hudLog("editor", errE) end
        local okB, errB = pcall(drawBasket)
        if not okB then hudLog("basket", errB) end
        return
    end
    if message and clock < messageUntil and not crs.bigOn then
        pcall(function()
            local W, H = view.w, view.h
            local tw = #message * 13 + 40
            vise.ui.draw_rect(W / 2 - tw / 2, H - 140, tw, 44, 0, 0, 0, 0.7, 8)
            vise.ui.draw_text(W / 2 - tw / 2 + 20, H - 130, message, 1, 0.85, 0.2, 1)
        end)
    end
    if phoneIsOpen() then
        if appOpen and not screenLive then
            local okP, errP = pcall(drawPhoneCard)
            XF, clip = nil, nil
            if not okP then hudLog("phone", errP) end
        end
    end
    local okB, errB = pcall(drawBasket)
    if not okB then hudLog("basket", errB) end
    local okT, errT = pcall(fly.drawPutt)
    if not okT then hudLog("putt", errT) end
    local okG, errG = pcall(fly.bag.draw)
    if not okG then hudLog("bag", errG) end
end)

vise.on_unload(function(reason)
    if ed.on and reason ~= "shutdown" then
        local okP, ped = pcall(vise.native.call, "PLAYER::PLAYER_PED_ID", "->h")
        pcall(editorExit, okP and ped or nil, nil)
    end
    pcall(rtGiveBack)
    if reason == "removed" then
        -- Script taken out for good: take its objects with it. On "reload" they stay and get kept.
        pcall(vise.events.emit, "discgolf:obj_clear", nil)
    end
    if appId ~= nil and type(vise.gameui) == "table" and type(vise.gameui.phone) == "table" then
        pcall(vise.gameui.phone.app_remove, appId)
    end
end)

vise.log(string.format("Disc golf course loaded: %d hole(s)", #course))
