"""Swiftwater Mile: a neon seaside resort on a spit of sand between two waters.

Big wheel, a long pier, art-deco hotels, a wooden coaster, a lido, beach huts
and palms wound with lights. The fields are
explained in assets/models/README.md.
"""
import math
import random

import numpy as np

from build_scenery import CONCRETE, FLOOD, RED, ROOF, STEEL, STEEL_DARK, WARM, WARM_DIM, windows
from rl_mesh import MeshBuilder, Paint
from rl_shapes import around, dome, ring_flat

CYAN = Paint("#21d4fd", glow=1.0)
PINK = Paint("#ff4f9a", glow=1.0)
YELLOW = Paint("#ffe66d", glow=0.95)
MINT = Paint("#5dffc3", glow=0.9)
CREAM = Paint("#b9b4c4")
SHELL = Paint("#8a84a6")
DECK = Paint("#6b5548")
DECK_DARK = Paint("#43363a")
TIMBER = Paint("#c4bccb")
TRUNK = Paint("#6d5648")
LEAF = Paint("#2f7a63")
LEAF_LIT = Paint("#46a583")
POOL = Paint("#1fc7e8", glow=0.75)

VERGE = "#3b3c55"
WATER = True
GROUND = ("#332c3a", "#8a7058")      # night sand
FILLER_COUNT = 0                    # extras() lays out the town in streets instead
LIT = ("big_wheel", "pleasure_pier", "deco_hotel", "deco_hotel_pink", "arcade_hall", "coaster", "lido", "bandstand",
       "cone_kiosk", "beach_huts")
FOOT = 3.0      # bases reach this far down, so nothing hovers where the sand slopes
LANDMARKS = {"Big wheel": "big_wheel", "Pier": "pleasure_pier"}


def big_wheel():
    """64 m tall, turned to face the track, on a lit round plaza."""
    mb = MeshBuilder()
    hub, radius, count = 35.0, 28.0, 20
    mb.cylinder_z((0, 0, -FOOT), 17, 1.0 + FOOT, 28, CONCRETE)
    ring_flat(mb, (0, 0, 1.0), 15.4, 16.4, 28, PINK)
    for k, (x, y, a) in enumerate(around(10, 11.5)):
        mb.box((x, y, 1.1), (7.0, 0.5, 0.2), CYAN if k % 2 else YELLOW, turn=a)
    for s in (-1, 1):
        for x in (-13, 13):
            mb.beam((x, s * 7.0, 1), (0, s * 2.6, hub), 1.2, CREAM)
        rim = []
        for k in range(count):
            a = 2 * math.pi * k / count
            rim.append((radius * math.cos(a), s * 1.7, hub + radius * math.sin(a)))
        for k in range(count):
            mb.beam(rim[k], rim[(k + 1) % count], 0.55, CYAN if s > 0 else PINK)
            inner = [0.55 * (v - c) + c for v, c in zip(rim[k], (0, 0, hub))]
            nxt = [0.55 * (v - c) + c for v, c in zip(rim[(k + 1) % count], (0, 0, hub))]
            inner[1] = nxt[1] = s * 1.7
            mb.beam(inner, nxt, 0.3, YELLOW)
            mb.beam((0, s * 1.7, hub), rim[k], 0.24, PINK if k % 2 else CYAN)
    mb.beam((0, -3.4, hub), (0, 3.4, hub), 2.6, YELLOW)
    cabins = (Paint("#d8436f"), Paint("#2f9fc4"), Paint("#d9b542"))
    for k in range(count):
        a = 2 * math.pi * k / count
        x, z = (radius + 0.4) * math.cos(a), hub + (radius + 0.4) * math.sin(a)
        mb.box((x, 0, z - 1.5), (2.2, 2.6, 1.6), cabins[k % 3], skip_bottom=False)
        mb.box((x, 0, z - 0.35), (1.9, 2.3, 0.7), WARM)
    mb.box((0, 13.5, 2.8), (9, 3.4, 3.6), DECK, top=PINK)
    mb.box((0, 15.25, 2.8), (8, 0.1, 1.6), WARM)
    return mb


