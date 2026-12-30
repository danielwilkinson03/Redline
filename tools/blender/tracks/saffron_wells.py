"""Saffron Wells: mud-brick towers and lantern-lit wells between striped fields of spice."""
import math
import random

from build_scenery import WARM, WARM_DIM
from rl_mesh import MeshBuilder, Paint
from tracks import parts

VERGE = "#3d2c1e"
GROUND = ("#2a1d14", "#64432a")
FILLER_COUNT = 0
LANDMARKS = {"Dovecote tower": "dovecote", "Granary domes": "granary"}
LIT = ("dovecote", "granary", "mud_house", "mud_tower", "well", "market")

MUD = "#96683f"
MUD_PALE = "#ad8052"
HOLE = Paint("#2a1a10")
POLE = Paint("#4a3420")
SPICES = ("#d98e2b", "#c0432a", "#f0c23c", "#7a4e7e", "#8a9a3a")


def dovecote():
    """A 26 m pigeon tower: tapering mud brick, rows of nest holes and perches, and a lit crown."""
    mb = MeshBuilder()
    prof = [(7.2, -2), (6.8, 2), (6.0, 9), (5.2, 16), (4.8, 21)]
    parts.lathe(mb, (0, 0, 0), prof, 16, lambda i: parts.shade(MUD, 0.85 + 0.09 * i))
    parts.lathe(mb, (0, 0, 21), [(5.4, 0), (5.4, 1.2)], 16, Paint(MUD_PALE))
    for k in range(8):
        a = 2 * math.pi * k / 8
        parts.lathe(mb, (4.9 * math.cos(a), 4.9 * math.sin(a), 22), [(0.75, 0), (0.6, 2.2), (0.05, 3.4)], 6, Paint(MUD_PALE))
    parts.lathe(mb, (0, 0, 21.8), [(3.2, 0), (3.0, 2.6), (2.0, 4.4), (0.05, 5.6)], 10, Paint(MUD))
    parts.lathe(mb, (0, 0, 22.4), [(3.3, 0), (3.3, 1.0)], 10, WARM, cap=False)
    for row in range(7):
        z = 5.2 + row * 2.2
        r = 6.45 - (z - 5) * 0.112
        for k in range(12):
            a = 2 * math.pi * (k + 0.5 * (row % 2)) / 12
            c, s = math.cos(a), math.sin(a)
            lit = (row * 5 + k * 3) % 7 == 0
            mb.box((c * r, s * r, z), (0.35, 0.7, 0.8), WARM_DIM if lit else HOLE, turn=a)
            if row % 2 == 0:
                mb.beam((c * r, s * r, z - 0.75), (c * (r + 1.2), s * (r + 1.2), z - 0.7), 0.16, POLE)
    mb.box((0, 6.75, 1.5), (2.2, 0.8, 3.4), WARM)
    # Low yard wall
    for k in range(20):
        a = 2 * math.pi * k / 20
        if abs(a - math.pi / 2) > 0.3:
            mb.box((13 * math.cos(a), 13 * math.sin(a), 0.3), (0.8, 4.2, 3.2), parts.shade(MUD, 0.8 + 0.1 * (k % 3)), turn=a)
    mb.bake_occlusion(strength=0.45, rays=20, reach=4.0)
    return mb


