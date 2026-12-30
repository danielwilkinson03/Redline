"""Thimble Ring: a tight lap wrapped round a hilltop mill village, every window lit."""
import math
import random

import numpy as np

from build_scenery import WARM, WARM_DIM, windows
from rl_mesh import MeshBuilder, Paint
from tracks import parts

VERGE = "#332c33"
GROUND = ("#221f22", "#4d4c40")
FILLER_COUNT = 0
LANDMARKS = {"Mill chimney": "mill", "Water wheel": "water_wheel"}
LIT = ("mill", "water_wheel", "cottage_a", "cottage_b", "terrace", "inn", "clock_tower", "street_lamp")

BRICK = "#7d4636"
STONE = "#7b7264"
SLATE = "#3d3f4a"
TILE = "#7a4232"
CREAM = "#a3957c"


def mill():
    """The spinning mill: five floors of lit windows and a 52 m chimney banded in light."""
    mb = MeshBuilder()
    rng = random.Random(4)
    w, d, h = 44.0, 15.0, 19.0
    mb.box((-4, 0, h / 2 - 1), (w, d, h + 2), Paint(BRICK), top=Paint(SLATE))
    mb.box((-4, 0, h + 0.4), (w + 0.8, d + 0.8, 0.8), Paint(STONE), top=Paint(SLATE))
    for face in (1, -1):
        windows(mb, -25, 17, face * d / 2, 1.0, h - 0.5, 14, 5, rng, 0.8, face)
    for k in range(3):
        parts.gable(mb, (-18 + k * 14, 0, h + 0.8 - 0), (13.4, d, 0.4), 4.0, Paint(BRICK), Paint(SLATE), eaves=0.3)
    # Stair tower with a water tank
    mb.box((20.5, 1, 13), (7, 8, 28), Paint(BRICK), top=Paint(SLATE))
    for z in (4, 9, 14, 19, 24):
        mb.box((20.5, 5.06, z), (2.0, 0.14, 2.4), WARM)
    parts.lathe(mb, (20.5, 1, 27), [(2.9, 0), (2.9, 3.2), (0.2, 5.0)], 10, Paint("#4f6f66"))
    # Engine house and the chimney
    parts.gable(mb, (12, -13, 0), (15, 10, 7), 4, Paint(BRICK), Paint(SLATE))
    mb.box((25, -13, 1.6), (7, 7, 5.2), Paint(STONE))
    prof = [(2.9, 3), (2.6, 14), (2.25, 28), (1.95, 42), (1.8, 48), (2.5, 50), (2.5, 52), (2.1, 52.4)]
    parts.lathe(mb, (25, -13, 0), prof, 12, lambda i: Paint(STONE) if i in (4, 5) else parts.shade(BRICK, 0.9 + 0.05 * i))
    for z, r in ((16, 2.68), (30, 2.33), (44, 2.02)):
        parts.lathe(mb, (25, -13, z), [(r, 0), (r, 0.7)], 12, WARM, cap=False)
    mb.box((25, -13, 52.8), (0.9, 0.9, 0.9), Paint("#ff3b30", glow=1.0))
    # Yard wall, gate lamps and wool bales
    for x in (-26, 14):
        mb.box((x - 1, 13, 0.4), (17, 0.7, 3.2), Paint(STONE))
    for x in (-16, 4):
        mb.box((x, 13, 2.0), (0.9, 0.9, 6), Paint(STONE))
        mb.box((x, 13, 5.5), (0.7, 0.7, 0.9), parts.LANTERN, skip_bottom=False)
    for k in range(6):
        mb.box((-10 + (k % 3) * 2.4, 10.4 - (k // 3) * 1.8, 0.7), (1.9, 1.4, 1.5), Paint("#b9ab8c"))
    mb.bake_occlusion(strength=0.45, rays=20, reach=5.0)
    return mb


def water_wheel():
    """Stone watermill with a 13 m wheel, its race and a pond."""
    mb = MeshBuilder()
    rng = random.Random(6)
    parts.gable(mb, (6, 0, 0), (20, 12, 9.5), 6.5, Paint(STONE), Paint(TILE))
    for face in (1, -1):
        windows(mb, -3, 15, face * 6, 1.0, 9, 6, 3, rng, 0.75, face)
    parts.gable(mb, (20, 1, 0), (9, 9, 5), 4, Paint(CREAM), Paint(TILE))
    windows(mb, 16.5, 23.5, 5.5, 1.0, 4.8, 3, 1, rng, 1.0)
    parts.chimney(mb, (13, 0, 14), 4.4, Paint(STONE), 1.2)
    # The wheel, facing the road
    wood, dark = Paint("#6d4a30"), Paint("#3b2a1e")
    cx, cy, cz, r = -11.0, 3.0, 6.2, 6.6
    n = 20
    for y in (cy - 1.3, cy + 1.3):
        rings = [[mb.vert(cx + rr * math.cos(2 * math.pi * k / n), yy, cz + rr * math.sin(2 * math.pi * k / n)) for k in range(n)]
                 for rr, yy in ((r, y - 0.2), (r, y + 0.2), (r * 0.86, y + 0.2), (r * 0.86, y - 0.2))]
        for a in range(4):
            mb.bridge(rings[(a + 1) % 4], rings[a], wood)
        for k in range(8):
            a = 2 * math.pi * k / 8
            mb.beam((cx, y, cz), (cx + r * 0.9 * math.cos(a), y, cz + r * 0.9 * math.sin(a)), 0.36, dark)
    for k in range(n):
        a = 2 * math.pi * k / n
        c, s = math.cos(a), math.sin(a)
        mb.beam((cx + c * r * 0.93, cy - 1.3, cz + s * r * 0.93), (cx + c * r * 0.93, cy + 1.3, cz + s * r * 0.93), 0.8, wood, height=0.25)
    mb.beam((cx, cy - 3, cz), (cx, cy + 3, cz), 0.9, dark)
    # Launder bringing water over the top, and the splash
    water = Paint("#8fc9c4", glow=0.4)
    mb.box((-19, cy, 13.4), (16, 2.6, 0.8), dark, skip_bottom=False)
    mb.box((-19, cy, 13.85), (15.8, 2.0, 0.14), water)
    for x in (-25, -19):
        mb.box((x, cy, 6), (0.6, 2.2, 14.4), dark)
    for k in range(3):
        y = cy - 0.8 + k * 0.7
        mb.face([mb.vert(-17.9, y + 0.6, 0), mb.vert(-17.9, y, 0), mb.vert(-17.2, y, 13), mb.vert(-17.2, y + 0.6, 13)][::-1], water)
        mb.face([mb.vert(-17.95, y + 0.6, 0), mb.vert(-17.95, y, 0), mb.vert(-17.25, y, 13), mb.vert(-17.25, y + 0.6, 13)], water)
    pond = [mb.vert(-14 + 12 * math.cos(2 * math.pi * k / 16), 8 + 6.5 * math.sin(2 * math.pi * k / 16), 0.3) for k in range(16)]
    mb.face(pond, Paint("#2f6a70", glow=0.22))
    for k in range(18):
        a = 2 * math.pi * k / 18
        parts.blob(mb, (-14 + 12.3 * math.cos(a), 8 + 6.8 * math.sin(a), 0.1), (1.3, 1.0, 0.8), "#6a645a", rng, 6, 2, 0.2)
    for x, y in ((2, 9), (12, 9)):
        mb.add(parts.lamp_post(height=3.4), offset=(x, y, 0))
    mb.bake_occlusion(strength=0.45, rays=20, reach=4.0)
    return mb


def cottage_a():
    return parts.cottage(1, CREAM, TILE, size=(10, 7.5, 5.0), rise=4.0, lit=0.75)


def cottage_b():
    return parts.cottage(5, STONE, SLATE, size=(12.5, 8, 5.2), rise=4.4, lit=0.7)


def terrace():
    """Four mill workers' houses in a row, each a step out of line with the next."""
    mb = MeshBuilder()
    rng = random.Random(9)
    for k in range(4):
        x, wall = -10.5 + k * 7.0, (BRICK, CREAM, BRICK, STONE)[k]
        lift = 0.5 * (k % 2)
        parts.gable(mb, (x, 0, 0), (7.0, 8, 5.4 + lift), 3.6, Paint(wall), Paint((SLATE, SLATE, TILE, SLATE)[k]), eaves=0.35)
        for face in (1, -1):
            windows(mb, x - 3.0, x + 3.0, face * 4, 0.8, 5.4, 2, 2, rng, 0.75, face)
        mb.box((x + 0.1, 4.06, 1.1), (1.1, 0.12, 2.2), Paint(("#2f5a58", "#7a2f2a", "#3a4a6a", "#5a5230")[k]))
        parts.chimney(mb, (x + 3.2, -0.6, 7.2), 3.0, Paint(BRICK), 1.0)
    mb.bake_occlusion(strength=0.45, rays=16, reach=3.0)
    return mb


def inn():
    """The village inn, with lanterns strung over its yard."""
    mb = MeshBuilder()
    rng = random.Random(2)
    parts.gable(mb, (0, 0, 0), (17, 10, 7.4), 5.4, Paint(CREAM), Paint(TILE), eaves=0.9)
    parts.gable(mb, (0, 4.5, 0), (7, 7, 6.2), 4.2, Paint(CREAM), Paint(TILE), turn=math.pi / 2)
    for x in (-7.6, -4.2, 4.2, 7.6):
        mb.box((x, 5.06, 3.6), (0.35, 0.16, 7.2), Paint("#3a2a20"))
    for face in (1, -1):
        windows(mb, -8, 8, face * 5, 1.0, 7.0, 6, 2, rng, 0.9, face)
    for x in (-1.6, 1.6):
        mb.box((x, 8.06, 4.6), (1.4, 0.14, 1.6), WARM)
    mb.box((0, 8.1, 1.3), (1.8, 0.2, 2.6), WARM_DIM)
    for x in (-8, 8):
        parts.chimney(mb, (x * 0.8, -1, 10.5), 4.0, Paint(BRICK), 1.2)
        mb.box((x, 14, 1.4), (0.2, 0.2, 6.2), Paint("#3a2a20"))
    for k in range(9):
        x = -7 + k * 1.75
        parts.glow_dot(mb, (x, 14, 4.3 - 0.9 * (1 - ((k - 4) / 4) ** 2)), 0.34, parts.LANTERN)
    for x in (-5, 0, 5):
        mb.box((x, 11.6, 0.55), (2.6, 1.4, 0.9), Paint("#5a4030"))
    mb.bake_occlusion(strength=0.45, rays=16, reach=3.0)
    return mb


def clock_tower():
    mb = MeshBuilder()
    mb.box((0, 0, 1), (9, 9, 6), Paint(STONE), taper=(0.92, 0.92))
    mb.box((0, 0, 12), (6, 6, 18), Paint(STONE), taper=(0.92, 0.92))
    mb.box((0, 0, 21.3), (6.8, 6.8, 0.7), Paint(CREAM), skip_bottom=False)
    parts.lathe(mb, (0, 0, 21.6), [(3.9, 0), (2.2, 3.0), (0.1, 8.0)], 4, Paint("#4f6f66"), smooth=False, turn=math.pi / 4)
    for turn in range(4):
        side = MeshBuilder()
        n = 12
        face = [side.vert(1.9 * math.cos(-2 * math.pi * k / n), 2.92, 18 + 1.9 * math.sin(-2 * math.pi * k / n)) for k in range(n)]
        side.face(face, Paint("#ffe6b0", glow=0.9))
        side.beam((0, 2.98, 18), (0, 2.98, 19.5), 0.22, Paint("#241d1a"))
        side.beam((0, 2.98, 18), (-0.95, 2.98, 18.5), 0.26, Paint("#241d1a"))
        side.box((0, 2.95, 11), (0.8, 0.2, 2.6), WARM_DIM)
        mb.add(side, turn=turn * math.pi / 2)
    mb.box((0, 4.35, 1.4), (1.8, 0.3, 3.2), WARM)
    mb.bake_occlusion(strength=0.4, rays=16, reach=4.0)
    return mb


def street_lamp():
    return parts.lamp_post(height=4.4)


def garden_tree():
    return parts.broadleaf(4, "#4b5c38", height=10, spread=4.4, lumps=3, segments=6, rings=2)


def orchard():
    mb = MeshBuilder()
    for k in range(6):
        mb.add(parts.broadleaf(k, "#55613a", height=6.5, spread=3.0, lumps=2, segments=5, rings=2),
               offset=(-7 + (k % 3) * 7, -3.5 + (k // 3) * 7, 0), turn=k)
    return mb


PIECES = {
    "mill": (mill, 33), "water_wheel": (water_wheel, 27), "cottage_a": (cottage_a, 6.6), "cottage_b": (cottage_b, 7.8),
    "terrace": (terrace, 14.5), "inn": (inn, 14.5), "clock_tower": (clock_tower, 6.5), "street_lamp": (street_lamp, 0.6),
    "garden_tree": (garden_tree, 4.2), "orchard": (orchard, 11),
}


def ground_height(b, x, z, clear, h):
    if parts.inside(b, x, z):
        # The village climbs to its square
        return h + 11 * parts.ramp(10, 85, clear)
    # and the hill falls away outside, down to rolling farmland
    fall = 16 * parts.ramp(45, 210, clear) - 5 * parts.ramp(20, 120, clear) * parts.noise(x, z, 80, 5)
    for px, pz, r in b.landmark_spots:
        fall *= parts.ramp(r, r + 60, math.hypot(x - px, z - pz))
    return h - fall


def ground_colour(b, x, z, colour):
    if parts.inside(b, x, z):
        # Cobbles
        return parts.mix(colour, (0.36, 0.31, 0.29), 0.65)
    return parts.mix(colour, (0.23, 0.28, 0.17), 0.6 * parts.ramp(0.35, 0.7, parts.noise(x, z, 55, 6)))


def extras(b):
    t = b.t
    rng = random.Random(8)
    spun = lambda x, z: parts.facing_road(b, x, z)
    # The square, at the highest open spot inside the lap
    best = max(((x, z) for x in range(-300, 300, 12) for z in range(10, 300, 12) if parts.inside(b, x, z) and b.clear(x, z, 9, 4)),
               key=lambda p: b.ground_at(*p))
    b.put("clock_tower", *best, turn=spun(*best))
    for k in range(8):
        a = 2 * math.pi * k / 8
        x, z = best[0] + 12 * math.cos(a), best[1] + 12 * math.sin(a)
        if b.clear(x, z, 0.6, 2):
            b.put("street_lamp", x, z)
    # Streets: rows of houses that follow the road, thinning out with distance
    houses = ("terrace", "cottage_a", "cottage_b", "terrace", "cottage_a", "cottage_b", "terrace", "inn")
    for row, (gap, keep) in enumerate(((3.0, 0.72), (30.0, 0.72), (56.0, 0.7), (84.0, 0.35))):
        for side in (0, 1):
            m = 6.0 * row
            while m < t.length:
                kind = houses[rng.randrange(len(houses))]
                r = b.radius[kind]
                i = t.at(m)
                p = t.point(i, (1 if side else -1) * (t.wall[side][i] + gap + {"terrace": 5, "inn": 15}.get(kind, 5)))
                x, z = float(p[0]), float(p[2])
                if rng.random() < keep and row_fits(b, x, z, kind, i):
                    b.put(kind, x, z, turn=spun(x, z))
                    m += r * 2 + 1
                else:
                    m += 7
    parts.scatter(b, ["street_lamp"], 90, 91, near=(1.2, 60))
    parts.scatter(b, ["garden_tree"], 95, 92, near=(1.2, 70), scale=(0.7, 1.2))
    parts.spread(b, ["orchard"], 16, 93, gap=35, where=lambda x, z: not parts.inside(b, x, z))
    # Garden and field walls outside the village
    mb = MeshBuilder()
    lo, hi = t.xz.min(0) - 160, t.xz.max(0) + 160
    k = 0
    for f in range(7):
        x = lo[0] + (hi[0] - lo[0]) * (f + 0.5) / 7
        z = lo[1] + (hi[1] - lo[1]) * (f + 0.5) / 7
        for line in ([(x, lo[1]), (x + 30, (lo[1] + hi[1]) / 2), (x - 10, hi[1])], [(lo[0], z), ((lo[0] + hi[0]) / 2, z - 25), (hi[0], z + 15)]):
            k += 1
            parts.wall_line(b, mb, line, Paint(STONE), width=0.9, height=1.3, gaps=0.05, seed=k, keep=30.0)
    b.finish(mb, "field_walls", "rl_prop")


def row_fits(b, x, z, kind, i):
    """Long houses are checked at both ends, so a row can stand close to the barrier."""
    d = b.t.fwd[i][[0, 2]]
    half, deep = {"terrace": (10.5, 4.6), "inn": (6, 8)}.get(kind, (2.5, 5.2))
    ahead = (-1 if (np.array([x, z]) - b.t.xz[i]) @ b.t.right[i][[0, 2]] > 0 else 1) * b.t.right[i][[0, 2]]
    reach = 14 if kind == "inn" else 4
    here = b.ground_at(x, z)
    for a in (-half, 0, half):
        if not b.clear(x + d[0] * a, z + d[1] * a, deep, 1.5):
            return False
        # Foundations go 2 m down, the inn's yard less
        for f, limit in ((0, 1.6), (-4, 1.6), (reach, 1.0 if kind == "inn" else 1.6)):
            if here - b.ground_at(x + d[0] * a + ahead[0] * f, z + d[1] * a + ahead[1] * f) > limit:
                return False
    return True
