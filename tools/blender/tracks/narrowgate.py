"""Narrowgate: a hill town of pale stone, closed in by its old wall."""
import math
import random

import numpy as np

from rl_mesh import MeshBuilder, Paint
from rl_shapes import block, crenels, FOOTING, gable_roof, hip_roof, hull, line_road, scatter, wall_lights

STONE = Paint("#a08d6c")
STONE_LIGHT = Paint("#c0ab84")
STONE_DARK = Paint("#6b5f50")
TILE = Paint("#7d4336")
TILE_OLD = Paint("#6a4a40")
WOOD = Paint("#3b2f2c")
LAMP = Paint("#ffcf86", glow=0.9)
WASH = Paint("#e3d5b0", glow=0.35)      # stone lit from below
BANNER = Paint("#c8403c", glow=0.45)
RED = Paint("#ff3b30", glow=1.0)

VERGE = "#403c38"
GROUND = ("#2b2724", "#6d6150")
WATER = False
FILLER_COUNT = 0        # extras scatters its own, on level ground


def stone_house():
    rng = random.Random(31)
    mb = MeshBuilder()
    block(mb, 0, 0, 12, 9, 6.6, STONE)
    gable_roof(mb, 0, 0, 6.6, 12, 9, 3.4, TILE, STONE)
    block(mb, 5, -5.5, 6, 6, 4.4, STONE_LIGHT)
    gable_roof(mb, 5, -5.5, 4.4, 6, 6, 2.4, TILE_OLD, STONE_LIGHT, along="y")
    mb.box((-3.6, -1.5, 9.4), (1.1, 1.1, 3.4), STONE_DARK)
    wall_lights(mb, 0, 0, 12, 9, 0.8, 6.0, 4, 2, rng, 0.5)
    mb.box((0, 4.55, 1.3), (1.5, 0.14, 2.6), WOOD)
    mb.box((1.4, 4.8, 2.9), (0.4, 0.4, 0.6), LAMP, skip_bottom=False)
    mb.bake_occlusion(strength=0.5, rays=16, reach=4.0)
    return mb


def lane_houses():
    """A crooked row of tall, narrow houses."""
    rng = random.Random(32)
    mb = MeshBuilder()
    x = -15.0
    for w, h, push, wall, roof in ((6.4, 9.5, 0, STONE, TILE), (7.4, 7.4, 0.8, STONE_LIGHT, TILE_OLD),
                                   (5.6, 11, -0.5, STONE_LIGHT, TILE), (6.6, 8.4, 0.5, STONE, TILE_OLD),
                                   (4.8, 6.4, 0, STONE_LIGHT, TILE)):
        cx = x + w / 2
        block(mb, cx, push, w, 9, h, wall)
        gable_roof(mb, cx, push, h, w, 9, w * 0.42, roof, wall, eaves=0.35, along="y")
        wall_lights(mb, cx, push, w, 9, 3.2, h - 0.3, 2, 2, rng, 0.55, sides=3)
        mb.box((cx, push + 4.55, 1.3), (1.4, 0.14, 2.6), LAMP if w < 6 else WOOD)
        x += w
    mb.bake_occlusion(strength=0.5, rays=16, reach=4.0)
    return mb


def chapel():
    mb = MeshBuilder()
    block(mb, 0, -3, 8, 15, 7, STONE_LIGHT)
    gable_roof(mb, 0, -3, 7, 8, 15, 4.4, TILE_OLD, STONE_LIGHT, along="y")
    block(mb, 0, 6.2, 5, 5, 13, STONE)
    hip_roof(mb, 0, 6.2, 13, 5, 5, 6, TILE, flare=0.5, top=0.05)
    for s in (-1, 1):
        for y in (-8, -4, 0):
            mb.box((s * 4.03, y, 4), (0.12, 1.1, 3.4), LAMP)
    mb.box((0, 8.75, 1.6), (1.8, 0.14, 3.2), LAMP)
    mb.cylinder_x((0, 8.72, 9.6), 1.1, 0.1, 10, LAMP, LAMP)
    mb.bake_occlusion(strength=0.45, rays=16, reach=4.0)
    return mb


