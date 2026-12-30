"""Shapes that more than one track's landmarks use, on top of rl_mesh."""
import math


def dome(mb, centre, radius, height, segments, paint, steps=4, rib=None):
    """Half an egg standing on `centre`. `rib` paints every other strip."""
    x, y, z = centre
    rings = []
    for k in range(steps):
        a = k / steps * math.pi / 2
        r, h = radius * math.cos(a), height * math.sin(a)
        rings.append([mb.vert(x + r * math.cos(2 * math.pi * s / segments),
                              y + r * math.sin(2 * math.pi * s / segments), z + h) for s in range(segments)])
    pick = (lambda s: rib if rib and s % 2 else paint)
    for lo, hi in zip(rings, rings[1:]):
        mb.bridge(lo, hi, pick, smooth=rib is None)
    top = mb.vert(x, y, z + height)
    for s in range(segments):
        mb.face((rings[-1][s], rings[-1][(s + 1) % segments], top), pick(s), rib is None)


def ring_flat(mb, centre, inner, outer, segments, paint, thick=0.2):
    """Raised flat ring, such as a lit rim seen from above."""
    x, y, z = centre
    ids = [[mb.vert(x + r * math.cos(2 * math.pi * s / segments), y + r * math.sin(2 * math.pi * s / segments), h)
            for s in range(segments)] for r, h in ((outer, z), (outer, z + thick), (inner, z + thick))]
    mb.bridge(ids[0], ids[1], paint)
    mb.bridge(ids[1], ids[2], paint)


def hip_roof(mb, centre, size, height, paint, ridge=0.5, over=0.5):
    """Four-sided roof on a box top. `ridge` is the ridge's share of the length along x."""
    x, y, z = centre
    a, b = size[0] / 2 + over, size[1] / 2 + over
    r = size[0] / 2 * ridge
    v = [mb.vert(x + i, y + j, z) for i, j in ((-a, -b), (a, -b), (a, b), (-a, b))]
    e, w = mb.vert(x + r, y, z + height), mb.vert(x - r, y, z + height)
    mb.face((v[0], v[1], e, w), paint)
    mb.face((v[1], v[2], e), paint)
    mb.face((v[2], v[3], w, e), paint)
    mb.face((v[3], v[0], w), paint)


def around(count, radius, start=0.0):
    """(x, y, angle) evenly round a circle."""
    for k in range(count):
        a = start + 2 * math.pi * k / count
        yield radius * math.cos(a), radius * math.sin(a), a

