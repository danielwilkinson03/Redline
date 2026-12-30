"""Highglass Pass: a cold road under snow peaks, past a lodge and a frozen lake."""
import math
import random

from rl_mesh import MeshBuilder, Paint
from rl_places import (bare_slopes, block, flatten, gable_roof, line_road, noise, pine, rock,
                       scatter, smoothstep, wall_lights)

SNOW = Paint("#dbe8f2")
SNOW_SHADE = Paint("#9fb8cc")
NEEDLES = Paint("#24443f")
FROSTED = Paint("#8fb0b8")
LOG = Paint("#5a3d2c")
LOG_DARK = Paint("#3c2a22")
STONE = Paint("#4d5866")
STEEL = Paint("#5d6b7a")
AMBER = Paint("#ff9a56", glow=0.9)
WARM = Paint("#ffc583", glow=0.85)
ICE_GLOW = Paint("#9cdcf0", glow=0.4)
RED = Paint("#ff3b30", glow=1.0)

VERGE = "#8ea6ba"
GROUND = ("#54708c", "#c3d6e4")
WATER = False
FILLER_COUNT = 0        # extras scatters its own, on level ground
LAKE_R = 58.0


def snow_pines():
    rng = random.Random(41)
    mb = MeshBuilder()
    for k in range(9):
        a, r = k * 2.4, 1.5 + 2.6 * math.sqrt(k)
        pine(mb, r * math.cos(a), r * math.sin(a), rng.uniform(8, 15), NEEDLES if k % 3 else FROSTED, SNOW, z=-0.5)
    return mb


def chalet():
    rng = random.Random(42)
    mb = MeshBuilder()
    block(mb, 0, 0, 10, 9, 2.4, STONE)
    mb.box((0, 0, 4.2), (10.6, 9.6, 3.6), LOG)
    gable_roof(mb, 0, 0, 6.0, 10.6, 9.6, 4.4, SNOW, LOG, eaves=1.6, along="y")
    mb.box((3, -2, 9.6), (1.1, 1.1, 3.2), STONE, top=SNOW)
    wall_lights(mb, 0, 0, 10.6, 9.6, 2.6, 5.9, 3, 1, rng, 0.85)
    mb.box((0, 5.6, 2.7), (10.6, 1.8, 0.25), LOG_DARK, skip_bottom=False)
    mb.box((0, 4.9, 7.6), (1.8, 0.14, 1.6), WARM)
    mb.bake_occlusion(strength=0.45, rays=16, reach=3.0)
    return mb


def snow_rocks():
    rng = random.Random(43)
    mb = MeshBuilder()
    for x, y, r, h in ((0, 0, 5.5, 7.5), (6, 2.5, 3.2, 3.6), (-5, 3, 2.6, 2.6), (2, -6, 2.8, 4.2)):
        rock(mb, x, y, r, h, STONE, rng, top=SNOW)
    return mb


def mountain_lodge():
    """Big timber lodge with a glowing glass front, 46 m wide."""
    rng = random.Random(44)
    mb = MeshBuilder()
    block(mb, 0, 0, 48, 20, 3.5, STONE, top=SNOW_SHADE)
    for x, w, h in ((-15, 17, 7.5), (15, 17, 7.5)):
        mb.box((x, -1, 3.5 + h / 2), (w, 14, h), LOG)
        gable_roof(mb, x, -1, 3.5 + h, w, 14, 5.2, SNOW, LOG, eaves=1.4)
        wall_lights(mb, x, -1, w, 14, 4.4, 3.2 + h, 5, 2, rng, 0.75)
    mb.box((0, 0, 8.5), (14, 18, 10), LOG_DARK)
    gable_roof(mb, 0, 0, 13.5, 14, 18, 9, SNOW, LOG_DARK, eaves=2.0, along="y")
    for k in range(4):
        mb.box((-4.8 + k * 3.2, 9.06, 8.2), (2.6, 0.14, 7.6), WARM)
    a = [mb.vert(5.6, 9.1, 13.4), mb.vert(-5.6, 9.1, 13.4), mb.vert(0, 9.1, 20.2)]
    mb.face(a, AMBER)
    for x in (-21, -11, 11, 21):
        mb.box((x, 9.4, 4.6), (0.4, 0.4, 2.2), LOG_DARK)
        mb.box((x, 9.4, 6.0), (0.8, 0.8, 0.8), AMBER, skip_bottom=False)
    mb.box((-9, -5, 17), (2.4, 2.4, 9), STONE, top=SNOW)
    for x, y, h in ((-27, 5, 13), (-29, -5, 16), (27, 4, 12), (29, -6, 15)):
        pine(mb, x, y, h, NEEDLES, SNOW)
    mb.bake_occlusion(strength=0.45, rays=16, reach=5.0)
    return mb


