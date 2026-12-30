"""Aurel Crown: the final, through a gold-lit hill capital at dusk.

The palace and its dome, a triumphal arch, three giant jewels at the corners
named after them, and streets that ring a plaza with a crown in the middle.
The fields are explained in assets/models/README.md.
"""
import math
import random

import numpy as np

from build_scenery import CONCRETE, WARM, WARM_DIM, windows
from rl_mesh import MeshBuilder, Paint
from rl_shapes import around, dome, hip_roof, ring_flat

STONE = Paint("#a8957f")
STONE_PALE = Paint("#cdbb9d")
STONE_DARK = Paint("#6d5d62")
PLASTER = (Paint("#a98a78"), Paint("#97808a"), Paint("#b39a7c"), Paint("#8a6f78"))
ROOF_PLUM = Paint("#5b3a63")
ROOF_CLAY = Paint("#9a4c40")
GOLD = Paint("#d9ab33")
GOLD_LIT = Paint("#ffcf5a", glow=0.8)
GOLD_SOFT = Paint("#e8a63c", glow=0.45)
LEAF = Paint("#33503f")
LEAF_DARK = Paint("#263f38")
WATER_LIT = Paint("#59b7d8", glow=0.55)

VERGE = "#3c3350"
WATER = False
GROUND = ("#2a2234", "#66506a")
FILLER_COUNT = 0        # extras() places every building, so each can be levelled on its slope
LIT = ("palace", "triumphal_arch", "jewel_ruby", "jewel_diamond", "jewel_amethyst", "crown_plaza", "town_row",
       "town_row_plum", "back_row", "back_row_plum", "basilica")
LANDMARKS = {"Palace dome": "palace", "Triumphal arch": "triumphal_arch"}
HOUSES = (27, 12.5)     # footprint of every row of houses
FOOT = 5.0      # buildings reach this far down, so they can stand on a slope


def _block(mb, centre, size, paint, top=None):
    """A box from below ground up to centre z + height. `size` is (x, y, height)."""
    x, y, z = centre
    mb.box((x, y, z + size[2] / 2), size, paint, top=top)


def palace():
    """64 m wide, with a gold-ribbed dome 47 m up, facing the track over a forecourt."""
    rng = random.Random(12)
    mb = MeshBuilder()
    _block(mb, (0, 0, -FOOT), (66, 38, FOOT + 1.2), STONE_DARK, top=STONE)
    for s in (-1, 1):
        mb.box((0, s * 18.8, 1.3), (66, 0.35, 0.3), GOLD_LIT)
        mb.box((s * 32.8, 0, 1.3), (0.35, 38, 0.3), GOLD_LIT)
    # Wings, end pavilions and the middle block
    for s in (-1, 1):
        _block(mb, (s * 18, -4, 1.2), (22, 14, 12), STONE_PALE)
        hip_roof(mb, (s * 18, -4, 13.2), (22, 14), 4.2, ROOF_PLUM, 0.8)
        for face, y in ((1, 3), (-1, -11)):
            windows(mb, s * 18 - 10, s * 18 + 10, y, 2.4, 12.6, 8, 3, rng, 0.85, face)
        _block(mb, (s * 27.5, -2, 1.2), (9, 20, 15), STONE)
        windows(mb, s * 27.5 - 4, s * 27.5 + 4, 8, 2.4, 15.4, 3, 3, rng, 0.9)
        dome(mb, (s * 27.5, -2, 16.2), 4.3, 5.6, 12, GOLD, 4, rib=ROOF_PLUM)
        mb.box((s * 27.5, -2, 22.6), (0.4, 0.4, 2.4), GOLD_LIT)
        mb.box((s * 27.5, -2, 16.3), (9.3, 20.3, 0.3), GOLD_SOFT, top=STONE_DARK)
    _block(mb, (0, -3, 1.2), (22, 22, 17), STONE_PALE, top=STONE)
    windows(mb, -10, 10, 8, 10.5, 17.5, 7, 2, rng, 1.0)
    # Portico
    for k in range(6):
        mb.cylinder_z((-7.5 + k * 3, 11, 1.2), 0.65, 8.6, 8, STONE_PALE)
    mb.box((0, 8.06, 5.0), (16, 0.1, 7.4), GOLD_SOFT)
    mb.box((0, 10.2, 10.3), (18.5, 4.8, 1.0), STONE_PALE, skip_bottom=False)
    front = [mb.vert(9.2, 12.6, 10.8), mb.vert(-9.2, 12.6, 10.8), mb.vert(0, 12.6, 14.4)]
    mb.face(front, STONE)
    back = [mb.vert(9.2, 8, 10.8), mb.vert(-9.2, 8, 10.8), mb.vert(0, 8, 14.4)]
    mb.face((front[0], front[2], back[2], back[0]), ROOF_PLUM)
    mb.face((front[2], front[1], back[1], back[2]), ROOF_PLUM)
    # Drum and dome
    mb.cylinder_z((0, -3, 18.2), 10.6, 1.0, 24, STONE)
    ring_flat(mb, (0, -3, 19.2), 9.6, 10.4, 24, GOLD_LIT)
    mb.cylinder_z((0, -3, 19.2), 8.8, 7.4, 24, STONE_PALE)
    for x, y, a in around(12, 8.85):
        mb.box((x, -3 + y, 22.8), (0.12, 1.6, 4.6), WARM, turn=a)
    ring_flat(mb, (0, -3, 26.4), 8.4, 9.6, 24, GOLD_LIT, 0.4)
    dome(mb, (0, -3, 26.8), 9.2, 11.5, 24, Paint("#e0b23c", glow=0.12), 6, rib=Paint("#7a4f86"))
    mb.cylinder_z((0, -3, 37.8), 1.9, 3.6, 10, WARM)
    dome(mb, (0, -3, 41.4), 2.3, 2.6, 10, GOLD, 3)
    mb.box((0, -3, 45.2), (0.4, 0.4, 3.2), GOLD_LIT)
    mb.box((0, -3, 46.2), (1.8, 0.4, 0.4), GOLD_LIT, skip_bottom=False)
    mb.bake_occlusion(strength=0.45, rays=20, reach=5.0)
    return mb