def granary():
    """Seven beehive grain domes round a threshing floor."""
    mb = MeshBuilder()
    floor = [mb.vert(8 * math.cos(2 * math.pi * k / 16), 8 + 8 * math.sin(2 * math.pi * k / 16), 0.25) for k in range(16)]
    mb.face(floor, Paint("#c49a5c"))
    spots = ((-20, 2, 6.4, 12.5), (-10, -9, 7.4, 15.5), (5, -12, 8.2, 18), (19, -6, 6.8, 13.5), (24, 7, 5.2, 10), (-24, 14, 4.6, 8.5), (14, -20, 5.4, 11))
    for n, (x, y, r, h) in enumerate(spots):
        shape = [(r, -2), (r, h * 0.12), (r * 0.94, h * 0.35), (r * 0.76, h * 0.62), (r * 0.44, h * 0.86), (r * 0.12, h * 0.98)]
        parts.lathe(mb, (x, y, 0), shape, 14, lambda i, n=n: parts.shade((MUD, MUD_PALE)[n % 2], 0.84 + 0.07 * i))
        for ring, f in ((0.36, 0.95), (0.6, 0.79)):
            for k in range(10):
                a = 2 * math.pi * k / 10
                mb.box((x + r * f * math.cos(a), y + r * f * math.sin(a), h * ring), (1.1, 0.2, 0.2), POLE, turn=a)
        a = math.atan2(8 - y, -x)
        c, s = math.cos(a), math.sin(a)
        mb.box((x + c * r * 0.97, y + s * r * 0.97, 1.4), (0.7, 1.7, 3.0), WARM, turn=a)
        parts.lathe(mb, (x, y, h * 0.97), [(0.5, 0), (0.35, 1.3), (0.05, 1.9)], 6, Paint("#e0b050", glow=0.4))
    # Spice drying on the threshing floor
    for k, colour in enumerate(SPICES):
        a = 0.6 + k * 1.2
        parts.lathe(mb, (4.6 * math.cos(a), 8 + 4.6 * math.sin(a), 0.2), [(1.9, 0), (0.05, 1.6)], 9, parts.shade(colour, 0.95))
    mb.box((0, 8, 2.4), (0.25, 0.25, 5.0), POLE)
    mb.box((0, 8, 5.1), (0.9, 0.9, 1.1), parts.LANTERN, skip_bottom=False)
    mb.bake_occlusion(strength=0.45, rays=20, reach=4.0)
    return mb


def mud_block(mb, x, y, w, d, h, tone, rng, lit=0.6):
    mb.box((x, y, h / 2 - 1), (w, d, h + 2), parts.shade(MUD, tone), taper=(0.94, 0.94), top=parts.shade(MUD_PALE, tone * 0.85))
    for a, b, l, t in ((0, d / 2, w, 0.4), (0, -d / 2, w, 0.4), (w / 2, 0, 0.4, d), (-w / 2, 0, 0.4, d)):
        mb.box((x + a * 0.92, y + b * 0.92, h + 0.3), (l * 0.94, t * 0.94, 0.7), parts.shade(MUD_PALE, tone))
    for s in (-1, 1):
        for k in range(int(w / 2.4)):
            px = x - w / 2 + 1.5 + k * 2.4
            mb.beam((px, y + s * d * 0.45, h - 0.7), (px, y + s * (d * 0.5 + 0.7), h - 0.7), 0.2, POLE)
            if rng.random() < lit:
                mb.box((px, y + s * d * 0.487, h * 0.55), (0.8, 0.25, 1.1), rng.choice((WARM, WARM_DIM)))


def mud_house():
    mb = MeshBuilder()
    rng = random.Random(3)
    mud_block(mb, -2.5, 0, 9, 8, 4.4, 1.0, rng)
    mud_block(mb, 4.2, -1, 6.5, 6.5, 7.2, 0.9, rng, 0.7)
    mb.box((-3.4, 3.95, 1.2), (1.3, 0.3, 2.5), Paint("#2f6b74"))
    for k in range(4):
        a, b = -6.6 + k * 1.5, -5.1 + k * 1.5
        tone = Paint("#c0432a") if k % 2 else Paint("#e2c48c")
        mb.box(((a + b) / 2, 5.5, 2.9), (1.5, 3.1, 0.12), tone, skip_bottom=False)
    for x in (-6.4, -0.8):
        mb.box((x, 6.9, 1.2), (0.16, 0.16, 3.4), POLE)
    mb.box((-3.6, 6.6, 2.4), (0.45, 0.45, 0.6), parts.LANTERN, skip_bottom=False)
    mb.bake_occlusion(strength=0.5, rays=16, reach=3.0)
    return mb


