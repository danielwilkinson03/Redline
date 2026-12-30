"""Harrow Stone: a bowl on an open moor, cut up by dry stone walls and watched over by standing stones."""
import math
import random

from build_scenery import WARM
from rl_mesh import MeshBuilder, Paint
from tracks import parts

VERGE = "#2f3530"
GROUND = ("#1c241c", "#4c5640")
FILLER_COUNT = 0
LANDMARKS = {"Hilltop cairn": "cairn", "Ruined sheepfold": "sheepfold"}
LIT = ("cairn", "sheepfold", "croft")

STONES = [Paint(c) for c in ("#65675f", "#585b55", "#706e5e", "#4d514e")]
FIRE = Paint("#ff9a3c", glow=1.0)
EMBER = Paint("#ffd27a", glow=1.0)


def cairn():
    """A beacon cairn: a stepped cone of moor stone with a fire burning on top."""
    mb = MeshBuilder()
    rng = random.Random(2)
    r, z = 9.0, -2.0
    while r > 2.0:
        h = rng.uniform(1.5, 1.9)
        n = max(7, int(r * 2.1))
        for k in range(n):
            a = 2 * math.pi * (k + 0.5 * (int(z) % 2)) / n
            size = 2 * math.pi * r / n
            mb.box((r * math.cos(a), r * math.sin(a), z + h / 2), (1.7, size * rng.uniform(0.86, 1.02), h * rng.uniform(0.9, 1.1)),
                   rng.choice(STONES), turn=a, taper=(0.84, 0.92))
        z += h
        r -= 1.15
    mb.cylinder_z((0, 0, z - 3.0), r + 1.0, 3.2, 8, STONES[3])
    parts.lathe(mb, (0, 0, z), [(1.7, 0), (2.3, 1.1)], 8, Paint("#2b2a28"), smooth=False)
    for k, (s, h) in enumerate(((1.7, 3.4), (1.1, 4.8), (0.8, 3.9))):
        a = k * 2.1
        parts.lathe(mb, (0.6 * math.cos(a) * (k > 0), 0.6 * math.sin(a) * (k > 0), z + 0.6), [(s * 0.8, 0), (s, h * 0.3), (0.05, h)], 5,
                    EMBER if k == 1 else FIRE, smooth=False)
    # Steps up the front, and a ring of smaller stones
    for k in range(5):
        mb.box((0, 9.8 - k * 0.9, k * 0.8 - 0.4), (3.0, 1.1, 1.6), STONES[1])
    for k in range(8):
        a = 2 * math.pi * k / 8 + 0.39
        mb.box((15 * math.cos(a), 15 * math.sin(a), -0.7), (1.2, 0.8, 6.2), rng.choice(STONES), turn=a, taper=(0.7, 0.6))
    mb.bake_occlusion(strength=0.55, rays=20, reach=3.5)
    return mb


def sheepfold():
    """Round stone pens with the roof long gone, still used on lambing nights."""
    mb = MeshBuilder()
    rng = random.Random(5)
    for cx, cy, r, gap in ((0, 0, 13, 1.57), (-17, 5, 8, 0.4), (15, 9, 6.5, 2.4)):
        n = int(r * 2.6)
        for k in range(n):
            a = 2 * math.pi * k / n
            if abs((a - gap + math.pi) % (2 * math.pi) - math.pi) < 2.0 / r:
                continue
            fallen = rng.random() < 0.18
            h = rng.uniform(0.7, 1.3) if fallen else rng.uniform(2.0, 2.7)
            mb.box((cx + r * math.cos(a), cy + r * math.sin(a), h / 2 - 1.1), (1.1, 2 * math.pi * r / n * 1.04, h + 2.2),
                   rng.choice(STONES), turn=a, taper=(0.75, 1.0))
    # What is left of the shepherd's bothy: two gables and a lit doorway
    mb.box((-2, -7, 1.4), (9, 0.9, 4.8), STONES[1])
    for s in (-1, 1):
        x = -2 + s * 4.5
        q = [(x, -7, -1), (x, 0, -1), (x, 0, 3.2), (x, -3.5, 6.4), (x, -7, 3.2)]
        a = [mb.vert(px + 0.45, py, pz) for px, py, pz in q]
        b = [mb.vert(px - 0.45, py, pz) for px, py, pz in q]
        mb.face(a, STONES[0])
        mb.face(b[::-1], STONES[0])
        mb.bridge(b, a, STONES[2])
    mb.box((-2, -3.5, 0.3), (1.6, 1.6, 0.6), Paint("#2b2a28"))
    parts.lathe(mb, (-2, -3.5, 0.6), [(0.7, 0), (0.9, 0.5), (0.05, 2.2)], 5, FIRE, smooth=False)
    mb.box((2.0, 13.0, 2.6), (0.2, 0.2, 5.4), Paint("#3a2f26"))
    mb.box((2.0, 13.0, 5.4), (0.7, 0.7, 0.8), parts.LANTERN, skip_bottom=False)
    for k in range(9):
        a, r = rng.uniform(0, 6.28), rng.uniform(4, 10)
        mb.add(sheep(), offset=(r * math.cos(a) * 0.8 + 2, abs(r * math.sin(a)) * 0.8 + 0.5, 0), turn=rng.uniform(0, 6.28))
    mb.bake_occlusion(strength=0.5, rays=20, reach=3.0)
    return mb