def triumphal_arch():
    """28 m tall, lit gold inside, on a round plaza."""
    mb = MeshBuilder()
    mb.cylinder_z((0, 0, -FOOT), 19, FOOT + 0.6, 28, STONE_DARK, top=STONE)
    ring_flat(mb, (0, 0, 0.6), 17.4, 18.2, 28, GOLD_LIT)
    for s in (-1, 1):
        _block(mb, (s * 9.2, 0, 0.6), (8.4, 10, 15.4), STONE_PALE)
        for y in (-5.3, 5.3):
            for x in (6.0, 12.4):
                mb.cylinder_z((s * x, y, 0.6), 0.75, 14.2, 8, STONE_PALE)
            mb.box((s * 9.2, y, 8.5), (3.4, 0.3, 6.0), GOLD_SOFT)
        mb.box((s * 4.95, 0, 7.6), (0.12, 8.6, 13.6), GOLD_SOFT)
    # Curve of the opening, as a ring of blocks under the top
    n = 10
    for y, face in ((5, 1), (-5, -1)):
        for k in range(n):
            a, b = math.pi * k / n, math.pi * (k + 1) / n
            p = [(5 * math.cos(a), 13.4 + 5 * math.sin(a)), (5 * math.cos(b), 13.4 + 5 * math.sin(b))]
            q = [mb.vert(p[0][0], y, p[0][1]), mb.vert(p[1][0], y, p[1][1]), mb.vert(p[1][0], y, 19),
                 mb.vert(p[0][0], y, 19)]
            mb.face(q[::-1] if face < 0 else q, STONE_PALE)
    for k in range(n):
        a, b = math.pi * k / n, math.pi * (k + 1) / n
        q = [mb.vert(5 * math.cos(t), y, 13.4 + 5 * math.sin(t)) for t, y in ((a, -5), (b, -5), (b, 5), (a, 5))]
        mb.face(q, GOLD_LIT)
    for s in (-1, 1):
        _block(mb, (s * 9.2, 0, 16), (8.4, 10, 3), STONE_PALE)
    mb.box((0, 0, 19.4), (28.4, 11.8, 0.9), STONE, skip_bottom=False)
    for s in (-1, 1):
        mb.box((0, s * 5.95, 19.4), (28.4, 0.2, 0.3), GOLD_LIT, skip_bottom=False)
    _block(mb, (0, 0, 19.8), (25, 9, 4.6), STONE_PALE, top=STONE)
    for y in (-4.55, 4.55):
        mb.box((0, y, 22), (15, 0.12, 1.8), GOLD_SOFT, skip_bottom=False)
    # Four gold horses' worth of statue, kept to simple shapes
    for x in (-3.6, -1.2, 1.2, 3.6):
        mb.box((x, 1.4, 26.0), (0.9, 3.0, 1.4), GOLD, skip_bottom=False)
        mb.box((x, 3.0, 27.3), (0.6, 0.8, 2.0), GOLD)
        for y in (0.4, 2.4):
            mb.box((x, y, 24.9), (0.6, 0.35, 1.0), GOLD)
    mb.box((0, -1.6, 25.8), (4.0, 2.4, 2.4), GOLD)
    mb.box((0, -1.6, 28.2), (0.9, 0.9, 2.8), GOLD, taper=(0.6, 0.6))
    mb.bake_occlusion(strength=0.5, rays=20, reach=4.0)
    return mb


