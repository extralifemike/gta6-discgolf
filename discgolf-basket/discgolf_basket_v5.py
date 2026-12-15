#!/usr/bin/env python3
"""discgolf_basket_v5.py -- disc golf basket 5.2 (12 linked chains of 9 links, metal tones on pole, cage and chains, yellow band); first written as test 2: rewrite GTA VI's shop skateboard rack prop into a small disc golf basket.

Test 1 showed that the rack (mint_skateboards_dsp_01a, model code 0x6EFFD188BE34A35C) can be reshaped in place and
streamed in through vise-vfs (mods/stream/). This version draws a basket: pole, tray, top band, spokes and two rings
of chains. It is built at BUILD_SCALE (0.30) of real size, because every part has to stay inside the culling sphere
of the rack's own meshlets; the course editor places it at x3.33 so it comes out at real size. The model's origin is
the bottom of the pole, so the basket stands on the spot it is placed on (the spawner puts the origin there; test 1).

Same method as test 1: reads the stock drawable from YOUR game with vicerpf, rewrites it in place (same size, same
vertex and triangle counts), everything not used becomes degenerate (invisible) triangles, and writes a loose RSC8
file for vise-vfs. Textures stay the rack's own: the chains take a black spot of its deck texture, the rest a white one.

Method, format notes and most of the reading / writing code: vise-skate's tools/gen/gen_skateboard_zdr.py
(https://github.com/xdyujx/vise-skate, MIT License, Copyright (c) 2026 xdyujx; licence text in LICENSE-vise-skate.txt).
Changed here: the shapes, the plan (nothing of the rack is kept; parts are spread over all meshlets of the main
geometry), the checks, and the position range test in write_geometry. Nothing from Skate 3 is used.

Usage (pure Python standard library; run with -I so nothing next to it gets imported):
  python -I discgolf_basket_zdr.py --game "C:/Games/Grand Theft Auto VI/game" --vicerpf "C:/.../vicerpf.exe"
  python -I discgolf_basket_zdr.py --src discgolf_out/mint_skateboards_dsp_01a.entry.bin   # entry saved by test 1
It writes discgolf_out/mods/stream/discgolf/mint_skateboards_dsp_01a.zdr next to itself (or --out). It never writes
to the game folder. Every log line starts with "Disc golf:".
"""
from __future__ import annotations

import argparse
import math
import struct
import subprocess
import sys
from pathlib import Path

ENTRY = "levels.rpf/levels/americas/props/commercial/am_shop_fixings.rpf/mint_skateboards_dsp_01a.zdr"
# The archive TOC's resource location words for this entry on build 1.0.2.1 (vise-skate: vicerpf toc of
# am_shop_fixings.rpf). Used for the RSC8 header and to check that the entry we read is the expected one.
VFLAGS, PFLAGS = 0x7A5B, 0xD841
VIRT = VFLAGS & 0x7FFFFFF0  # 31312
PHYS = PFLAGS & ~0xF        # 55360
ENTRY_SIZE = VIRT + PHYS
V0, P0 = 0x50000000, 0x60000000
MODEL_CODE = "0x6EFFD188BE34A35C"  # VISE model_hash64("mint_skateboards_dsp_01a")

BUILD_SCALE = 0.30        # model size / real size; the editor places it at 1 / 0.30 = x3.33
SPHERE_MARGIN = 0.95      # every vertex within 95 % of the host meshlet's culling radius
UV_WHITE = (0.322, 0.110)  # vise-skate's UV_WHEEL: white area of the rack's deck texture
UV_BLACK = (0.120, 0.500)  # vise-skate's UV_TRUCK: black grip tape

# Version 3: each part can take its own spot of the rack's main picture (UV, 1.0 = one picture width). A part that
# is not listed keeps the spot it is built with above (white, chains black). Filled in once we have seen the
# rack's pictures (--pictures); until then this matches test 2 exactly.
PART_UV = {
    # "pole": (u, v), "tray": (u, v), "band": (u, v), "spokes": (u, v), "collar": (u, v), "chains": (u, v),
    # Mike, 15:00: yellow band. Spots read from the rack's own picture (vicerpf convert .glb, picture 2 = shader 2,
    # v = 0 at the top as vise-skate reads it): yellow (219, 178, 7) and light grey (219, 219, 219), both flat over
    # 33 x 33 pixels. The rest keeps the white deck spot (also light grey) it is built with.
    "band": (0.656, 0.312),
}
# Version 5 (Mike, 15:05: "something that doesn't make them all look like a dull gray"): the metal parts use three
# flat spots of the same picture, set per face, so the pole, cage and chains show light, steel and dark facets the
# way polished metal does. Measured in picture 2 (1024 x 1024): light grey (218, 218, 218) flat over 61 pixels,
# steel blue-grey (173, 182, 208) flat over 25, dark grey (59, 59, 59) flat over 35. Not tested in game yet.
TONE = {"L": (0.3794, 0.7856), "S": (0.2808, 0.4995), "D": (0.3521, 0.6011)}
# Colour test: the model also stores a colour (RGBA, one byte each) on every corner. If the game's shader
# multiplies the picture by it, a listed part comes out in that colour; if not, nothing changes. Parts not listed
# keep the colour the rack's corner already had. Byte order R, G, B, A is a guess: if the band shows blue
# instead of orange, the game reads B, G, R, A.
PART_COLOUR = {}
COLOUR_TEST = {"band": (255, 80, 0, 255)}  # orange band, used with --colour-test

# ---- reader (vise-skate, MIT) ----

class Buf:
    def __init__(self, data: bytes, virt: int):
        self.d = bytearray(data)
        self.virt = virt

    def u8(self, o): return self.d[o]
    def u16(self, o): return struct.unpack_from("<H", self.d, o)[0]
    def u32(self, o): return struct.unpack_from("<I", self.d, o)[0]
    def u64(self, o): return struct.unpack_from("<Q", self.d, o)[0]
    def f32(self, o): return struct.unpack_from("<f", self.d, o)[0]

    def w16(self, o, v): self._chk(o, 2); struct.pack_into("<H", self.d, o, v)
    def w32(self, o, v): self._chk(o, 4); struct.pack_into("<I", self.d, o, v)
    def w64(self, o, v): self._chk(o, 8); struct.pack_into("<Q", self.d, o, v)
    def wf32(self, o, v): self._chk(o, 4); struct.pack_into("<f", self.d, o, v)

    def _chk(self, o, n):
        if not (0 <= o and o + n <= len(self.d)):
            raise ValueError(f"write at 0x{o:x}+{n} outside the resource ({len(self.d)} bytes)")

    def v(self, o):
        p = self.u64(o)
        if not (V0 <= p < V0 + self.virt):
            raise ValueError(f"pointer at 0x{o:x} = 0x{p:x} is not a virtual-block pointer")
        return p - V0

    def p(self, o):
        p = self.u64(o)
        if not (P0 <= p < P0 + len(self.d) - self.virt):
            raise ValueError(f"pointer at 0x{o:x} = 0x{p:x} is not a physical-block pointer")
        return self.virt + p - P0


def octa_decode(w):
    x = (w & 1023) / 1023 * 2 - 1
    y = ((w >> 10) & 1023) / 1023 * 2 - 1
    z = 1 - abs(x) - abs(y)
    t = max(-z, 0.0)
    x += -t if x >= 0 else t
    y += -t if y >= 0 else t
    n = math.sqrt(x * x + y * y + z * z) or 1.0
    return (x / n, y / n, z / n)