def pleasure_pier():
    """Boards on iron legs, 165 m out to sea behind the origin, with a fun palace at the end."""
    rng = random.Random(4)
    mb = MeshBuilder()
    mb.box((0, -56, 0.9), (13, 126, 0.7), DECK_DARK, top=DECK, skip_bottom=False)
    mb.box((0, -142, 0.9), (48, 50, 0.7), DECK_DARK, top=DECK, skip_bottom=False)
    for y in range(-6, -118, -14):
        for x in (-5, 5):
            mb.beam((x, y, -7), (x, y, 0.7), 0.7, STEEL_DARK)
    for x in range(-20, 21, 10):
        for y in (-120, -142, -164):
            mb.beam((x, y, -7), (x, y, 0.7), 0.8, STEEL_DARK)
    for s in (-1, 1):
        mb.box((s * 6.4, -56, 1.75), (0.22, 126, 0.22), CYAN)
        mb.box((s * 23.8, -142, 1.75), (0.22, 50, 0.22), PINK)
    mb.box((0, -166.8, 1.75), (48, 0.22, 0.22), PINK)
    for y in range(0, -117, -13):
        for s in (-1, 1):
            mb.box((s * 5.9, y, 3.6), (0.22, 0.22, 4.7), STEEL)
            mb.box((s * 5.9, y, 6.1), (0.8, 0.8, 0.8), YELLOW, skip_bottom=False)
    # Kiosks down the middle
    for k, y in enumerate((-24, -46, -68, -90)):
        mb.box((0, y, 2.9), (4.2, 7.0, 3.3), CREAM, top=(PINK, CYAN, YELLOW, MINT)[k])
        for s in (-1, 1):
            mb.box((s * 2.15, y, 2.8), (0.08, 5.4, 1.4), WARM)
    # Entrance arch, read from the track
    for s in (-1, 1):
        mb.box((s * 6.6, 5, 5.2), (2.4, 2.4, 10.4), CREAM)
        dome(mb, (s * 6.6, 5, 10.4), 1.7, 2.6, 8, CYAN, 3)
    mb.box((0, 5, 9.2), (11, 1.2, 2.2), STEEL_DARK, skip_bottom=False)
    for z in (8.2, 10.2):
        mb.box((0, 5.66, z), (11, 0.1, 0.24), PINK, skip_bottom=False)
    for k in range(7):
        mb.box((-4.2 + k * 1.4, 5.66, 9.2), (0.7, 0.1, 1.1), YELLOW, skip_bottom=False)
    # Fun palace: a hall with a great ribbed dome and four small ones
    mb.box((0, -144, 5.0), (30, 24, 7.6), CREAM, top=SHELL)
    windows(mb, -14, 14, -132, 2.0, 7.4, 9, 2, rng, 0.8)
    windows(mb, -14, 14, -156, 2.0, 7.4, 9, 2, rng, 0.7, -1)
    for s in (-1, 1):
        mb.box((0, -144 + s * 12.1, 8.95), (30.6, 0.5, 0.45), CYAN)
        mb.box((s * 15.1, -144, 8.95), (0.5, 24.6, 0.45), CYAN)
    mb.cylinder_z((0, -144, 8.8), 9.4, 2.4, 20, CREAM)
    dome(mb, (0, -144, 11.2), 9.4, 9.0, 20, Paint("#2b4fa8"), 5, rib=PINK)
    mb.box((0, -144, 22.6), (0.4, 0.4, 5.0), STEEL)
    mb.box((0, -144, 25.2), (1.2, 1.2, 1.2), YELLOW, skip_bottom=False)
    for x in (-12.5, 12.5):
        for y in (-153.5, -134.5):
            dome(mb, (x, y, 9.0), 2.5, 3.8, 10, CYAN, 3)
    # Helter-skelter
    mb.cylinder_z((-17.5, -125, 1.2), 3.6, 14, 12, Paint("#c93f6d"), top_radius=2.0)
    for k in range(26):
        a, b = k * 0.62, (k + 1) * 0.62
        ra, rb = 4.6 - k * 0.055, 4.6 - (k + 1) * 0.055
        mb.beam((-17.5 + ra * math.cos(a), -125 + ra * math.sin(a), 1.8 + k * 0.48),
                (-17.5 + rb * math.cos(b), -125 + rb * math.sin(b), 1.8 + (k + 1) * 0.48), 0.9, YELLOW, height=0.25)
    mb.cylinder_z((-17.5, -125, 15.2), 2.9, 3.4, 12, CYAN, top_radius=0.1)
    # Carousel
    mb.cylinder_z((16.5, -125, 1.25), 6.0, 0.6, 16, CREAM)
    mb.cylinder_z((16.5, -125, 1.85), 1.0, 4.0, 8, WARM)
    for x, y, _ in around(10, 4.4):
        mb.box((16.5 + x, -125 + y, 3.2), (0.7, 1.3, 1.1), Paint("#d8d2dc"))
    mb.cylinder_z((16.5, -125, 5.8), 6.4, 0.6, 16, YELLOW)
    mb.cylinder_z((16.5, -125, 6.4), 6.4, 2.6, 16, PINK, top_radius=0.2)
    return mb


