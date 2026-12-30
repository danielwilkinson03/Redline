"""Mirewater: a causeway road across a shallow lake, with reed beds, jetties and lantern boats."""
import math
import random

from build_scenery import WARM
from rl_mesh import MeshBuilder, Paint
from tracks import parts

VERGE = "#2b3a34"
GROUND = ("#17231f", "#3c5243")
FILLER_COUNT = 0
LANDMARKS = {"Old boathouse": "boathouse", "Reed-cutter's windmill": "windmill"}
LIT = ("boathouse", "windmill", "stilt_hut")

WATER_BELOW = 2.2       # lake level under the lowest road
TIMBER = Paint("#54432f")
TIMBER_DARK = Paint("#392e22")
THATCH = "#7a6a40"
REED = ("#6f7f4a", "#5d7044", "#87874e")


def reeds(seed=1, count=11, tall=2.6):
    rng = random.Random(seed)
    mb = MeshBuilder()
    for k in range(count):
        a, r = rng.uniform(0, 6.28), 1.7 * math.sqrt(rng.random())
        x, y, h, w = r * math.cos(a), r * math.sin(a), tall * rng.uniform(0.6, 1.1), 0.13
        lean = rng.uniform(-0.35, 0.35)
        tone = Paint(rng.choice(REED))
        base = [mb.vert(x + w * math.cos(t), y + w * math.sin(t), -1.4) for t in (a, a + 2.09, a + 4.19)]
        tip = mb.vert(x + lean, y + lean * 0.6, h)
        for i in range(3):
            mb.face((base[i], base[(i + 1) % 3], tip), tone)
        if k % 3 == 0:
            mb.box((x + lean * 0.8, y + lean * 0.5, h * 0.86), (0.2, 0.2, 0.6), Paint("#5a3d28"))
    return mb


def lilies():
    rng = random.Random(3)
    mb = MeshBuilder()
    for k in range(7):
        x, y, r = rng.uniform(-3, 3), rng.uniform(-3, 3), rng.uniform(0.5, 0.95)
        mb.face([mb.vert(x + r * math.cos(t * 1.0472), y + r * math.sin(t * 1.0472), 0.06 + k * 0.004) for t in range(6)],
                Paint(("#3f6b45", "#4f7a4a")[k % 2]))
        if k % 3 == 0:
            mb.box((x, y, 0.22), (0.4, 0.4, 0.3), Paint("#f0d9c0", glow=0.3), taper=(0.4, 0.4))
    return mb


def rowboat(mb=None, at=(0, 0, 0), turn=0.0):
    boat = MeshBuilder()
    outline = [(-0.55, -2.2), (0.55, -2.2), (0.9, -0.6), (0.8, 1.0), (0.0, 2.6), (-0.8, 1.0), (-0.9, -0.6)]
    boat.plate([(x * 0.7, y * 0.85) for x, y in outline], -0.35, 0.18, TIMBER_DARK)
    rim = [boat.vert(x, y, 0.55) for x, y in outline]
    low = [boat.vert(x * 0.75, y * 0.88, 0.0) for x, y in outline]
    boat.bridge(low, rim, Paint("#6b3f2e"))
    inner = [[boat.vert(x * s, y * s, z) for x, y in outline] for s, z in ((0.75, 0.2), (1.0, 0.55))]
    boat.bridge(inner[1], inner[0], TIMBER)
    for y in (-1.2, 0.5):
        boat.box((0, y, 0.38), (1.3, 0.35, 0.08), TIMBER)
    boat.box((0, 2.1, 1.2), (0.1, 0.1, 1.6), TIMBER_DARK)
    boat.box((0, 2.1, 2.1), (0.4, 0.4, 0.5), parts.LANTERN, skip_bottom=False)
    if mb is None:
        return boat
    mb.add(boat, offset=at, turn=turn)
    return mb


def lantern_boat():
    return rowboat()


def deck(mb, x0, x1, y0, y1, z, piles=4.0):
    mb.box(((x0 + x1) / 2, (y0 + y1) / 2, z), (x1 - x0, y1 - y0, 0.25), TIMBER, skip_bottom=False)
    for i in range(int((x1 - x0) / piles) + 1):
        for j in range(int((y1 - y0) / piles) + 1):
            mb.box((min(x1 - 0.2, x0 + 0.2 + i * piles), min(y1 - 0.2, y0 + 0.2 + j * piles), z - 1.6), (0.32, 0.32, 4.2), TIMBER_DARK)