def octa_encode(n):
    x, y, z = n
    s = abs(x) + abs(y) + abs(z)
    x, y, z = x / s, y / s, z / s
    if z < 0:
        x, y = (1 - abs(y)) * (1 if x >= 0 else -1), (1 - abs(x)) * (1 if y >= 0 else -1)
    q = lambda c: max(0, min(1023, int(round((c + 1) / 2 * 1023))))
    return q(x) | q(y) << 10 | 1 << 31


def fp16(u):
    return struct.unpack("<e", struct.pack("<H", u))[0]


class Geometry:
    """One geometry: its vertex streams (decoded) and meshlets, with the byte offsets to write them back."""

    def __init__(self, b: Buf, lod: int, model: int, index: int, g: int, shader: int):
        self.lod, self.model, self.index, self.shader = lod, model, index, shader
        vb = b.v(g + 8)
        self.vb = vb
        self.vd = b.p(vb + 0x18)
        self.vbytes = b.u32(vb + 8) * b.u16(vb + 0xC)
        decl = b.v(vb + 0x40)
        self.streams = {s: (b.u32(decl + 4 * s), b.u8(decl + 0xD0 + s), b.u8(decl + 0x104 + s))
                        for s in range(52) if b.u8(decl + 0xD0 + s)}
        if set(self.streams) != {0, 4, 24, 28}:
            raise ValueError(f"LOD{lod} geometry {index}: streams {sorted(self.streams)} (expected 0, 4, 24, 28)")
        if self.streams[0][1:] != (8, 0x10) or self.streams[4][1:] != (4, 0x29) or \
                self.streams[24][1:] != (4, 0x1C) or self.streams[28][1:] != (4, 0x26):
            raise ValueError(f"LOD{lod} geometry {index}: stream formats {self.streams}")
        offs = [self.streams[s][0] for s in (0, 4, 24, 28)]
        self.nv = (offs[1] - offs[0]) // 8
        if offs != [0x80, 0x80 + 8 * self.nv, 0x80 + 12 * self.nv, 0x80 + 16 * self.nv] or \
                0x80 + 20 * self.nv > self.vbytes:
            raise ValueError(f"LOD{lod} geometry {index}: stream layout {offs} for {self.nv} vertices")
        self.order = b.u32(self.vd + 0x6C)
        if self.order != 1:
            raise ValueError(f"LOD{lod} geometry {index}: axis order {self.order} (only 1 handled)")
        self.off = [b.f32(self.vd + 0x60 + 4 * k) for k in range(3)]
        self.scl = [b.f32(self.vd + 0x70 + 4 * k) for k in range(3)]
        self.pos, self.nrm, self.col, self.uv, self.nword = [], [], [], [], []
        for i in range(self.nv):
            q = b.u64(self.vd + 0x80 + 8 * i)
            f = (q >> 8) & 0xFFFFFF, ((q >> 32) & 0xFFFF) << 8 | (q & 0xFF), q >> 48
            a, bb, c = (f[k] * self.scl[k] + self.off[k] for k in range(3))
            self.pos.append([bb, c, a])  # order 1: (A, B, C) = (z, x, y)
            w = b.u32(self.vd + offs[1] + 4 * i)
            self.nword.append(w)
            self.nrm.append(octa_decode(w))
            self.col.append(b.u32(self.vd + offs[2] + 4 * i))
            u, vv = struct.unpack_from("<hh", b.d, self.vd + offs[3] + 4 * i)
            self.uv.append((u / 8192, vv / 8192))
        # meshlets
        mo = b.v(g + 0x40)
        self.mo = mo
        mb = b.v(mo)
        self.md = md = b.p(mb + 0x18)
        self.mbytes = b.u32(mb + 8) * b.u16(mb + 0xC)
        self.mcount, self.mflag, self.ntri, self.nref = b.u16(md), b.u16(md + 2), b.u32(md + 4), b.u32(md + 8)
        if b.u16(mo + 8) != self.mcount or b.u16(mo + 0xA) != self.ntri or (b.u32(mo + 0xC) >> 8) & 0xFFFF != self.nref:
            raise ValueError(f"LOD{lod} geometry {index}: meshlet descriptor counts disagree with the buffer")
        self.tri_at = md + 12 + 16 * self.mcount
        self.ref_at = self.tri_at + 4 * self.ntri
        if self.ref_at + 2 * self.nref > md + self.mbytes:
            raise ValueError(f"LOD{lod} geometry {index}: meshlet data past its buffer")
        self.meshlets = []
        last = (0, 0)
        for k in range(self.mcount):
            o = md + 12 + 16 * k
            fr, ft = b.u16(o + 4), b.u16(o + 6)
            while fr < last[0]: fr += 1 << 16
            while ft < last[1]: ft += 1 << 16
            last = (fr, ft)
            self.meshlets.append({"desc": o, "fr": fr, "ft": ft})
        for k, m in enumerate(self.meshlets):
            m["fr2"] = self.meshlets[k + 1]["fr"] if k + 1 < self.mcount else self.nref
            m["ft2"] = self.meshlets[k + 1]["ft"] if k + 1 < self.mcount else self.ntri
            m["refs"] = [b.u16(self.ref_at + 2 * r) for r in range(m["fr"], m["fr2"])]
            m["tris"] = []
            for t in range(m["ft"], m["ft2"]):
                w = b.u32(self.tri_at + 4 * t)
                loc = (w & 127, (w >> 7) & 127, (w >> 14) & 127)
                if (w >> 21) != k or max(loc) >= len(m["refs"]):
                    raise ValueError(f"LOD{lod} geometry {index} meshlet {k}: bad triangle word 0x{w:08x}")
                m["tris"].append(loc)
            if any(r >= self.nv for r in m["refs"]):
                raise ValueError(f"LOD{lod} geometry {index} meshlet {k}: vertex reference past {self.nv}")


def parse(b: Buf):
    geoms = []
    for lod in range(4):
        lp = b.u64(0x50 + 8 * lod)
        if lp == 0:
            continue
        L = b.v(0x50 + 8 * lod)
        ml, mn = b.v(L), b.u16(L + 8)
        for mi in range(mn):
            m = b.v(ml + 8 * mi)
            ga, gn = b.v(m + 8), b.u16(m + 0x10)
            sm = b.v(m + 0x20)
            for gi in range(gn):
                g = Geometry(b, lod, m, gi, b.v(ga + 8 * gi), b.u16(sm + 2 * gi))
                g.model_bounds = b.v(m + 0x18)
                g.model_geoms = gn
                geoms.append(g)
    return geoms




# ---------------------------------------------------------------------------------------------------------------
# the basket (real-size metres, z up, origin at the bottom of the pole; scaled by BUILD_SCALE at the end)
# ---------------------------------------------------------------------------------------------------------------

class Mesh:
    def __init__(self):
        self.v, self.t, self.parts, self.vpart = [], [], [], []
        self.cur = None

    def add(self, p, n, uv):
        self.v.append((tuple(p), _norm(n), uv))
        self.vpart.append(self.cur)
        return len(self.v) - 1

    def part(self, name):
        self.cur = name
        self.parts.append((name, len(self.t)))


def _norm(v):
    l = math.sqrt(sum(c * c for c in v)) or 1.0
    return tuple(c / l for c in v)


