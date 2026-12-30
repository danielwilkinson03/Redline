"""Lantern Row: a dense old city, all tiered roofs, shopfronts and strings of paper lanterns."""
import math
import random

from rl_mesh import MeshBuilder, Paint
from rl_shapes import block, hip_roof, line_road, scatter, wall_lights

PLASTER = Paint("#5b4048")
PLASTER_WARM = Paint("#6e4c44")
TIMBER = Paint("#33212b")
TILE = Paint("#3d2c46")
TILE_RED = Paint("#6b2c2c")
STONE = Paint("#4b4350")
RED = Paint("#e8452f", glow=0.9)
AMBER = Paint("#ffb347", glow=0.9)
CREAM = Paint("#f7e3b5", glow=0.8)
SHOP = Paint("#ffb347", glow=0.55)

VERGE = "#2f2a36"
GROUND = ("#1d1424", "#4a3348")
WATER = False
FILLER_COUNT = 0        # extras scatters its own, on level ground


def lantern(mb, x, y, z, paint, size=0.8):
    """Paper lantern hanging with its middle at z."""
    mb.cylinder_z((x, y, z - size * 0.7), size * 0.35, size * 0.7, 5, paint, top_radius=size * 0.62)
    mb.cylinder_z((x, y, z), size * 0.62, size * 0.7, 5, paint, top_radius=size * 0.35)


def shopfront(mb, x, y, w, paint=SHOP):
    mb.box((x, y + 0.08, 1.7), (w, 0.16, 2.4), paint)
    mb.box((x, y + 0.9, 3.4), (w + 0.8, 2.0, 0.22), TILE_RED, skip_bottom=False)


def tiers(mb, x, y, w, d, floors, wall, roof, rng, floor_h=3.8):
    """A house with a skirt of tiles over each floor and a hipped roof."""
    z = 0.0
    for k in range(floors):
        block(mb, x, y, w, d, floor_h, wall, z=z, footing=0 if k else 5)
        wall_lights(mb, x, y, w, d, z + 0.9, z + floor_h - 0.4, 5, 1, rng, 0.55 if k else 0.0)
        z += floor_h
        if k < floors - 1:
            hip_roof(mb, x, y, z - 0.35, w, d, 0.9, roof, flare=1.1, top=0.95)
            w, d = w * 0.9, d * 0.9
    hip_roof(mb, x, y, z, w, d, 3.4, roof, flare=1.5, top=0.3)
    return z + 3.4


def town_house():
    rng = random.Random(21)
    mb = MeshBuilder()
    tiers(mb, 0, 0, 13, 11, 3, PLASTER, TILE, rng)
    shopfront(mb, 0, 5.5, 9)
    for x in (-5.2, 5.2):
        lantern(mb, x, 6.5, 2.7, RED)
    mb.bake_occlusion(strength=0.5, rays=16, reach=4.0)
    return mb


def shop_row():
    """Four narrow houses side by side, each a different height."""
    rng = random.Random(22)
    mb = MeshBuilder()
    for k, (floors, wall, roof) in enumerate(((2, PLASTER_WARM, TILE), (3, PLASTER, TILE_RED),
                                              (2, PLASTER, TILE), (4, PLASTER_WARM, TILE))):
        x = (k - 1.5) * 8.6
        tiers(mb, x, 0, 7.6, 10, floors, wall, roof, rng, 3.5)
        shopfront(mb, x, 5.0, 5.4, SHOP if k % 2 else CREAM)
        lantern(mb, x + 3.6, 6.2, 2.6, AMBER if k % 2 else RED)
    mb.bake_occlusion(strength=0.5, rays=12, reach=4.0)
    return mb


