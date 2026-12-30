"""Kestrel Downs: open chalk hills, a great white bird cut in the turf, windmills and balloons."""
import math
import random

from rl_mesh import MeshBuilder, Paint
from rl_places import block, flatten, gable_roof, line_road, noise, round_tree, scatter, smoothstep, wall_lights

GRASS = Paint("#4c6b45")
GRASS_HIGH = Paint("#5f7f4e")
LEAF = Paint("#33543a")
LEAF_PALE = Paint("#4f7146")
TRUNK = Paint("#4a3a2c")
CHALK = Paint("#f0ead2", glow=0.45)
FLINT = Paint("#7f8278")
BOARD = Paint("#c9c2ac")
THATCH = Paint("#8a7348")
SLATE = Paint("#46525c")
HAY = Paint("#b79a55")
WARM = Paint("#ffc977", glow=0.9)
SAIL = Paint("#f0ead2", glow=0.35)
BLUE = Paint("#5fa8d8", glow=0.8)

VERGE = "#3c5a40"
GROUND = ("#2a4636", "#6b8a58")
WATER = False
FILLER_COUNT = 0        # extras scatters its own, on level ground


def tree_clump():
    rng = random.Random(51)
    mb = MeshBuilder()
    for k in range(6):
        a, r = k * 2.4, 3.1 * math.sqrt(k)
        round_tree(mb, r * math.cos(a), r * math.sin(a), rng.uniform(7, 11), LEAF if k % 2 else LEAF_PALE, TRUNK)
    return mb


def hedge():
    """30 m of hedgerow with two trees in it."""
    rng = random.Random(52)
    mb = MeshBuilder()
    for k in range(10):
        mb.box((-13.5 + k * 3, rng.uniform(-0.3, 0.3), 0.1), (3.4, 2.0, 3.4 + rng.uniform(0, 0.8)),
               LEAF if k % 3 else LEAF_PALE, taper=(0.9, 0.6))
    round_tree(mb, -7, 0, 8, LEAF_PALE, TRUNK)
    round_tree(mb, 9, 0, 9.5, LEAF, TRUNK)
    return mb


def farm():
    """Flint farmhouse, weatherboard barn and a yard of round bales."""
    rng = random.Random(53)
    mb = MeshBuilder()
    block(mb, -8, 0, 13, 8, 5.4, FLINT)
    gable_roof(mb, -8, 0, 5.4, 13, 8, 4, THATCH, FLINT, eaves=0.9)
    wall_lights(mb, -8, 0, 13, 8, 0.8, 5.0, 4, 2, rng, 0.6)
    mb.box((-12.6, 0, 9.6), (1.2, 1.2, 3), FLINT)
    block(mb, 9, -4, 10, 17, 5.6, SLATE)
    gable_roof(mb, 9, -4, 5.6, 10, 17, 4.4, Paint("#6b3f34"), SLATE, along="y")
    mb.box((9, 4.56, 2.4), (4.6, 0.14, 4.8), WARM)
    for x, y in ((0, 9), (3, 10), (1.5, 7.2)):
        mb.cylinder_x((x, y, 0.9), 0.95, 1.5, 9, HAY, HAY)
    mb.bake_occlusion(strength=0.45, rays=16, reach=4.0)
    return mb


def windmill():
    """White smock mill, 30 m to the top sail, with lit sails."""
    mb = MeshBuilder()
    mb.cylinder_z((0, 0, -4), 5.2, 7.5, 10, FLINT, top_radius=5.0)
    mb.cylinder_z((0, 0, 3.5), 6.6, 0.4, 10, TRUNK, top=THATCH)
    mb.cylinder_z((0, 0, 3.9), 4.5, 12, 8, BOARD, top_radius=2.9)
    mb.cylinder_z((0, 0, 15.9), 3.3, 3.2, 8, SLATE, top_radius=1.0)
    for z, r in ((6.5, 4.2), (11, 3.6)):
        mb.box((0, r + 0.05, z), (1.1, 0.3, 1.5), WARM)
    mb.box((0, 5.06, 1.4), (1.6, 0.3, 2.8), WARM)
    hub = (0, 4.6, 17.0)
    mb.beam((0, 1, 17.0), (0, 5.0, 17.0), 0.7, TRUNK)
    for k in range(4):
        a = k * math.pi / 2 + 0.45
        c, s = math.cos(a), math.sin(a)
        mb.beam(hub, (12.2 * c, 4.6, 17 + 12.2 * s), 0.32, TRUNK)
        q = []
        for along, across in ((2.6, 0.1), (12, 0.1), (12, 2.4), (2.6, 2.0)):
            q.append(mb.vert(along * c - across * s, 4.75, 17 + along * s + across * c))
        mb.face(q[::-1], SAIL)
        mb.face([mb.vert(*mb.verts[v]) for v in q], SAIL)
    mb.bake_occlusion(strength=0.35, rays=16, reach=3.0)
    return mb


