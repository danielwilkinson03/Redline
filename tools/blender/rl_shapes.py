"""Building blocks shared by the per-track files in tracks/: houses, trees, rocks, lattice masts and hills.

Same axes as build_scenery.py: origin on the ground, front toward +Y.
"""
import math
import random

import numpy as np

from rl_mesh import MeshBuilder, Paint

LAMPLIGHT = (Paint("#ffc46b", glow=0.9), Paint("#d9893c", glow=0.45), Paint("#d9893c", glow=0.45),
             Paint("#f7dca4", glow=0.6))
FOOTING = 5.0       # how far buildings reach below ground, so none hangs over a slope


def smoothstep(a, b, x):
    t = min(max((x - a) / (b - a), 0.0), 1.0)
    return t * t * (3 - 2 * t)


def block(mb, x, y, w, d, h, wall, top=None, z=0.0, footing=FOOTING, taper=(1.0, 1.0)):
    """A box standing on the ground at height z, with its walls carried below it."""
    if footing:
        mb.box((x, y, z - footing / 2), (w, d, footing), wall)
    mb.box((x, y, z + h / 2), (w, d, h), wall, top=top, taper=taper)


def gable_roof(mb, x, y, z, w, d, rise, roof, wall, eaves=0.6, along="x"):
    """Pitched roof over a w by d box whose walls end at height z. The ridge runs along x or y."""
    part = MeshBuilder()
    if along == "y":
        w, d = d, w
    hw, hd = w / 2, d / 2
    for s in (-1, 1):
        ids = [part.vert(s * hw, -hd, 0), part.vert(s * hw, hd, 0), part.vert(s * hw, 0, rise)]
        part.face(ids if s > 0 else ids[::-1], wall)
    drop = eaves * rise / hd
    for s in (-1, 1):
        lo, hi = -drop, rise
        a = [(-hw - eaves, s * (hd + eaves), lo), (hw + eaves, s * (hd + eaves), lo),
             (hw + eaves, 0, hi), (-hw - eaves, 0, hi)]
        top = [part.vert(px, py, pz + 0.25) for px, py, pz in a]
        part.face(top if s < 0 else top[::-1], roof)
        under = [part.vert(*p) for p in a]
        part.face(under[::-1] if s < 0 else under, wall)
        edge = (under[0], under[1], top[1], top[0])
        part.face(edge if s < 0 else edge[::-1], roof)
        for edge in ((under[1], under[2], top[2], top[1]), (under[3], under[0], top[0], top[3])):
            part.face(edge if s < 0 else edge[::-1], roof)
    mb.add(part, (x, y, z), turn=math.pi / 2 if along == "y" else 0.0)


def hip_roof(mb, x, y, z, w, d, rise, roof, flare=1.0, top=0.25):
    """Four-sided roof, wider than the walls by `flare` on each side."""
    lo = [(-1, -1), (1, -1), (1, 1), (-1, 1)]
    ring0 = [mb.vert(x + a * (w / 2 + flare), y + b * (d / 2 + flare), z) for a, b in lo]
    ring1 = [mb.vert(x + a * w / 2 * (1 - (1 - top) * 0.45), y + b * d / 2 * (1 - (1 - top) * 0.45), z + rise * 0.42)
             for a, b in lo]
    ring2 = [mb.vert(x + a * w / 2 * top, y + b * d / 2 * top, z + rise) for a, b in lo]
    mb.bridge(ring0, ring1, roof)
    mb.bridge(ring1, ring2, roof)
    mb.face(ring2, roof)
    mb.face(ring0[::-1], roof)


def windows(mb, x0, x1, y, z0, z1, cols, rows, rng, lit):
    """Lamplit windows on a wall that faces +Y."""
    dx, dz = (x1 - x0) / cols, (z1 - z0) / rows
    for c in range(cols):
        for r in range(rows):
            if rng.random() > lit:
                continue
            a, b = x0 + (c + 0.24) * dx, x0 + (c + 0.76) * dx
            lo, hi = z0 + (r + 0.25) * dz, z0 + (r + 0.8) * dz
            mb.face([mb.vert(b, y + 0.04, lo), mb.vert(a, y + 0.04, lo), mb.vert(a, y + 0.04, hi),
                     mb.vert(b, y + 0.04, hi)], rng.choice(LAMPLIGHT))