def _jewel(colour, facets):
    """A cut gem 11 m tall in gold claws, on a stepped plinth."""
    lit, deep = Paint(colour, glow=0.95), Paint(colour, glow=0.45)
    mb = MeshBuilder()
    _block(mb, (0, 0, -FOOT), (13, 13, FOOT + 0.8), STONE_DARK, top=STONE)
    mb.cylinder_z((0, 0, 0.8), 4.6, 1.2, 16, STONE_PALE)
    ring_flat(mb, (0, 0, 0.8), 5.2, 5.7, 16, lit)
    mb.cylinder_z((0, 0, 2.0), 2.6, 5.0, 12, STONE_PALE, top_radius=1.8)
    prof = ((7.4, 0.4), (12.6, 4.4), (15.4, 4.0), (17.6, 2.3))
    rings = [[mb.vert(r * math.cos(2 * math.pi * (k + j / 2) / facets), r * math.sin(2 * math.pi * (k + j / 2) / facets), z)
              for k in range(facets)] for j, (z, r) in enumerate(prof)]
    for lo, hi in zip(rings, rings[1:]):
        for k in range(facets):
            n = (k + 1) % facets
            mb.face((lo[k], lo[n], hi[k]), lit if k % 2 else deep)
            mb.face((lo[n], hi[n], hi[k]), deep if k % 2 else lit)
    mb.face(tuple(rings[-1]), lit)
    for x, y, _ in around(4, 1.0, math.pi / 4):
        mb.beam((x * 1.4, y * 1.4, 7.0), (x * 4.2, y * 4.2, 11.4), 0.5, GOLD)
        mb.beam((x * 4.2, y * 4.2, 11.4), (x * 4.3, y * 4.3, 13.6), 0.5, GOLD)
    return mb


def jewel_ruby():
    return _jewel("#ff4a4f", 8)


def jewel_diamond():
    return _jewel("#cfeaff", 10)


def jewel_amethyst():
    return _jewel("#a766ff", 8)