def _ring(n, phase=0.0):
    return [(math.cos(2 * math.pi * k / n + phase), math.sin(2 * math.pi * k / n + phase)) for k in range(n)]


def wall(M, r0, z0, r1, z1, n, uv, inward=False):
    """Frustum wall from radius r0 at z0 to r1 at z1, smooth shaded."""
    slope = (r0 - r1) / (z1 - z0)
    s = -1 if inward else 1
    ring = _ring(n)
    lo = [M.add((r0 * c, r0 * d, z0), (s * c, s * d, s * slope), uv) for c, d in ring]
    hi = [M.add((r1 * c, r1 * d, z1), (s * c, s * d, s * slope), uv) for c, d in ring]
    for k in range(n):
        k2 = (k + 1) % n
        M.t += [(lo[k], lo[k2], hi[k2]), (lo[k], hi[k2], hi[k])]


def annulus(M, ri, ro, z, n, uv, up=True):
    nz = (0, 0, 1 if up else -1)
    ring = _ring(n)
    a = [M.add((ri * c, ri * d, z), nz, uv) for c, d in ring]
    b = [M.add((ro * c, ro * d, z), nz, uv) for c, d in ring]
    for k in range(n):
        k2 = (k + 1) % n
        M.t += [(a[k], b[k], b[k2]), (a[k], b[k2], a[k2])]


def disc(M, r, z, n, uv, up=True):
    nz = (0, 0, 1 if up else -1)
    c = M.add((0, 0, z), nz, uv)
    rim = [M.add((r * a, r * b, z), nz, uv) for a, b in _ring(n)]
    for k in range(n):
        M.t.append((c, rim[k], rim[(k + 1) % n]))


def strand(M, pts, w, sides, uv):
    """Thin smooth prism through the points (a chain link run or a spoke), no end caps."""
    rings = []
    for i, p in enumerate(pts):
        a = pts[max(i - 1, 0)]
        b = pts[min(i + 1, len(pts) - 1)]
        d = _norm([b[k] - a[k] for k in range(3)])
        up = (0, 0, 1) if abs(d[2]) < 0.9 else (1, 0, 0)
        u = _norm((d[1] * up[2] - d[2] * up[1], d[2] * up[0] - d[0] * up[2], d[0] * up[1] - d[1] * up[0]))
        v = (d[1] * u[2] - d[2] * u[1], d[2] * u[0] - d[0] * u[2], d[0] * u[1] - d[1] * u[0])
        ring = []
        for c, s in _ring(sides):
            n = tuple(c * u[k] + s * v[k] for k in range(3))
            ring.append(M.add(tuple(p[k] + w / 2 * n[k] for k in range(3)), n, uv))
        rings.append(ring)
    for r0, r1 in zip(rings, rings[1:]):
        for k in range(sides):
            k2 = (k + 1) % sides
            M.t += [(r0[k], r0[k2], r1[k2]), (r0[k], r1[k2], r1[k])]


# Real sizes (metres), roughly a standard basket: top band 60 cm across, 1.32 m high; cage 58 cm across, rim at 72 cm.
# Version 4 (Mike, 2026-12-15 14:54, with three photos of real baskets): the chains hang straight down from the band
# and only pull in to the pole just above the cage, and the cage is wire (top ring, bottom ring, upright bars and
# floor wires) instead of a solid bucket.
POLE_R, POLE_TOP = 0.024, 1.37
CAGE_TOP, CAGE_R, CAGE_BOT, CAGE_RB, WIRE = 0.72, 0.29, 0.50, 0.23, 0.012
TRAY_Z0, TRAY_Z1, TRAY_R0, TRAY_R1, TRAY_T = CAGE_BOT, CAGE_TOP, CAGE_RB, CAGE_R, 0.010  # minimal version only
BAND_Z0, BAND_Z1, BAND_R, BAND_T = 1.22, 1.32, 0.30, 0.010
# Mike, 15:00: "the chains should be below the" cage: they hang down into the cage and gather at the pole inside it.
COLLAR_Z0, COLLAR_Z1, COLLAR_R = 0.57, 0.62, 0.035
CHAIN_W = 0.020
CHAINS = 12  # 5.2 (Mike, 15:15: keep all the cage wires and 12 chains): 12 chains of 9 links, the most that fit
LINK_W, LINK_GAP = 0.034, 0.06  # link width; gap at each end of a link, as a share of its length


def tone_by_normal(n):
    """Light on faces turned up, dark on faces turned well down, steel on the rest."""
    return TONE["L"] if n[2] > 0.3 else TONE["D"] if n[2] < -0.6 else TONE["S"]


def _frame(pts, i):
    a = pts[max(i - 1, 0)]
    b = pts[min(i + 1, len(pts) - 1)]
    d = _norm([b[k] - a[k] for k in range(3)])
    up = (0, 0, 1) if abs(d[2]) < 0.9 else (1, 0, 0)
    u = _norm((d[1] * up[2] - d[2] * up[1], d[2] * up[0] - d[0] * up[2], d[0] * up[1] - d[1] * up[0]))
    v = (d[1] * u[2] - d[2] * u[1], d[2] * u[0] - d[0] * u[2], d[0] * u[1] - d[1] * u[0])
    return d, u, v


def metal_strand(M, pts, w, sides, phase=0.0):
    """Thin prism with flat faces, each face light, steel or dark by which way it points (see tone_by_normal)."""
    frames = [_frame(pts, i) for i in range(len(pts))]
    for k in range(sides):
        a0, a1 = phase + 2 * math.pi * k / sides, phase + 2 * math.pi * (k + 1) / sides
        am = (a0 + a1) / 2
        _, u, v = frames[0]
        fn = _norm(tuple(math.cos(am) * u[j] + math.sin(am) * v[j] for j in range(3)))
        uv = tone_by_normal(fn)
        col = []
        for p, (_, u, v) in zip(pts, frames):
            fn = _norm(tuple(math.cos(am) * u[j] + math.sin(am) * v[j] for j in range(3)))
            c0 = tuple(p[j] + w / 2 * (math.cos(a0) * u[j] + math.sin(a0) * v[j]) for j in range(3))
            c1 = tuple(p[j] + w / 2 * (math.cos(a1) * u[j] + math.sin(a1) * v[j]) for j in range(3))
            col.append((M.add(c0, fn, uv), M.add(c1, fn, uv)))
        for (p0, p1), (q0, q1) in zip(col, col[1:]):
            M.t += [(p0, p1, q1), (p0, q1, q0)]


def metal_hoop(M, r, z, n, w):
    pts = [(r * c, r * s, z) for c, s in _ring(n)]
    metal_strand(M, pts + [pts[0]], w, 3, math.pi / 2 - math.pi / 3)  # one face straight up


def metal_pole(M, r, z0, z1, n, pattern):
    """Pole with flat faces in a repeating pattern of tones (pattern letters from TONE)."""
    for k in range(n):
        a0, a1 = 2 * math.pi * k / n, 2 * math.pi * (k + 1) / n
        am = (a0 + a1) / 2
        fn = (math.cos(am), math.sin(am), 0.0)
        uv = TONE[pattern[k % len(pattern)]]
        q = [M.add((r * math.cos(a), r * math.sin(a), z), fn, uv) for z in (z0, z1) for a in (a0, a1)]
        M.t += [(q[0], q[1], q[3]), (q[0], q[3], q[2])]