def mud_tower():
    """Fortified tower house with pegs and small high windows."""
    mb = MeshBuilder()
    rng = random.Random(8)
    mb.box((0, 0, 7.5), (8, 8, 19), parts.shade(MUD, 0.95), taper=(0.72, 0.72))
    for sx in (-1, 1):
        for sy in (-1, 1):
            mb.box((sx * 2.7, sy * 2.7, 17.8), (1.0, 1.0, 2.0), Paint(MUD_PALE), taper=(0.4, 0.4))
    for turn in range(4):
        side = MeshBuilder()
        for row, z in enumerate((4.0, 9.0, 14.0)):
            y = 4 - (z + 2) / 19 * 1.12
            for x in (-1.2, 1.2):
                side.beam((x, y - 0.3, z), (x, y + 0.7, z), 0.2, POLE)
            if row and rng.random() < 0.8:
                side.box((rng.choice((-0.8, 0.8)), y, z + 1.1), (0.7, 0.3, 1.2), WARM)
        mb.add(side, turn=turn * math.pi / 2)
    mb.box((0, 3.9, 1.3), (1.5, 0.4, 2.6), WARM_DIM)
    mb.bake_occlusion(strength=0.4, rays=16, reach=4.0)
    return mb


def well():
    """Village well with a tiled canopy and a lantern over the water."""
    mb = MeshBuilder()
    parts.lathe(mb, (0, 0, 0), [(2.2, -1), (2.0, 1.1)], 12, Paint(MUD_PALE), cap=False)
    mb.cylinder_z((0, 0, 0.9), 1.75, 0.15, 12, Paint("#2d6a72"), top=Paint("#3f98a0", glow=0.35))
    for sx in (-1, 1):
        for sy in (-1, 1):
            mb.box((sx * 2.4, sy * 2.4, 1.6), (0.3, 0.3, 4.6), POLE)
    parts.lathe(mb, (0, 0, 3.8), [(4.3, 0), (4.3, 0.2), (0.05, 2.4)], 4, Paint("#2f6b74"), smooth=False, turn=math.pi / 4)
    mb.box((0, 0, 3.0), (0.6, 0.6, 0.8), parts.LANTERN, skip_bottom=False)
    return mb


def palm():
    mb = MeshBuilder()
    rng = random.Random(4)
    pts = [(0, 0, -1.5), (0.3, 0, 3), (0.9, 0, 6.5), (1.8, 0, 9.5)]
    for a, b in zip(pts, pts[1:]):
        mb.beam(a, b, 0.55 - pts.index(a) * 0.08, Paint("#6b5136"))
    for k in range(9):
        a = 2 * math.pi * k / 9 + rng.uniform(-0.2, 0.2)
        c, s, r = math.cos(a), math.sin(a), rng.uniform(3.4, 4.3)
        w = 0.55
        root = (1.8, 0, 9.5)
        mid = [(1.8 + c * r * 0.5 + s * e, s * r * 0.5 - c * e, 10.3) for e in (-w, w)]
        tip = (1.8 + c * r, s * r, 8.2 + rng.uniform(-0.6, 0.6))
        tone = parts.shade("#55703a", rng.uniform(0.8, 1.1))
        for f in ((root, mid[0], mid[1]), (mid[0], tip, mid[1])):
            parts.leaf(mb, f, tone)
    return mb


def field(seed, crop, leaf):
    """Eight rows of one spice, 26 x 20 m, with a few flowers above the leaves."""
    rng = random.Random(seed)
    mb = MeshBuilder()
    for k in range(8):
        y = -8.75 + k * 2.5
        n = 2
        for j in range(n):
            if rng.random() < 0.03:
                continue
            x, h = -13 + 26 * (j + 0.5) / n, rng.uniform(0.75, 1.1)
            mb.box((x, y, h / 2 - 0.6), (26 / n, 1.5, h + 1.2), parts.shade(leaf, rng.uniform(0.8, 1.1)),
                   top=parts.shade(crop, rng.uniform(0.8, 1.1)), taper=(0.99, 0.6))
    return mb


def field_saffron():
    return field(1, "#c07a26", "#5a5a2c")


def field_violet():
    return field(2, "#65447a", "#48563a")


def field_paprika():
    return field(3, "#a83c26", "#4c5a30")


