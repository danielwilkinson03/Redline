"""Ember Flats: a salt desert that glows after dark, with brine pans, tents and red rock."""
import math
import random

from rl_mesh import MeshBuilder, Paint
from rl_shapes import block, gable_roof, lattice, line_road, noise, rock, scatter, smoothstep

SALT = Paint("#efe2d2")
SALT_SHADE = Paint("#c9b3a4")
ROCK = Paint("#8a4632")
ROCK_TOP = Paint("#b06a48")
STEEL = Paint("#6b5a5c")
STEEL_DARK = Paint("#3a2c33")
RUST = Paint("#8f4a30")
CANVAS = Paint("#f6c28b", glow=0.5)
CANVAS_RED = Paint("#d9653f", glow=0.42)
EMBER = Paint("#e0683c", glow=0.95)
WARM = Paint("#ffc98a", glow=0.9)
RED = Paint("#ff3b30", glow=1.0)

VERGE = "#7a5040"
GROUND = ("#5c3630", "#c78c6a")
WATER = False
FILLER_COUNT = 0        # extras scatters its own, on level ground


def salt_cone(mb, x, y, r, h):
    mb.cylinder_z((x, y, -1), r, 1 + h * 0.55, 14, SALT_SHADE, top_radius=r * 0.5)
    mb.cylinder_z((x, y, h * 0.55), r * 0.5, h * 0.45, 14, SALT, top_radius=0.3)


def salt_works():
    """White salt hills, a conveyor, tanks and a furnace shed. 66 m wide."""
    mb = MeshBuilder()
    mb.box((0, 0, -1.8), (66, 44, 4), SALT_SHADE)
    salt_cone(mb, -20, -4, 12, 17)
    salt_cone(mb, -3, -10, 9.5, 13)
    salt_cone(mb, -14, 13, 7, 8)
    # Conveyor up to the tallest hill
    mb.beam((14, 6, 4), (-20, -4, 20), 1.8, RUST, height=1.2)
    for f in (0.3, 0.62, 0.9):
        x, y, z = 14 - 34 * f, 6 - 10 * f, 4 + 16 * f
        mb.beam((x - 1.5, y, 0), (x, y, z), 0.5, STEEL)
        mb.beam((x + 1.5, y, 0), (x, y, z), 0.5, STEEL)
        mb.box((x, y, z + 0.9), (0.8, 2.2, 0.35), WARM)
    block(mb, 20, 4, 18, 16, 11, RUST, footing=0)
    gable_roof(mb, 20, 4, 11, 18, 16, 4, STEEL_DARK, RUST, along="y")
    for x in (15.5, 20, 24.5):
        mb.box((x, 12.1, 3.4), (3.4, 0.2, 6), EMBER)
    mb.box((20, 12.1, 9.4), (13, 0.2, 1.2), WARM)
    for k in range(3):
        mb.cylinder_z((11 + k * 8, -13, 0), 3.2, 12, 14, STEEL, top=STEEL_DARK)
        mb.cylinder_z((11 + k * 8, -13, 10.6), 3.32, 0.4, 14, EMBER)
    mb.cylinder_z((30, -4, 0), 1.6, 30, 12, RUST, top_radius=1.1)
    mb.cylinder_z((30, -4, 29.4), 1.35, 0.6, 12, RED)
    mb.bake_occlusion(strength=0.4, rays=16, reach=5.0)
    return mb


def signal_mast():
    """72 m lattice mast with rings of ember light, held by cables."""
    mb = MeshBuilder()
    mb.box((0, 0, 0.4), (9, 9, 2.4), STEEL_DARK)
    lattice(mb, 5.6, 1.4, 1.6, 66, 9, STEEL, 0.36)
    for z, r in ((20, 3.4), (38, 2.7), (56, 2.0)):
        mb.cylinder_z((0, 0, z), r, 0.7, 12, EMBER)
    mb.box((0, 0, 69), (0.4, 0.4, 7), STEEL)
    mb.box((0, 0, 72.8), (1.1, 1.1, 1.1), RED, skip_bottom=False)
    for k in range(3):
        a = math.pi / 6 + k * 2 * math.pi / 3
        x, y = 23 * math.cos(a), 23 * math.sin(a)
        for z in (30, 54):
            mb.beam((x, y, 0.8), (0, 0, z), 0.13, STEEL)
        mb.box((x, y, 0), (2, 2, 2.4), STEEL_DARK)
        mb.box((x, y, 1.5), (0.7, 0.7, 0.6), RED)
    block(mb, 9, 3, 6, 5, 3, RUST)
    mb.box((9, 5.56, 1.6), (3.6, 0.12, 1.3), WARM)
    return mb