def battlement_box(mb, x, y, w, d, h, wall, z=0.0, footing=FOOTING):
    block(mb, x, y, w, d, h, wall, top=STONE_DARK, z=z, footing=footing)
    for k in range(4):
        side = MeshBuilder()
        across, out = (w, d) if k % 2 == 0 else (d, w)
        crenels(side, -across / 2, across / 2, out / 2 - 0.35, z + h, 0.7, wall)
        side.box((0, out / 2 + 0.05, z + h - 1.0), (across + 0.3, 0.3, 0.35), WASH, skip_bottom=False)
        mb.add(side, (x, y, 0), turn=k * math.pi / 2)


def castle_keep():
    """Keep, corner turrets and a walled yard, washed with light. 42 m to the banner."""
    rng = random.Random(33)
    mb = MeshBuilder()
    mb.cylinder_z((0, 0, -6), 34, 9, 18, STONE_DARK, top_radius=27)
    z = 3.0
    for k in range(4):
        side = MeshBuilder()
        if k == 0:      # gatehouse, facing the track
            for s in (-1, 1):
                battlement_box(side, s * 5.4, 19, 5, 6, 11, STONE, z=z, footing=3)
            side.box((0, 19, z + 7.5), (6, 4, 4), STONE)
            side.box((0, 21.1, z + 2.6), (5, 0.16, 5.2), LAMP)
            for s in (-1, 1):
                side.box((s * 12.6, 18, z + 3), (10, 2, 6), STONE)
                crenels(side, s * 12.6 - 5, s * 12.6 + 5, 18.6, z + 6, 0.6, STONE)
        else:
            side.box((0, 18, z + 3), (35, 2, 6), STONE)
            crenels(side, -17, 17, 18.6, z + 6, 0.6, STONE)
        side.cylinder_z((18, 18, 0), 3.4, z + 9, 10, STONE_LIGHT)
        side.cylinder_z((18, 18, z + 9), 4.2, 4.6, 10, TILE, top_radius=0.1)
        side.cylinder_z((18, 18, z + 7.6), 3.55, 0.4, 10, WASH)
        mb.add(side, turn=k * math.pi / 2)
    battlement_box(mb, 0, -3, 17, 17, 23, STONE_LIGHT, z=z, footing=0)
    wall_lights(mb, 0, -3, 17, 17, z + 5, z + 20, 4, 3, rng, 0.5)
    for sx in (-1, 1):
        for sy in (-1, 1):
            x, y = sx * 8.5, -3 + sy * 8.5
            mb.cylinder_z((x, y, z), 2.6, 28, 10, STONE)
            mb.cylinder_z((x, y, z + 26.4), 2.75, 0.5, 10, WASH)
            mb.cylinder_z((x, y, z + 28), 3.3, 6, 10, TILE, top_radius=0.1)
    for s in (-1, 1):
        mb.box((s * 4.4, 5.6, z + 13), (2.2, 0.16, 9), BANNER, skip_bottom=False)
    mb.box((0, -3, z + 29), (0.3, 0.3, 12), WOOD)
    mb.box((2.2, -3, z + 33.6), (4.2, 0.12, 2.4), BANNER, skip_bottom=False)
    mb.bake_occlusion(strength=0.45, rays=16, reach=5.0)
    return mb


def bell_tower():
    """Slim tower with an open, glowing belfry, 41 m tall."""
    mb = MeshBuilder()
    block(mb, 0, 0, 11, 11, 4, STONE_DARK)
    mb.box((0, 0, 14.5), (7.6, 7.6, 21), STONE_LIGHT)
    for z in (10, 17, 24.6):
        mb.box((0, 0, z), (8.3, 8.3, 0.6), STONE, skip_bottom=False)
    for k in range(4):
        side = MeshBuilder()
        for z in (7, 13.4, 20.6):
            side.box((0, 3.86, z), (0.9, 0.12, 2.4), LAMP)
        side.box((3.2, 3.2, 28.2), (1.2, 1.2, 6.6), STONE_LIGHT)
        side.box((0, 3.2, 31.0), (6.4, 1.0, 1.0), STONE_LIGHT, skip_bottom=False)
        side.box((0, 3.75, 25.2), (6.4, 0.12, 0.3), LAMP)
        mb.add(side, turn=k * math.pi / 2)
    mb.box((0, 0, 28), (3.6, 3.6, 5.8), Paint("#ffcf86", glow=0.6))
    mb.cylinder_z((0, 0, 26.6), 2.6, 3.4, 12, Paint("#6b5a2e"), top_radius=1.0)
    hip_roof(mb, 0, 0, 31.6, 7.6, 7.6, 8, TILE, flare=0.9, top=0.04)
    mb.box((0, 0, 40.4), (0.25, 0.25, 2.2), WOOD)
    mb.box((0, 0, 41.6), (0.6, 0.6, 0.6), RED, skip_bottom=False)
    mb.bake_occlusion(strength=0.4, rays=16, reach=4.0)
    return mb