def tea_house():
    """Eight-sided pavilion of three shrinking floors."""
    mb = MeshBuilder()
    mb.cylinder_z((0, 0, -4), 7.4, 4.8, 8, STONE)
    z, r = 0.8, 5.6
    for k in range(3):
        mb.cylinder_z((0, 0, z), r, 3.6, 8, SHOP if k == 0 else TIMBER)
        mb.cylinder_z((0, 0, z + 1.0), r + 0.06, 1.5, 8, AMBER)
        for a in range(8):
            t = a * math.pi / 4
            mb.box((r * 1.03 * math.cos(t), r * 1.03 * math.sin(t), z + 1.8), (0.5, 0.5, 3.6), TILE_RED, turn=t)
        mb.cylinder_z((0, 0, z + 3.4), r + 1.9, 1.5, 8, TILE, top_radius=r * 0.7)
        z, r = z + 4.6, r * 0.76
    mb.cylinder_z((0, 0, z - 0.2), r + 1.0, 3.2, 8, TILE_RED, top_radius=0.1)
    for a in range(8):
        t = a * math.pi / 4 + math.pi / 8
        lantern(mb, 6.9 * math.cos(t), 6.9 * math.sin(t), 3.0, RED, 0.7)
    mb.bake_occlusion(strength=0.45, rays=16, reach=3.0)
    return mb


def clock_tower():
    """The city's clock: four lit faces over a tiered roof, 44 m tall."""
    rng = random.Random(23)
    mb = MeshBuilder()
    block(mb, 0, 0, 20, 20, 5, STONE, top=TILE)
    hip_roof(mb, 0, 0, 5, 20, 20, 2.2, TILE, flare=1.6, top=0.7)
    mb.box((0, 0, 17), (10, 10, 22), PLASTER, taper=(0.88, 0.88))
    wall_lights(mb, 0, 0, 9.9, 9.9, 9, 20, 3, 3, rng, 0.6)
    hip_roof(mb, 0, 0, 22.4, 9, 9, 1.4, TILE_RED, flare=1.6, top=0.95)
    mb.box((0, 0, 29.4), (10.4, 10.4, 11.4), TIMBER)
    for k in range(4):
        face = MeshBuilder()
        ring = [face.vert(4.3 * math.cos(a * math.pi / 12), 5.3, 29.4 + 4.3 * math.sin(a * math.pi / 12))
                for a in range(24)]
        face.face(ring[::-1], CREAM)
        for a in range(12):
            t = a * math.pi / 6
            face.box((3.7 * math.cos(t), 5.36, 29.4 + 3.7 * math.sin(t)), (0.35, 0.08, 0.35), TIMBER, skip_bottom=False)
        face.beam((0, 5.42, 29.4), (1.5, 5.42, 31.4), 0.42, TIMBER, height=0.1)
        face.beam((0, 5.42, 29.4), (-1.6, 5.42, 32.2), 0.3, TIMBER, height=0.1)
        face.box((0, 5.35, 34.6), (10, 0.25, 0.35), RED, skip_bottom=False)
        mb.add(face, turn=k * math.pi / 2)
        t = k * math.pi / 2 + math.pi / 4
        lantern(mb, 9.4 * math.cos(t), 9.4 * math.sin(t), 33.6, RED, 1.6)
    hip_roof(mb, 0, 0, 35.1, 10.4, 10.4, 6.4, TILE, flare=2.2, top=0.12)
    mb.cylinder_z((0, 0, 41.4), 0.5, 3.0, 6, AMBER, top_radius=0.05)
    mb.bake_occlusion(strength=0.4, rays=16, reach=4.0)
    return mb