def boathouse():
    """Big tarred boathouse with its doors open over the water and boats inside."""
    mb = MeshBuilder()
    wall, roof = Paint("#4a3b30"), Paint("#38453f")
    # Front half on land (toward the road), slipway at the back over the lake
    parts.gable(mb, (0, 0, 0.6), (24, 15, 6.5), 6.5, wall, roof, eaves=1.2)
    for s in (-1, 1):
        for k in range(4):
            mb.box((-9 + k * 6, s * 7.56, 4.4), (2.2, 0.14, 1.8), WARM if (k + s) % 3 else Paint("#d9893c", glow=0.45))
        for k in range(9):
            mb.box((-12 + k * 3, s * 7.55, 3.6), (0.3, 0.2, 6.6), TIMBER_DARK)
    mb.box((12.1, 0, 3.4), (0.2, 8, 5.6), Paint("#d9893c", glow=0.5))
    mb.box((-12.1, 0, 3.4), (0.2, 6, 5.0), TIMBER_DARK)
    mb.box((0, 7.7, 2.2), (4.2, 0.2, 3.6), Paint("#ffb65a", glow=0.6))
    mb.box((0, 0, 14.2), (3.0, 3.0, 2.2), wall)
    mb.box((0, 0, 14.5), (3.1, 3.1, 1.0), WARM)
    parts.lathe(mb, (0, 0, 15.3), [(2.6, 0), (0.05, 2.2)], 4, roof, smooth=False, turn=math.pi / 4)
    deck(mb, 12, 28, -6, 6, 0.5)
    deck(mb, -14, 14, -17, -8, 0.3)
    for x, y, t in ((20, -9, 0.2), (24, 9, 1.7), (-6, -20, 1.4), (6, -20.5, 1.8)):
        rowboat(mb, (x, y, -0.4), t)
    for x, y in ((27.5, -5.5), (27.5, 5.5), (-13.5, -16.5), (13.5, -16.5), (13, 6)):
        mb.box((x, y, 1.9), (0.18, 0.18, 3.0), TIMBER_DARK)
        mb.box((x, y, 3.6), (0.6, 0.6, 0.75), parts.LANTERN, skip_bottom=False)
    mb.bake_occlusion(strength=0.5, rays=20, reach=4.0)
    return mb


def windmill():
    """Thatched smock mill, 25 m to the cap, that pumps the reed beds dry."""
    mb = MeshBuilder()
    rng = random.Random(4)
    parts.lathe(mb, (0, 0, 0), [(6.4, -3), (6.0, 3.4)], 8, Paint("#6a4a3e"), smooth=False)
    parts.lathe(mb, (0, 0, 3.4), [(7.6, 0), (7.6, 0.35)], 8, TIMBER, smooth=False)
    parts.lathe(mb, (0, 0, 3.7), [(5.4, 0), (4.4, 7), (3.5, 14.5)], 8, lambda i: parts.shade(THATCH, 0.9 + 0.12 * i), smooth=False)
    parts.lathe(mb, (0, 0, 18.2), [(4.1, 0), (4.0, 1.4), (2.6, 3.6), (0.3, 4.6)], 8, Paint("#3d4a42"), smooth=False)
    for k in range(8):
        a = 2 * math.pi * k / 8 + math.pi / 8
        mb.box((7.3 * math.cos(a), 7.3 * math.sin(a), 4.4), (0.14, 0.14, 1.1), TIMBER_DARK)
    for z, y in ((1.6, 5.75), (6.2, 4.75), (10.8, 4.1), (15.0, 3.45)):
        mb.box((0, y, z), (1.3, 0.35, 1.7), WARM)
        mb.box((0, -y, z), (1.3, 0.35, 1.7), WARM)
    # Sails, facing the road
    hub = (0, 5.4, 19.4)
    mb.beam((0, 1, 19.4), (0, 5.8, 19.4), 0.9, TIMBER_DARK)
    for k in range(4):
        a = math.pi / 4 + k * math.pi / 2 + 0.22
        c, s = math.cos(a), math.sin(a)
        mb.beam(hub, (c * 13.5, 5.4, 19.4 + s * 13.5), 0.4, TIMBER)
        q = []
        for r, off in ((2.6, 0.1), (13.0, 0.1), (13.0, 2.7), (2.6, 2.1)):
            q.append((c * r - s * off, 5.45, 19.4 + s * r + c * off))
        cloth = Paint("#b9ae93")
        mb.face([mb.vert(*p) for p in q][::-1], cloth)
        mb.face([mb.vert(p[0], 5.35, p[2]) for p in q], cloth)
        for r in (3.5, 6, 8.5, 11):
            mb.beam((c * r, 5.52, 19.4 + s * r), (c * r - s * 2.4, 5.52, 19.4 + s * r + c * 2.4), 0.14, TIMBER_DARK)
        mb.box((c * 13.5, 5.6, 19.4 + s * 13.5), (0.5, 0.5, 0.5), parts.LANTERN, skip_bottom=False)
    # Reed stacks and a cutter's hut
    for x, y in ((-10, 5), (-12, 0), (10.5, 3), (-9.5, -6)):
        parts.lathe(mb, (x, y, 0), [(1.7, -1), (1.5, 1.4), (0.5, 3.4), (0.8, 4.0)], 7, lambda i: parts.shade("#8d7f4c", 0.8 + 0.15 * i),
                    smooth=False)
    mb.add(parts.cottage(3, "#5b4a3a", THATCH, size=(8, 6, 3), rise=3.2, lit=1.0, rows=1), offset=(11.5, -6.5, 0), turn=-0.5)
    mb.bake_occlusion(strength=0.5, rays=20, reach=4.0)
    return mb