def sheep():
    mb = MeshBuilder()
    rng = random.Random(1)
    parts.blob(mb, (0, 0, 0.85), (0.48, 0.75, 0.48), "#b9b7a8", rng, 6, 2, 0.08)
    mb.box((0, 0.88, 1.02), (0.3, 0.46, 0.36), Paint("#26241f"), skip_bottom=False)
    for x in (-0.24, 0.24):
        for y in (-0.4, 0.4):
            mb.box((x, y, 0.2), (0.11, 0.11, 0.6), Paint("#26241f"))
    return mb


def flock():
    mb = MeshBuilder()
    rng = random.Random(17)
    for _ in range(6):
        mb.add(sheep(), offset=(rng.uniform(-4.5, 4.5), rng.uniform(-4.5, 4.5), 0), turn=rng.uniform(0, 6.28))
    return mb


def standing_stone():
    mb = MeshBuilder()
    rng = random.Random(8)
    lo = [(-1.0, -0.5), (1.0, -0.6), (1.1, 0.5), (-0.9, 0.6)]
    rings = [[mb.vert(x * s + rng.uniform(-0.12, 0.12) + lean, y * s + rng.uniform(-0.1, 0.1), z) for x, y in lo]
             for z, s, lean in ((-1.5, 1.1, 0), (2.4, 1.0, 0.1), (4.6, 0.82, 0.3), (5.6, 0.45, 0.45))]
    for k in range(3):
        mb.bridge(rings[k], rings[k + 1], STONES[k % 2])
    mb.face(rings[-1], STONES[2])
    return mb


def croft():
    return parts.cottage(6, "#8b897b", "#4a4a45", size=(13, 7, 3.6), rise=3.4, lit=0.8, rows=1)


def thorn():
    """A hawthorn bent flat by the wind. All of them lean the same way."""
    mb = MeshBuilder()
    rng = random.Random(3)
    mb.beam((0, 0, -1.0), (0.5, 0, 1.8), 0.5, parts.BARK)
    mb.beam((0.5, 0, 1.8), (2.2, 0.2, 3.4), 0.34, parts.BARK)
    parts.blob(mb, (2.6, 0.1, 3.9), (2.9, 1.8, 1.1), "#43503a", rng, 7, 2, 0.2)
    parts.blob(mb, (4.6, 0.3, 4.4), (2.0, 1.3, 0.8), "#4c5940", rng, 6, 2, 0.2)
    return mb


def gorse():
    mb = MeshBuilder()
    rng = random.Random(7)
    for x, y, r in ((0, 0, 1.6), (1.5, 0.7, 1.1), (-1.2, 1.0, 1.0)):
        parts.blob(mb, (x, y, r * 0.4), (r, r, r * 0.8), "#4d5a34", rng, 6, 2, 0.2)
        for _ in range(5):
            a, t = rng.uniform(0, 6.28), rng.uniform(0.3, 1.0)
            mb.box((x + r * 0.85 * math.cos(a) * math.cos(t), y + r * 0.85 * math.sin(a) * math.cos(t), r * 0.4 + r * 0.72 * math.sin(t)),
                   (0.34, 0.34, 0.26), Paint("#d8b83e"))
    return mb


