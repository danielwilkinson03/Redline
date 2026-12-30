"""Longfall: two huge straights under the floodlit wall of a dam."""
import math
import random

from rl_mesh import MeshBuilder, Paint
from rl_shapes import (bare_slopes, block, flatten, lattice, line_road, noise, pine, rock,
                       scatter, smoothstep, wall_lights)

CONCRETE = Paint("#77838d")
CONCRETE_LIGHT = Paint("#98a5ae")
CONCRETE_DARK = Paint("#47525d")
STEEL = Paint("#56636f")
NEEDLES = Paint("#25433f")
NEEDLES_PALE = Paint("#35564c")
STONE = Paint("#4a5560")
LAKE = Paint("#1f4660")
FOAM = Paint("#d8eef6", glow=0.55)
POOL = Paint("#5fb3d2", glow=0.35)
AMBER = Paint("#f2a23a", glow=0.9)
FLOOD = Paint("#eaf4ff", glow=0.9)
COOL = Paint("#7da7bf", glow=0.6)
RED = Paint("#ff3b30", glow=1.0)

VERGE = "#33444f"
GROUND = ("#26383c", "#5b7a5c")
WATER = False
FILLER_COUNT = 0        # extras scatters its own, on level ground
DAM_H = 40.0
BAY = 40.0          # width of one dam section
WINGS = 4           # sections each side of the spillway


def dam_body(mb):
    """One bay: sloping face toward the track, crest road, and the reservoir behind."""
    w = BAY / 2
    prof = [(24, -8), (21, 0), (6, DAM_H - 6), (4.4, DAM_H), (-4.4, DAM_H), (-4.4, DAM_H - 4), (-74, DAM_H - 4),
            (-74, -8)]
    paints = [CONCRETE_DARK, CONCRETE, CONCRETE_LIGHT, CONCRETE_DARK, CONCRETE, LAKE, STONE]
    a = [mb.vert(w, y, z) for y, z in prof]
    b = [mb.vert(-w, y, z) for y, z in prof]
    for k, paint in enumerate(paints):
        mb.face((a[k], b[k], b[k + 1], a[k + 1]), paint)
    mb.face(b[::-1], STONE)
    mb.face(a, STONE)
    mb.box((0, 4.2, DAM_H + 0.6), (BAY, 0.4, 1.2), CONCRETE_LIGHT)
    mb.box((0, -4.2, DAM_H + 0.6), (BAY, 0.4, 1.2), CONCRETE_LIGHT)
    mb.box((0, 4.5, DAM_H - 0.4), (BAY, 0.2, 0.35), AMBER, skip_bottom=False)


def face_y(z):
    return 21 - 15 * z / (DAM_H - 6)


def dam_wall():
    """A plain bay with two buttresses washed by floodlights."""
    mb = MeshBuilder()
    dam_body(mb)
    for x in (-10, 10):
        mb.beam((x, face_y(-4) + 0.6, -4), (x, face_y(DAM_H - 6) + 0.6, DAM_H - 6), 3.0, CONCRETE_LIGHT, height=2.6)
        # Light climbing the wall beside each buttress, fading with height
        for k, glow in enumerate((0.7, 0.42, 0.22, 0.1)):
            z0, z1 = 1 + k * 6, 7 + k * 6
            half0, half1 = 1.2 + k * 0.7, 1.9 + k * 0.7
            q = [mb.vert(x + 5 + half0, face_y(z0) + 0.1, z0), mb.vert(x + 5 - half0, face_y(z0) + 0.1, z0),
                 mb.vert(x + 5 - half1, face_y(z1) + 0.1, z1), mb.vert(x + 5 + half1, face_y(z1) + 0.1, z1)]
            mb.face(q, Paint("#cfe4ef", glow=glow))
        mb.box((x + 5, face_y(0) + 2.5, 0.6), (2.0, 1.0, 1.2), FLOOD)
    for x in (-13, 7):
        mb.box((x, 0, DAM_H + 2.6), (0.25, 0.25, 5.2), STEEL)
        mb.box((x, 0, DAM_H + 5.3), (0.5, 3.0, 0.3), FLOOD, skip_bottom=False)
    return mb