def _hotel(wall, neon, second, seed):
    """Stepped art-deco front with lit fins, 30 x 18 m and 27 m tall."""
    rng = random.Random(seed)
    mb = MeshBuilder()
    mb.box((0, 0, 7.5 - FOOT / 2), (30, 18, 15 + FOOT), wall, top=ROOF)
    mb.box((0, -1, 18), (18, 14, 6), wall, top=ROOF)
    mb.box((0, -1, 23), (7, 9, 5), wall, top=ROOF)
    for face, y in ((1, 9), (-1, -9)):
        windows(mb, -14, -4, y, 1.5, 14.0, 4, 4, rng, 0.55 if face > 0 else 0.3, face)
        windows(mb, 4, 14, y, 1.5, 14.0, 4, 4, rng, 0.55 if face > 0 else 0.3, face)
    for z, w, d, y in ((15.1, 30.5, 18.5, 0), (21.1, 18.5, 14.5, -1), (25.5, 7.5, 9.5, -1)):
        for s in (-1, 1):
            mb.box((0, y + s * d / 2, z), (w, 0.3, 0.45), neon)
            mb.box((s * w / 2, y, z), (0.3, d, 0.45), neon)
    for x in (-2.4, 0, 2.4):
        mb.box((x, 9.25, 9.8), (0.5, 0.5, 16.0), second)
    mb.box((0, 10.6, 3.6), (12, 3.4, 0.4), second, skip_bottom=False)
    mb.box((0, 9.1, 1.7), (8, 0.15, 3.0), WARM)
    mb.box((0, -1, 28.2), (0.35, 0.35, 5.4), STEEL)
    mb.box((0, -1, 31), (0.8, 0.8, 0.8), RED, skip_bottom=False)
    mb.bake_occlusion(strength=0.45, rays=20, reach=4.0)
    return mb


def deco_hotel():
    return _hotel(CREAM, CYAN, PINK, 21)


def deco_hotel_pink():
    return _hotel(SHELL, PINK, YELLOW, 22)


def arcade_hall():
    """Low amusement hall with a sunburst on its roof, so it reads from above."""
    mb = MeshBuilder()
    mb.box((0, 0, 3.2 - FOOT / 2), (32, 20, 6.4 + FOOT), Paint("#4a3f6b"), top=Paint("#352d52"))
    mb.box((0, 10.8, 5.4), (32, 1.8, 2.2), STEEL_DARK, skip_bottom=False)
    for k in range(12):
        x = -14.3 + k * 2.6
        mb.face([mb.vert(x + a, 11.78, 5.4 + c) for a, c in ((0.75, -0.6), (-0.75, -0.6), (-0.75, 0.6), (0.75, 0.6))],
                (PINK, YELLOW, CYAN)[k % 3])
    mb.box((0, 10.08, 1.9), (28, 0.12, 3.4), WARM)
    for z in (4.2, 6.6):
        mb.box((0, 11.75, z), (32, 0.16, 0.24), PINK, skip_bottom=False)
    for k in range(9):
        a = math.pi * k / 8
        x, y = math.cos(a), math.sin(a)
        mb.beam((x * 3.4, -7 + y * 3.4, 6.6), (x * 12.5, -7 + y * 12.5, 6.6), 0.7, YELLOW if k % 2 else CYAN, 0.3)
    mb.cylinder_z((0, -7, 6.4), 2.2, 0.5, 12, PINK)
    mb.bake_occlusion(strength=0.45, rays=20, reach=3.0)
    return mb