def stilt_hut():
    mb = MeshBuilder()
    deck(mb, -5.5, 5.5, -4.5, 6.5, 2.2, 5.0)
    mb.add(parts.cottage(7, "#5a4a3a", THATCH, size=(7.5, 6, 3.2), rise=3.4, lit=0.95, rows=1), offset=(0, -0.8, 4.2 - 2.0 + 0.1))
    for k in range(5):
        mb.box((3.4, 7.0 + k * 0.6, 1.9 - k * 0.5), (1.6, 0.5, 0.12), TIMBER, skip_bottom=False)
    mb.box((-5.2, 6.2, 3.8), (0.16, 0.16, 3.2), TIMBER_DARK)
    mb.box((-5.2, 6.2, 5.5), (0.55, 0.55, 0.7), parts.LANTERN, skip_bottom=False)
    rowboat(mb, (-7.5, 2.5, -0.1), 0.2)
    return mb


def jetty():
    mb = MeshBuilder()
    deck(mb, -1.3, 1.3, -12, 6, 0.9, 5.5)
    deck(mb, -4.5, 4.5, -15, -12, 0.9, 4.2)
    for x, y in ((-4.2, -14.6), (4.2, -14.6), (1.2, -3)):
        mb.box((x, y, 2.2), (0.16, 0.16, 2.6), TIMBER_DARK)
        mb.box((x, y, 3.6), (0.5, 0.5, 0.65), parts.LANTERN, skip_bottom=False)
    rowboat(mb, (3.0, -7.5, 0.0), 0.1)
    return mb


def willow():
    """Drooping willow: a crown with curtains of leaves hanging to the water."""
    mb = MeshBuilder()
    rng = random.Random(5)
    parts.lathe(mb, (0, 0, 0), [(1.1, -2), (0.7, 1.5), (0.6, 5.5)], 6, parts.BARK, False)
    parts.blob(mb, (0, 0, 8.2), (4.6, 4.6, 2.8), "#4c6a3f", rng, 8, 2, 0.14)
    for k in range(11):
        a = 2 * math.pi * k / 11
        r0, r1, w = 3.7, rng.uniform(4.6, 5.6), 1.05
        c, s = math.cos(a), math.sin(a)
        low = rng.uniform(1.4, 3.6)
        q = [(c * r1 - s * w * 0.5, s * r1 + c * w * 0.5, low), (c * r1 + s * w * 0.5, s * r1 - c * w * 0.5, low),
             (c * r0 + s * w, s * r0 - c * w, 8.6), (c * r0 - s * w, s * r0 + c * w, 8.6)]
        tone = parts.shade("#58794a", rng.uniform(0.75, 1.1))
        parts.leaf(mb, q, tone)
    mb.bake_occlusion(strength=0.45, rays=16, reach=4.0)
    return mb


def alder():
    return parts.broadleaf(6, "#38543a", height=13, spread=5.0, lumps=3, segments=6, rings=2)


