"""Pieces and placing helpers shared by the tracks in this folder.

Same rules as build_scenery.py: origin on the ground, front toward +Y, and
nothing here may be random without a fixed seed.
"""
import math
import random

import numpy as np

from build_scenery import WARM, WARM_DIM, windows
from rl_mesh import MeshBuilder, Paint

BARK = Paint("#4a3a2c")
STONE = Paint("#6a6c66")
STONE_DARK = Paint("#4b4e4b")
LANTERN = Paint("#ffbf5e", glow=1.0)
SUNK = 2.0      # how far foundations reach below ground, for slopes


def shade(colour, by):
    """The same colour, lighter (by > 1) or darker."""
    return Paint(tuple(min(1.0, v * by) for v in (colour if isinstance(colour, tuple) else Paint(colour).colour)))


# -- shapes ----------------------------------------------------------------
def lathe(mb, centre, profile, segments, paint, cap=True, smooth=True, squash=1.0, turn=0.0):
    """Solid of revolution from (radius, height) pairs, bottom to top."""
    cx, cy, z0 = centre
    rings = []
    for r, z in profile:
        rings.append([mb.vert(cx + r * math.cos(turn + 2 * math.pi * k / segments),
                              cy + r * squash * math.sin(turn + 2 * math.pi * k / segments), z0 + z)
                      for k in range(segments)])
    for i in range(len(rings) - 1):
        mb.bridge(rings[i], rings[i + 1], paint(i) if callable(paint) else paint, smooth)
    if cap:
        mb.face(tuple(rings[-1]), paint(len(rings) - 2) if callable(paint) else paint)


def blob(mb, centre, radii, colour, rng, segments=7, rings=3, rough=0.16):
    """Faceted lump for leaves and boulders: darker below, lighter on top."""
    cx, cy, cz = centre
    rows = []
    for j in range(1, rings + 1):
        # Two rings alone would look like a box, so they sit where a dome bulges
        a = (-0.25, 0.75)[j - 1] if rings == 2 else -math.pi / 2 + math.pi * j / (rings + 1)
        off = rng.random()
        row = []
        for k in range(segments):
            b = 2 * math.pi * (k + off * 0.5) / segments
            f = 1 + rng.uniform(-rough, rough)
            row.append(mb.vert(cx + radii[0] * f * math.cos(a) * math.cos(b),
                               cy + radii[1] * f * math.cos(a) * math.sin(b),
                               cz + radii[2] * f * math.sin(a)))
        rows.append(row)
    low = mb.vert(cx, cy, cz - radii[2])
    high = mb.vert(cx, cy, cz + radii[2])
    tone = [shade(colour, 0.62 + 0.62 * j / (rings + 1)) for j in range(rings + 2)]
    for k in range(segments):
        n = (k + 1) % segments
        mb.face((low, rows[0][n], rows[0][k]), tone[0])
        mb.face((high, rows[-1][k], rows[-1][n]), tone[-1])
    for j in range(rings - 1):
        mb.bridge(rows[j], rows[j + 1], tone[j + 1])


def leaf(mb, points, paint, under=None):
    """A flat face seen from both sides. Each side needs its own corners, or Blender drops one as a duplicate."""
    mb.face([mb.vert(*p) for p in points], paint)
    mb.face([mb.vert(*p) for p in reversed(points)], under or paint)


def glow_dot(mb, at, size, paint):
    mb.box(at, (size, size, size), paint, skip_bottom=False)


def gable(mb, centre, size, rise, wall, roof, turn=0.0, eaves=0.6):
    """Walls and a pitched roof, ridge along x. `centre` is on the ground."""
    part = MeshBuilder()
    w, d, h = size
    part.box((0, 0, (h - SUNK) / 2), (w, d, h + SUNK), wall)
    for s in (-1, 1):
        a = [part.vert(s * w / 2, -d / 2, h), part.vert(s * w / 2, d / 2, h), part.vert(s * w / 2, 0, h + rise)]
        part.face(a if s > 0 else a[::-1], wall)
    x, y, drop = w / 2 + eaves * 0.7, d / 2 + eaves, rise * eaves / (d / 2)
    for s in (-1, 1):
        q = [(-x, s * y, h - drop), (x, s * y, h - drop), (x, 0, h + rise), (-x, 0, h + rise)]
        top = [part.vert(px, py, pz + 0.28) for px, py, pz in q]
        low = [part.vert(px, py, pz) for px, py, pz in q]
        part.face(top if s < 0 else top[::-1], roof)
        part.face(low[::-1] if s < 0 else low, roof)
        edge = (low[0], low[1], top[1], top[0])
        part.face(edge if s < 0 else edge[::-1], roof)
    mb.add(part, offset=centre, turn=turn)