def coaster():
    """White timber coaster, an oval 92 x 40 m with three hills."""
    mb = MeshBuilder()
    count = 56
    path = []
    for k in range(count):
        a = 2 * math.pi * k / count
        x = 44 * math.copysign(abs(math.cos(a)) ** 0.75, math.cos(a))
        y = 17 * math.copysign(abs(math.sin(a)) ** 0.75, math.sin(a))
        z = 9 + 8.5 * math.sin(a * 3 + 0.6) * (0.75 + 0.25 * math.cos(a)) + 5 * max(0, math.cos(a)) ** 3
        path.append((x, y, max(2.2, z)))
    for k in range(count):
        p, q = path[k], path[(k + 1) % count]
        mb.beam(p, q, 2.2, TIMBER, height=0.4)
        lit = CYAN if k // 7 % 2 else PINK
        out = math.atan2(p[1] / 17, p[0] / 44), math.atan2(q[1] / 17, q[0] / 44)
        mb.beam((p[0] + 1.2 * math.cos(out[0]), p[1] + 1.2 * math.sin(out[0]), p[2] + 0.5),
                (q[0] + 1.2 * math.cos(out[1]), q[1] + 1.2 * math.sin(out[1]), q[2] + 0.5), 0.3, lit)
        if k % 2 == 0:
            for r in (-1.1, 1.1):
                mb.beam((p[0] + 2.2 * r * math.cos(out[0]), p[1] + 2.2 * r * math.sin(out[0]), -FOOT),
                        (p[0] + r * math.cos(out[0]), p[1] + r * math.sin(out[0]), p[2]), 0.4, TIMBER)
            n = path[(k + 2) % count]
            if p[2] > 5:
                mb.beam((p[0], p[1], p[2] * 0.15), (n[0], n[1], n[2] * 0.85), 0.28, TIMBER)
    for c in range(4):
        p, q = path[c + 9], path[c + 10]
        mb.beam([a + (b - a) * 0.08 + (0, 0, 1.2)[i] for i, (a, b) in enumerate(zip(p, q))],
                [a + (b - a) * 0.88 + (0, 0, 1.2)[i] for i, (a, b) in enumerate(zip(p, q))], 1.9, RED, height=1.5)
    mb.box((-4, 0, 2.2 - FOOT / 2), (22, 9, 4.4 + FOOT), Paint("#4a3f6b"), top=Paint("#352d52"))
    mb.box((-4, 0, 4.5), (18, 0.6, 0.3), YELLOW)
    mb.box((-4, 0, 4.5), (0.6, 7, 0.3), YELLOW)
    return mb


def lido():
    """Lit open-air pool, 46 x 24 m, with changing rooms and a diving tower."""
    mb = MeshBuilder()
    mb.box((0, 0, 0.5 - FOOT / 2), (46, 26, 1.0 + FOOT), Paint("#77718c"))
    outline = [(18 * math.copysign(abs(math.cos(a)) ** 0.5, math.cos(a)),
                8 * math.copysign(abs(math.sin(a)) ** 0.5, math.sin(a)) + 1)
               for a in (2 * math.pi * k / 24 for k in range(24))]
    mb.plate([(x * 1.06, (y - 1) * 1.12 + 1) for x, y in outline], 1.0, 1.12, FLOOD)
    mb.plate(outline, 1.1, 1.2, POOL)
    for y in (-3.2, 1, 5.2):
        mb.box((0, y, 1.24), (31, 0.25, 0.08), Paint("#0f7fb0", glow=0.5))
    mb.box((0, -11.2, 3.0), (42, 3.4, 4.0), CREAM, top=PINK)
    for k in range(10):
        mb.box((-18 + k * 4, -9.45, 2.4), (1.8, 0.1, 2.4), WARM_DIM)
    mb.beam((20.5, 1, 1), (20.5, 1, 8), 0.9, CREAM)
    mb.box((18.6, 1, 8), (5.0, 1.6, 0.3), CYAN, skip_bottom=False)
    mb.box((19.2, 1, 5), (3.6, 1.4, 0.3), YELLOW, skip_bottom=False)
    for k in range(9):
        x = -18 + k * 4.5
        mb.box((x, 11.4, 1.4), (1.0, 2.0, 0.5), (PINK, YELLOW, MINT)[k % 3])
    return mb


