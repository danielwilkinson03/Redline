"""Fernhollow: a lap between giant trees, with fireflies and lamplight on the forest floor."""
import math
import random

from build_scenery import WARM
from rl_mesh import MeshBuilder, Paint
from tracks import parts

VERGE = "#1c2f22"
GROUND = ("#0e1f14", "#22482a")
FILLER_COUNT = 0
LANDMARKS = {"Fallen giant oak": "fallen_oak", "Woodcutter's hut": "woodcutter_hut"}
LIT = ("woodcutter_hut", "forest_lamp", "glowcaps", "fallen_oak")

BARK = Paint("#4a3a2a")
MOSS = "#3f6a35"
CAP = Paint("#8fe0b0", glow=0.75)
FLY = Paint("#ffe08a", glow=1.0)


def giant_a():
    return parts.broadleaf(3, "#2f5232", height=28, spread=10.5, lumps=4, bark=BARK, segments=6, rings=2)


def giant_b():
    return parts.broadleaf(8, "#455f30", height=23, spread=9.5, lumps=4, bark=BARK, segments=6, rings=2)


def pine():
    return parts.conifer(5, "#1d4233", height=27, spread=5.4, tiers=5)


def grove():
    return parts.grove(14, "#294a30", height=25, reach=17, count=7)


def fern():
    """Arching fronds, seen from both sides."""
    mb = MeshBuilder()
    rng = random.Random(4)
    for k in range(7):
        a = 2 * math.pi * (k + rng.random() * 0.5) / 7
        ca, sa = math.cos(a), math.sin(a)
        size = rng.uniform(1.3, 1.9)
        tone = parts.shade("#48753c", rng.uniform(0.8, 1.15))
        mid = [(ca * size * 0.55 - sa * w, sa * size * 0.55 + ca * w, size * 0.62) for w in (-0.28, 0.28)]
        root, tip = (0, 0, -0.2), (ca * size, sa * size, size * 0.38)
        for f in ((root, mid[0], mid[1]), (mid[0], tip, mid[1])):
            parts.leaf(mb, f, tone)
    return mb


def glowcaps():
    """A ring of luminous mushrooms around a mossy stump."""
    mb = MeshBuilder()
    rng = random.Random(6)
    parts.lathe(mb, (0, 0, 0), [(1.7, -1.0), (1.3, 0.5), (1.15, 1.3)], 9, lambda i: BARK)
    for k in range(6):
        a = 2 * math.pi * k / 6 + rng.uniform(-0.2, 0.2)
        r, h = rng.uniform(1.8, 2.7), rng.uniform(0.35, 1.0)
        at = (r * math.cos(a), r * math.sin(a), 0)
        mb.box((at[0], at[1], h / 2 - 0.2), (0.12, 0.12, h + 0.4), Paint("#c9c6a8"))
        parts.lathe(mb, (at[0], at[1], h), [(0.55, 0), (0.05, 0.32)], 5, CAP)
    return mb


def fireflies():
    mb = MeshBuilder()
    rng = random.Random(12)
    for _ in range(9):
        a, r = rng.uniform(0, 6.28), rng.uniform(0.5, 4.5)
        x, y, z, s = r * math.cos(a), r * math.sin(a), rng.uniform(0.8, 5.0), 0.13
        top, low = mb.vert(x, y, z + s), mb.vert(x, y, z - s)
        ring = [mb.vert(x + s * math.cos(k * 2.0944), y + s * math.sin(k * 2.0944), z) for k in range(3)]
        for k in range(3):
            n = (k + 1) % 3
            mb.face((ring[k], ring[n], top), FLY)
            mb.face((ring[n], ring[k], low), FLY)
    return mb


def fallen_oak():
    """The oldest tree in the wood, on its side: 46 m of trunk, a wall of roots and glowing shelf fungus."""
    mb = MeshBuilder()
    rng = random.Random(21)
    trunk = MeshBuilder()
    stations = [(-21, 0, 4.2, -1.4, 7.4, 2), (-17, 0.2, 3.3, -0.6, 6.0, 2), (-8, 0.5, 2.9, -0.5, 5.4, 2),
                (2, 0.0, 2.6, -0.4, 4.9, 2), (12, -0.8, 2.2, 0.0, 4.4, 2), (21, -1.4, 1.5, 0.8, 3.8, 2)]

    def bark(i, k, n):
        # Moss along the top, bark below
        up = -math.sin(2 * math.pi * (k + 0.5) / n)
        return parts.shade(MOSS, 0.75 + 0.1 * (i % 3)) if up > 0.55 else parts.shade(BARK.colour, 0.8 + 0.12 * (k % 3))

    trunk.loft(stations, 12, bark, smooth=False)
    mb.add(trunk, turn=math.pi / 2)
    # Root plate, torn out of the ground
    for k in range(13):
        a = 2 * math.pi * k / 13
        reach = rng.uniform(6.0, 9.5)
        mb.beam((21, 0, 3), (22.6 + rng.uniform(-1, 1.5), reach * math.cos(a), 3 + max(-3.5, reach * math.sin(a))), 1.0,
                parts.shade(BARK.colour, rng.uniform(0.6, 0.95)))
    parts.blob(mb, (22.5, 0, 2.6), (1.8, 5.2, 4.6), "#3a2c20", rng, 8, 3, 0.2)
    # Broken limbs with the last of the leaves
    for x, y, z, s in ((-20, 9, 7, 4.2), (-25, -5, 5, 3.8), (-14, -9, 6, 3.4), (-27, 5, 9, 3.6)):
        mb.beam((-14 if x > -20 else -19, 0, 2.6), (x, y, z), 0.9, BARK)
        parts.blob(mb, (x, y, z), (s, s, s * 0.7), "#3f5c2e", rng, 7, 3)
    for k in range(11):
        x = -13 + k * 2.8 + rng.uniform(-0.6, 0.6)
        side = 1 if k % 3 else -1
        z = rng.uniform(1.8, 4.2)
        mb.box((x, side * 3.0, z), (rng.uniform(1.0, 1.9), 1.2, 0.26), CAP, taper=(0.7, 0.7), skip_bottom=False)
    # Way through, cut by the foresters, lit from inside
    mb.box((6, 2.72, 1.5), (3.2, 0.3, 3.4), Paint("#1a120c"))
    mb.box((6, 2.92, 3.4), (3.8, 0.4, 0.4), WARM, skip_bottom=False)
    mb.bake_occlusion(strength=0.55, rays=20, reach=5.0)
    return mb