def crown_plaza():
    """The city's centre: a 26 m wide gold crown standing in a lit fountain."""
    mb = MeshBuilder()
    mb.cylinder_z((0, 0, -FOOT), 24, FOOT + 0.5, 36, STONE_DARK, top=STONE)
    ring_flat(mb, (0, 0, 0.5), 22.4, 23.2, 36, GOLD_LIT)
    mb.cylinder_z((0, 0, 0.5), 18.5, 0.6, 32, STONE_PALE, top=WATER_LIT)
    mb.cylinder_z((0, 0, 1.0), 11.5, 1.0, 24, STONE_DARK, top=STONE)
    n, low, high = 40, 11.0, 13.0
    lo = [mb.vert(low * math.cos(2 * math.pi * k / n), low * math.sin(2 * math.pi * k / n), 2.0) for k in range(n)]
    hi, ins = [], []
    for k in range(n):
        a = 2 * math.pi * k / n
        point = abs((k % 5) - 2.5) / 2.5        # eight points
        z = 7.0 + 6.5 * point
        r = low + (high - low) * z / 13.5
        hi.append(mb.vert(r * math.cos(a), r * math.sin(a), z))
        ins.append(mb.vert((r - 0.7) * math.cos(a), (r - 0.7) * math.sin(a), z))
    floor = [mb.vert((low - 0.7) * math.cos(2 * math.pi * k / n), (low - 0.7) * math.sin(2 * math.pi * k / n), 2.0)
             for k in range(n)]
    gold = Paint("#e8b93f", glow=0.35)
    mb.bridge(lo, hi, gold)
    mb.bridge(hi, ins, GOLD_LIT)
    mb.bridge(ins, floor, GOLD_SOFT)
    for z, r in ((2.0, 11.1), (5.6, 11.7)):
        ring_flat(mb, (0, 0, z), r - 0.2, r + 0.5, n, GOLD_LIT, 0.6)
    gems = (Paint("#ff4a4f", glow=1.0), Paint("#7fd8ff", glow=1.0), Paint("#a766ff", glow=1.0))
    for k, (x, y, a) in enumerate(around(8, 13.0)):
        dome(mb, (x, y, 13.4), 0.95, 1.6, 8, gems[k % 3], 3)
    for k, (x, y, a) in enumerate(around(16, 11.75, math.pi / 16)):
        mb.box((x, y, 4.1), (0.6, 1.5, 1.6), gems[k % 3], turn=a, skip_bottom=False)
    for x, y, _ in around(6, 5.5):
        mb.cylinder_z((x, y, 2.0), 0.3, 4.6, 6, WATER_LIT, top_radius=0.08)
    mb.cylinder_z((0, 0, 2.0), 0.7, 9.5, 8, WATER_LIT, top_radius=0.12)
    return mb


def _door(mb, x, half, y, paint):
    mb.face([mb.vert(x + half, y, 0.5), mb.vert(x - half, y, 0.5), mb.vert(x - half, y, 2.9), mb.vert(x + half, y, 2.9)],
            paint)


def _row(roofs, seed, widths=(5.4, 6.0, 4.8, 5.8, 5.0), front=0.62, back=0.3):
    """Joined town houses, 27 x 12 m, lit front and back."""
    rng = random.Random(seed)
    mb = MeshBuilder()
    x = -13.5
    for k, w in enumerate(widths):
        h = rng.uniform(9.5, 15.5)
        d = rng.uniform(10.5, 12.5)
        c = x + w / 2
        _block(mb, (c, 0, -FOOT), (w, d, FOOT + h), PLASTER[(k + seed) % 4])
        hip_roof(mb, (c, 0, h), (w, d), rng.uniform(3.0, 4.4), roofs[k % len(roofs)], 0.15, 0.25)
        rows = 2 if h < 12 else 3
        windows(mb, x + 0.4, x + w - 0.4, d / 2, 3.6, h - 0.6, 2, rows, rng, front)
        windows(mb, x + 0.4, x + w - 0.4, -d / 2, 3.6, h - 0.6, 2, rows, rng, back, -1)
        _door(mb, c, w * 0.3, d / 2 + 0.05, WARM if k % 2 else WARM_DIM)
        if k == 1:
            mb.box((c + w * 0.25, -d * 0.2, h + 2.8), (0.9, 0.9, 3.2), STONE_DARK)
        x += w
    mb.bake_occlusion(strength=0.45, rays=16, reach=4.0)
    return mb


CLAY_ROOFS = (ROOF_CLAY, Paint("#87453e"), Paint("#a65a48"))
PLUM_ROOFS = (ROOF_PLUM, Paint("#6b4470"), Paint("#4d3560"))


def town_row():
    return _row(CLAY_ROOFS, 1)


def town_row_plum():
    return _row(PLUM_ROOFS, 2)


def back_row():
    """Plainer houses for streets farther from the road."""
    return _row(CLAY_ROOFS, 3, (9, 9.4, 8.6), 0.45, 0.2)


def back_row_plum():
    return _row(PLUM_ROOFS, 4, (8.6, 9, 9.4), 0.45, 0.2)