PIECES = {
    "boathouse": (boathouse, 24), "windmill": (windmill, 16), "stilt_hut": (stilt_hut, 8), "jetty": (jetty, 9),
    "willow": (willow, 5.2), "alder": (alder, 4.6), "reeds": (reeds, 1.6), "lilies": (lilies, 1.9),
    "lantern_boat": (lantern_boat, 2.4),
}


def ground_height(b, x, z, clear, h):
    # A shore that wanders in and out, and low islands beyond it
    shore = 5 + 30 * parts.noise(x, z, 85, 6) ** 1.6
    isle = parts.ramp(0.68, 0.78, parts.noise(x, z, 110, 12))
    under = parts.ramp(shore, shore + 24, clear) * (1 - isle)
    for lx, lz, r in b.landmark_spots:
        under *= parts.ramp(r - 4, r + 20, math.hypot(x - lx, z - lz))
    level = float(b.t.pos[:, 1].min())
    h = h * (1 - under) + (level - 7.5) * under
    # The boathouse stands just above the lake, with water under its docks at one side and the back
    lx, lz, r = b.landmark_spots[0]
    side, front = boathouse_axes(b, lx, lz, x, z)
    near = 1 - parts.ramp(r, r + 22, math.hypot(x - lx, z - lz))
    wet = parts.ramp(0, 9, max(side - 13, -front - 8))
    shelf = lake(b) + 0.95 - 3.6 * wet
    near *= parts.ramp(2, 16, clear)
    return h * (1 - near) + min(h, shelf) * near


def boathouse_axes(b, lx, lz, x, z):
    """How far a spot is to the boathouse's right and in front of it, as modelled."""
    i = b.t.at(next(m["at_m"] for m in b.data["scenery"]["landmarks"] if m["name"] == "Old boathouse"))
    front = b.t.right[i][[0, 2]] * (-1 if (lx - b.t.xz[i, 0]) * b.t.right[i, 0] + (lz - b.t.xz[i, 1]) * b.t.right[i, 2] > 0 else 1)
    dx, dz = x - lx, z - lz
    return -front[1] * dx + front[0] * dz, front[0] * dx + front[1] * dz


def ground_colour(b, x, z, colour):
    # Wet mud along the waterline
    wet = 1 - parts.ramp(0.4, 2.0, b.ground_at(x, z) - lake(b))
    return parts.mix(colour, (0.20, 0.17, 0.12), 0.7 * wet)


def lake(b):
    return float(b.t.pos[:, 1].min()) - WATER_BELOW


def extras(b):
    level = lake(b)
    parts.drop_floating_stands(b)
    parts.water_sheet(b, "lake", level)
    deep = lambda x, z: b.ground_at(x, z) < level - 1.2
    dry = lambda x, z: b.ground_at(x, z) > level + 0.7
    edge = lambda x, z: -1.0 < b.ground_at(x, z) - level < 0.5
    spun = lambda x, z: parts.facing_road(b, x, z)

    def afloat(kinds, count, seed, near, where, **more):
        """Like scatter, but at water level."""
        before = {k: len(b.places.get(k, ())) for k in kinds}
        parts.scatter(b, kinds, count, seed, near=near, where=where, **more)
        for k, n in before.items():
            for spot in b.places.get(k, [])[n:]:
                spot[1] = round(level, 3)

    afloat(["jetty"], 14, 61, (2, 40), edge, turn=spun, scale=(0.9, 1.1))
    afloat(["stilt_hut"], 15, 62, (6, 70), lambda x, z: -3.5 < b.ground_at(x, z) - level < 0, turn=spun)
    afloat(["lantern_boat"], 34, 63, (4, 90), deep, scale=(1.1, 1.5))
    afloat(["lilies"], 60, 64, (2, 60), lambda x, z: -5 < b.ground_at(x, z) - level < -0.7, scale=(1.0, 1.8))
    parts.scatter(b, ["willow", "alder", "alder"], 110, 65, flat=3.0, near=(1.5, 50), where=dry, scale=(0.8, 1.3))
    parts.spread(b, ["alder"], 60, 66, where=dry, gap=25, scale=(0.9, 1.4))
    afloat(["reeds"], 400, 67, (2.5, 60), lambda x, z: -1.8 < b.ground_at(x, z) - level < 0.4, scale=(1.0, 1.9))