def chimney(mb, at, height, paint, size=0.9):
    mb.box((at[0], at[1], at[2] + height / 2), (size, size, height), paint)
    mb.box((at[0], at[1], at[2] + height + 0.1), (size * 1.25, size * 1.25, 0.25), shade(paint.colour, 0.7))


def cottage(seed, wall, roof, size=(11.0, 7.5, 4.6), rise=3.6, lit=0.6, rows=2):
    rng = random.Random(seed)
    mb = MeshBuilder()
    w, d, h = size
    gable(mb, (0, 0, 0), size, rise, Paint(wall), Paint(roof))
    for face in (1, -1):
        windows(mb, -w / 2 + 0.8, w / 2 - 0.8, face * d / 2, 0.8, h - 0.1, max(2, round(w / 3)), rows, rng, lit, face)
    mb.box((w * 0.12, d / 2 + 0.06, 1.1), (1.2, 0.12, 2.2), Paint("#3a2a22"))
    glow_dot(mb, (w * 0.12 + 1.0, d / 2 + 0.2, 2.3), 0.35, LANTERN)
    chimney(mb, (w * 0.34, 0, h + rise - 0.6), 1.9, Paint(wall))
    mb.bake_occlusion(strength=0.5, rays=16, reach=3.0)
    return mb


# -- plants and stones -----------------------------------------------------
def broadleaf(seed, colour, height=17.0, spread=6.5, lumps=4, bark=BARK, segments=7, rings=3):
    rng = random.Random(seed)
    mb = MeshBuilder()
    r = height * 0.045
    lathe(mb, (0, 0, 0), [(r * 1.9, -SUNK), (r * 1.35, 0.4), (r, height * 0.25), (r * 0.7, height * 0.6)], 6, bark, False)
    blob(mb, (0, 0, height * 0.76), (spread * 0.72, spread * 0.72, height * 0.24), colour, rng, segments, rings)
    for k in range(lumps):
        a = 2 * math.pi * (k + rng.random() * 0.4) / lumps
        z = height * rng.uniform(0.50, 0.66)
        out = spread * 0.55
        blob(mb, (out * math.cos(a), out * math.sin(a), z), (spread * 0.52, spread * 0.52, height * 0.16),
             shade(colour, rng.uniform(0.8, 1.05)).colour, rng, segments, rings)
    mb.bake_occlusion(strength=0.55, rays=16, reach=5.0)
    return mb


def grove(seed, colour, height=20.0, reach=15.0, count=7):
    """Treetops seen from afar: one lumpy patch of canopy, much lighter than separate trees."""
    rng = random.Random(seed)
    mb = MeshBuilder()
    for k in range(count):
        a, d = 2.4 * k, reach * 0.68 * math.sqrt(k / max(1, count - 1))
        h, r = height * rng.uniform(0.7, 1.0), reach * rng.uniform(0.36, 0.5)
        x, y = d * math.cos(a), d * math.sin(a)
        blob(mb, (x, y, h * 0.62), (r, r, h * 0.38), shade(colour, rng.uniform(0.75, 1.1)).colour, rng, 6, 2, 0.2)
        lathe(mb, (x, y, 0), [(0.7, -SUNK), (0.5, h * 0.4)], 4, BARK, False)
    mb.bake_occlusion(strength=0.6, rays=16, reach=6.0)
    return mb


def conifer(seed, colour, height=19.0, spread=4.2, tiers=4):
    rng = random.Random(seed)
    mb = MeshBuilder()
    lathe(mb, (0, 0, 0), [(0.55, -SUNK), (0.45, height * 0.25)], 5, BARK, False)
    for k in range(tiers):
        f = k / tiers
        z, r = height * (0.14 + 0.80 * f), spread * (1 - 0.72 * f)
        top = min(height, z + height * 0.36)
        turn = rng.random() * 2
        ring = [mb.vert(r * (1 + rng.uniform(-0.12, 0.12)) * math.cos(turn + 2 * math.pi * i / 7),
                        r * math.sin(turn + 2 * math.pi * i / 7), z) for i in range(7)]
        tip, under = mb.vert(0, 0, top), mb.vert(0, 0, z + height * 0.05)
        tone, dark = shade(colour, 0.75 + 0.4 * f), shade(colour, 0.4)
        for i in range(7):
            n = (i + 1) % 7
            mb.face((ring[i], ring[n], tip), tone)
            mb.face((ring[n], ring[i], under), dark)
    return mb