HILL_W, HILL_D, HILL_H = 118.0, 92.0, 27.0


def hill_z(x, y):
    """The figure's hillside: steep and smooth toward the track, falling away behind."""
    e = math.hypot(x / (HILL_W / 2), (y + 6) / (HILL_D / 2))
    return HILL_H * (1 - smoothstep(0.0, 1.0, e)) - 1.5


# Tints for the patchwork of fields
CROPS = ((1, 1, 1), (1.18, 1.10, 0.9), (0.86, 0.95, 0.9), (1.3, 1.16, 0.8))

# Half the hovering bird, seen from the track: (across, up the slope). Mirrored for the other half.
WING = [(2.5, 7), (12, 13), (23, 12), (33, 4.5), (37, -2.5), (28, 1.0), (24, -2.0), (19, 1.5),
        (14, -1.5), (9, 2), (3.5, -1)]
BODY = [(0, 14.5), (2.2, 12.5), (3.0, 7), (3.4, -1), (2.2, -8), (6.5, -18), (3.2, -17), (2.4, -19.5), (0, -18)]


def chalk_figure():
    """A hovering kestrel cut into a chalk hill, about 74 m from wing to wing."""
    mb = MeshBuilder()
    nx, ny = 22, 16
    grid = {}
    for a in range(nx + 1):
        for c in range(ny + 1):
            x, y = (a / nx - 0.5) * HILL_W, (c / ny - 0.5) * HILL_D - 6
            grid[a, c] = mb.vert(x, y, hill_z(x, y))
            mb.light[grid[a, c]] = 0.62 + 0.38 * (hill_z(x, y) + 1.5) / HILL_H
    for a in range(nx):
        for c in range(ny):
            mb.face((grid[a, c], grid[a + 1, c], grid[a + 1, c + 1], grid[a, c + 1]),
                    GRASS_HIGH if (a * 7 + c * 3) % 5 == 0 else GRASS, True)

    def lay(outline, flip):
        """Drape a flat outline on the hill in strips."""
        ys = [p[1] for p in outline]
        n = len(outline)
        # Cut at every corner of the outline, so the shape never changes within a strip
        cuts = sorted({*ys, *(min(ys) + 1.6 * k for k in range(1, int((max(ys) - min(ys)) / 1.6) + 1))})
        for v, hi in zip(cuts, cuts[1:]):
            if hi - v < 0.05:
                continue
            spans = []
            for level in (v + 0.02, hi - 0.02):
                hits = sorted(p[0] + (level - p[1]) * (q[0] - p[0]) / (q[1] - p[1])
                              for p, q in ((outline[k], outline[(k + 1) % n]) for k in range(n))
                              if (p[1] <= level) != (q[1] <= level))
                spans.append(list(zip(hits[::2], hits[1::2])))
            for lo, up in zip(*spans):
                cells = max(1, round((lo[1] - lo[0]) / 4))
                for c in range(cells):
                    q = []
                    for (x0, x1), level, f in ((lo, v, c), (lo, v, c + 1), (up, hi + 0.12, c + 1), (up, hi + 0.12, c)):
                        x = (x0 + (x1 - x0) * f / cells) * flip
                        # "Up" the figure is up the slope, which is toward -Y; the front looks along +Y
                        y = 18 - level * 0.92
                        q.append(mb.vert(-x, y, hill_z(x, y) + 0.45))
                    mb.face(q if flip > 0 else q[::-1], CHALK)
    for flip in (1, -1):
        lay(WING, flip)
        lay(BODY, flip)
    return mb