def woodcutter_hut():
    mb = MeshBuilder()
    rng = random.Random(9)
    log = Paint("#6a4a30")
    parts.gable(mb, (0, 0, 0), (11, 8, 4.2), 4.4, log, Paint("#3d5236"), eaves=1.3)
    for z in (0.7, 1.7, 2.7, 3.7):
        for s in (-1, 1):
            mb.box((0, s * 4.05, z), (11.6, 0.3, 0.45), parts.shade(log.colour, 0.75))
    mb.box((-1.2, 4.24, 1.2), (1.5, 0.2, 2.6), Paint("#2a1c12"))
    for x in (2.6, -4.0):
        mb.box((x, 4.24, 2.3), (1.7, 0.2, 1.3), WARM)
    for s in (-1, 1):
        mb.box((s * 5.56, 0, 2.4), (0.16, 1.8, 1.4), WARM)
    parts.chimney(mb, (3.6, -1.5, 4.0), 5.2, parts.STONE, 1.3)
    mb.box((3.6, -1.5, 9.45), (0.8, 0.8, 0.12), Paint("#ff8a3a", glow=0.9))
    # Stacked logs, a chopping block and a lamp in the yard
    for row in range(4):
        for k in range(7 - row):
            mb.cylinder_x((-11.5, 2.0 + (k + row / 2) * 1.0, 0.5 + row * 0.86), 0.5, 5.0, 6, log, Paint("#c99a62"))
    for k in range(5):
        mb.cylinder_x((9.5, -3.0 + k * 1.3, 0.65), 0.65, 9.0, 7, BARK, Paint("#c99a62"))
    mb.cylinder_z((5.5, 8.0, -0.5), 0.8, 1.4, 8, BARK, top=Paint("#c99a62"))
    mb.beam((5.5, 8.0, 1.0), (6.3, 8.4, 2.1), 0.14, Paint("#8a6a44"))
    mb.box((-5.0, 8.5, 1.7), (0.2, 0.2, 4.4), BARK)
    mb.box((-5.0, 8.5, 4.1), (0.7, 0.7, 0.8), parts.LANTERN, skip_bottom=False)
    for k in range(3):
        parts.lathe(mb, (-14 + k * 1.2, -8 + k * 6, 0), [(0.9, -1), (0.7, 0.9)], 7, BARK)
    mb.bake_occlusion(strength=0.5, rays=20, reach=3.5)
    return mb


def forest_lamp():
    return parts.lamp_post(height=3.6)


PIECES = {
    "giant_a": (giant_a, 7.5), "giant_b": (giant_b, 7.0), "pine": (pine, 4.5), "grove": (grove, 15),
    "fern": (fern, 1.6),
    "glowcaps": (glowcaps, 3.0), "fireflies": (fireflies, 2.0), "fallen_oak": (fallen_oak, 29),
    "woodcutter_hut": (woodcutter_hut, 17), "forest_lamp": (forest_lamp, 0.6),
}


def ground_height(b, x, z, clear, h):
    away = parts.ramp(12, 70, clear)
    h += away * 7 * (parts.noise(x, z, 75, 1) - 0.35)
    if not parts.inside(b, x, z):
        h += 26 * parts.ramp(70, 250, clear)
    return h


def ground_colour(b, x, z, colour):
    # Leaf litter in drifts
    return parts.mix(colour, (0.24, 0.20, 0.10), 0.55 * parts.ramp(0.5, 0.85, parts.noise(x, z, 38, 5)))


def extras(b):
    parts.scatter(b, ["forest_lamp"], 34, 31, near=(1.5, 5))
    parts.scatter(b, ["glowcaps"], 20, 32, flat=0.8, near=(2, 20))
    parts.scatter(b, ["giant_a", "giant_b", "giant_a", "pine", "pine"], 295, 33, near=(1.5, 34), scale=(0.7, 1.15))
    parts.spread(b, ["grove"], 46, 34, reach=190, gap=30, scale=(0.8, 1.2))
    parts.scatter(b, ["fern"], 200, 35, near=(1.0, 14), scale=(0.8, 1.5))
    parts.scatter(b, ["fireflies"], 60, 36, near=(1.5, 14))