def chain_path(r_top, z_top, segs, ang):
    c, s = math.cos(ang), math.sin(ang)
    if segs >= 3:
        prof = [(r_top, z_top), (r_top * 0.95, 0.96), (r_top * 0.68, 0.76), (COLLAR_R + 0.012, COLLAR_Z1)]
    else:
        prof = [(r_top, z_top), (r_top * 0.85, 0.85), (COLLAR_R + 0.012, COLLAR_Z1)]
    return [(r * c, r * s, z) for r, z in prof]


def _along(path, links):
    """links + 1 points spaced evenly along the path."""
    L = [math.dist(a, b) for a, b in zip(path, path[1:])]
    tot, out = sum(L), []
    for i in range(links + 1):
        t, j = tot * i / links, 0
        while j < len(L) - 1 and t > L[j]:
            t -= L[j]
            j += 1
        f = min(t / L[j], 1.0)
        out.append(tuple(path[j][k] + (path[j + 1][k] - path[j][k]) * f for k in range(3)))
    return out


def linked_chain(M, path, links, w):
    """A chain of links. Version 5.1/5.2 (Mike, 15:12: more links): each link is the smallest closed solid,
    four triangles: a flat edge across the chain at its top end and another at its bottom end turned a quarter
    turn, so it looks like a twisted link from every side. Every other link is turned a further eighth of a turn
    and in the other tone (light, steel), with a small gap at each end."""
    pts = _along(path, links)
    for i in range(links):
        A0, B0 = pts[i], pts[i + 1]
        A = tuple(A0[k] + (B0[k] - A0[k]) * LINK_GAP for k in range(3))  # a small gap between links
        B = tuple(B0[k] - (B0[k] - A0[k]) * LINK_GAP for k in range(3))
        d = _norm([B[k] - A[k] for k in range(3)])
        up = (0, 0, 1) if abs(d[2]) < 0.9 else (1, 0, 0)
        u = _norm((d[1] * up[2] - d[2] * up[1], d[2] * up[0] - d[0] * up[2], d[0] * up[1] - d[1] * up[0]))
        v = (d[1] * u[2] - d[2] * u[1], d[2] * u[0] - d[0] * u[2], d[0] * u[1] - d[1] * u[0])
        uv = TONE["L"] if i % 2 == 0 else TONE["S"]
        rot = (math.pi / 4) * (i % 2)
        cr, sr = math.cos(rot), math.sin(rot)
        e1 = tuple(cr * u[k] + sr * v[k] for k in range(3))   # top edge direction
        e2 = tuple(-sr * u[k] + cr * v[k] for k in range(3))  # bottom edge direction, a quarter turn on
        mid = tuple((A[k] + B[k]) / 2 for k in range(3))
        P = [tuple(A[k] + s_ * w / 2 * e1[k] for k in range(3)) for s_ in (1, -1)] + \
            [tuple(B[k] + s_ * w / 2 * e2[k] for k in range(3)) for s_ in (1, -1)]
        ids = [M.add(p, tuple(p[k] - mid[k] for k in range(3)), uv) for p in P]
        a, b_, c, e = ids
        M.t += [(a, b_, c), (a, e, b_), (c, e, a), (b_, e, c)]  # winding fixed later against the normals


def chain_run(M, count, r_top, z_top, segs, phase, sides=3, links=0):
    """Chains that hang straight down from r_top and pull in to the collar over the last stretch."""
    for k in range(count):
        path = chain_path(r_top, z_top, segs, 2 * math.pi * k / count + phase)
        if links:
            linked_chain(M, path, links, LINK_W)
        else:
            strand(M, path, CHAIN_W, sides, TONE["L"])


def chains(M, count, r_top, z_top, r_bot, z_bot, bulge, segs, phase, sides=3):
    for k in range(count):
        a = 2 * math.pi * k / count + phase
        c, s = math.cos(a), math.sin(a)
        pts = []
        for i in range(segs + 1):
            f = i / segs
            r = r_top + (r_bot - r_top) * f + bulge * 4 * f * (1 - f)
            pts.append((r * c, r * s, z_top + (z_bot - z_top) * f))
        strand(M, pts, CHAIN_W, sides, TONE["L"])


def hoop(M, r, z, n, w, uv):
    """A closed wire ring."""
    pts = [(r * c, r * s, z) for c, s in _ring(n)]
    strand(M, pts + [pts[0]], w, 3, uv)


def cage(M, ring_top, ring_bot, bars, floor, uv=None, metal_top=False):
    uv = uv or TONE["S"]
    if metal_top:
        metal_hoop(M, CAGE_R, CAGE_TOP, ring_top, WIRE * 1.3)
    else:
        hoop(M, CAGE_R, CAGE_TOP, ring_top, WIRE * 1.3, TONE["L"])
    if ring_bot:
        hoop(M, CAGE_RB, CAGE_BOT, ring_bot, WIRE, uv)
    for i, (c, s) in enumerate(_ring(bars, 0.1)):
        strand(M, [(CAGE_RB * c, CAGE_RB * s, CAGE_BOT), (CAGE_R * c, CAGE_R * s, CAGE_TOP)], WIRE, 3,
               TONE["L"] if i % 2 == 0 else TONE["S"])
    for c, s in _ring(floor, 0.3):
        strand(M, [(POLE_R * c, POLE_R * s, CAGE_BOT), (CAGE_RB * c, CAGE_RB * s, CAGE_BOT)], WIRE, 3, TONE["S"])


TIERS = ["full", "full2", "medium", "low", "minimal"]  # full2 = full with 8 links per chain instead of 9
START = {0: 0, 1: 2, 2: 3, 3: 4}