def balloon():
    """Tethered hot-air balloon, lit from inside, 27 m tall."""
    mb = MeshBuilder()
    stripes = (Paint("#f0ead2", glow=0.42), Paint("#5fa8d8", glow=0.42), Paint("#e0803c", glow=0.42))
    prof = [(8.0, 1.6), (12, 5.2), (16, 7.9), (20, 8.4), (24, 6.0), (26.4, 2.4)]
    n = 12
    rings = [[mb.vert(r * math.cos(2 * math.pi * k / n), r * math.sin(2 * math.pi * k / n), z) for k in range(n)]
             for z, r in prof]
    for a, c in zip(rings, rings[1:]):
        mb.bridge(a, c, lambda k: stripes[k % 3], True)
    mb.face(rings[-1], stripes[0])
    mb.face(rings[0][::-1], WARM)
    mb.box((0, 0, 4.6), (1.8, 1.8, 1.4), THATCH, skip_bottom=False)
    for sx in (-1, 1):
        for sy in (-1, 1):
            mb.beam((sx * 0.8, sy * 0.8, 5.3), (sx * 1.1, sy * 1.1, 8.0), 0.08, TRUNK)
    mb.beam((0, 0, -2), (0, 0, 4), 0.12, TRUNK)
    mb.box((0, 0, 0.3), (3, 3, 0.6), FLINT)
    return mb


PIECES = {
    "tree_clump": (tree_clump, 11), "hedge": (hedge, 16), "farm": (farm, 18), "windmill": (windmill, 13),
    "chalk_figure": (chalk_figure, 60), "balloon": (balloon, 10),
}
LIT = ("farm", "windmill", "balloon")
LANDMARKS = {"Chalk hill figure": "chalk_figure", "Row of windmills": "windmill"}


def ground_height(b, x, z, clear, h):
    """Long rolling downs, higher toward the edges."""
    h += smoothstep(20, 90, clear) * 7 * noise(x, z, 80, 1.1)
    h += smoothstep(90, 250, clear) * (14 + 18 * noise(x, z, 130, 3.0))
    for spot in b.landmark_spots:
        if spot[2] > 40:
            i, _ = b.t.nearest(spot[0], spot[1])
            h = flatten(b, x, z, clear, h, spot, float(b.t.pos[i, 1]) - 1.0)
    return h


def ground_colour(b, x, z, colour):
    """Patchwork of pasture, with worn chalk showing here and there."""
    if noise(x, z, 34, 5.0) > 0.62:
        return tuple(0.45 * c + 0.55 * s for c, s in zip(colour, (0.72, 0.71, 0.62)))
    # Bent field edges, with neighbours sometimes sharing a crop
    a, c = x + 0.35 * z + 34 * noise(z, x, 120, 2.0), z - 0.2 * x + 34 * noise(x, z, 120, 6.0)
    row = int(c // 118)
    field = random.Random(row * 1009 + int((a + 53 * row) // 150)).randrange(4)
    return tuple(c * s for c, s in zip(colour, CROPS[field]))


def extras(b):
    """Balloons in the open middle of the lap and beyond the bends, and hedges along the road."""
    t, rng = b.t, random.Random(54)
    lo, hi = t.xz.min(0) - 60, t.xz.max(0) + 60
    placed = 0
    for _ in range(400):
        x, z = rng.uniform(lo[0], hi[0]), rng.uniform(lo[1], hi[1])
        if placed < 7 and b.clear(x, z, 10, 14) and all(
                math.hypot(x - p[0], z - p[2]) > 130 for p in b.places.get("balloon", ())):
            b.put("balloon", x, z, turn=rng.uniform(0, 6))
            placed += 1
    x, _, z, *_ = b.places["chalk_figure"][0]
    line_road(b, [("hedge", 31, 4, 4), ("tree_clump", 20, 20, 1)], setback=5, skip=0.3, views=[(x, z, 95)])
    scatter(b, [("tree_clump", 6), ("hedge", 5), ("farm", 2)], 48)
