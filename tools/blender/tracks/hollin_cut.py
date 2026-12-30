"""Hollin Cut: a river gorge. The lap runs down one wall and back up the other, with the river far below."""
import math
import random

import numpy as np

from build_scenery import WARM
from rl_mesh import MeshBuilder, Paint
from tracks import parts

VERGE = "#2a322c"
GROUND = ("#1c2820", "#40533f")
FILLER_COUNT = 0
LANDMARKS = {"Rope bridge": "rope_bridge", "Waterfall": "waterfall"}
LIT = ("cliff_house", "waterfall", "rope_bridge")

DEPTH = 24.0        # how far the gorge drops inside the lap
RAVINE = 19.0       # and the side ravine under the rope bridge
ROCK = ("#59605a", "#4a524e", "#6a6d62")
FOAM = Paint("#d8efe6", glow=0.55)
FALL = Paint("#8fc4bd", glow=0.35)
ROPE = Paint("#8a7350")
PLANK = Paint("#6e5436")


def span(mb, p0, p1, sag, posts=True):
    """Rope bridge between two points, planks and all, with lanterns along the ropes."""
    p0, p1 = np.array(p0, float), np.array(p1, float)
    n = max(8, int(np.linalg.norm(p1 - p0) / 2.2))
    along = (p1 - p0) * [1, 1, 0]
    along /= np.linalg.norm(along)
    side = np.array([-along[1], along[0], 0])
    turn = math.atan2(along[1], along[0])
    line = [p0 + (p1 - p0) * k / n - np.array([0, 0, sag * (1 - (2 * k / n - 1) ** 2)]) for k in range(n + 1)]
    for k in range(n):
        a, b = line[k], line[k + 1]
        mb.box((a + b) / 2, (np.linalg.norm(b - a) * 0.8, 2.4, 0.16), PLANK, turn=turn, skip_bottom=False)
        for s in (-1.3, 1.3):
            up = np.array([0, 0, 1.3])
            mb.beam(a + side * s + up, b + side * s + up, 0.14, ROPE)
            if k % 2:
                mb.beam(a + side * s, a + side * s + up, 0.1, ROPE)
        if k % 4 == 2:
            mb.box(a + side * 1.3 + np.array([0, 0, 1.75]), (0.5, 0.5, 0.65), parts.LANTERN, skip_bottom=False)
    if posts:
        for p in (p0, p1):
            for s in (-1.7, 1.7):
                q = p + side * s
                mb.box((q[0], q[1], q[2] + 1.0), (0.7, 0.7, 6.0), parts.BARK, turn=turn)
            mb.beam(p - side * 2.4 + [0, 0, 3.7], p + side * 2.4 + [0, 0, 3.7], 0.55, parts.BARK)


def rope_bridge():
    """Footbridge over a side ravine, between two rock stacks. Its origin is the ravine floor."""
    mb = MeshBuilder()
    rng = random.Random(3)
    for s in (-1, 1):
        parts.lathe(mb, (s * 23, 0, 0), [(7.6, -2), (6.6, 8), (6.0, 17), (4.6, RAVINE + 3)], 9,
                    lambda i: Paint(ROCK[i % 3]), smooth=False)
        parts.blob(mb, (s * 26, -4, RAVINE + 2), (3.6, 3.2, 3.0), ROCK[2], rng, 7, 3, 0.2)
        mb.add(parts.conifer(4 + s, "#24452f", 9, 2.4, 3), offset=(s * 26.5, 2.0, RAVINE + 3))
    span(mb, (-19.5, 0, RAVINE + 3.1), (19.5, 0, RAVINE + 3.1), 3.2)
    mb.bake_occlusion(strength=0.45, rays=16, reach=4.0)
    return mb