def basket(tier):
    M = Mesh()
    if tier in ("full", "full2"):
        n = 12
        M.part("pole"); metal_pole(M, POLE_R, 0.0, POLE_TOP, 8, "LSDSLSDS"); disc(M, POLE_R, POLE_TOP, 6, TONE["L"])
        M.part("band"); wall(M, BAND_R, BAND_Z0, BAND_R, BAND_Z1, n, UV_WHITE)
        wall(M, BAND_R - BAND_T, BAND_Z0, BAND_R - BAND_T, BAND_Z1, n, UV_WHITE, inward=True)
        M.part("spokes")
        for c, s in _ring(3, math.pi / 6):
            strand(M, [(POLE_R * c, POLE_R * s, BAND_Z1 - 0.012), ((BAND_R - BAND_T) * c, (BAND_R - BAND_T) * s,
                                                                    BAND_Z1 - 0.012)], 0.014, 3, TONE["S"])
        M.part("collar"); wall(M, COLLAR_R, COLLAR_Z0, COLLAR_R, COLLAR_Z1, 6, TONE["S"])
        M.part("tray"); cage(M, 12, 6, 8, 3, metal_top=True)
        M.part("chains")
        chain_run(M, CHAINS, BAND_R - 0.03, BAND_Z0 + 0.02, 3, 0.0, links=9 if tier == "full" else 8)
    elif tier == "medium":
        n = 12
        M.part("pole"); metal_pole(M, POLE_R, 0.0, POLE_TOP, 6, "LSD")
        M.part("band"); wall(M, BAND_R, BAND_Z0, BAND_R, BAND_Z1, n, UV_WHITE)
        M.part("collar"); wall(M, COLLAR_R, COLLAR_Z0, COLLAR_R, COLLAR_Z1, 6, TONE["S"])
        M.part("tray"); cage(M, 8, 0, 4, 0)
        M.part("chains")
        chain_run(M, CHAINS, BAND_R - 0.03, BAND_Z0 + 0.02, 2, 0.0, links=5)
    elif tier == "low":
        n = 8
        M.part("pole"); metal_pole(M, POLE_R, 0.0, POLE_TOP, 4, "LS")
        M.part("band"); wall(M, BAND_R, BAND_Z0, BAND_R, BAND_Z1, n, UV_WHITE)
        M.part("tray"); cage(M, 8, 0, 4, 0)
        M.part("chains")
        chains(M, 8, BAND_R - 0.03, BAND_Z0, COLLAR_R + 0.03, COLLAR_Z1, 0.0, 1, 0.0)
    else:
        n = 6
        M.part("pole"); wall(M, POLE_R, 0.0, POLE_R, POLE_TOP, 4, TONE["L"])
        M.part("tray"); wall(M, TRAY_R0, TRAY_Z0, TRAY_R1, TRAY_Z1, n, TONE["S"])
        M.part("band"); wall(M, BAND_R, BAND_Z0, BAND_R, BAND_Z1, n, UV_WHITE)
        M.part("chains"); wall(M, BAND_R - 0.03, BAND_Z0, COLLAR_R + 0.03, COLLAR_Z1, n, TONE["L"])
    # to model size, winding counter-clockwise from outside (against the vertex normals), as the rack's
    M.v = [(tuple(c * BUILD_SCALE for c in p), n_, PART_UV.get(part, uv)) for (p, n_, uv), part in zip(M.v, M.vpart)]
    M.col = [PART_COLOUR.get(part) for part in M.vpart]  # None = keep the rack corner's own colour
    for i, (a, b_, c) in enumerate(M.t):
        P = [M.v[j][0] for j in (a, b_, c)]
        e1 = [P[1][k] - P[0][k] for k in range(3)]
        e2 = [P[2][k] - P[0][k] for k in range(3)]
        cr = (e1[1] * e2[2] - e1[2] * e2[1], e1[2] * e2[0] - e1[0] * e2[2], e1[0] * e2[1] - e1[1] * e2[0])
        nn = [sum(M.v[j][1][k] for j in (a, b_, c)) for k in range(3)]
        if sum(cr[k] * nn[k] for k in range(3)) < 0:
            M.t[i] = (a, c, b_)
    return M


# ---------------------------------------------------------------------------------------------------------------
# plan: pack the basket's triangles into the meshlets of each detail level's main geometry
# ---------------------------------------------------------------------------------------------------------------

def pack(b, g, M, host):
    """Fill the meshlets one after another with the mesh's triangles. A meshlet can only use its own vertex
    references (they stay as they are), so a mesh vertex used in two meshlets gets a copy in each. Returns the
    placement or None if it doesn't fit."""
    assigned = set()
    data = {}      # vertex index -> (pos, normal word, uv)
    new_tris = {}  # meshlet index -> list of local triangles
    ti = 0
    for k, m in enumerate(g.meshlets):
        if ti >= len(M.t):
            break
        seen, free = set(), []
        for l, v in enumerate(m["refs"]):
            if v not in seen and v not in assigned:
                seen.add(v)
                free.append(l)
        local, out = {}, []
        while ti < len(M.t) and len(out) < len(m["tris"]):
            need = [x for x in dict.fromkeys(M.t[ti]) if x not in local]
            if len(local) + len(need) > len(free):
                break
            for x in need:
                local[x] = free[len(local)]
            out.append(tuple(local[x] for x in M.t[ti]))
            ti += 1
        for x, l in local.items():
            v = m["refs"][l]
            assigned.add(v)
            p, n, uv = M.v[x]
            data[v] = (p, octa_encode(n), uv, M.col[x])
        if out:
            new_tris[k] = out
    if ti < len(M.t):
        return None
    return assigned, data, new_tris


def plan(b, geoms, log):
    for g in geoms:
        g.new_pos = [list(p) for p in g.pos]
        g.new_nrm = list(g.nword)
        g.new_uv = list(g.uv)
        g.new_col = list(g.col)
        for m in g.meshlets:
            m["new_tris"] = [None] * len(m["tris"])
            m["new_geometry"] = False
    info = {}
    for lod in sorted({g.lod for g in geoms}):
        gs = [g for g in geoms if g.lod == lod]
        g = next((x for x in gs if x.shader == 2), None) or max(gs, key=lambda x: x.nv)
        done = None
        for tier in TIERS[START.get(lod, 4):]:
            M = basket(tier)
            # Host meshlet: a cone-free one (word e == 0) whose culling sphere holds the whole basket. Its culling
            # words (radius, centre, cone) are copied to every meshlet that gets basket parts (vise-skate does the
            # same; its sphere centre = the meshlet's vertex box centre is that project's guess, and test 1's pole
            # showed in game with it).
            hosts = []
            for k, m in enumerate(g.meshlets):
                if b.u16(m["desc"] + 14) != 0:
                    continue
                rad = fp16(b.u16(m["desc"] + 2))
                if not (rad > 0 and math.isfinite(rad)):
                    continue
                sp = [g.pos[r] for r in m["refs"]]
                sc = [(min(p[i] for p in sp) + max(p[i] for p in sp)) / 2 for i in range(3)]
                far = max(math.dist(p, sc) for p, _, _ in M.v)
                if far <= rad * SPHERE_MARGIN:
                    hosts.append((rad * SPHERE_MARGIN - far, k, rad, sc, far))
            if not hosts:
                log(f"Disc golf: LOD{lod}: no meshlet's culling sphere holds the '{tier}' basket")
                continue
            p = pack(b, g, M, None)
            if p is None:
                log(f"Disc golf: LOD{lod}: the '{tier}' basket ({len(M.v)} vertices, {len(M.t)} triangles) "
                    f"doesn't fit in geometry {g.index}; trying a simpler one")
                continue
            done = (tier, M, max(hosts), p)
            break
        if done is None:
            raise ValueError(f"LOD{lod}: no basket version fits")
        tier, M, (_, hk, hrad, hsc, hfar), (assigned, data, new_tris) = done
        for v, (pos, nw, uv, col) in data.items():
            g.new_pos[v] = list(pos)
            g.new_nrm[v] = nw
            g.new_uv[v] = uv
            if col is not None:
                r_, g_, b_, a_ = col
                g.new_col[v] = r_ | g_ << 8 | b_ << 16 | a_ << 24
        for k, ts in new_tris.items():
            m = g.meshlets[k]
            for j, t in enumerate(ts):
                m["new_tris"][j] = t
            m["new_geometry"] = True
        park = [0.0, 0.0, POLE_R * BUILD_SCALE]  # inside the pole: unused vertices sit here, drawn by nothing
        for v in range(g.nv):
            if v not in assigned:
                g.new_pos[v] = list(park)
        for x in gs:
            x.park = park
        info[lod] = (g, hk, hrad, hsc, M, sorted(new_tris))
        log(f"Disc golf: LOD{lod}: '{tier}' basket, {len(M.v)} vertices and {len(M.t)} triangles "
            f"({len(assigned)} vertex slots used of {g.nv}) in geometry {g.index} (shader {g.shader}), meshlets "
            f"{sorted(new_tris)}; culling words from meshlet {hk} (radius {hrad:.3f} m, farthest basket point "
            f"{hfar:.3f} m from its centre)")
    return info