def basilica():
    """Twin-towered church, 38 m long, with a gold spire on each tower."""
    mb = MeshBuilder()
    _block(mb, (0, -4, -FOOT), (13, 30, FOOT + 13), STONE)
    for s in (-1, 1):
        slope = [mb.vert(s * 7.2, 11.2, 12.8), mb.vert(s * 7.2, -19.2, 12.8), mb.vert(0, -19.2, 19), mb.vert(0, 11.2, 19)]
        mb.face(slope if s < 0 else slope[::-1], ROOF_PLUM)
        _block(mb, (s * 5.6, 12, -FOOT), (6, 6, FOOT + 22), STONE_PALE)
        mb.cylinder_z((s * 5.6, 12, 22), 3.4, 11, 8, GOLD, top_radius=0.1)
        mb.box((s * 5.6, 15.05, 18), (2.2, 0.1, 4.4), WARM)
        mb.box((s * 5.6, 12, 22.1), (6.4, 6.4, 0.35), GOLD_SOFT, top=STONE_DARK)
        for k in range(5):
            mb.box((s * 6.55, -16 + k * 5.4, 7.2), (0.1, 1.7, 6.0), WARM_DIM)
    for y, up in ((-19, False), (11, True)):
        g = [mb.vert(6.5, y, 13), mb.vert(-6.5, y, 13), mb.vert(0, y, 18.8)]
        mb.face(g if up else g[::-1], STONE)
    mb.box((0, 11.05, 4), (3.6, 0.2, 7), WARM)
    ring = [(1.7 * math.cos(2 * math.pi * k / 12), 1.7 * math.sin(2 * math.pi * k / 12)) for k in range(12)]
    mb.face([mb.vert(-a, 11.12, 12.4 + b) for a, b in ring], Paint("#ff7a6b", glow=0.9))
    mb.bake_occlusion(strength=0.45, rays=16, reach=4.0)
    return mb


def _cypress(mb, x, y, h):
    mb.cylinder_z((x, y, -1), h * 0.09, 1 + h * 0.3, 5, LEAF_DARK, top_radius=h * 0.14)
    mb.cylinder_z((x, y, h * 0.3), h * 0.14, h * 0.7, 5, LEAF, top_radius=0.05)


def cypresses():
    """A small garden: a ring of cypresses round a lamp."""
    mb = MeshBuilder()
    for k, (x, y, _) in enumerate(around(7, 6.5)):
        _cypress(mb, x, y, 8.5 + (k * 5 % 4))
    mb.cylinder_z((0, 0, -FOOT), 3.0, FOOT + 0.5, 10, STONE_DARK, top=STONE)
    mb.cylinder_z((0, 0, 0.5), 0.25, 4.0, 6, CONCRETE)
    mb.box((0, 0, 4.9), (0.9, 0.9, 0.9), GOLD_LIT, skip_bottom=False)
    return mb


def avenue_tree():
    """One cypress and a street lamp, for lining roads."""
    mb = MeshBuilder()
    _cypress(mb, -1.0, 0, 7.5)
    mb.cylinder_z((1.2, 0, -1), 0.16, 5.4, 3, CONCRETE)
    mb.box((1.2, 0, 4.7), (0.7, 0.7, 0.7), GOLD_LIT)
    return mb


def far_land():
    """Flat dark country reaching to the horizon from one edge of the modelled ground."""
    mb = MeshBuilder()
    mb.face([mb.vert(x, y, 0) for x, y in ((-3000, -2400), (3000, -2400), (3000, 0), (-3000, 0))],
            Paint((0.073, 0.091, 0.084)))
    return mb


PIECES = {
    "palace": (palace, 36), "triumphal_arch": (triumphal_arch, 20), "jewel_ruby": (jewel_ruby, 9.5),
    "jewel_diamond": (jewel_diamond, 9.5), "jewel_amethyst": (jewel_amethyst, 9.5),
    "crown_plaza": (crown_plaza, 25), "town_row": (town_row, 15), "town_row_plum": (town_row_plum, 15),
    "back_row": (back_row, 15), "back_row_plum": (back_row_plum, 15),
    "basilica": (basilica, 20), "cypresses": (cypresses, 9), "avenue_tree": (avenue_tree, 1.6),
    "far_land": (far_land, 0),
}


