"""Stannick Quarry: a floodlit open pit, cut in benches, with machines working through the night."""
import math
import random

from build_scenery import CRANE, FLOOD, ORANGE, RED, STEEL, STEEL_DARK, WARM, WARM_DIM
from rl_mesh import MeshBuilder, Paint
from tracks import parts

VERGE = "#4a4030"
GROUND = ("#2b251b", "#6a5c43")
FILLER_COUNT = 0
LANDMARKS = {"Rock crusher": "rock_crusher", "Giant excavator": "excavator"}
LIT = ("rock_crusher", "excavator", "light_tower", "dump_truck", "site_office")

BENCH = 8.0         # height of one quarry step
SAND = "#8f7b55"
ROCK = "#776849"
YELLOW = Paint("#c78a1e")
YELLOW_DARK = Paint("#8f6216")
TIRE = Paint("#1d1c1b")


def conveyor(mb, p0, p1, width=1.8):
    """Belt on trestles, with a lamp at the top."""
    mb.beam(p0, p1, width, STEEL_DARK, height=0.9)
    mb.beam((p0[0], p0[1], p0[2] + 0.55), (p1[0], p1[1], p1[2] + 0.55), width * 0.7, Paint(SAND), height=0.25)
    n = max(2, int(math.dist(p0, p1) / 9))
    for k in range(1, n + 1):
        x, y, z = (a + (b - a) * k / (n + 0.4) for a, b in zip(p0, p1))
        if z > 2:
            for s in (-1.1, 1.1):
                mb.beam((x + s, y + s, -1), (x + s * 0.4, y + s * 0.4, z), 0.32, STEEL)
    mb.box((p1[0], p1[1], p1[2] + 1.5), (0.7, 0.7, 0.7), FLOOD, skip_bottom=False)


def heap(mb, x, y, r, h, colour=SAND, seed=1):
    rng = random.Random(seed)
    n = 11
    foot = [mb.vert(x + r * rng.uniform(0.9, 1.1) * math.cos(2 * math.pi * k / n), y + r * rng.uniform(0.9, 1.1) * math.sin(2 * math.pi * k / n), -1)
            for k in range(n)]
    mid = [mb.vert(x + r * 0.45 * math.cos(2 * math.pi * k / n), y + r * 0.45 * math.sin(2 * math.pi * k / n), h * 0.62) for k in range(n)]
    tip = mb.vert(x, y, h)
    mb.bridge(foot, mid, parts.shade(colour, 0.9))
    for k in range(n):
        mb.face((mid[k], mid[(k + 1) % n], tip), parts.shade(colour, 1.08))


def rock_crusher():
    """Three-storey crushing plant: feed ramp, jaw house, screens, and belts out to the heaps."""
    mb = MeshBuilder()
    clad, dark = Paint("#6c6a60"), Paint("#45443f")
    mb.box((0, 0, 9), (13, 11, 20), clad, top=dark)
    mb.box((0, 0, 20.4), (9, 8, 3.2), dark, top=STEEL_DARK)
    parts.lathe(mb, (0, 0, 21.5), [(3.0, 0), (6.6, 4.2)], 4, YELLOW, smooth=False, turn=math.pi / 4)
    for z in (6, 12, 17.5):
        mb.box((0, 5.8, z), (14.5, 1.7, 0.25), STEEL_DARK, skip_bottom=False)
        mb.beam((-7.2, 6.6, z + 1.1), (7.2, 6.6, z + 1.1), 0.12, YELLOW)
        for x in (-4.6, -1.6, 1.6, 4.6):
            mb.box((x, 5.53, z + 1.7), (1.7, 0.12, 1.3), WARM if (x + z) % 2 < 1 else WARM_DIM)
    mb.box((0, 5.6, 1.8), (5, 0.3, 4.6), ORANGE)
    mb.box((-13, -1, 5), (9, 8, 13), clad, top=dark, taper=(0.9, 0.9))
    for k in range(3):
        parts.lathe(mb, (13 + k * 5.4, -8, 0), [(0.4, 0), (2.4, 4.5), (2.4, 12), (0.4, 14)], 10, Paint("#8c8779"))
        for s in (-1.7, 1.7):
            mb.box((13 + k * 5.4 + s, -8, 2), (0.3, 0.3, 6), STEEL)
    conveyor(mb, (-34, 5, 0.6), (-1, 0, 24.5), 2.4)
    conveyor(mb, (6, 3, 7), (27, 13, 13.5))
    conveyor(mb, (-15, 3, 6), (-22, 21, 11.5))
    heap(mb, 28.5, 14, 9.5, 11.5, SAND, 1)
    heap(mb, -22.8, 23, 8.0, 9.5, "#9c9484", 2)
    heap(mb, -36, 5, 6, 4, ROCK, 3)
    mb.box((0, 0, 28.4), (0.24, 0.24, 6), STEEL)
    mb.box((0, 0, 31.6), (0.8, 0.8, 0.8), RED, skip_bottom=False)
    mb.bake_occlusion(strength=0.5, rays=20, reach=5.0)
    return mb