# ---- writer (vise-skate, MIT; range test changed) ----

def f32(x):
    return struct.unpack("<f", struct.pack("<f", x))[0]


def write_geometry(b: Buf, g: Geometry, log):
    # positions: quantisation per axis (A = z 24 bit, B = x 24 bit, C = y 16 bit)
    axes = (2, 0, 1)
    bits = (24, 24, 16)
    off, scl = list(g.off), list(g.scl)
    changed = False
    for k, (ax, nb) in enumerate(zip(axes, bits)):
        vals = [p[ax] for p in g.new_pos]
        lo, hi = min(vals), max(vals)
        # Changed from vise-skate: test the range in quantised steps (a 24-bit step can be smaller than a fixed
        # tolerance), and make sure the rounded float32 offset is not above the lowest value.
        qlo = round((lo - off[k]) / scl[k]) if scl[k] else -1
        qhi = round((hi - off[k]) / scl[k]) if scl[k] else 1 << nb
        if qlo < 0 or qhi > (1 << nb) - 1:
            o = f32(lo)
            while o > lo:
                o = f32(o - max(abs(o) * 1e-7, 1e-9))
            off[k] = o
            scl[k] = f32((hi - o) / ((1 << nb) - 1) * (1 + 1e-5)) or f32(1e-7)
            changed = True
    if changed:
        log(f"LOD{g.lod} g{g.index}: position range rewritten: offsets {[round(x, 5) for x in off]} "
            f"scales {[f'{x:.4g}' for x in scl]} (was {[round(x, 5) for x in g.off]} {[f'{x:.4g}' for x in g.scl]})")
        for k in range(3):
            b.wf32(g.vd + 0x60 + 4 * k, off[k])
            b.wf32(g.vd + 0x70 + 4 * k, scl[k])
    worst = 0.0
    for i, p in enumerate(g.new_pos):
        f = []
        for k, (ax, nb) in enumerate(zip(axes, bits)):
            q = int(round((p[ax] - off[k]) / scl[k]))
            if not (0 <= q < (1 << nb)):
                raise ValueError(f"LOD{g.lod} g{g.index} vertex {i}: axis {ax} value {p[ax]} out of range")
            worst = max(worst, abs(q * scl[k] + off[k] - p[ax]))
            f.append(q)
        A, B, Cc = f
        word = (A << 8) | ((B >> 8) << 32) | (B & 0xFF) | (Cc << 48)
        b.w64(g.vd + 0x80 + 8 * i, word)
        b.w32(g.vd + 0x80 + 8 * g.nv + 4 * i, g.new_nrm[i])
        b.w32(g.vd + 0x80 + 12 * g.nv + 4 * i, g.new_col[i])
        u = [int(round(c * 8192)) for c in g.new_uv[i]]
        if not all(-32768 <= c <= 32767 for c in u):
            raise ValueError(f"LOD{g.lod} g{g.index} vertex {i}: UV {g.new_uv[i]} out of range")
        struct.pack_into("<hh", b.d, g.vd + 0x80 + 16 * g.nv + 4 * i, *u)
    if worst > 2e-5:
        raise ValueError(f"LOD{g.lod} g{g.index}: quantisation error {worst}")
    # triangles
    for k, m in enumerate(g.meshlets):
        for j, t in enumerate(m["new_tris"]):
            if t is None:
                t = (0, 0, 0)  # degenerate: nothing is drawn
            if max(t) >= len(m["refs"]):
                raise ValueError(f"LOD{g.lod} g{g.index} meshlet {k}: local index past its {len(m['refs'])} refs")
            b.w32(g.tri_at + 4 * (m["ft"] + j), t[0] | t[1] << 7 | t[2] << 14 | k << 21)
    return worst


def used_aabb(g: Geometry):
    pts = []
    for m in g.meshlets:
        for t in m["new_tris"]:
            if t is not None and len({m["refs"][l] for l in t}) == 3:
                pts += [g.new_pos[m["refs"][l]] for l in t]
    if not pts:
        return None
    return [min(p[k] for p in pts) for k in range(3)], [max(p[k] for p in pts) for k in range(3)]


def write_record(b: Buf, at: int, box_):
    lo, hi = box_
    for k in range(3):
        b.wf32(at + 4 * k, lo[k])
        b.wf32(at + 16 + 4 * k, hi[k])
    b.wf32(at + 12, lo[0])  # the stored records repeat x in w
    b.wf32(at + 28, hi[0])


def union(boxes):
    boxes = [x for x in boxes if x]
    return [min(x[0][k] for x in boxes) for k in range(3)], [max(x[1][k] for x in boxes) for k in range(3)]



# ---------------------------------------------------------------------------------------------------------------
# rewrite, header, checks
# ---------------------------------------------------------------------------------------------------------------

def rewrite(data: bytes, log):
    b = Buf(data, VIRT)
    geoms = parse(b)
    info = plan(b, geoms, log)
    for g in geoms:
        write_geometry(b, g, lambda s: log("Disc golf: " + s))
    for lod, (g, hk, hrad, hsc, M, used) in info.items():
        host = g.meshlets[hk]
        far = max(math.dist(g.new_pos[m["refs"][l]], hsc) for m in g.meshlets for t in m["new_tris"]
                  if t is not None for l in t)
        if far > hrad:
            raise ValueError(f"LOD{lod}: basket reaches {far:.3f} m from meshlet {hk}'s centre, radius {hrad:.3f}")
        # descriptor word a = (refs - 1) | (triangles - 1) << 7 stays; b (fp16 radius), c, d, e are the host's
        words = bytes(b.d[host["desc"] + 2:host["desc"] + 4]) + bytes(b.d[host["desc"] + 8:host["desc"] + 16])
        for k in used:
            m = g.meshlets[k]
            b.d[m["desc"] + 2:m["desc"] + 4] = words[:2]
            b.d[m["desc"] + 8:m["desc"] + 16] = words[2:]
    lod_union = {}
    for g in geoms:
        box_ = used_aabb(g) or (list(g.park), list(g.park))
        g.box = box_
        write_record(b, g.model_bounds + 32 * (g.index + 1), box_)
    for lod in sorted({g.lod for g in geoms}):
        gs = [g for g in geoms if g.lod == lod]
        for mb in sorted({g.model_bounds for g in gs}):
            write_record(b, mb, union([g.box for g in gs if g.model_bounds == mb]))
        lod_union[lod] = union([g.box for g in gs])
    lo, hi = union(list(lod_union.values()))
    centre = [(lo[k] + hi[k]) / 2 for k in range(3)]
    radius = math.sqrt(sum((hi[k] - lo[k]) ** 2 for k in range(3))) / 2
    for k in range(3):
        b.wf32(0x20 + 4 * k, centre[k])
        b.wf32(0x30 + 4 * k, lo[k])
        b.wf32(0x40 + 4 * k, hi[k])
    b.wf32(0x2C, radius)
    log(f"Disc golf: new model bounds min ({', '.join(f'{x:.4f}' for x in lo)}) max ({', '.join(f'{x:.4f}' for x in hi)})"
        f"; at x{1 / BUILD_SCALE:.3f} that is {(hi[2] - lo[2]) / BUILD_SCALE:.2f} m tall and "
        f"{(hi[0] - lo[0]) / BUILD_SCALE:.2f} m across")
    return bytes(b.d), info


