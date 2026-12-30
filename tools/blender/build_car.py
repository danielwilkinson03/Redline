"""The Redline race car: one original design, tinted per team by the game.

An open-wheeler with a split "tuning fork" nose, a closed canopy, a tall spine
fin and a swept rear wing. Glowing strips in the team's ribbon colour run along
the shoulders and across the tail, so a car reads as an arrow from high above.

Four versions go in one file. The game shows the simplest one that still looks
right at the current distance:  LOD0 pit lane, LOD1 close, LOD2 race view,
LOD3 whole track in view.
"""
import math

from rl_mesh import (RIBBON, SECONDARY, TEAM, TEAM2, MeshBuilder, Paint, export,
                     reset, smooth_stations)

CARBON = Paint("#1d2026")
CARBON_LIT = Paint("#2c3038")
RUBBER = Paint("#17181b")
FAR_RUBBER = Paint("#0c0d0f")
RIM = Paint("#8d949f")
HUB = Paint(slot=SECONDARY)
GLASS = Paint("#14263c")
GLASS_TOP = Paint("#3d6489")
HEADLIGHT = Paint("#eaf4ff", glow=1.0)
STRIP = Paint(glow=1.0, slot=RIBBON)
TAIL = Paint("#ff2a2a", glow=1.0)
# The band round each tire is recoloured by the game to show the tire type.
TIRE_BAND = Paint("#d8d8d8", glow=0.12, slot=4)  # more glow washes the color out

# Wheel centres in Blender axes: (x, y, radius, width). Keep in step with car.gdshader.
WHEELS = [(-0.80, 1.55, 0.34, 0.32), (0.80, 1.55, 0.34, 0.32),
          (-0.78, -1.60, 0.36, 0.40), (0.78, -1.60, 0.36, 0.40)]

# y, centre x, half width, z bottom, z top, squareness
BODY = [(-2.25, 0, 0.10, 0.26, 0.44, 2.4), (-1.75, 0, 0.17, 0.16, 0.66, 2.4),
        (-1.10, 0, 0.27, 0.10, 0.84, 2.3), (-0.45, 0, 0.34, 0.09, 0.90, 2.4),
        (0.10, 0, 0.36, 0.09, 0.70, 2.8), (0.80, 0, 0.32, 0.10, 0.60, 3.0),
        (1.35, 0, 0.26, 0.13, 0.52, 3.0), (1.72, 0, 0.21, 0.17, 0.45, 3.0)]
PRONG = [(1.45, 0.14, 0.095, 0.17, 0.46, 2.6), (1.90, 0.17, 0.080, 0.17, 0.39, 2.4),
         (2.30, 0.21, 0.065, 0.17, 0.30, 2.2), (2.56, 0.235, 0.040, 0.18, 0.25, 2.0)]
POD = [(-1.55, 0.27, 0.10, 0.10, 0.34, 2.4), (-1.00, 0.44, 0.20, 0.09, 0.46, 2.6),
       (-0.40, 0.55, 0.27, 0.09, 0.55, 3.2), (0.15, 0.58, 0.28, 0.10, 0.58, 3.8),
       (0.48, 0.57, 0.25, 0.13, 0.56, 4.0)]
CANOPY = [(-0.52, 0, 0.10, 0.66, 0.90, 2.0), (-0.20, 0, 0.225, 0.58, 1.00, 2.0),
          (0.20, 0, 0.245, 0.52, 0.95, 2.0), (0.60, 0, 0.19, 0.48, 0.76, 2.0),
          (0.92, 0, 0.06, 0.50, 0.58, 2.0)]


def body_paint(stations, segments):
    def pick(i, k, n):
        y = (stations[i][0] + stations[i + 1][0]) / 2
        up = -math.sin(2 * math.pi * (k + 0.5) / n)
        if up < -0.55:
            return CARBON
        if up > 0.72 and y > 0.7:
            return TEAM2
        return TEAM
    return pick