def excavator():
    """Bucket-wheel excavator, 78 m from the wheel to the counterweight. Works side-on to the road."""
    mb = MeshBuilder()
    for x in (-7, 7):
        for y in (-6, 6):
            mb.box((x, y, 1.0), (9, 3.4, 3.4), TIRE, taper=(0.8, 1.0))
            mb.box((x, y + 1.75, 1.0), (6.5, 0.2, 1.8), STEEL_DARK)
    mb.box((0, 0, 4.0), (15, 13, 2.4), YELLOW_DARK, skip_bottom=False)
    parts.lathe(mb, (0, 0, 5), [(6.0, 0), (5.2, 2.6)], 14, YELLOW)
    mb.box((-3, 0, 11), (15, 9, 7), YELLOW, top=YELLOW_DARK, skip_bottom=False)
    for x in (-8, -5, -2, 1):
        for s in (-1, 1):
            mb.box((x, s * 4.55, 12.2), (1.9, 0.12, 1.5), WARM)
    # Mast with cables to both arms
    top = (0, 0, 35)
    for s in (-3.4, 3.4):
        mb.beam((-4, s, 14), (0, s * 0.3, 35), 0.9, YELLOW)
        mb.beam((4, s, 13), (0, s * 0.3, 35), 0.9, YELLOW)
        # Wheel boom and counterweight boom, as lattice girders
        for z in (0, 3.0):
            mb.beam((4, s * 0.7, 11 + z), (33, s * 0.45, 9 + z * 0.7), 0.6, YELLOW)
            mb.beam((-9, s * 0.7, 13 + z), (-33, s * 0.7, 18 + z), 0.6, YELLOW)
        for k in range(6):
            a, b = 4 + k * 4.8, 4 + (k + 1) * 4.8
            mb.beam((a, s * 0.62, 11 - (a - 4) * 0.069), (b, s * 0.6, 14 - (b - 4) * 0.1), 0.3, YELLOW_DARK)
            a, b = -9 - k * 4, -9 - (k + 1) * 4
            mb.beam((a, s * 0.7, 13 + (-9 - a) * 0.21), (b, s * 0.7, 16 + (-9 - b) * 0.21), 0.3, YELLOW_DARK)
        for end in ((31, s * 0.45, 11.5), (17, s * 0.6, 13), (-31, s * 0.7, 20.8), (-19, s * 0.7, 18.5)):
            mb.beam((0, s * 0.3, 35), end, 0.2, STEEL)
    mb.box((-34, 0, 18.5), (6, 7, 6), YELLOW_DARK, skip_bottom=False)
    mb.box((27, 0, 13.4), (4, 4, 3), YELLOW, skip_bottom=False)
    mb.box((27, 2.05, 13.6), (3, 0.12, 1.6), WARM)
    # The wheel: turns about y, so the road sees it as a full circle
    cx, cz, r = 37.5, 9.0, 8.4
    n = 16
    for s in (-1, 1):
        outer = [mb.vert(cx + r * math.cos(2 * math.pi * k / n), s * 0.9, cz + r * math.sin(2 * math.pi * k / n)) for k in range(n)]
        inner = [mb.vert(cx + r * 0.72 * math.cos(2 * math.pi * k / n), s * 0.9, cz + r * 0.72 * math.sin(2 * math.pi * k / n)) for k in range(n)]
        mb.bridge(*((outer, inner) if s < 0 else (inner, outer)), Paint("#a5521f"))
        if s < 0:
            back_out, back_in = outer, inner
    mb.bridge(outer, back_out, YELLOW_DARK)
    mb.bridge(back_in, inner, YELLOW_DARK)
    for k in range(8):
        a = 2 * math.pi * k / 8
        mb.beam((cx, 0, cz), (cx + r * 0.8 * math.cos(a), 0, cz + r * 0.8 * math.sin(a)), 0.7, YELLOW)
    for k in range(12):
        a = 2 * math.pi * k / 12
        c, s = math.cos(a), math.sin(a)
        mb.beam((cx + c * r, 0, cz + s * r), (cx + c * (r + 1.7) - s * 1.0, 0, cz + s * (r + 1.7) + c * 1.0), 2.2, STEEL_DARK)
    # Discharge belt, floodlights and warning lamps
    conveyor(mb, (-6, 5, 9), (-14, 27, 12), 2.0)
    for p in ((0, 0, 35.6), (-37, 0, 22), (37.5, 0, 19.6)):
        mb.box(p, (0.9, 0.9, 0.9), RED, skip_bottom=False)
    for x, z in ((10, 14.6), (18, 13.8), (25, 15.4), (-14, 18.0), (-22, 19.8)):
        mb.box((x, 2.8, z), (1.3, 0.5, 0.6), FLOOD, skip_bottom=False)
    mb.bake_occlusion(strength=0.45, rays=16, reach=4.0)
    return mb