def waterfall():
    """The river's side stream dropping 34 m off the cliff in three leaps."""
    mb = MeshBuilder()
    rng = random.Random(11)
    # Rock steps, highest at the back
    for y, z, w in ((-16, 34, 46), (-7, 21, 42), (2, 9, 36)):
        n = 7
        for k in range(n):
            x = -w / 2 + w * (k + 0.5) / n
            mid = abs(k - 3) == 0
            h = z - (1.6 if mid else rng.uniform(-3.0, 2.0))
            mb.box((x, y + rng.uniform(-1, 1) * (not mid), h / 2 - 4), (w / n * 1.12, 12, h + 8), Paint(rng.choice(ROCK)),
                   taper=(0.9, 0.86))
    # Sheets of water: slightly uneven strips, brighter at the lip and the foot
    for y, top, foot in ((-10.4, 32.4, 19.6), (-1.6, 19.4, 7.6), (7.6, 7.4, -0.2)):
        for k in range(6):
            x = -2.9 + k * 1.0
            q = [mb.vert(x + 1.02, y + 0.9, foot), mb.vert(x, y + 0.9 + 0.3 * (k % 2), foot),
                 mb.vert(x, y - 0.4, top), mb.vert(x + 1.02, y - 0.4, top)]
            mb.face(q, FOAM if k % 3 == 1 else FALL)
        for k in range(7):
            parts.blob(mb, (rng.uniform(-4, 4), y + 1.5 + rng.uniform(-0.5, 1.5), foot + 0.2), (1.3, 1.1, 0.7), "#d8efe6", rng, 5, 2)
        mb.box((0, y - 3.4, top + 0.05), (5.6, 6.2, 0.12), FALL)
    pool = [mb.vert(11 * math.cos(a), 15 + 7.5 * math.sin(a), 0.25) for a in (2 * math.pi * k / 14 for k in range(14))]
    mb.face(pool, Paint("#3f8088", glow=0.3))
    for k in range(12):
        a = 2 * math.pi * k / 12
        parts.blob(mb, (11.6 * math.cos(a), 15 + 8 * math.sin(a), 0.1), (1.6, 1.4, 1.1), rng.choice(ROCK), rng, 6, 2, 0.2)
    for x, y, z in ((-17, -12, 34), (15, -14, 35), (-13, -3, 21), (17, -2, 20), (-14, 6, 8)):
        mb.add(parts.conifer(int(x) & 7, "#24452f", 10, 2.6, 3), offset=(x, y, z - 1.0))
    mb.bake_occlusion(strength=0.55, rays=16, reach=6.0)
    return mb


def cliff_house():
    """Timber house on stilts, hung off the slope."""
    mb = MeshBuilder()
    for x in (-4.5, 0, 4.5):
        for y in (-3, 4.8):
            mb.box((x, y, -2.0), (0.45, 0.45, 10), parts.BARK)
    mb.box((0, 1.4, 2.8), (12.5, 11.5, 0.35), PLANK, skip_bottom=False)
    mb.add(parts.cottage(4, "#6b4c34", "#2e3a36", size=(10.5, 7, 4.0), rise=3.4, lit=0.85, rows=1), offset=(0, -0.6, 3.0))
    for x in (-6, -2, 2, 6):
        mb.box((x, 7.0, 3.6), (0.16, 0.16, 1.4), parts.BARK)
    mb.beam((-6.2, 7.0, 4.2), (6.2, 7.0, 4.2), 0.16, ROPE)
    mb.box((6, 7.0, 4.7), (0.5, 0.5, 0.65), parts.LANTERN, skip_bottom=False)
    return mb


def pine():
    return parts.conifer(5, "#24462f", height=20, spread=4.2, tiers=4)


def pine_slim():
    return parts.conifer(9, "#2f5238", height=15, spread=3.0, tiers=4)


def crag():
    """Slabs of layered rock standing out of the slope."""
    mb = MeshBuilder()
    rng = random.Random(6)
    for k in range(5):
        w, h = rng.uniform(5, 9), rng.uniform(5, 13)
        mb.box((-9 + k * 4.4, rng.uniform(-2, 2), h / 2 - 3), (w, rng.uniform(5, 8), h + 6), Paint(ROCK[k % 3]),
               turn=rng.uniform(-0.3, 0.3), taper=(0.62, 0.5), top=Paint("#465239"))
    mb.bake_occlusion(strength=0.5, rays=16, reach=4.0)
    return mb


def rocks():
    return parts.boulders(4, "#4d524c", 2.2, 4)


def bush():
    mb = MeshBuilder()
    rng = random.Random(2)
    for x, y, r in ((0, 0, 1.5), (1.4, 0.8, 1.0)):
        parts.blob(mb, (x, y, r * 0.5), (r, r, r * 0.8), "#3f5a37", rng, 6, 2, 0.2)
    return mb


PIECES = {
    "rope_bridge": (rope_bridge, 30), "waterfall": (waterfall, 26), "cliff_house": (cliff_house, 9), "pine": (pine, 3.8),
    "pine_slim": (pine_slim, 2.8), "crag": (crag, 11), "rocks": (rocks, 4.4), "bush": (bush, 2.6),
}