def wall_lights(mb, x, y, w, d, z0, z1, cols, rows, rng, lit=0.5, sides=4):
    """Lit windows on the walls of a w by d building centred at x, y."""
    for k in range(sides):
        side = MeshBuilder()
        across, out = (w, d) if k % 2 == 0 else (d, w)
        n = max(1, round(cols * across / w))
        windows(side, -across / 2 + 0.5, across / 2 - 0.5, out / 2, z0, z1, n, rows, rng, lit)
        mb.add(side, (x, y, 0), turn=k * math.pi / 2)


def pine(mb, x, y, h, needles, cap=None, z=0.0):
    """Three stacked cones. `cap` paints the upper two, for snow."""
    mb.cylinder_z((x, y, z - 3.5), h * 0.03, h * 0.25 + 3.5, 4, needles)
    for k, (lo, hi, r) in enumerate(((0.12, 0.58, 0.24), (0.38, 0.80, 0.18), (0.64, 1.0, 0.12))):
        ring = [mb.vert(x + h * r * math.cos(a * math.pi / 3), y + h * r * math.sin(a * math.pi / 3), z + h * lo)
                for a in range(6)]
        tip = mb.vert(x, y, z + h * hi)
        for a in range(6):
            mb.face((ring[a], ring[(a + 1) % 6], tip), cap if cap and k else needles)


def round_tree(mb, x, y, h, leaves, trunk):
    mb.cylinder_z((x, y, -3.5), h * 0.05, h * 0.4 + 3.5, 4, trunk)
    r = h * 0.34
    mb.cylinder_z((x, y, h * 0.28), r * 0.62, h * 0.22, 7, leaves, top_radius=r)
    mb.cylinder_z((x, y, h * 0.50), r, h * 0.28, 7, leaves, top_radius=r * 0.8)
    mb.cylinder_z((x, y, h * 0.78), r * 0.8, h * 0.22, 7, leaves, top_radius=r * 0.2)


def rock(mb, x, y, r, h, stone, rng, top=None, sides=7, levels=3):
    """An uneven boulder or rock stack."""
    rings = []
    start = rng.uniform(0, 1)
    for k in range(levels + 1):
        f = k / levels
        size = r * (1 - 0.55 * f ** 1.6)
        rings.append([mb.vert(x + size * rng.uniform(0.82, 1.12) * math.cos(start + 2 * math.pi * s / sides),
                              y + size * rng.uniform(0.82, 1.12) * math.sin(start + 2 * math.pi * s / sides),
                              h * f if k else -3.5) for s in range(sides)])
    for a, b in zip(rings, rings[1:]):
        mb.bridge(a, b, stone)
    mb.face(rings[-1], top or stone)


def lattice(mb, w0, w1, z0, z1, bays, paint, thick=0.3, x=0.0, y=0.0):
    """Four-legged open mast from width w0 at z0 to w1 at z1."""
    def corner(k, f):
        w = (w0 + (w1 - w0) * f) / 2
        a, b = ((-1, -1), (1, -1), (1, 1), (-1, 1))[k % 4]
        return x + a * w, y + b * w, z0 + (z1 - z0) * f
    for k in range(4):
        mb.beam(corner(k, 0), corner(k, 1), thick, paint)
        for b in range(bays):
            lo, hi = b / bays, (b + 1) / bays
            mb.beam(corner(k + b % 2, lo), corner(k + 1 - b % 2, hi), thick * 0.55, paint)


def crenels(mb, x0, x1, y, z, depth, paint, step=2.4):
    """Battlements along x."""
    n = max(1, int((x1 - x0) / step))
    gap = (x1 - x0) / n
    for k in range(n):
        mb.box((x0 + (k + 0.5) * gap, y, z + 0.6), (gap * 0.55, depth, 1.2), paint)


def noise(x, z, size, seed=0.0):
    """Smooth, repeatable bumps from -1 to 1, about `size` metres across."""
    a, b = x / size, z / size
    return (math.sin(a * 2.1 + seed + 1.3 * math.sin(b * 1.7 + seed))
            + math.sin(b * 2.3 - seed + 1.1 * math.sin(a * 1.9))
            + math.sin((a + b) * 1.4 + 2 * seed)) / 3


def flatten(builder, x, z, clear, h, spot, level, blend=25.0):
    """Level ground around a wide landmark at `spot` (x, z, radius), without touching the roadside."""
    away = math.hypot(x - spot[0], z - spot[1])
    share = (1 - smoothstep(spot[2], spot[2] + blend, away)) * smoothstep(4, 16, clear)
    return h + (level - h) * share


def level(b, spots, limit=3.0):
    """Is the ground at these (x, z) spots close enough to one height for a rigid piece?"""
    heights = [b.ground_at(x, z) for x, z in spots]
    return max(heights) - min(heights) <= limit