def boulders(seed, colour, size=2.6, count=3):
    rng = random.Random(seed)
    mb = MeshBuilder()
    for k in range(count):
        s = size * rng.uniform(0.45, 1.0) if k else size
        a = rng.uniform(0, 6.28)
        d = 0 if k == 0 else size * 1.15
        blob(mb, (d * math.cos(a), d * math.sin(a), s * 0.25), (s, s * 0.8, s * 0.75), colour, rng, 6, 2, 0.22)
    mb.bake_occlusion(strength=0.5, rays=16, reach=2.0)
    return mb


def lamp_post(paint=LANTERN, height=4.2):
    mb = MeshBuilder()
    mb.box((0, 0, height / 2 - 0.5), (0.18, 0.18, height + 1), Paint("#2b2a2c"))
    mb.box((0, 0, height + 0.3), (0.55, 0.55, 0.65), paint, taper=(0.75, 0.75), skip_bottom=False)
    mb.box((0, 0, height + 0.72), (0.8, 0.8, 0.18), Paint("#2b2a2c"), taper=(0.3, 0.3))
    return mb


# -- placing ---------------------------------------------------------------
def noise(x, z, size, seed=0):
    """Smooth value noise, 0 to 1. The same everywhere, every time."""
    def corner(a, b):
        n = (a * 374761393 + b * 668265263 + seed * 974634777) & 0xFFFFFFFF
        n = ((n ^ (n >> 13)) * 1274126177) & 0xFFFFFFFF
        return ((n ^ (n >> 16)) & 0xFFFF) / 65535
    x, z = x / size, z / size
    a, b = math.floor(x), math.floor(z)
    u, v = x - a, z - b
    u, v = u * u * (3 - 2 * u), v * v * (3 - 2 * v)
    return ((corner(a, b) * (1 - u) + corner(a + 1, b) * u) * (1 - v)
            + (corner(a, b + 1) * (1 - u) + corner(a + 1, b + 1) * u) * v)


def ramp(a, b, x):
    t = min(1.0, max(0.0, (x - a) / (b - a)))
    return t * t * (3 - 2 * t)


def mix(a, b, t):
    return tuple(p * (1 - t) + q * t for p, q in zip(a, b))


def inside(builder, x, z):
    """Is this spot encircled by the lap?"""
    p = builder.t.xz
    q = np.roll(p, -1, 0)
    cross = (p[:, 1] > z) != (q[:, 1] > z)
    p, q = p[cross], q[cross]
    return bool((x < (q[:, 0] - p[:, 0]) * (z - p[:, 1]) / (q[:, 1] - p[:, 1]) + p[:, 0]).sum() % 2)


def put(builder, kind, x, z, turn=0.0, scale=1.0, sink=0.0):
    g = builder.grounded(x, z)
    builder.place(kind, (g[0], g[1] - sink, g[2]), turn=turn, scale=scale)


def facing_road(builder, x, z):
    """Turn that points a piece's front at the nearest bit of road."""
    i, _ = builder.t.nearest(x, z)
    d = builder.t.xz[i] - np.array([x, z])
    return math.atan2(-d[0], -d[1])


def footing(builder, x, z, r):
    """Lowest and highest ground under a round piece."""
    spots = [builder.ground_at(x, z)]
    for reach in (0.5, 0.95):
        spots += [builder.ground_at(x + r * reach * math.cos(k * math.pi / 4), z + r * reach * math.sin(k * math.pi / 4))
                  for k in range(8)]
    return min(spots), max(spots)


def scatter(builder, kinds, count, seed, near=(2.0, 60.0), scale=(0.85, 1.2), where=None, turn=None, flat=None,
            settle=False):
    """Drop pieces at random beside the road, thickest close to it.

    `near` is how many metres past the barrier they may stand, measured from
    the piece's own edge. `where(x, z)` can refuse a spot. `flat` is the most
    the ground may rise or fall under the piece. `settle` stands it on the
    lowest ground under it, for heaps and rocks that may sit into a slope.
    """
    t, rng = builder.t, random.Random(seed)
    placed = 0
    for _ in range(count * 30):
        if placed >= count:
            break
        kind = rng.choice(kinds)
        size = rng.uniform(*scale)
        r = builder.radius[kind] * size
        i, side = rng.randrange(t.n), rng.choice((0, 1))
        off = t.wall[side][i] + r + near[0] + (near[1] - near[0]) * rng.random() ** 1.6
        p = t.point(i, (1 if side else -1) * off)
        x, z = float(p[0]), float(p[2])
        if (where and not where(x, z)) or not builder.clear(x, z, r, near[0]):
            continue
        low, high = footing(builder, x, z, r)
        if flat is not None and high - low > flat:
            continue
        put(builder, kind, x, z, turn(x, z) if turn else rng.uniform(0, 6.28), size,
            builder.ground_at(x, z) - low if settle else 0.0)
        placed += 1
    return placed