def cone_kiosk():
    """An ice cream parlour shaped like its product, 15 m tall."""
    mb = MeshBuilder()
    mb.cylinder_z((0, 0, -FOOT), 5.2, 0.5 + FOOT, 14, CONCRETE)
    mb.cylinder_z((0, 0, 0.5), 2.0, 7.2, 14, Paint("#c98b4a"), top_radius=4.0)
    for z, r in ((2.6, 2.75), (4.8, 3.3), (6.8, 3.9)):
        ring_flat(mb, (0, 0, z), r - 0.3, r + 0.15, 14, WARM, 0.18)
    dome(mb, (0, 0, 7.7), 4.6, 3.6, 14, Paint("#ff8fc0", glow=0.55), 4)
    dome(mb, (0, 0, 10.6), 3.2, 3.0, 12, Paint("#bff3ff", glow=0.6), 3)
    dome(mb, (0, 0, 13.2), 1.1, 1.8, 8, RED, 3)
    mb.box((0, 4.6, 1.7), (6.4, 2.2, 2.4), CREAM, top=YELLOW)
    mb.box((0, 5.75, 1.9), (5.4, 0.1, 1.2), WARM)
    return mb


def bandstand():
    mb = MeshBuilder()
    mb.cylinder_z((0, 0, -FOOT), 6.0, 1.2 + FOOT, 12, CONCRETE, top=DECK)
    ring_flat(mb, (0, 0, 1.2), 5.4, 5.8, 12, CYAN)
    for x, y, _ in around(6, 4.8):
        mb.beam((x, y, 1.2), (x, y, 5.4), 0.3, CREAM)
    mb.cylinder_z((0, 0, 5.4), 6.2, 0.4, 12, YELLOW)
    dome(mb, (0, 0, 5.8), 6.2, 3.4, 12, Paint("#2b4fa8"), 3, rib=CREAM)
    mb.box((0, 0, 9.7), (0.6, 0.6, 1.4), PINK)
    mb.cylinder_z((0, 0, 5.1), 1.6, 0.3, 8, FLOOD)
    return mb


def beach_huts():
    """Ten striped huts in a row, 30 m long."""
    mb = MeshBuilder()
    colours = [Paint(c) for c in ("#3f8fb8", "#c9557f", "#d9bd58", "#5fae93", "#b9b4c4")]
    for k in range(10):
        x, p = -13.5 + k * 3, colours[k % 5]
        mb.box((x, 0, 1.5), (2.4, 3.0, 2.2), p)
        for s in (-1, 1):
            v = [(x + s * 1.4, -1.7, 2.5), (x + s * 1.4, 1.7, 2.5), (x, 1.7, 3.9), (x, -1.7, 3.9)]
            ids = [mb.vert(*q) for q in v]
            mb.face(ids if s > 0 else ids[::-1], CREAM if k % 2 else p)
        g = [mb.vert(x + 1.2, 1.5, 2.6), mb.vert(x - 1.2, 1.5, 2.6), mb.vert(x, 1.5, 3.8)]
        mb.face(g, CREAM)
        mb.box((x, 1.55, 1.4), (1.0, 0.1, 1.7), WARM_DIM)
    mb.box((0, 1.2, 0.45 - FOOT / 2), (31, 6.0, FOOT), DECK)
    mb.box((0, 4.1, 0.5), (31, 0.16, 0.16), CYAN)
    return mb