def rsc8(body: bytes) -> bytes:
    if len(body) != VIRT + PHYS:
        raise ValueError(f"body is {len(body)} bytes, the flags say {VIRT + PHYS}")
    word4 = 0x1F00 | (VFLAGS & 0xF) << 4 | (PFLAGS & 0xF)
    return struct.pack("<4sIII", b"RSC8", word4, VFLAGS, PFLAGS) + body


def verify(src: bytes, out: bytes, info, log):
    """Re-parse the result with the same reader and check what the game will read."""
    a, b = Buf(src, VIRT), Buf(out, VIRT)
    ga, gb = parse(a), parse(b)
    if len(ga) != len(gb):
        raise ValueError("geometry count changed")
    allowed = bytearray(len(src))
    def allow(o, n):
        allowed[o:o + n] = b"\x01" * n
    allow(0x20, 0x30)
    for g in gb:
        allow(g.vd + 0x60, 0x20)
        allow(g.vd + 0x80, 20 * g.nv)
        allow(g.tri_at, 4 * g.ntri)
        for m in g.meshlets:
            allow(m["desc"] + 2, 2)
            allow(m["desc"] + 8, 8)
        allow(g.model_bounds, 32 * (g.model_geoms + 1))
    diff = [i for i in range(len(src)) if src[i] != out[i] and not allowed[i]]
    if diff:
        raise ValueError(f"{len(diff)} bytes changed outside the edited fields, first at 0x{diff[0]:x}")
    drawn = {}
    for g0, g1 in zip(ga, gb):
        if (g0.lod, g0.index, g0.nv, g0.ntri, g0.mcount) != (g1.lod, g1.index, g1.nv, g1.ntri, g1.mcount):
            raise ValueError("geometry layout changed")
        lo = hi = None
        n = 0
        for k, m in enumerate(g1.meshlets):
            w = b.u16(m["desc"])
            if w != (len(m["refs"]) - 1) | (len(m["tris"]) - 1) << 7:
                raise ValueError(f"LOD{g1.lod} g{g1.index} meshlet {k}: count word 0x{w:04x} disagrees")
            for t in m["tris"]:
                vs = [m["refs"][l] for l in t]
                if len(set(vs)) < 3:
                    continue
                n += 1
                for v in vs:
                    p = g1.pos[v]
                    lo = p if lo is None else [min(lo[i], p[i]) for i in range(3)]
                    hi = p if hi is None else [max(hi[i], p[i]) for i in range(3)]
        rec = [b.f32(g1.model_bounds + 32 * (g1.index + 1) + 4 * i) for i in (0, 1, 2, 4, 5, 6)]
        if lo is not None and any(abs(x - y) > 1e-4 for x, y in zip(rec, list(lo) + list(hi))):
            raise ValueError(f"LOD{g1.lod} g{g1.index}: stored box {rec} does not match the drawn triangles")
        drawn[g1.lod] = drawn.get(g1.lod, 0) + n
    for lod, (g, hk, hrad, hsc, M, used) in info.items():
        if drawn.get(lod) != len(M.t):
            raise ValueError(f"LOD{lod}: {drawn.get(lod)} triangles drawn, the basket has {len(M.t)}")
        g1 = next(x for x in gb if x.lod == lod and x.index == g.index and x.model == g.model)
        # every drawn vertex is where the basket puts it (after quantisation)
        want = [p for p, _, _ in M.v]
        for m in g1.meshlets:
            for t in m["tris"]:
                vs = [m["refs"][l] for l in t]
                if len(set(vs)) == 3:
                    for v in vs:
                        if min(math.dist(g1.pos[v], p) for p in want) > 1e-4:
                            raise ValueError(f"LOD{lod}: a drawn vertex {g1.pos[v]} is not a basket vertex")
        hd = b.d[g1.meshlets[hk]["desc"]:g1.meshlets[hk]["desc"] + 16]
        for k in used:
            d = b.d[g1.meshlets[k]["desc"]:g1.meshlets[k]["desc"] + 16]
            if d[2:4] != hd[2:4] or d[8:16] != hd[8:16]:
                raise ValueError(f"LOD{lod} meshlet {k}: culling words differ from the host's")
    log(f"Disc golf: check OK: the file reads back; only vertex data, triangles, meshlet culling words and bounds "
        f"changed; triangles drawn per detail level {drawn}")


# ---------------------------------------------------------------------------------------------------------------
# --pictures: the rack's own pictures, so we can pick spots for each part
# ---------------------------------------------------------------------------------------------------------------