def frozen_lake():
    """A sheet of ice with lit cracks, a ring of lanterns and a few fishing huts."""
    rng = random.Random(45)
    mb = MeshBuilder()
    n = 36
    shore = [LAKE_R * (0.80 + 0.10 * math.sin(3 * a) + 0.07 * math.cos(5 * a + 1))
             for a in (2 * math.pi * k / n for k in range(n))]

    def ring(f, z):
        return [mb.vert(shore[k] * f * math.cos(2 * math.pi * k / n), shore[k] * f * math.sin(2 * math.pi * k / n), z)
                for k in range(n)]
    bank, edge = ring(1.12, -1.2), ring(1.0, 1.1)
    mb.bridge(bank, edge, SNOW, True)
    ice0, ice1, ice2 = ring(0.96, 0.7), ring(0.62, 0.7), ring(0.28, 0.7)
    mb.bridge(edge, ice0, SNOW_SHADE)
    mb.bridge(ice0, ice1, Paint("#7fb4cc"), True)
    mb.bridge(ice1, ice2, Paint("#5e9cbd"), True)
    mb.face(ice2, Paint("#4a86ab"))
    for k in range(7):
        a = k * 0.9 + rng.uniform(-0.2, 0.2)
        p = (4 * math.cos(a), 4 * math.sin(a))
        for step in range(4):
            a += rng.uniform(-0.6, 0.6)
            q = (p[0] + 9 * math.cos(a), p[1] + 9 * math.sin(a))
            mb.beam((*p, 0.72), (*q, 0.72), 0.35, ICE_GLOW, height=0.08)
            p = q
    for k in range(0, n, 2):
        a = 2 * math.pi * k / n
        x, y = shore[k] * 0.99 * math.cos(a), shore[k] * 0.99 * math.sin(a)
        mb.box((x, y, 1.9), (0.2, 0.2, 2.0), LOG_DARK)
        mb.box((x, y, 3.0), (0.7, 0.7, 0.8), AMBER, skip_bottom=False)
    for x, y in ((14, 18), (-20, 9), (6, -22)):
        mb.box((x, y, 1.9), (3.4, 3.0, 2.4), Paint("#a8432f"))
        gable_roof(mb, x, y, 3.1, 3.4, 3.0, 1.4, SNOW, LOG, eaves=0.3)
        mb.box((x, y + 1.55, 1.9), (1.2, 0.1, 1.2), WARM)
    return mb


def lift_tower():
    """Cable lift pylon with a lit cabin, one 48 m span long."""
    mb = MeshBuilder()
    mb.box((0, 0, 3), (1.3, 1.3, 26), STEEL, taper=(0.6, 0.6))
    mb.box((0, 0, 16), (7.4, 0.8, 0.8), STEEL, skip_bottom=False)
    mb.box((0, 0, 16.8), (0.6, 0.6, 0.6), RED, skip_bottom=False)
    for x in (-3.4, 3.4):
        for k in range(4):
            y0, y1 = -24 + k * 12, -12 + k * 12
            z0, z1 = (16.4 - 1.6 * (1 - (abs(y) / 24 - 1) ** 2) for y in (y0, y1))
            mb.beam((x, y0, z0), (x, y1, z1), 0.12, STEEL)
    for x, y in ((-3.4, 9), (3.4, -12)):
        mb.box((x, y, 14.0), (0.14, 0.14, 2.6), STEEL)
        mb.box((x, y, 11.8), (2.2, 2.8, 2.4), WARM, top=SNOW, skip_bottom=False)
        mb.box((x, y, 10.8), (2.4, 3.0, 0.8), Paint("#b0452e"), skip_bottom=False)
    return mb


PIECES = {
    "snow_pines": (snow_pines, 9), "chalet": (chalet, 8.5), "snow_rocks": (snow_rocks, 8.5),
    "mountain_lodge": (mountain_lodge, 31), "frozen_lake": (frozen_lake, 60), "lift_tower": (lift_tower, 6),
}
LIT = ("chalet", "mountain_lodge")
LANDMARKS = {"Mountain lodge": "mountain_lodge", "Frozen lake": "frozen_lake"}


def ground_height(b, x, z, clear, h):
    """Peaks all round, starting well back from the road so they never hide the race."""
    rise = smoothstep(55, 235, clear)
    ridge = 1 - abs(noise(x, z, 95, 0.7))
    h += rise * (30 + 95 * ridge ** 2) + smoothstep(18, 60, clear) * 4 * noise(x, z, 38, 2.0)
    for spot in b.landmark_spots:
        i, _ = b.t.nearest(spot[0], spot[1])
        h = flatten(b, x, z, clear, h, spot, float(b.t.pos[i, 1]) - 0.8, 40)
    return h


def ground_colour(b, x, z, colour):
    """Bare rock where the peaks are too steep for snow."""
    return bare_slopes(b, x, z, colour, (0.24, 0.29, 0.36))


def extras(b):
    """A cable lift beside the lodge, then pines, rocks and chalets."""
    x, _, z, yaw, _ = b.places["mountain_lodge"][0]
    along, back = (math.cos(yaw), -math.sin(yaw)), (math.sin(yaw), math.cos(yaw))
    # The spans are level, so every tower stands at one height, on the flattest line that has room
    best = None
    for way in (-1, 1):
        for start in range(44, 200, 12):
            for behind in range(-40, 60, 10):
                line = [(x + along[0] * way * m + back[0] * behind, z + along[1] * way * m + back[1] * behind)
                        for m in range(start - 24, start + 48 * 3 + 25, 24)]
                if all(b.clear(*p, 7, 3) for p in line):
                    heights = [b.ground_at(*p) for p in line]
                    if best is None or max(heights) - min(heights) < best[0]:
                        best = (max(heights) - min(heights), max(heights), line[1::2])
    if best and best[0] < 8:
        for px, pz in best[2]:
            b.place("lift_tower", (px, best[1], pz), (along[0], 0, along[1]))
    line_road(b, [("snow_pines", 18, 18, 4), ("snow_rocks", 15, 15, 1), ("chalet", 13, 13, 1)], skip=0.35)
    scatter(b, [("snow_pines", 8), ("chalet", 3), ("snow_rocks", 3)], 50)