def scatter(b, pieces, count, limit=3.0):
    """Like the builder's own filler, but only on fairly level ground, so nothing floats or sinks.

    `pieces` is a list of (piece, weight).
    """
    t, rng = b.t, random.Random(b.data["id"] + "scatter")
    lo, hi = t.xz.min(0) - 130, t.xz.max(0) + 130
    kinds = [k for k, w in pieces for _ in range(w)]
    placed = 0
    for _ in range(4000):
        if placed >= count:
            break
        x, z, kind = rng.uniform(lo[0], hi[0]), rng.uniform(lo[1], hi[1]), rng.choice(kinds)
        r = b.radius[kind]
        rim = [(x + r * f * math.cos(a), z + r * f * math.sin(a)) for f in (0.5, 1) for a in np.arange(0, 6.2, 0.79)]
        if b.clear(x, z, r, 8) and level(b, [(x, z), *rim], limit):
            i, _ = t.nearest(x, z)
            b.put(kind, x, z, turn=math.atan2(t.right[i][0], t.right[i][2]) + rng.choice((0, math.pi / 2, math.pi)))
            placed += 1


def line_road(b, pieces, setback=5.0, space=2.0, skip=0.0, views=()):
    """Stand pieces side by side just behind the barriers, both sides, facing the road.

    `pieces` is a list of (piece, width, depth, weight). Runs of road where one doesn't fit stay empty.
    `views` holds circles (x, z, radius) to leave open, so a landmark can be seen from the road.
    """
    t, rng = b.t, random.Random(b.data["id"] + "roadside")
    kinds = [p for p in pieces for _ in range(p[3])]
    ours = []       # (centre x, centre z, along, out, half width, half depth)

    def inside(px, pz, box, grow):
        dx, dz = px - box[0], pz - box[1]
        return (abs(dx * box[2][0] + dz * box[2][1]) < box[4] + grow
                and abs(dx * box[3][0] + dz * box[3][1]) < box[5] + grow)

    def samples(box):
        return [(box[0] + box[2][0] * box[4] * u + box[3][0] * box[5] * v,
                 box[1] + box[2][1] * box[4] * u + box[3][1] * box[5] * v)
                for u in (-1, -0.5, 0, 0.5, 1) for v in (-1, 0, 1)]

    def fits(box):
        spots = samples(box)
        for x, z in spots:
            i, d = t.nearest(x, z)
            side = 1 if (x - t.xz[i, 0]) * t.right[i, 0] + (z - t.xz[i, 1]) * t.right[i, 2] > 0 else 0
            if d < t.wall[side][i] + setback - 1.0:
                return False
            if any(math.hypot(x - u, z - v) < r for u, v, r in taken):
                return False
            if any(inside(x, z, other, 1.0) for other in ours):
                return False
        return level(b, spots) and not any(inside(x, z, box, 1.0) for other in ours[-40:] for x, z in samples(other))

    taken = [*b.taken, *views]
    for side in (-1, 1):
        m = 0.0
        while m < t.length:
            name, width, depth, _ = rng.choice(kinds)
            i = t.at(m + width / 2)
            if rng.random() < skip:
                m += width * 0.6
                continue
            p = t.point(i, side * (t.wall[(side + 1) // 2][i] + setback + depth / 2))
            along, out = t.fwd[i][[0, 2]], t.right[i][[0, 2]] * side
            box = (p[0], p[2], along, out, width / 2, depth / 2)
            if fits(box):
                ours.append(box)
                b.put(name, p[0], p[2], -t.right[i] * side)
                m += width + space
            else:
                m += 6.0


def bare_slopes(b, x, z, colour, stone):
    """Ground colour, turning to stone where the ground is steep."""
    rise = max(abs(b.ground_at(x + 6, z) - b.ground_at(x - 6, z)), abs(b.ground_at(x, z + 6) - b.ground_at(x, z - 6)))
    bare = smoothstep(8.5, 12.5, rise)
    return tuple(c * (1 - bare) + s * bare for c, s in zip(colour, stone))


def hull(points):
    """Convex outline of 2D points, in order."""
    pts = sorted(map(tuple, np.round(points, 3)))

    def half(seq):
        out = []
        for p in seq:
            while len(out) > 1 and ((out[-1][0] - out[-2][0]) * (p[1] - out[-2][1])
                                    - (out[-1][1] - out[-2][1]) * (p[0] - out[-2][0])) <= 0:
                out.pop()
            out.append(p)
        return out[:-1]
    return half(pts) + half(pts[::-1])