def market():
    """Night market: striped stalls round heaps of spice."""
    mb = MeshBuilder()
    for n, (x, y) in enumerate(((-8, 0), (0, 0), (8, 0), (-4, -8), (4, -8))):
        for sx in (-2.6, 2.6):
            for sy in (-2, 2):
                mb.box((x + sx, y + sy, 0.9), (0.16, 0.16, 3.8), POLE)
        for k in range(5):
            mb.box((x - 2.4 + k * 1.2, y, 2.95), (1.2, 4.8, 0.14), Paint(SPICES[n]) if k % 2 == 0 else Paint("#d8c49a"), skip_bottom=False)
        mb.box((x, y + 0.6, 0.45), (4.8, 2.4, 0.9), POLE)
        for k in range(4):
            parts.lathe(mb, (x - 1.8 + k * 1.2, y + 0.7, 0.9), [(0.55, 0), (0.05, 0.7)], 6, Paint(SPICES[(n + k) % 5]))
        mb.box((x, y + 1.9, 2.55), (0.4, 0.4, 0.5), parts.LANTERN, skip_bottom=False)
    return mb


def lantern():
    return parts.lamp_post(height=3.2)


PIECES = {
    "dovecote": (dovecote, 15), "granary": (granary, 31), "mud_house": (mud_house, 9), "mud_tower": (mud_tower, 6),
    "well": (well, 3.6), "palm": (palm, 2.6), "field_saffron": (field_saffron, 15.5), "field_violet": (field_violet, 15.5),
    "field_paprika": (field_paprika, 15.5), "market": (market, 13), "lantern": (lantern, 0.6),
}


def ground_height(b, x, z, clear, h):
    # Nearly flat, with long dunes on the horizon
    h += parts.ramp(14, 60, clear) * 1.6 * (parts.noise(x, z, 120, 3) - 0.4)
    if not parts.inside(b, x, z):
        h += parts.ramp(110, 250, clear) * 24 * parts.noise(x, z, 90, 5)
    return h


def ground_colour(b, x, z, colour):
    # Dust, pale in drifts
    return parts.mix(colour, (0.52, 0.38, 0.24), 0.5 * parts.ramp(0.55, 0.85, parts.noise(x, z, 70, 8)))


def extras(b):
    t = b.t
    spun = lambda x, z: parts.facing_road(b, x, z)
    parts.scatter(b, ["market"], 3, 70, flat=1.0, near=(4, 25), turn=spun, scale=(1.0, 1.0))
    # Fields in blocks that share one direction, like land split between families
    lo, hi = t.xz.min(0) - 150, t.xz.max(0) + 150
    crops = ("field_saffron", "field_violet", "field_paprika")
    c, s = math.cos(0.45), math.sin(0.45)
    reach, count = 700, 0
    spots = []
    for i in range(-reach // 29, reach // 29):
        for j in range(-reach // 23, reach // 23):
            u, v = i * 29.0, j * 23.0
            cx, cz = t.xz.mean(0)
            spots.append((cx + u * c - v * s, cz + u * s + v * c, i, j))
    spots.sort(key=lambda p: t.nearest(p[0], p[1])[1])
    for x, z, i, j in spots:
        if count >= 160 or not (lo[0] < x < hi[0] and lo[1] < z < hi[1]):
            continue
        plot = parts.noise(i * 10, j * 10, 32, 2)
        if parts.noise(i * 10, j * 10, 25, 9) < 0.30 or not field_fits(b, x, z):
            continue
        b.fields = getattr(b, "fields", [])
        b.fields.append((x, z))
        b.places.setdefault(crops[(plot > 0.40) + (plot > 0.58)], []).append(
            [round(float(q), 3) for q in (x, b.ground_at(x, z) - 0.05, z, -0.45, 1.0)])
        count += 1
    b.taken += [(x + a * c, z + a * s, 10.5) for x, z in b.fields for a in (-7, 7)]
    parts.scatter(b, ["mud_house", "mud_house", "mud_tower"], 44, 71, flat=1.8, near=(2.5, 60), scale=(0.9, 1.15), turn=spun)
    parts.scatter(b, ["well"], 12, 72, flat=1.2, near=(2, 30))
    parts.scatter(b, ["palm"], 110, 73, near=(1.5, 60), scale=(0.8, 1.3))
    parts.scatter(b, ["lantern"], 40, 74, near=(1.2, 6))


def field_fits(b, x, z):
    c, s = math.cos(0.45), math.sin(0.45)
    for u in (-13, 0, 13):
        for v in (-9.5, 9.5):
            px, pz = x + u * c - v * s, z + u * s + v * c
            if not b.clear(px, pz, 1.0, 3):
                return False
    return b.clear(x, z, 8, 0)