def ground_height(b, x, z, clear, h):
    if parts.inside(b, x, z):
        return h - DEPTH * parts.ramp(2, 26, clear) * (0.92 + 0.16 * parts.noise(x, z, 40, 3))
    # Outside, the gorge walls climb in ledges
    climb = 62 * parts.ramp(24, 210, clear) * (0.75 + 0.5 * parts.noise(x, z, 80, 7))
    ledge = 9.0
    step = math.floor(climb / ledge)
    climb = ledge * (step + parts.ramp(0.45, 1.0, climb / ledge - step))
    bx, bz, _ = b.landmark_spots[0]
    i, _ = b.t.nearest(bx, bz)
    out = np.array([bx, bz]) - b.t.xz[i]
    out /= np.linalg.norm(out)
    u, v = (x - bx) * out[0] + (z - bz) * out[1], (z - bz) * out[0] - (x - bx) * out[1]
    # The side ravine under the rope bridge
    cut = math.exp(-(v / 13.0) ** 2) * parts.ramp(3, 22, clear) * parts.ramp(-60, -30, u) * (1 - parts.ramp(60, 150, u))
    near = 1 - parts.ramp(24, 52, math.hypot(x - bx, z - bz))
    climb *= 1 - near
    wx, wz, r = b.landmark_spots[1]
    climb *= parts.ramp(r * 0.6, r + 22, math.hypot(x - wx, z - wz))
    return h + climb - RAVINE * cut


def ground_colour(b, x, z, colour):
    y = b.ground_at(x, z)
    a = 14.0
    slope = max(abs(b.ground_at(x + a, z) - b.ground_at(x - a, z)), abs(b.ground_at(x, z + a) - b.ground_at(x, z - a))) / (2 * a)
    rock = parts.mix((0.30, 0.31, 0.27), (0.46, 0.44, 0.36), 0.5 + 0.5 * math.sin(y * 0.9))
    return parts.mix(colour, rock, 0.85 * parts.ramp(0.22, 0.5, slope))


def extras(b):
    t = b.t
    parts.drop_floating_stands(b)
    low = float(t.pos[:, 1].min()) - DEPTH + 9.0
    parts.water_sheet(b, "river", low, reach=400.0)
    # Two footbridges right across the gorge, from wall to wall
    mb = MeshBuilder()
    for m in (640, 1090):
        i = t.at(m)
        side = t.pit_side
        a = t.point(i, side * (t.wall[(side + 1) // 2][i] + 3.0))
        way = t.right[i] * side
        far = None
        for step in range(20, 260, 2):
            p = a + way * step
            j, d = t.nearest(p[0], p[2])
            if min((j - i) % t.n, (i - j) % t.n) > 60 and d < t.wall[(side + 1) // 2][j] + 4.0:
                far = p
                far[1] = t.pos[j][1]
                break
        if far is None:
            print(f"  no far side for the footbridge at {m} m")
            continue
        span(mb, (a[0], -a[2], a[1] + 0.4), (far[0], -far[2], far[1] + 0.4), 5.0)
        for f in np.linspace(0, 1, 12):
            q = a + (far - a) * f
            b.taken.append((q[0], q[2], 5.0))
    b.finish(mb, "footbridges", "rl_prop")
    dry = lambda x, z: b.ground_at(x, z) > low + 0.8
    turn = lambda x, z: parts.facing_road(b, x, z)
    # Keep big rocks out of the view of the landmarks
    open_view = lambda x, z: dry(x, z) and all(math.hypot(x - p, z - q) > 65 for p, q, _ in b.landmark_spots)
    parts.scatter(b, ["cliff_house"], 16, 51, flat=5.0, near=(2, 40), scale=(0.9, 1.1), where=dry, turn=turn)
    parts.scatter(b, ["crag"], 46, 52, flat=9.0, settle=True, near=(3, 70), scale=(0.7, 1.3), where=open_view, turn=turn)
    parts.scatter(b, ["pine", "pine_slim"], 330, 53, near=(1.5, 75), scale=(0.7, 1.3), where=dry)
    parts.spread(b, ["pine"], 130, 54, gap=60, scale=(0.9, 1.5), where=dry)
    parts.scatter(b, ["rocks", "bush", "bush"], 170, 55, settle=True, near=(1, 30), scale=(0.7, 1.5), where=dry)