def brine_pans():
    """Six shallow evaporation ponds, each a different shade of sunset."""
    mb = MeshBuilder()
    mb.box((0, 0, -0.9), (45, 31, 3.4), SALT)
    shades = ("#e8798a", "#e0683c", "#5fb0b0", "#f0a25a", "#b8587a", "#7fc0b0")
    for k, c in enumerate(shades):
        x, y = (k % 3 - 1) * 14.6, (k // 3 - 0.5) * 14.6
        mb.box((x, y, 0.84), (13, 13, 0.1), Paint(c, glow=0.34))
    for x, y in ((-7.3, 0), (7.3, 0)):
        salt_cone(mb, x, y, 1.6, 2.6)
    return mb


def desert_camp():
    """Lit tents around a fire."""
    mb = MeshBuilder()
    for k in range(5):
        a = 0.5 + k * 1.22
        x, y, r = 9 * math.cos(a), 9 * math.sin(a), 3.6 if k % 2 else 4.4
        cloth = CANVAS_RED if k % 2 else CANVAS
        mb.cylinder_z((x, y, -3), r, 5.0, 8, cloth, top_radius=r * 0.96)
        mb.cylinder_z((x, y, 2.0), r * 1.12, 2.9, 8, cloth, top_radius=0.15)
        mb.box((x, y, 5.1), (0.14, 0.14, 1.0), STEEL_DARK)
    mb.cylinder_z((0, 0, -2.5), 1.5, 2.9, 8, ROCK, top=STEEL_DARK)
    mb.cylinder_z((0, 0, 0.4), 0.9, 1.9, 6, EMBER, top_radius=0.1)
    for x, y in ((3, 2), (-3, 1), (1, -3)):
        mb.box((x, y, -0.6), (2.2, 0.7, 2.5), RUST)
    return mb


def red_rocks():
    rng = random.Random(72)
    mb = MeshBuilder()
    for x, y, r, h in ((0, 0, 7, 15), (9, 3, 4.6, 9), (-7, 5, 4, 6.5), (4, -8, 3.4, 4.5)):
        rock(mb, x, y, r, h, ROCK, rng, top=ROCK_TOP, sides=8, levels=4)
    return mb


def salt_crust():
    """Cracked plates of dry salt lying on the desert floor."""
    rng = random.Random(73)
    mb = MeshBuilder()
    for q in range(-3, 4):
        for c in range(-3, 4):
            x, y = (q + c * 0.5) * 6.4, c * 5.5
            if math.hypot(x, y) > 19:
                continue
            n = 6
            r = rng.uniform(2.9, 3.4)
            turns = [math.pi / 6 + k * math.pi / 3 for k in range(n)]
            ids = [mb.vert(x + r * math.cos(a), y + r * math.sin(a), 0.55) for a in turns]
            mb.face(ids, SALT if rng.random() < 0.5 else SALT_SHADE)
            low = [mb.vert(mb.verts[v][0], mb.verts[v][1], -3.0) for v in ids]
            mb.bridge(low, ids, SALT_SHADE)
    return mb


PIECES = {
    "salt_works": (salt_works, 38), "signal_mast": (signal_mast, 25), "brine_pans": (brine_pans, 27),
    "desert_camp": (desert_camp, 14), "red_rocks": (red_rocks, 13), "salt_crust": (salt_crust, 21),
}
LIT = ("salt_works", "desert_camp", "brine_pans")
LANDMARKS = {"Salt works": "salt_works", "Signal mast": "signal_mast"}


def ground_height(b, x, z, clear, h):
    """Dead flat by the road, with long dunes on the horizon."""
    crest = 1 - abs(noise(x + 0.5 * z, z * 0.4, 70, 0.9))
    return h + smoothstep(120, 240, clear) * 24 * crest ** 2


def ground_colour(b, x, z, colour):
    """Pale drifts of salt over darker sand."""
    salt = smoothstep(0.1, 0.6, noise(x, z, 60, 4.0))
    return tuple(c * (1 - 0.6 * salt) + s * 0.6 * salt for c, s in zip(colour, (0.86, 0.76, 0.68)))


def extras(b):
    """Salt crust, rocks and camps beside the road."""
    line_road(b, [("salt_crust", 40, 34, 3), ("red_rocks", 24, 22, 2), ("desert_camp", 26, 26, 1),
                  ("brine_pans", 46, 32, 2)], skip=0.3, space=8)
    scatter(b, [("red_rocks", 4), ("desert_camp", 2), ("brine_pans", 3), ("salt_crust", 4)], 40, limit=1.8)