def dam_spillway():
    """The middle bay: three gates pouring white water into a lit pool."""
    mb = MeshBuilder()
    dam_body(mb)
    for x in (-15, -5, 5, 15):
        mb.beam((x, face_y(-4) + 1.0, -4), (x, face_y(DAM_H - 4) + 1.0, DAM_H - 4), 1.8, CONCRETE_LIGHT, height=4.0)
        mb.box((x, 1, DAM_H + 4.5), (2.4, 6, 9), CONCRETE)
    mb.box((0, 1, DAM_H + 9.6), (34, 7, 1.6), CONCRETE_DARK, skip_bottom=False)
    mb.box((0, 4.6, DAM_H + 9.6), (34, 0.2, 0.5), AMBER, skip_bottom=False)
    for x in (-10, 0, 10):
        mb.box((x, 1.5, DAM_H + 3.0), (7.6, 1.0, 5.4), Paint("#b8562c"), skip_bottom=False)
        z0 = DAM_H - 7
        for k in range(4):
            z1 = z0 - 8.2
            q = [mb.vert(x - 3.7, face_y(z0) + 0.7, z0), mb.vert(x - 3.7, face_y(z1) + 0.7, z1),
                 mb.vert(x + 3.7, face_y(z1) + 0.7, z1), mb.vert(x + 3.7, face_y(z0) + 0.7, z0)]
            mb.face(q[::-1], FOAM if k % 3 == 0 else Paint("#a9d3e4", glow=0.5))
            z0 = z1
    mb.box((0, 29, -1.6), (36, 15, 4), CONCRETE_DARK, top=POOL)
    mb.box((0, 23.6, 0.55), (33, 3.4, 0.5), FOAM)
    for s in (-1, 1):
        mb.box((s * 18.4, 29, 0.6), (1.2, 16, 2.2), CONCRETE_LIGHT)
    mb.box((0, 36.8, 0.6), (38, 1.0, 1.6), CONCRETE_LIGHT)
    return mb


def turbine_hall():
    """Long power house with tall lit windows, fed by three great pipes. 54 m wide."""
    mb = MeshBuilder()
    block(mb, 0, 0, 54, 18, 15, CONCRETE, top=CONCRETE_DARK)
    mb.box((0, 0, 15.5), (56, 20, 1.0), CONCRETE_LIGHT, skip_bottom=False)
    mb.box((0, 0, 17.2), (46, 8, 2.4), Paint("#f2c98a", glow=0.45), top=CONCRETE_DARK)
    for k in range(9):
        x = -24 + k * 6
        for s in (-1, 1):
            mb.box((x, s * 9.05, 7.6), (3.4, 0.14, 10.6), AMBER if k % 4 else COOL)
        mb.box((x + 3, 9.4, 7.5), (1.0, 1.0, 15), CONCRETE_LIGHT)
    for x in (-16, 0, 16):
        for k in range(8):
            t0, t1 = 2 * math.pi * k / 8, 2 * math.pi * (k + 1) / 8
            q = [(x + 2.4 * math.cos(t), y, z + 2.4 * math.sin(t)) for y, z, t in
                 ((-9, 4, t0), (-9, 4, t1), (-31, 17, t1), (-31, 17, t0))]
            mb.face([mb.vert(*p) for p in q], Paint("#5d7f8f"), True)
        mb.box((x, -29, 8), (7, 5, 22), CONCRETE_DARK, top=CONCRETE)
        mb.box((x, -26.4, 17.5), (6, 0.2, 0.4), AMBER)
    for x in (-21, -14, 14, 21):
        mb.box((x, 15, 1.6), (3.6, 2.6, 3.2), STEEL)
        for dx in (-1, 0, 1):
            mb.cylinder_z((x + dx, 15, 3.2), 0.24, 1.6, 6, Paint("#a8643a"))
    mb.bake_occlusion(strength=0.4, rays=12, reach=5.0)
    return mb


SPAN = 72.0


def pylon():
    """Power line tower with the wires to the next one, one 72 m span."""
    mb = MeshBuilder()
    lattice(mb, 6.4, 1.8, -2, 24, 4, STEEL, 0.34)
    lattice(mb, 1.8, 1.2, 24, 33, 2, STEEL, 0.28)
    for z, reach in ((23, 7.5), (28, 6.0)):
        mb.beam((-reach, 0, z), (reach, 0, z), 0.5, STEEL)
        for s in (-1, 1):
            mb.box((s * reach, 0, z - 0.9), (0.24, 0.24, 1.6), COOL)
            last = None
            for k in range(7):
                f = k / 6
                away = 2 * abs(f - 0.5)
                p = (s * reach, (f - 0.5) * SPAN, z - 1.7 - 3.4 * away * (2 - away))
                if last:
                    mb.beam(last, p, 0.09, STEEL)
                last = p
    mb.box((0, 0, 33.4), (0.8, 0.8, 0.8), RED, skip_bottom=False)
    return mb


def pines():
    rng = random.Random(61)
    mb = MeshBuilder()
    for k in range(9):
        a, r = k * 2.4, 1.6 + 2.7 * math.sqrt(k)
        pine(mb, r * math.cos(a), r * math.sin(a), rng.uniform(8, 15), NEEDLES if k % 3 else NEEDLES_PALE)
    return mb