def pod_paint(stations):
    def pick(i, k, n):
        a = 2 * math.pi * (k + 0.5) / n
        up, out = -math.sin(a), math.cos(a)
        y = (stations[i][0] + stations[i + 1][0]) / 2
        if up < -0.45:
            return CARBON
        if y < -0.75 or (up < 0.25 and out > 0):
            return TEAM2
        return TEAM
    return pick


def wing(mb, y, z, half_span, chord, sweep, rise, paint, thickness=0.03, pitch=0.0, steps=4, edge=None):
    """Swept wing: a flat plate whose tips trail back by `sweep` and climb by `rise`."""
    front, back = [], []
    for i in range(steps * 2 + 1):
        u = -1 + i / steps
        x = u * half_span
        yy = y - sweep * abs(u) ** 1.5
        front.append((x, yy))
        back.append((x, yy - chord * (1 - 0.25 * abs(u))))
    outline = [*back, *reversed(front)]
    height = {}
    for (fx, fy), (bx, by) in zip(front, back):
        lift = rise * (abs(fx) / half_span) ** 2
        height[(fx, fy)] = lift
        height[(bx, by)] = lift + pitch
    lo = {p: mb.vert(p[0], p[1], z + height[p]) for p in outline}
    hi = {p: mb.vert(p[0], p[1], z + height[p] + thickness) for p in outline}
    mb.bridge([lo[p] for p in outline], [hi[p] for p in outline], edge or paint)
    for i in range(len(front) - 1):
        a, b, c, d = back[i], back[i + 1], front[i + 1], front[i]
        mb.face((hi[a], hi[b], hi[c], hi[d]), paint, True)
        mb.face((lo[d], lo[c], lo[b], lo[a]), edge or paint, True)


def end_plate(mb, x, y0, y1, z0, z1, paint, slant=0.0):
    t = 0.014
    pts = [(y1, z0), (y0, z0), (y0 - slant, z1), (y1, z1)]
    a = [mb.vert(x - t, y, z) for y, z in pts]
    b = [mb.vert(x + t, y, z) for y, z in pts]
    mb.bridge(b, a, paint)
    mb.face(tuple(b), paint)
    mb.face(tuple(reversed(a)), paint)


def wheel(mb, index, segments, detail):
    x, y, r, w = WHEELS[index]
    side = -1 if x < 0 else 1
    if detail >= 2:
        # Hub, dished rim, coloured band, sidewall and tread, mirrored both sides.
        profile = [(-0.70, 0.30, RIM), (-0.80, 0.62, RIM), (-0.98, 0.66, RUBBER), (-1.0, 0.74, RUBBER),
                   (-1.0, 0.84, TIRE_BAND), (-0.86, 0.97, RUBBER), (-0.70, 1.0, RUBBER),
                   (0.70, 1.0, RUBBER), (0.86, 0.97, RUBBER), (1.0, 0.84, RUBBER), (1.0, 0.74, TIRE_BAND),
                   (0.98, 0.66, RUBBER), (0.80, 0.62, RUBBER), (0.70, 0.30, RIM)]
    elif detail == 1:
        profile = [(-0.80, 0.60, RIM), (-1.0, 0.72, RUBBER), (-1.0, 0.86, TIRE_BAND), (-0.80, 1.0, RUBBER),
                   (0.80, 1.0, RUBBER), (1.0, 0.86, RUBBER), (1.0, 0.72, TIRE_BAND), (0.80, 0.60, RUBBER)]
    else:
        # Drawn darker, because this version has no baked shading.
        profile = [(-1.0, 0.95, FAR_RUBBER), (1.0, 0.95, FAR_RUBBER)]
    mb.cylinder_x((x, y, r), r, w, segments, RUBBER, HUB if detail else FAR_RUBBER, wheel=index + 1,
                  profile=profile)
    if detail >= 2:
        # Five spokes, so a spinning wheel visibly spins.
        for k in range(5):
            a = 2 * math.pi * k / 5
            sx = x + side * w * 0.42
            pts = []
            for rr, half in ((0.10, 0.030), (0.215, 0.022)):
                for s in (-1, 1):
                    pts.append(mb.vert(sx, y + rr * math.cos(a) - s * half * math.sin(a),
                                       r + rr * math.sin(a) + s * half * math.cos(a)))
            f = (pts[0], pts[2], pts[3], pts[1])
            mb.face(f if side > 0 else tuple(reversed(f)), HUB, wheel=index + 1)