def palm():
    """9 m palm, trunk wound with lights."""
    mb = MeshBuilder()
    levels = [-1, 1.6, 2.0, 3.8, 4.2, 6.0, 6.4, 8.4]     # bare trunk, then a band of lights, and so on
    rings = [[mb.vert(x, y, z) for x, y, _ in around(4, 0.38 - z * 0.02)] for z in levels]
    for k in range(len(levels) - 1):
        mb.bridge(rings[k], rings[k + 1], (YELLOW if k == 3 else PINK) if k % 2 else TRUNK)
    for k, (x, y, a) in enumerate(around(8, 1.0)):
        c, s = math.cos(a + 1.571), math.sin(a + 1.571)
        root = mb.vert(0, 0, 8.4)
        l, r = mb.vert(x * 1.9 + c * 0.6, y * 1.9 + s * 0.6, 8.9), mb.vert(x * 1.9 - c * 0.6, y * 1.9 - s * 0.6, 8.9)
        tip = mb.vert(x * 4.2, y * 4.2, 7.2 - (k % 2) * 0.7)
        mb.face((root, r, l), LEAF)
        mb.face((l, r, tip), LEAF_LIT)
    return mb


def yacht():
    """Party boat strung with bulbs, 22 m."""
    mb = MeshBuilder()
    hull = [(-2.6, -10), (2.6, -10), (3.0, 2), (1.6, 8), (0, 11), (-1.6, 8), (-3.0, 2)]
    mb.plate(hull, -0.5, 1.6, DECK, edge=Paint("#c9c4d4"))
    mb.box((0, -3, 2.7), (4.0, 9, 2.2), CREAM, top=SHELL)
    for s in (-1, 1):
        mb.box((s * 2.03, -3, 2.9), (0.08, 7.6, 0.9), WARM)
    mb.beam((0, 1, 1.6), (0, 1, 13), 0.3, CREAM)
    for y in (-10, 10):
        mb.beam((0, 1, 13), (0, y, 2), 0.22, YELLOW)
    mb.box((0, -6, 4.1), (3.4, 2.4, 0.3), CYAN)
    return mb


PIECES = {
    "big_wheel": (big_wheel, 19), "pleasure_pier": (pleasure_pier, 11), "deco_hotel": (deco_hotel, 18),
    "deco_hotel_pink": (deco_hotel_pink, 18), "arcade_hall": (arcade_hall, 20), "coaster": (coaster, 50),
    "lido": (lido, 27), "cone_kiosk": (cone_kiosk, 6), "bandstand": (bandstand, 6.5),
    "beach_huts": (beach_huts, 16), "palm": (palm, 1.5), "yacht": (yacht, 11),
}


def _shore(x, z):
    """How far the sand reaches past the barriers: a slow wave, so the coast isn't a straight line."""
    return 62 + 13 * math.sin(x / 71 + z / 113) + 9 * math.sin(x / 37 - z / 53 + 1.7)


def _inside(b, x, z):
    """Is this point within the lap?"""
    odd = False
    ring = b.t.xz[::4]
    for (x0, z0), (x1, z1) in zip(ring, [*ring[1:], ring[0]]):
        if (z0 > z) != (z1 > z) and x < (x1 - x0) * (z - z0) / (z1 - z0) + x0:
            odd = not odd
    return odd


def ground_height(builder, x, z, clear, h):
    """Sand that slides under the water instead of ending in a quay."""
    if _inside(builder, x, z):
        return h
    # A smooth headland under the big wheel, but none for the pier
    near = min((math.hypot(x - u, z - v) - r for u, v, r in builder.landmark_spots if r > 15), default=99)
    clear = min(clear, _shore(x, z) + max(0.0, near - 14))
    t = min(1.0, max(0.0, (clear - _shore(x, z)) / 42))
    return h - 11.0 * t * t * (3 - 2 * t)


def is_land(builder, x, z, dist, inside):
    return inside or dist < 175