def night_market():
    """Rows of glowing stalls under one long striped canopy, 48 x 26 m."""
    rng = random.Random(24)
    mb = MeshBuilder()
    mb.box((0, 0, -1.9), (50, 28, 4), STONE)
    stripes = 16
    w = 48 / stripes
    for k in range(stripes):
        x0 = -24 + k * w
        paint = Paint("#c43a2a", glow=0.38) if k % 2 else Paint("#f0d49a", glow=0.38)
        # Three swags across the depth
        for b in range(3):
            y0, y1 = -13 + b * 26 / 3, -13 + (b + 1) * 26 / 3
            ym = (y0 + y1) / 2
            for (ya, za), (yb, zb) in (((y0, 6.0), (ym, 8.8)), ((ym, 8.8), (y1, 6.0))):
                q = [mb.vert(x0, ya, za), mb.vert(x0 + w, ya, za), mb.vert(x0 + w, yb, zb), mb.vert(x0, yb, zb)]
                mb.face(q, paint)
                mb.face([mb.vert(*mb.verts[v]) for v in q[::-1]], paint)
    for x in range(-24, 25, 12):
        for b in range(4):
            mb.box((x, -13 + b * 26 / 3, 3.0), (0.4, 0.4, 6.0), TIMBER)
    goods = [Paint(c, glow=0.5) for c in ("#ffb347", "#ff7a3c", "#f7e3b5", "#5fd0b8", "#e85a7a")]
    for x in range(-21, 22, 6):
        for y in (-8.7, 0, 8.7):
            mb.box((x, y, 0.8), (4.2, 2.2, 1.4), TIMBER)
            mb.box((x, y, 1.65), (3.8, 1.8, 0.3), rng.choice(goods))
    for k in range(17):
        for y in (-13.6, 13.6):
            lantern(mb, -24 + k * 3, y, 5.2, (RED, AMBER, CREAM)[k % 3], 0.75)
    return mb


STRING_W = 60.0


def lantern_string():
    """Lanterns on a wire, 60 m long. Everything hangs at least 9 m up, over the road."""
    mb = MeshBuilder()
    count, last = 16, None
    for k in range(count + 1):
        f = k / count
        x, z = (f - 0.5) * STRING_W, 10.6 + 3.0 * (2 * f - 1) ** 2
        if last:
            mb.beam(last, (x, 0, z), 0.09, TIMBER)
        if 0 < k < count:
            lantern(mb, x, 0, z - 0.75, (RED, AMBER, RED, CREAM)[k % 4], 0.95)
        last = (x, 0, z)
    return mb


def lantern_pole():
    mb = MeshBuilder()
    mb.box((0, 0, 4.4), (0.5, 0.5, 18.4), TIMBER, taper=(0.7, 0.7))
    mb.box((0, 0, 0.5), (1.3, 1.3, 1.0), STONE)
    lantern(mb, 0, 0.9, 6.0, AMBER, 1.0)
    return mb


PIECES = {
    "town_house": (town_house, 9.5), "shop_row": (shop_row, 18.5), "tea_house": (tea_house, 8.5),
    "clock_tower": (clock_tower, 15), "night_market": (night_market, 28),
    "lantern_string": (lantern_string, 1), "lantern_pole": (lantern_pole, 1.5),
}
LIT = ("town_house", "shop_row", "tea_house", "clock_tower", "night_market")
LANDMARKS = {"Clock tower": "clock_tower", "Night market canopy": "night_market"}


def extras(b):
    """Streets of shopfronts, with lantern strings hung over the straights from poles behind the barriers."""
    t = b.t
    gap = 46.0
    for k in range(int(t.length / gap)):
        i = t.at(20 + k * gap)
        if t.pit_gap(i) is not None or abs(t.curve[i]) > 0.004:
            continue
        left, right = -t.wall[0][i] - 2.4, t.wall[1][i] + 2.4
        ends = [t.point(i, left), t.point(i, right)]
        if any(abs(b.t.nearest(p[0], p[2])[1] - abs(lat)) > 1.0 for p, lat in zip(ends, (left, right))):
            continue
        # The wire is scaled to the gap, and lifted so that shrinking it doesn't lower it
        scale = (right - left) / STRING_W
        middle = t.point(i, (left + right) / 2, 13.6 * (1 - scale))
        b.place("lantern_string", middle, t.fwd[i], scale=scale)
        for p, way in zip(ends, (1, -1)):
            b.place("lantern_pole", p, t.right[i] * way)
    line_road(b, [("shop_row", 35, 12, 1), ("town_house", 16, 14, 2)], setback=5.5, space=1.5)
    scatter(b, [("town_house", 7), ("shop_row", 1), ("tea_house", 1)], 40)