def boulders():
    rng = random.Random(62)
    mb = MeshBuilder()
    for x, y, r, h in ((0, 0, 4.6, 5), (5.5, 2, 3, 3), (-4.6, 3, 2.4, 2.2), (1.5, -5, 2.4, 2.6)):
        rock(mb, x, y, r, h, STONE, rng, top=Paint("#6a7780"))
    return mb


def works_hut():
    """Dam workers' store: a shed, two pipes and a lamp."""
    rng = random.Random(63)
    mb = MeshBuilder()
    block(mb, 0, 0, 15, 9, 5, CONCRETE_DARK, top=STEEL)
    wall_lights(mb, 0, 0, 15, 9, 1.6, 4.2, 4, 1, rng, 0.7)
    for y in (-7, -9.4):
        mb.cylinder_x((0, y, 1.1), 1.1, 14, 8, Paint("#5d7f8f"), CONCRETE_DARK)
    mb.box((9.4, 3, 4.5), (0.3, 0.3, 9), STEEL)
    mb.box((9.4, 3, 9.1), (1.6, 1.0, 0.4), AMBER, skip_bottom=False)
    mb.bake_occlusion(strength=0.45, rays=16, reach=3.0)
    return mb


PIECES = {
    "dam_spillway": (dam_spillway, 38), "dam_wall": (dam_wall, 22), "turbine_hall": (turbine_hall, 34),
    "pylon": (pylon, 6), "pines": (pines, 10), "boulders": (boulders, 7.5), "works_hut": (works_hut, 12),
}
LIT = ("dam_spillway", "dam_wall", "turbine_hall", "works_hut")
LANDMARKS = {"Dam wall": "dam_spillway", "Turbine hall": "turbine_hall"}


def _dam_axes(b):
    """Where the dam stands, and the directions along it and toward the track."""
    x, z, r = next(s for s in b.landmark_spots if s[2] == PIECES["dam_spillway"][1])
    i, d = b.t.nearest(x, z)
    out = ((x - b.t.xz[i, 0]) / d, (z - b.t.xz[i, 1]) / d)
    return x, z, (-out[1], out[0]), out, float(b.t.pos[i, 1])


def ground_height(b, x, z, clear, h):
    """Valley sides: they carry the ends of the dam and close in the reservoir behind it."""
    cx, cz, along, out, level = _dam_axes(b)
    u = (x - cx) * along[0] + (z - cz) * along[1]
    v = (x - cx) * out[0] + (z - cz) * out[1]
    half = BAY * (WINGS + 0.5)
    h += smoothstep(60, 220, clear) * (10 + 9 * noise(x, z, 90, 0.4))
    beside = smoothstep(half - 26, half + 12, abs(u)) * smoothstep(half + 170, half + 40, abs(u))
    shore = smoothstep(28, 60, v)
    top = level + DAM_H + 6 + 7 * noise(x, z, 50, 2.2)
    h += (top - h) * max(beside * smoothstep(-34, 10, v), shore * smoothstep(half + 170, half + 40, abs(u))) \
        * smoothstep(20, 60, clear)
    # Level ground under the wall itself
    if abs(u) < half - 14 and -44 < v < 28:
        h = min(h, level - 0.5)
    for spot in b.landmark_spots:
        if spot[2] == PIECES["turbine_hall"][1]:
            i, _ = b.t.nearest(spot[0], spot[1])
            h = flatten(b, x, z, clear, h, spot, float(b.t.pos[i, 1]) - 0.5)
    return h


def ground_colour(b, x, z, colour):
    """Rock where the valley sides are steep."""
    return bare_slopes(b, x, z, colour, (0.50, 0.56, 0.60))


def extras(b):
    """The rest of the dam either side of the spillway, a power line along the pit straight, and trees."""
    x, y, z, yaw, _ = b.places["dam_spillway"][0]
    along = (math.cos(yaw), -math.sin(yaw))
    for k in range(-WINGS, WINGS + 1):
        if k:
            b.place("dam_wall", (x + along[0] * BAY * k, y, z + along[1] * BAY * k), turn=yaw)
    t = b.t
    i = t.at(t.length - 40)
    side = -t.pit_side
    fwd = t.fwd[i]
    base = t.point(i, side * (t.wall[(side + 1) // 2][i] + 62))
    for k in range(-5, 5):
        p = base + fwd * SPAN * k
        ends = [p + fwd * SPAN * f for f in (-0.45, 0, 0.45)]
        if all(b.clear(q[0], q[2], 9, 2) for q in ends):
            b.put("pylon", p[0], p[2], fwd)
    front = [(x + along[0] * BAY * k, z + along[1] * BAY * k, 75) for k in range(-3, 4)]
    line_road(b, [("pines", 19, 19, 4), ("boulders", 14, 13, 1)], skip=0.55, views=front)
    scatter(b, [("pines", 7), ("boulders", 2), ("works_hut", 2)], 38)