def _inside(b, x, z):
    """Is this point within the lap?"""
    odd = False
    ring = b.t.xz[::4]
    for (x0, z0), (x1, z1) in zip(ring, [*ring[1:], ring[0]]):
        if (z0 > z) != (z1 > z) and x < (x1 - x0) * (z - z0) / (z1 - z0) + x0:
            odd = not odd
    return odd


def ground_height(builder, x, z, clear, h):
    """The city climbs away from the lap on every side but the south, where the plain opens."""
    # Level ground for the palace and the arch
    near = min((math.hypot(x - u, z - v) - r for u, v, r in builder.landmark_spots), default=99)
    clear = min(clear, 24 + max(0.0, near - 8) * 1.5)
    if clear < 24 or _inside(builder, x, z):
        return h
    t = min(1.0, (clear - 24) / 150) * min(1.0, max(0.0, (245 - clear) / 60))     # level again at the far edge
    north = min(1.0, max(0.0, (60 - z) / 240))
    swell = 0.7 + 0.3 * math.sin(x / 61 + 0.8) * math.cos(z / 77)
    return h + 34 * north * swell * t * t * (3 - 2 * t)


def ground_colour(builder, x, z, colour):
    """Pale paving round the crown and the palace, gardens where the city thins out."""
    colour = np.array(colour)
    paved = 0.0
    for kind, reach in (("crown_plaza", 48), ("palace", 46), ("triumphal_arch", 30)):
        for px, _, pz, *_ in builder.places.get(kind, ()):
            paved = max(paved, 1.0 - math.hypot(px - x, pz - z) / (reach * 1.6))
    i, d = builder.t.nearest(x, z)
    green = 0.0 if _inside(builder, x, z) else min(1.0, max(0.0, (d - 60) / 130))
    colour = colour * (1 - green * 0.30, 1 + green * 0.10, 1 - green * 0.28)
    return colour * (1 + 0.55 * paved, 1 + 0.55 * paved, 1 + 0.25 * paved)