def build(detail):
    """detail 3 (richest) to 0 (a few dozen triangles)."""
    mb = MeshBuilder()
    seg = (8, 10, 16, 24)[detail]
    along = (5, 8, 14, 24)[detail]
    body = smooth_stations(BODY, along)
    mb.loft(body, seg, body_paint(body, seg))
    pod = smooth_stations(POD, (3, 5, 8, 14)[detail])
    pods = MeshBuilder()
    pods.loft(pod, seg, pod_paint(pod))
    if not detail:
        pods.loft([PRONG[0], PRONG[-1]], 6, TEAM2)
    if detail:
        # Radiator mouth
        y, cx, hw, zb, zt, p = POD[-1]
        pods.loft([(y - 0.02, cx, hw * 0.82, zb + 0.06, zt - 0.06, p),
                   (y + 0.012, cx, hw * 0.82, zb + 0.06, zt - 0.06, p)], seg, CARBON, smooth=False)
        prong = smooth_stations(PRONG, (0, 4, 5, 9)[detail])
        pods.loft(prong, max(8, seg // 2), TEAM2 if detail < 2 else (
            lambda i, k, n: TEAM2 if i > len(prong) * 0.45 else TEAM))
        # Headlight at the tip of each prong
        pods.box((0.235, 2.56, 0.215), (0.05, 0.03, 0.05), HEADLIGHT)
    # Glowing shoulder strip, following the top outer edge of the pod
    n = (2, 4, 6, 12)[detail]
    ribs = []
    for st in smooth_stations(POD, n + 1):
        y, cx, hw, zb, zt, _ = st
        ribs.append((cx + hw * 0.80, y * 0.96, zt - 0.012, 0.045 if detail else 0.06))
    for a, b in zip(ribs, ribs[1:]):
        q = [pods.vert(a[0] - a[3], a[1], a[2] + 0.03), pods.vert(a[0] + a[3], a[1], a[2] + 0.012),
             pods.vert(b[0] + b[3], b[1], b[2] + 0.012), pods.vert(b[0] - b[3], b[1], b[2] + 0.03)]
        pods.face(q, STRIP)
    mb.add(pods)
    mb.add(pods, mirror_x=True)

    canopy = smooth_stations(CANOPY, (3, 5, 8, 14)[detail])
    mb.loft(canopy, max(8, seg * 3 // 4), lambda i, k, n: (
        GLASS_TOP if -math.sin(2 * math.pi * (k + 0.5) / n) > 0.75 else GLASS))

    # Floor and diffuser
    floor = [(-0.62, -1.15), (-0.40, -1.95), (0.40, -1.95), (0.62, -1.15), (0.92, -0.75), (0.95, 0.35),
             (0.62, 0.80), (0.30, 1.15), (-0.30, 1.15), (-0.62, 0.80), (-0.95, 0.35), (-0.92, -0.75)]
    mb.plate(floor, 0.045, 0.075, CARBON)

    # Front wing: a swept main blade and, up close, a second blade
    steps = (1, 2, 3, 6)[detail]
    wing(mb, 2.62, 0.10, 0.97, 0.30, 0.34, 0.03, TEAM, pitch=0.03, steps=steps, edge=CARBON)
    if detail >= 2:
        wing(mb, 2.36, 0.17, 0.95, 0.18, 0.34, 0.04, TEAM2, thickness=0.02, pitch=0.06, steps=steps,
             edge=CARBON)
    # Rear wing, swept back
    wing(mb, -1.98, 0.84, 0.80, 0.34, 0.20, 0.0, TEAM, thickness=0.035, pitch=0.05, steps=steps,
         edge=CARBON)
    if detail >= 2:
        wing(mb, -2.26, 0.94, 0.79, 0.14, 0.20, 0.0, TEAM2, thickness=0.02, pitch=0.07, steps=steps,
             edge=CARBON)
    for s in (-1, 1):
        if detail:
            end_plate(mb, s * 0.97, 2.36, 1.98, 0.07, 0.27, TEAM2, slant=0.10)
            end_plate(mb, s * 0.80, -2.06, -2.56, 0.40, 1.04, TEAM2, slant=0.12)
        if detail >= 2:
            mb.beam((s * 0.10, -1.95, 0.45), (s * 0.10, -2.12, 0.86), 0.02, CARBON, height=0.10)
            # Wishbones
            for wy, by, bx in ((1.55, 1.30, 0.24), (-1.60, -1.35, 0.18)):
                for dy in (-0.17, 0.17):
                    for z0, z1 in ((0.22, 0.24), (0.44, 0.42)):
                        mb.beam((s * bx, by + dy * 1.6, z1), (s * 0.68, wy + dy * 0.2, z0), 0.03, CARBON_LIT,
                                height=0.014)
            # Mirrors on stalks, and a small guide vane ahead of each pod
            mb.beam((s * 0.33, 0.62, 0.52), (s * 0.50, 0.66, 0.66), 0.02, CARBON)
            mb.box((s * 0.54, 0.65, 0.68), (0.13, 0.05, 0.07), TEAM2)
            end_plate(mb, s * 0.80, 0.98, 0.60, 0.07, 0.34, CARBON_LIT, slant=0.12)

    # Tail light bar, plus the glowing trailing edge of the rear wing
    mb.box((0, -2.27, 0.36), (0.30, 0.03, 0.07), TAIL)
    mb.box((0, -2.10 - (0.34 if detail < 2 else 0.42), 0.93), (1.10, 0.03, 0.035), STRIP)

    # Spine fin with a lit crest and an air scoop
    if detail:
        fin = [(-2.08, 0.60), (-1.95, 0.99), (-1.10, 1.06), (-0.62, 0.98), (-0.62, 0.84), (-1.1, 0.80)]
        half = 0.012
        a = [mb.vert(-half, y, z) for y, z in fin]
        b = [mb.vert(half, y, z) for y, z in fin]
        mb.bridge(a, b, TEAM2)
        mb.face(tuple(a), TEAM2)
        mb.face(tuple(reversed(b)), TEAM2)
        mb.box((0, -1.52, 1.045), (0.035, 0.80, 0.02), STRIP)
        mb.loft([(-0.80, 0, 0.09, 0.84, 1.02, 2.4), (-0.42, 0, 0.115, 0.90, 1.10, 2.6)], 8 if detail < 3 else 14,
                TEAM)
        mb.loft([(-0.44, 0, 0.085, 0.925, 1.075, 2.6), (-0.412, 0, 0.085, 0.925, 1.075, 2.6)],
                8 if detail < 3 else 14, CARBON, smooth=False)

    for i in range(4):
        wheel(mb, i, (6, 10, 16, 28)[detail], detail)
    if detail:
        mb.bake_occlusion(strength=0.8, rays=(0, 24, 48, 64)[detail], reach=1.2)
    return mb


def main(out_dir):
    reset()
    counts = {}
    for lod, detail in enumerate((3, 2, 1, 0)):
        mb = build(detail)
        mb.to_object(f"car_lod{lod}", "rl_car")
        counts[f"car_lod{lod}"] = mb.triangles()
    export(f"{out_dir}/car/car.glb")
    return counts


if __name__ == "__main__":
    import os
    print(main(os.path.join(os.path.dirname(__file__), "../../assets/models")))