def spread(builder, kinds, count, seed, reach=150.0, gap=3.0, scale=(0.85, 1.2), where=None, turn=None, flat=None,
           settle=False):
    """Drop pieces evenly over the whole map, for places far from the road. Options as in scatter()."""
    t, rng = builder.t, random.Random(seed)
    lo, hi = t.xz.min(0) - reach, t.xz.max(0) + reach
    placed = 0
    for _ in range(count * 30):
        if placed >= count:
            break
        kind, size = rng.choice(kinds), rng.uniform(*scale)
        x, z = rng.uniform(lo[0], hi[0]), rng.uniform(lo[1], hi[1])
        if (where and not where(x, z)) or not builder.clear(x, z, builder.radius[kind] * size, gap):
            continue
        low, high = footing(builder, x, z, builder.radius[kind] * size)
        if flat is not None and high - low > flat:
            continue
        put(builder, kind, x, z, turn(x, z) if turn else rng.uniform(0, 6.28), size,
            builder.ground_at(x, z) - low if settle else 0.0)
        placed += 1
    return placed


def drop_floating_stands(builder, limit=1.8):
    """Take away grandstands that hang over a drop or water. The builder sets them level with the road."""
    keep = []
    for spot in builder.places.get("grandstand", []):
        x, y, z, yaw, _ = spot
        # Its front is -z turned by yaw, and it reaches about 11 m back from there
        back, side = (math.sin(yaw), math.cos(yaw)), (math.cos(yaw), -math.sin(yaw))
        low = min(builder.ground_at(x + back[0] * d + side[0] * w, z + back[1] * d + side[1] * w)
                  for d in (1, 10) for w in (-17, 0, 17))
        if low > y - limit:
            keep.append(spot)
        else:
            centre = (x + back[0] * 6, z + back[1] * 6)
            builder.taken = [t for t in builder.taken if math.dist(t[:2], centre) > 0.5]
    builder.places["grandstand"] = keep


def ground_vert(builder, mb, x, z, up=0.0):
    k = mb.vert(x, -z, builder.ground_at(x, z) + up)
    mb.light[k] = max(0.8, builder.ground_light(x, z))
    return k


def wall_line(builder, mb, points, paint, width=0.8, height=1.3, step=7.0, gaps=0.0, seed=0, keep=3.0):
    """A low wall following the ground, broken wherever the track or a piece is in the way."""
    rng = random.Random(seed)
    path = []
    for (x0, z0), (x1, z1) in zip(points, points[1:]):
        n = max(1, int(math.hypot(x1 - x0, z1 - z0) / step))
        path += [(x0 + (x1 - x0) * k / n, z0 + (z1 - z0) * k / n) for k in range(n)]
    path.append(points[-1])
    prev = None
    for k, (x, z) in enumerate(path):
        a, b = path[max(0, k - 1)], path[min(len(path) - 1, k + 1)]
        dx, dz = b[0] - a[0], b[1] - a[1]
        size = math.hypot(dx, dz) or 1.0
        px, pz = -dz / size * width / 2, dx / size * width / 2
        ring = None
        if builder.clear(x, z, 1.0, keep):
            up = height * rng.uniform(0.85, 1.1)
            ring = [ground_vert(builder, mb, x + px, z + pz, -0.8), ground_vert(builder, mb, x - px, z - pz, -0.8),
                    ground_vert(builder, mb, x - px * 0.7, z - pz * 0.7, up),
                    ground_vert(builder, mb, x + px * 0.7, z + pz * 0.7, up)]
        if prev and ring and rng.random() >= gaps:
            for m in range(1, 4):
                n = (m + 1) % 4
                mb.face((prev[n], ring[n], ring[m], prev[m]), paint)
        prev = ring


def water_sheet(builder, name, y, reach=2500.0):
    """Still water at one height under the whole map. The ground dips below it to make a lake."""
    mb = MeshBuilder()
    cx, cz = builder.t.xz.mean(0)
    mb.face([mb.vert(cx + a * reach, -cz + b * reach, y) for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))],
            Paint(builder.palette[0]))
    builder.finish(mb, name, "rl_water")