def _beside(b, metres, sign, past):
    """A point `past` metres beyond the barrier, and the way back to the road."""
    i = b.t.at(metres)
    return b.t.point(i, sign * (b.t.wall[(sign + 1) // 2][i] + past)), b.t.right[i] * -sign


def _stand(b, kind, x, z, facing, size):
    """Put a building down with its floor near the highest ground under it, unless the slope is too steep."""
    f = np.array([facing[0], facing[2]]) / math.hypot(facing[0], facing[2])
    side = np.array([-f[1], f[0]])
    ground = [b.ground_at(*(np.array([x, z]) + side * size[0] * u + f * size[1] * v))
              for u in (-0.5, -0.25, 0, 0.25, 0.5) for v in (-0.5, 0, 0.5)]
    y = max(ground) - 0.3
    if y - min(ground) > FOOT - 0.3:
        return False
    b.place(kind, (x, y, z), facing)
    return True


def _raise_landmarks(b):
    """The builder stands these on the ground at their centre; lift them clear of the slope behind."""
    for kind, size in (("palace", (66, 38)), ("triumphal_arch", (38, 38))):
        for spot in b.places.pop(kind, []):
            x, _, z, yaw, _ = spot
            if not _stand(b, kind, x, z, (-math.sin(yaw), 0, -math.cos(yaw)), size):
                raise SystemExit(f"{kind} stands on too steep a slope")


def _outskirts(b):
    """Scattered houses, churches and gardens around the city."""
    rng = random.Random(2)
    lo, hi = b.t.xz.min(0) - 130, b.t.xz.max(0) + 130
    kinds = ["back_row"] * 6 + ["back_row_plum"] * 6 + ["cypresses"] * 4 + ["basilica"]
    size = {"cypresses": (6, 6), "basilica": (18, 38)}
    placed = 0
    for _ in range(2500):
        if placed == 45:
            break
        x, z, kind = rng.uniform(lo[0], hi[0]), rng.uniform(lo[1], hi[1]), rng.choice(kinds)
        if not b.clear(x, z, PIECES[kind][1], 8):
            continue
        i, _ = b.t.nearest(x, z)
        turn = rng.choice((1, -1))
        way = b.t.right[i] if rng.random() < 0.7 else b.t.fwd[i]
        placed += _stand(b, kind, x, z, way * turn, size.get(kind, HOUSES))


def _horizon(b):
    """Carry the land on past the modelled ground, on all four sides."""
    y = float(b.t.pos[:, 1].min()) - 0.7
    cx, cz = (b.gx[0] + b.gx[-1]) / 2, (b.gz[0] + b.gz[-1]) / 2
    for x, z, facing in ((b.gx[0] + 10, cz, (1, 0, 0)), (b.gx[-1] - 10, cz, (-1, 0, 0)),
                         (cx, b.gz[0] + 10, (0, 0, 1)), (cx, b.gz[-1] - 10, (0, 0, -1))):
        b.place("far_land", (x, y, z), facing)


def _jewels(b):
    """Each stands outside the corner that carries its name."""
    kinds = {"East Jewel": "jewel_ruby", "High Jewel": "jewel_diamond", "West Jewel": "jewel_amethyst"}
    for corner in b.data["corners"]:
        kind = kinds.get(corner["name"])
        if not kind:
            continue
        i = b.t.at(corner["apex_m"])
        sign = -1 if corner["direction"] == "right" else 1
        for past in range(14, 60, 3):
            p = b.t.point(i, sign * (b.t.wall[(sign + 1) // 2][i] + past))
            if b.clear(p[0], p[2], PIECES[kind][1], 2):
                b.put(kind, p[0], p[2], b.t.right[i] * -sign)
                break
        else:
            print(f"  no room for {kind}")


def _centre(b):
    """The crown plaza goes in the roomiest spot behind the pits, with streets in rings around it."""
    t = b.t
    best = max(((x, z) for x in range(-260, 261, 20) for z in range(-190, -60, 10)),
               key=lambda p: (b.clear(*p, 25, 4), min(90, t.nearest(*p)[1]) - abs(p[0]) / 12))
    if not b.clear(*best, 25, 4):
        print("  no room for the crown plaza")
        return
    cx, cz = best
    # Level with the highest ground under it, so the hill can't cover the fountain
    top = max(b.ground_at(cx + x, cz + z) for r in (0, 12, 24) for x, z, _ in around(12, r))
    b.place("crown_plaza", (cx, top, cz), (0, 0, 1))
    for ring, (radius, count) in enumerate(((52, 9), (88, 16), (124, 23), (160, 30))):
        for x, z, a in around(count, radius, ring * 0.21):
            kind = ("town_row" if ring < 2 else "back_row") + ("" if (ring + int(a * 3)) % 2 else "_plum")
            if b.clear(cx + x, cz + z, 15, 1):
                _stand(b, kind, cx + x, cz + z, (-x, 0, -z), HOUSES)
        for x, z, _ in around(count * 2, radius - 17, 0.1):
            if b.clear(cx + x, cz + z, 1.6, 2):
                b.put("avenue_tree", cx + x, cz + z, (-x, 0, -z))


def extras(b):
    _raise_landmarks(b)
    _jewels(b)
    _centre(b)
    # Streets that follow the road: two rows outside the lap, and rows inside until they meet the rings
    built = 0
    for sign, rows in ((-b.t.pit_side, (24, 58)), (b.t.pit_side, (24, 56, 88, 120))):
        for past in rows:
            for k in range(int(b.t.length / 16)):
                p, facing = _beside(b, k * 16, sign, past)
                if b.clear(p[0], p[2], 15, 2):
                    kind = ("town_row" if past == rows[0] else "back_row") + ("" if built // 3 % 2 else "_plum")
                    built += _stand(b, kind, p[0], p[2], facing, HOUSES)
    # Trees and lamps along the outside of the lap
    for k in range(int(b.t.length / 24)):
        i = b.t.at(k * 24)
        for sign in (-1, 1):
            if sign == b.t.pit_side and b.t.pit_gap(i) is not None:
                continue
            p = b.t.point(i, sign * (b.t.wall[(sign + 1) // 2][i] + 6))
            if b.clear(p[0], p[2], 1.6, 2.5):
                b.put("avenue_tree", p[0], p[2], b.t.right[i] * -sign)
    _outskirts(b)
    _horizon(b)