def _beside(b, metres, sign, past):
    """A point `past` metres beyond the barrier, its station number and the way it faces."""
    i = b.t.at(metres % b.t.length)
    p = b.t.point(i, sign * (b.t.wall[(sign + 1) // 2][i] + past))
    return p, i, -b.t.right[i] * sign


def ground_colour(builder, x, z, colour):
    """Paving in the town, sand outside, darker where it is wet."""
    colour = np.array(colour)
    if _inside(builder, x, z):
        return colour * (0.62, 0.66, 1.0)
    low = min(1.0, max(0.0, (builder.water_y + 3.4 - builder.ground_at(x, z)) / 2.5))
    return colour * (1 - 0.45 * low)


def extras(b):
    # One of a kind, each at the corner named after it
    for kind, metres, sign, start in (("lido", 965, 1, 30), ("cone_kiosk", 1408, 1, 9), ("bandstand", 1268, -1, 9),
                                      ("coaster", 1700, 1, 60), ("arcade_hall", 1102, -1, 24)):
        r = PIECES[kind][1]
        for k in range(60):
            p, _, facing = _beside(b, metres + (k % 6) * (-1) ** k * 14, sign, start + k // 6 * 6)
            if b.clear(p[0], p[2], r, 2):
                b.put(kind, p[0], p[2], facing)
                break
        else:
            print(f"  no room for {kind}")
    # Beach huts along the sea side of both straights, clear of the pier
    for metres in list(range(1900, 2460, 44)) + list(range(560, 940, 44)):
        p, _, facing = _beside(b, metres, -1, 32)
        if b.clear(p[0], p[2], PIECES["beach_huts"][1], 2):
            b.put("beach_huts", p[0], p[2], facing)
    # Streets of hotels and arcades filling the infield, all facing the nearest road
    town = ("deco_hotel", "deco_hotel_pink", "arcade_hall", "deco_hotel", "deco_hotel_pink")
    inner = 1 if b.t.pit_side == 1 else -1
    built = 0
    for row in range(3):
        for k in range(int(b.t.length / 21)):
            p, _, facing = _beside(b, k * 21, inner, 26 + row * 45)
            kind = town[(built + row) % len(town)]
            if _inside(b, p[0], p[2]) and b.clear(p[0], p[2], PIECES[kind][1], 5):
                b.put(kind, p[0], p[2], facing)
                built += 1
    # A few more on the landward ends, outside the corners
    for metres in (300, 350, 1040, 1160, 1215, 1330, 1500, 1560, 1640, 1700, 1760, 1820):
        p, _, facing = _beside(b, metres, -inner, 30)
        kind = town[built % len(town)]
        if b.clear(p[0], p[2], PIECES[kind][1], 3):
            b.put(kind, p[0], p[2], facing)
            built += 1
    # Palms along the promenade
    for k in range(int(b.t.length / 17)):
        for sign in (-1, 1):
            p, i, _ = _beside(b, k * 17 + (sign > 0) * 8, sign, 5.5)
            if sign == b.t.pit_side and b.t.pit_gap(i) is not None:
                continue
            if b.clear(p[0], p[2], 1.5, 2.5):
                b.put("palm", p[0], p[2], turn=k * 1.3 + sign, scale=0.85 + 0.3 * (k * 7 % 5) / 5)
    # Party boats off the beach
    rng = random.Random(9)
    lo, hi = b.t.xz.min(0) - 190, b.t.xz.max(0) + 190
    for _ in range(900):
        if len(b.places.get("yacht", ())) >= 12:
            break
        x, z = rng.uniform(lo[0], hi[0]), rng.uniform(lo[1], hi[1])
        i, d = b.t.nearest(x, z)
        if (d > 150 and b.ground_at(x, z) < b.water_y - 2 and not _inside(b, x, z)
                and all(math.hypot(x - u, z - v) > 13 + r for u, v, r in b.taken + pier_reach(b))):
            b.place("yacht", (x, b.water_y, z), turn=rng.uniform(0, 6.28))


def pier_reach(b):
    """The pier stands over the sea behind its origin, so boats keep away from its whole length."""
    out = []
    for x, _, z, yaw, _ in b.places.get("pleasure_pier", ()):
        for d in range(0, 180, 20):
            out.append((x + math.sin(yaw) * d, z + math.cos(yaw) * d, 30 if d > 100 else 14))
    return out