WALL_L = 22.0


def town_wall():
    """One stretch of the wall round the town. Its front, with the lamps, faces inward."""
    mb = MeshBuilder()
    block(mb, 0, 0, WALL_L, 3, 8, STONE, top=STONE_DARK, footing=9)
    crenels(mb, -WALL_L / 2, WALL_L / 2, -1.2, 8, 0.6, STONE_LIGHT)
    mb.box((0, 1.56, 6.9), (WALL_L, 0.12, 0.3), WASH, skip_bottom=False)
    for x in (-5.5, 5.5):
        mb.box((x, 1.7, 3.2), (0.5, 0.4, 0.9), LAMP, skip_bottom=False)
    mb.bake_occlusion(strength=0.4, rays=16, reach=3.0)
    return mb


def wall_tower():
    mb = MeshBuilder()
    mb.cylinder_z((0, 0, -9), 5.0, 21, 12, STONE_LIGHT, top_radius=4.5)
    mb.cylinder_z((0, 0, 10.6), 4.75, 0.5, 12, WASH)
    mb.cylinder_z((0, 0, 12), 5.6, 6.5, 12, TILE, top_radius=0.1)
    for k in range(4):
        t = k * math.pi / 2
        mb.box((4.62 * math.cos(t), 4.62 * math.sin(t), 7), (0.3, 0.8, 2.0), LAMP, turn=t)
    mb.bake_occlusion(strength=0.4, rays=16, reach=3.0)
    return mb


PIECES = {
    "stone_house": (stone_house, 10), "lane_houses": (lane_houses, 17), "chapel": (chapel, 12),
    "castle_keep": (castle_keep, 34), "bell_tower": (bell_tower, 9),
    "town_wall": (town_wall, 6), "wall_tower": (wall_tower, 6),
}
LIT = ("stone_house", "lane_houses", "chapel", "castle_keep", "bell_tower")
LANDMARKS = {"Castle keep": "castle_keep", "Bell tower": "bell_tower"}


def extras(b):
    """Lanes of houses, and the town wall in one closed ring outside the track and its landmarks."""
    line_road(b, [("lane_houses", 32, 11, 2), ("stone_house", 14, 14, 3)], space=2.5, skip=0.12)
    around = []
    for x, z in b.t.xz[::8]:
        around += [(x + 74 * math.cos(a), z + 74 * math.sin(a)) for a in np.arange(0, 6.2, 0.4)]
    for x, z, r in b.taken:
        if r > 8:
            around += [(x + (r + 10) * math.cos(a), z + (r + 10) * math.sin(a)) for a in np.arange(0, 6.2, 0.4)]
    ring = hull(around)
    middle = np.mean(ring, axis=0)
    ends = np.array(ring + ring[:1])
    dist = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(ends, axis=0).T))])
    count = round(dist[-1] / WALL_L)
    marks = np.linspace(0, dist[-1], count + 1)
    corners = np.column_stack([np.interp(marks, dist, ends[:, a]) for a in (0, 1)])
    for k, (p, q) in enumerate(zip(corners, corners[1:])):
        x, z = (p + q) / 2
        along = q - p
        inward = np.array([-along[1], 0, along[0]])
        if inward[[0, 2]] @ (middle - (x, z)) < 0:
            inward = -inward
        b.put("town_wall", x, z, inward)
        if k % 5 == 0:
            b.put("wall_tower", *p, inward)
    scatter(b, [("stone_house", 6), ("lane_houses", 4), ("chapel", 1)], 42)