def dump_truck():
    """Haul truck as tall as a house, with headlights on."""
    mb = MeshBuilder()
    for x in (-3.0, 3.0):
        for y in (-3.4, 3.6):
            mb.cylinder_x((x, y, 1.7), 1.75, 1.6, 10, TIRE, STEEL_DARK)
    mb.box((0, 0.4, 2.7), (4.6, 11, 1.5), YELLOW_DARK, skip_bottom=False)
    mb.box((0, 5.2, 4.2), (6.6, 2.6, 2.6), YELLOW, skip_bottom=False)
    mb.box((-1.5, 4.6, 6.4), (2.8, 2.4, 2.0), YELLOW)
    mb.box((-1.5, 5.84, 6.5), (2.3, 0.1, 1.1), WARM_DIM)
    # Tipper body, open at the top and full of stone
    a = [mb.vert(*p) for p in ((-3.0, -6.2, 4.2), (3.0, -6.2, 4.2), (3.0, 3.2, 3.6), (-3.0, 3.2, 3.6))]
    b = [mb.vert(*p) for p in ((-3.7, -6.8, 6.4), (3.7, -6.8, 6.4), (3.7, 3.6, 7.2), (-3.7, 3.6, 7.2))]
    mb.bridge(a, b, YELLOW)
    mb.face(a[::-1], YELLOW_DARK)
    tip = mb.vert(0, -1.4, 9.0)
    for k in range(4):
        mb.face((b[k], b[(k + 1) % 4], tip), Paint(SAND))
    mb.box((0, 4.4, 7.5), (7.2, 2.6, 0.3), YELLOW, skip_bottom=False)
    for x in (-2.5, 2.5):
        mb.box((x, 6.55, 3.7), (1.0, 0.14, 0.7), FLOOD)
        mb.box((x, -6.9, 4.8), (0.5, 0.14, 0.4), RED)
    mb.box((2.2, 4.6, 8.1), (0.5, 0.5, 0.5), ORANGE)
    return mb


def light_tower():
    mb = MeshBuilder()
    mb.box((0, 0, 0.9), (2.2, 3.2, 1.8), YELLOW)
    mb.box((0, 0, 6.0), (0.28, 0.28, 9.0), STEEL)
    mb.box((0, 0.1, 10.6), (3.0, 0.3, 1.5), STEEL_DARK, skip_bottom=False)
    for x in (-1.0, 0, 1.0):
        for s in (-1, 1):
            mb.box((x, 0.1 + s * 0.2, 10.6), (0.8, 0.1, 1.1), FLOOD, skip_bottom=False)
    return mb


def spoil_heap():
    mb = MeshBuilder()
    heap(mb, 0, 0, 8.5, 6.0, SAND, 5)
    heap(mb, 7.5, 3, 5.5, 3.8, ROCK, 6)
    return mb


def rock_pile():
    return parts.boulders(4, "#6b5f46", 2.6, 5)


def boulder():
    return parts.boulders(9, "#796b4e", 3.4, 2)


def rock_face():
    """Cut stone, in layers, standing at the foot of a bench."""
    mb = MeshBuilder()
    rng = random.Random(6)
    for k in range(4):
        w = rng.uniform(5.5, 7.5)
        x, y, h = -9 + k * 6, rng.uniform(-1.5, 1.5), 0
        for layer in range(rng.randint(2, 4)):
            t = rng.uniform(2.0, 3.0)
            shrink = 1 - layer * 0.12
            mb.box((x, y - layer * 0.7, h + t / 2 - (1 if layer == 0 else 0)), (w * shrink, 6 * shrink, t + (2 if layer == 0 else 0)),
                   parts.shade((ROCK, SAND)[layer % 2], rng.uniform(0.75, 1.0)), taper=(0.94, 0.88), turn=rng.uniform(-0.08, 0.08))
            h += t
    mb.bake_occlusion(strength=0.5, rays=16, reach=3.0)
    return mb