def png_rgba(data: bytes):
    """Small PNG reader (8-bit grey, RGB, palette, grey+alpha, RGBA; not interlaced) -> (w, h, rows of RGBA)."""
    import zlib
    if data[:8] != b"\x89PNG\r\n\x1a\n":
        raise ValueError("not a PNG")
    o, idat, plte, trns = 8, b"", None, None
    while o < len(data):
        n, kind = struct.unpack_from(">I4s", data, o)
        body = data[o + 8:o + 8 + n]
        if kind == b"IHDR":
            w, h, bd, ct, _, _, il = struct.unpack(">IIBBBBB", body)
        elif kind == b"PLTE":
            plte = body
        elif kind == b"tRNS":
            trns = body
        elif kind == b"IDAT":
            idat += body
        o += 12 + n
    if bd != 8 or il != 0:
        raise ValueError(f"PNG bit depth {bd} interlace {il}")
    ch = {0: 1, 2: 3, 3: 1, 4: 2, 6: 4}[ct]
    raw = zlib.decompress(idat)
    stride = w * ch
    rows, prev, i = [], bytearray(stride), 0
    for _ in range(h):
        f = raw[i]
        line = bytearray(raw[i + 1:i + 1 + stride])
        i += 1 + stride
        for x in range(stride):
            a = line[x - ch] if x >= ch else 0
            b_ = prev[x]
            c = prev[x - ch] if x >= ch else 0
            if f == 1:
                line[x] = (line[x] + a) & 255
            elif f == 2:
                line[x] = (line[x] + b_) & 255
            elif f == 3:
                line[x] = (line[x] + (a + b_) // 2) & 255
            elif f == 4:
                pa, pb, pc = abs(b_ - c), abs(a - c), abs(a + b_ - 2 * c)
                line[x] = (line[x] + (a if pa <= pb and pa <= pc else b_ if pb <= pc else c)) & 255
        prev = line
        px = []
        for x in range(w):
            q = line[x * ch:(x + 1) * ch]
            if ct == 0:
                px.append((q[0], q[0], q[0], 255))
            elif ct == 2:
                px.append((q[0], q[1], q[2], 255))
            elif ct == 3:
                k = q[0]
                px.append((plte[3 * k], plte[3 * k + 1], plte[3 * k + 2], trns[k] if trns and k < len(trns) else 255))
            elif ct == 4:
                px.append((q[0], q[0], q[0], q[1]))
            else:
                px.append(tuple(q))
        rows.append(px)
    return w, h, rows


def pictures(args, here, log):
    """Convert the rack with vicerpf (a .glb holding one picture per material), save each picture as a PNG, and
    say which picture each part of the basket uses and what colour that spot is."""
    import json
    out = here / "discgolf_out" / "rack-pictures"
    out.mkdir(parents=True, exist_ok=True)
    path = str(Path(args.game) / ENTRY)
    log(f"Disc golf: running {args.vicerpf} convert {path} -o {out}")
    try:
        r = subprocess.run([args.vicerpf, "convert", path, "-o", str(out)], capture_output=True)
    except FileNotFoundError:
        sys.exit(f"Disc golf: can't find {args.vicerpf}; pass --vicerpf with its full path")
    for line in (r.stdout + r.stderr).decode("utf-8", "replace").splitlines()[-30:]:
        log("Disc golf: vicerpf said: " + line)
    glbs = sorted(out.rglob("*.glb"))
    if r.returncode != 0 or not glbs:
        sys.exit(f"Disc golf: vicerpf convert gave no .glb (exit {r.returncode}); send me all of the text above")
    raw = glbs[0].read_bytes()
    jlen = struct.unpack_from("<I", raw, 12)[0]
    j = json.loads(raw[20:20 + jlen])
    bin_at = 20 + jlen + 8
    log(f"Disc golf: {glbs[0].name}: {len(j.get('meshes', []))} meshes, {len(j.get('materials', []))} materials, "
        f"{len(j.get('images', []))} pictures")
    saved = {}
    for k, img in enumerate(j.get("images", [])):
        if "bufferView" not in img:
            log(f"Disc golf: picture {k} is not inside the .glb ({img.get('uri')})")
            continue
        bv = j["bufferViews"][img["bufferView"]]
        data = raw[bin_at + bv.get("byteOffset", 0):bin_at + bv.get("byteOffset", 0) + bv["byteLength"]]
        name = "".join(c if c.isalnum() or c in "-_" else "_" for c in img.get("name", f"picture{k}"))
        f = out / f"picture{k}_{name}.png"
        f.write_bytes(data)
        saved[k] = (f, data)
        try:
            w, h, _ = png_rgba(data)
            log(f"Disc golf: saved {f.name} ({w} x {h})")
        except Exception as e:
            log(f"Disc golf: saved {f.name} (could not read its size: {e})")
    for mi, mat in enumerate(j.get("materials", [])):
        t = mat.get("pbrMetallicRoughness", {}).get("baseColorTexture")
        src = j["textures"][t["index"]].get("source") if t else None
        log(f"Disc golf: material {mi} '{mat.get('name', '')}': picture {src}")
    for mesh_i, mesh in enumerate(j.get("meshes", [])[:1]):
        for pi, pr in enumerate(mesh.get("primitives", [])):
            log(f"Disc golf: mesh {mesh_i} part {pi}: material {pr.get('material')}")
    # The colour at each part's spot, on every picture (we don't know for sure which one the main geometry uses).
    spots = {"white (pole, tray, band now)": UV_WHITE, "black (chains now)": UV_BLACK}
    for part, uv in PART_UV.items():
        spots[part] = uv
    for k, (f, data) in saved.items():
        try:
            w, h, rows = png_rgba(data)
        except Exception:
            continue
        for label, (u, v) in spots.items():
            x = min(w - 1, max(0, int((u % 1.0) * w)))
            y = min(h - 1, max(0, int((v % 1.0) * h)))
            log(f"Disc golf: {f.name} at {label} ({u:.3f}, {v:.3f}) = RGBA {rows[y][x]}")
    log(f"Disc golf: pictures are in {out}. Send me the picture*.png files and all of this text.")


def main():
    here = Path(__file__).resolve().parent
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--game", help="game folder (the one with levels.rpf)")
    ap.add_argument("--vicerpf", default="vicerpf.exe", help="path to vicerpf.exe (default: vicerpf.exe on PATH)")
    ap.add_argument("--src", type=Path, help="the entry already saved with `vicerpf cat` (skips vicerpf)")
    ap.add_argument("--out", type=Path, default=here / "discgolf_out" / "mods" / "stream" / "discgolf" /
                    "mint_skateboards_dsp_01a.zdr")
    ap.add_argument("--analyse", action="store_true", help="only print what the model holds")
    ap.add_argument("--pictures", action="store_true", help="only save the rack's pictures (needs --game)")
    ap.add_argument("--colour-test", action="store_true", help="also give the band an orange corner colour")
    args = ap.parse_args()
    log = lambda s: print(s, flush=True)
    log("Disc golf: basket generator 5.2 (method and reader from vise-skate by xdyujx, MIT)")
    if args.pictures:
        if not args.game:
            sys.exit("Disc golf: --pictures needs --game \"<your GTA VI folder>\"")
        pictures(args, here, log)
        return
    if args.colour_test:
        PART_COLOUR.update(COLOUR_TEST)
        log(f"Disc golf: colour test on: {COLOUR_TEST}")
    for part, uv in PART_UV.items():
        log(f"Disc golf: {part} uses picture spot ({uv[0]:.3f}, {uv[1]:.3f})")
    if args.src:
        src = args.src.read_bytes()
        log(f"Disc golf: read {args.src} ({len(src)} bytes)")
    else:
        if not args.game:
            sys.exit("Disc golf: give --game \"<your GTA VI folder>\" (or --src <saved entry>)")
        path = str(Path(args.game) / ENTRY)
        log(f"Disc golf: running {args.vicerpf} cat {path}")
        try:
            r = subprocess.run([args.vicerpf, "cat", path], capture_output=True)
        except FileNotFoundError:
            sys.exit(f"Disc golf: can't find {args.vicerpf}; pass --vicerpf with its full path")
        if r.returncode != 0:
            err = r.stderr.decode("utf-8", "replace").strip()
            sys.exit(f"Disc golf: vicerpf failed (exit {r.returncode}): {err[-1500:]}")
        src = r.stdout
        saved = here / "discgolf_out" / "mint_skateboards_dsp_01a.entry.bin"
        saved.parent.mkdir(parents=True, exist_ok=True)
        saved.write_bytes(src)
        log(f"Disc golf: vicerpf gave {len(src)} bytes (saved as {saved})")
    if len(src) == ENTRY_SIZE + 16 and src[:16] == bytes(16):
        src = src[16:]  # archive form: 16 zero lead bytes
    if len(src) != ENTRY_SIZE:
        sys.exit(f"Disc golf: the entry is {len(src)} bytes, expected {ENTRY_SIZE} (another game build, or not "
                 f"the decoded entry?). Nothing was written.")
    if args.analyse:
        for g in parse(Buf(src, VIRT)):
            cols = {}
            for c in g.col:
                cols[c] = cols.get(c, 0) + 1
            top = ", ".join(f"0x{c:08X} x{n}" for c, n in sorted(cols.items(), key=lambda x: -x[1])[:3])
            log(f"Disc golf: LOD{g.lod} geometry {g.index}: shader {g.shader}, {g.nv} vertices, {g.ntri} triangles, "
                f"{g.mcount} meshlets; corner colours: {len(cols)} different, most {top}")
        return
    body, info = rewrite(src, log)
    verify(src, body, info, log)
    args.out.parent.mkdir(parents=True, exist_ok=True)
    args.out.write_bytes(rsc8(body))
    log(f"Disc golf: wrote {args.out} ({len(body) + 16} bytes)")
    log("Disc golf: done. Start the game fresh to see the new basket (linked chains, light, steel and dark metal faces, yellow band). "
        "Undo: put the .bak copy back.")


if __name__ == "__main__":
    main()