def rocks():
    return parts.boulders(4, "#53554f", 2.0, 4)


def heather():
    mb = MeshBuilder()
    rng = random.Random(9)
    for k in range(4):
        parts.blob(mb, (rng.uniform(-2.2, 2.2), rng.uniform(-2.2, 2.2), 0.05), (1.4, 1.1, 0.6), ("#523a4c", "#453644")[k % 2], rng, 6, 2, 0.2)
    return mb


PIECES = {
    "cairn": (cairn, 17), "sheepfold": (sheepfold, 25), "flock": (flock, 6), "standing_stone": (standing_stone, 1.8),
    "croft": (croft, 8.5), "thorn": (thorn, 3.6), "gorse": (gorse, 2.6), "rocks": (rocks, 3.2), "heather": (heather, 3.0),
}


def ground_height(b, x, z, clear, h):
    away = parts.ramp(10, 60, clear)
    h += away * 9 * (parts.noise(x, z, 95, 2) - 0.4)
    # The rim of the bowl
    if not parts.inside(b, x, z):
        h += 34 * parts.ramp(35, 230, clear)
    # The cairn stands on its own hill
    cx, cz, r = b.landmark_spots[0]
    d = math.hypot(x - cx, z - cz)
    return h + 9 * (1 - parts.ramp(r, r + 40, d)) * parts.ramp(1, 16, clear)


def ground_colour(b, x, z, colour):
    colour = parts.mix(colour, (0.27, 0.19, 0.26), 0.6 * parts.ramp(0.52, 0.8, parts.noise(x, z, 60, 4)))
    return parts.mix(colour, (0.36, 0.35, 0.26), 0.4 * parts.ramp(0.6, 0.85, parts.noise(x, z, 34, 9)))


def extras(b):
    t = b.t
    # Stone circle on the infield
    cx, cz = -230.0, -20.0
    for k in range(11):
        a = 2 * math.pi * k / 11
        x, z = cx + 17 * math.cos(a), cz + 17 * math.sin(a)
        if b.clear(x, z, 1.8, 4):
            b.put("standing_stone", x, z, facing=(cx - x, 0, cz - z), scale=1.0 + 0.25 * (k % 3))
    spun = lambda x, z: parts.facing_road(b, x, z)
    parts.scatter(b, ["croft"], 9, 41, flat=2.5, near=(5, 60), scale=(0.95, 1.1), turn=spun)
    # Field walls: long lines over the moor, a little crooked and broken in places
    lo, hi = t.xz.min(0) - 170, t.xz.max(0) + 170
    rng = random.Random(3)
    mb = MeshBuilder()
    lines = []
    x = lo[0]
    while x < hi[0]:
        lines.append([(x + 26 * math.sin(k * 1.1 + x), lo[1] + (hi[1] - lo[1]) * k / 9) for k in range(10)])
        x += rng.uniform(75, 115)
    z = lo[1]
    while z < hi[1]:
        lines.append([(lo[0] + (hi[0] - lo[0]) * k / 11, z + 22 * math.sin(k * 0.9 + z)) for k in range(12)])
        z += rng.uniform(80, 120)
    for k, line in enumerate(lines):
        parts.wall_line(b, mb, line, STONES[k % 3], width=1.0, height=1.5, gaps=0.07, seed=k)
    b.finish(mb, "field_walls", "rl_prop")
    parts.scatter(b, ["flock"], 26, 42, flat=1.2, near=(3, 60))
    parts.scatter(b, ["thorn"], 60, 43, near=(2, 60), settle=True, turn=lambda x, z: 0.5, scale=(0.8, 1.7))
    parts.scatter(b, ["gorse", "heather", "heather", "rocks"], 230, 44, near=(1.2, 50), scale=(0.8, 1.7), settle=True)
    parts.spread(b, ["rocks", "standing_stone", "thorn"], 60, 45, scale=(1.2, 2.4), gap=30, settle=True)