def site_office():
    """Stacked site cabins with a lit stair."""
    mb = MeshBuilder()
    for x, y, z, tone in ((0, 0, 0, "#7d8a86"), (0, 0, 2.8, "#8a7f5e"), (0, -3.4, 0, "#6b7672"), (9, 0, 0, "#8a7f5e")):
        mb.box((x, y, z + 1.3), (8, 3, 2.7), Paint(tone), top=parts.shade(tone, 0.6), skip_bottom=False)
        mb.box((x, y, z - 0.4), (7.6, 2.6, 0.9), STEEL_DARK)
        for k in (-2.6, 0.2, 2.6):
            mb.box((x + k, y + 1.55, z + 1.6), (1.4, 0.1, 1.0), WARM)
    mb.beam((-4.6, 1.8, 0), (-8, 1.8, 2.9), 1.0, YELLOW, height=0.25)
    mb.box((13.6, 1.4, 3), (0.2, 0.2, 7), STEEL)
    mb.box((13.6, 1.5, 6.6), (1.4, 0.3, 0.8), FLOOD, skip_bottom=False)
    return mb


PIECES = {
    "rock_crusher": (rock_crusher, 34), "excavator": (excavator, 45), "dump_truck": (dump_truck, 7.5),
    "light_tower": (light_tower, 2.2), "spoil_heap": (spoil_heap, 12), "rock_pile": (rock_pile, 5.4),
    "boulder": (boulder, 5), "rock_face": (rock_face, 12), "site_office": (site_office, 11),
}


def ground_height(b, x, z, clear, h):
    base = float(b.t.pos[:, 1].min())
    if parts.inside(b, x, z):
        # The infield steps down to the pit floor
        drop = 11 * parts.ramp(18, 95, clear)
        return max(base - 5, h - drop)
    # Outside, benches climb to the rim. Low roads have more wall above them.
    rise = BENCH * 0.5 + 0.42 * max(0.0, clear - 16) * (0.8 + 0.4 * parts.noise(x, z, 90, 4))
    for px, pz, r in b.landmark_spots:
        rise = min(rise, BENCH * 0.5 + 0.6 * max(0.0, math.hypot(x - px, z - pz) - r * 0.85))
    step = math.floor(rise / BENCH)
    rise = BENCH * (step + parts.ramp(0.55, 1.0, rise / BENCH - step))
    return min(h + rise * parts.ramp(8, 20, clear), 26.0 + 5 * parts.noise(x, z, 60, 8))


def ground_colour(b, x, z, colour):
    y = b.ground_at(x, z)
    a = 14.0
    slope = max(abs(b.ground_at(x + a, z) - b.ground_at(x - a, z)), abs(b.ground_at(x, z + a) - b.ground_at(x, z - a))) / (2 * a)
    layer = parts.mix((0.36, 0.30, 0.20), (0.60, 0.51, 0.35), 0.5 + 0.5 * math.sin(y * 0.55))
    colour = parts.mix(colour, layer, 0.8 * parts.ramp(0.12, 0.35, slope))
    return colour


def extras(b):
    spun = lambda x, z: parts.facing_road(b, x, z)
    level = lambda x, z: max(b.ground_at(x + u, z + v) for u, v in ((8, 0), (-8, 0), (0, 8), (0, -8))) - min(
        b.ground_at(x + u, z + v) for u, v in ((8, 0), (-8, 0), (0, 8), (0, -8))) < 1.6
    parts.scatter(b, ["site_office"], 5, 81, flat=1.0, near=(3, 40), where=level, turn=spun)
    parts.scatter(b, ["dump_truck"], 22, 82, flat=0.9, near=(2.5, 70), where=level, scale=(1.0, 1.0))
    parts.scatter(b, ["spoil_heap"], 34, 83, settle=True, near=(3, 80), where=level, scale=(0.7, 1.4))
    parts.scatter(b, ["rock_face"], 46, 84, flat=6.0, settle=True, near=(4, 70), scale=(0.8, 1.4), turn=spun)
    parts.scatter(b, ["light_tower"], 40, 85, flat=0.9, near=(2, 60), scale=(1.0, 1.2))
    parts.scatter(b, ["rock_pile", "boulder"], 200, 86, settle=True, near=(1, 60), scale=(0.5, 1.3))
    parts.spread(b, ["rock_face", "spoil_heap", "boulder"], 60, 87, gap=50, flat=6.0, settle=True, scale=(1.0, 1.8))
