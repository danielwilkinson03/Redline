"""Reusable trackside scenery. Tracks place these from their data; see build_track.py.

Origin on the ground, front toward +Y (Godot -Z). "Front" means the side that
faces the track.
"""
import math
import os
import random

from rl_mesh import MeshBuilder, Paint, export, reset

STEEL = Paint("#58616d")
STEEL_DARK = Paint("#2e353f")
CONCRETE = Paint("#4a515b")
ROOF = Paint("#39414c")
WALL = Paint("#414b58")
BRICK = Paint("#5a4038")
RUST = Paint("#7a4a30")
FLOOD = Paint("#f2f6ff", glow=1.0)
WARM = Paint("#ffc46b", glow=0.9)
WARM_DIM = Paint("#d9893c", glow=0.45)
COOL = Paint("#8fd8e8", glow=0.7)
ORANGE = Paint("#ff7a2f", glow=1.0)
RED = Paint("#ff3b30", glow=1.0)
CRANE = Paint("#c8642c")
WHITE = Paint("#c9ced6")


def windows(mb, x0, x1, y, z0, z1, cols, rows, rng, lit=0.4, face=1):
    """Lit windows on a wall that faces +Y (face=1) or -Y (face=-1)."""
    dx, dz = (x1 - x0) / cols, (z1 - z0) / rows
    for c in range(cols):
        for r in range(rows):
            if rng.random() > lit:
                continue
            a, b = x0 + (c + 0.2) * dx, x0 + (c + 0.8) * dx
            lo, hi = z0 + (r + 0.25) * dz, z0 + (r + 0.8) * dz
            yy = y + face * 0.04
            q = [mb.vert(b, yy, lo), mb.vert(a, yy, lo), mb.vert(a, yy, hi), mb.vert(b, yy, hi)]
            mb.face(q if face > 0 else q[::-1], rng.choice((WARM, WARM_DIM, WARM_DIM, COOL)))


def floodlight():
    mb = MeshBuilder()
    mb.box((0, 0, 0.4), (1.2, 1.2, 0.8), CONCRETE)
    mb.box((0, 0, 9.0), (0.42, 0.42, 17.0), STEEL, taper=(0.55, 0.55))
    mb.box((0, 0.30, 17.8), (4.4, 0.3, 1.9), STEEL_DARK, skip_bottom=False)
    for c in range(4):
        for r in range(2):
            x, z = -1.6 + c * 1.07, 17.35 + r * 0.9
            q = [mb.vert(x + 0.42, 0.47, z - 0.34), mb.vert(x - 0.42, 0.47, z - 0.34),
                 mb.vert(x - 0.42, 0.47, z + 0.34), mb.vert(x + 0.42, 0.47, z + 0.34)]
            mb.face(q, FLOOD)
    # A lit lip on top, so the lamp still shows from above
    mb.box((0, 0.36, 18.80), (4.4, 0.22, 0.10), FLOOD)
    return mb


def grandstand():
    """36 m wide, raked toward the track, with a crowd and a lit canopy."""
    rng = random.Random(7)
    mb = MeshBuilder()
    w, rows = 36.0, 9
    crowd = [Paint(c) for c in ("#8d95a3", "#6a7485", "#a8584a", "#4f7f9c", "#b59a5a", "#d0d4da", "#5d5a78",
                               "#2c323c")]
    for r in range(rows):
        y, z = -r * 1.15, 1.6 + r * 0.72
        mb.box((0, y, z / 2), (w, 1.15, z), CONCRETE)
        x = -w / 2 + 0.6
        while x < w / 2 - 0.6:
            if abs((x + 6) % 12 - 6) > 0.7 and rng.random() < 0.86:
                mb.box((x, y - 0.1, z + 0.48), (0.55, 0.45, 0.95), rng.choice(crowd), taper=(0.55, 0.7))
            x += 0.78
    back = -rows * 1.15
    mb.box((0, back - 0.2, 5.8), (w, 0.4, 11.6), WALL)
    mb.box((0, back / 2 - 0.4, 11.4), (w + 1, rows * 1.15 + 1.0, 0.3), ROOF, skip_bottom=False)
    mb.box((0, 0.35, 11.4), (w + 1, 0.14, 0.34), COOL)
    mb.box((0, back / 2, 11.2), (w - 2, 0.25, 0.08), FLOOD, skip_bottom=False)
    for x in (-w / 2 + 0.2, -w / 6, w / 6, w / 2 - 0.2):
        mb.box((x, back + 0.4, 5.8), (0.4, 0.4, 11.4), STEEL)
    mb.box((0, 0.62, 0.9), (w, 0.1, 1.0), STEEL_DARK)
    mb.bake_occlusion(strength=0.55, rays=20, reach=3.0)
    return mb


def start_gantry():
    """Spans the road at the start line; 14 m road plus verges."""
    mb = MeshBuilder()
    half = 10.0
    for s in (-1, 1):
        mb.box((s * half, 0, 3.9), (0.8, 0.8, 7.8), STEEL)
        mb.box((s * half, 0, 0.5), (1.6, 1.6, 1.0), CONCRETE)
    mb.box((0, 0, 7.4), (half * 2 + 0.8, 1.2, 1.3), STEEL_DARK, skip_bottom=False)
    for s in (-1, 1):
        mb.box((0, s * 0.62, 6.95), (half * 2, 0.08, 0.14), ORANGE, skip_bottom=False)
        for k in range(5):
            x = -2.4 + k * 1.2
            q = [mb.vert(x + 0.36, s * 0.63, 7.15), mb.vert(x - 0.36, s * 0.63, 7.15),
                 mb.vert(x - 0.36, s * 0.63, 7.87), mb.vert(x + 0.36, s * 0.63, 7.87)]
            mb.face(q if s > 0 else q[::-1], RED)
    mb.box((0, 0, 8.08), (half * 2 + 0.8, 0.3, 0.06), ORANGE)
    mb.bake_occlusion(strength=0.5, rays=24, reach=2.0)
    return mb


def arrow_board():
    """Lit chevrons for the outside of a corner, pointing to the right as seen from the road."""
    mb = MeshBuilder()
    for x in (-3.4, 3.4):
        mb.box((x, -0.1, 1.0), (0.2, 0.2, 2.0), STEEL_DARK)
    mb.box((0, 0, 1.7), (8.0, 0.16, 1.7), STEEL_DARK, skip_bottom=False)
    for k in range(4):
        x = 3.0 - k * 2.0
        for z0, z1 in ((0.98, 1.70), (2.42, 1.70)):
            a = [(x, z0), (x + 0.62, z0), (x - 0.10, z1), (x - 0.72, z1)]
            ids = [mb.vert(px, 0.10, pz) for px, pz in a]
            mb.face(ids if z0 > z1 else ids[::-1], ORANGE)
    return mb


def marshal_post():
    mb = MeshBuilder()
    mb.box((0, 0, 0.9), (2.4, 2.0, 1.8), WALL)
    mb.box((0, 0, 2.5), (2.0, 1.6, 1.4), WARM_DIM, taper=(1.05, 1.05))
    mb.box((0, 0.2, 3.3), (3.0, 2.8, 0.18), ROOF, skip_bottom=False)
    mb.box((1.1, 0.9, 3.55), (0.4, 0.3, 0.4), COOL)
    mb.bake_occlusion(strength=0.5, rays=24, reach=1.5)
    return mb


def warehouse():
    """Saw-tooth roofed hall, 40 x 24 m."""
    rng = random.Random(3)
    mb = MeshBuilder()
    w, d, h = 40.0, 24.0, 8.0
    mb.box((0, 0, h / 2), (w, d, h), BRICK, top=ROOF)
    teeth = 5
    for k in range(teeth):
        x0 = -w / 2 + k * w / teeth
        x1 = x0 + w / teeth
        a = [mb.vert(x0, -d / 2, h), mb.vert(x1, -d / 2, h), mb.vert(x0, -d / 2, h + 3.4)]
        b = [mb.vert(x0, d / 2, h), mb.vert(x1, d / 2, h), mb.vert(x0, d / 2, h + 3.4)]
        mb.face((a[0], a[1], a[2]), BRICK)
        mb.face((b[0], b[2], b[1]), BRICK)
        mb.face((a[1], b[1], b[2], a[2]), ROOF)
        mb.face((a[0], a[2], b[2], b[0]), WARM_DIM if k % 2 == 0 else STEEL_DARK)
    for face, y in ((1, d / 2), (-1, -d / 2)):
        windows(mb, -w / 2 + 1, w / 2 - 1, y, 3.6, 7.4, 12, 2, rng, 0.45, face)
        mb.box((-8, y + face * 0.1, 2.2), (6, 0.2, 4.4), STEEL_DARK)
        mb.box((9, y + face * 0.1, 2.2), (6, 0.2, 4.4), STEEL_DARK)
        mb.box((-8, y + face * 0.5, 4.7), (6.6, 0.8, 0.15), WARM, skip_bottom=False)
    mb.bake_occlusion(strength=0.5, rays=24, reach=5.0)
    return mb


def tower_block():
    """Lit offices for the skyline, 18 x 18 x 34 m."""
    rng = random.Random(11)
    mb = MeshBuilder()
    w, h = 18.0, 34.0
    mb.box((0, 0, h / 2), (w, w, h), WALL, top=ROOF)
    mb.box((2, -2, h + 1.4), (7, 6, 2.8), STEEL_DARK, top=ROOF)
    mb.box((0, 0, h + 0.2), (w + 0.4, w + 0.4, 0.4), STEEL_DARK, top=ROOF)
    for turn in range(4):
        side = MeshBuilder()
        windows(side, -w / 2 + 1, w / 2 - 1, w / 2, 2.0, h - 1.5, 6, 10, rng, 0.33)
        mb.add(side, turn=turn * math.pi / 2)
    mb.box((5, 5, h + 3.4), (0.3, 0.3, 6.4), STEEL)
    mb.box((5, 5, h + 6.8), (0.6, 0.6, 0.6), RED)
    return mb


def container_stack():
    rng = random.Random(5)
    mb = MeshBuilder()
    paints = [Paint(c) for c in ("#8f3f2c", "#2f5f73", "#b0772f", "#44566a", "#6d7278", "#3c6a55")]
    for r in range(3):
        for c in range(4):
            for z in range(rng.randint(1, 4)):
                p = rng.choice(paints)
                x, y, zc = (c - 1.5) * 2.8, (r - 1) * 13.0, 1.3 + z * 2.62
                mb.box((x, y, zc), (2.44, 12.2, 2.58), p)
                for k in (-1, 1):
                    mb.box((x, y + k * 6.0, zc + 1.31), (2.44, 0.14, 0.05), STEEL)
    mb.bake_occlusion(strength=0.65, rays=24, reach=4.0)
    return mb


def dock_crane():
    """Quayside gantry crane, 48 m tall. The boom reaches out over +Y."""
    mb = MeshBuilder()
    for sx in (-8, 8):
        for sy in (-9, 9):
            mb.beam((sx, sy, 0), (sx * 0.8, sy * 0.72, 32), 1.3, CRANE)
            mb.box((sx, sy, 0.8), (2.6, 4.0, 1.6), STEEL_DARK)
        mb.beam((sx, -9, 11), (sx, 9, 11), 0.9, CRANE)
        mb.beam((sx, -8.6, 12), (sx * 0.8, 6.6, 31), 0.6, CRANE)
    for sy in (-6.5, 6.5):
        mb.beam((-6.6, sy, 32), (6.6, sy, 32), 1.2, CRANE)
    for sx in (-3, 3):
        mb.beam((sx, -22, 33.4), (sx, 42, 33.4), 1.0, CRANE, height=1.6)
        mb.beam((sx, -4, 34), (0, 0, 48), 0.8, CRANE)
        mb.beam((sx, 5, 34), (0, 0, 48), 0.8, CRANE)
        mb.beam((0, 0, 48), (sx, 36, 34.4), 0.28, STEEL)
        mb.beam((0, 0, 48), (sx, -20, 34.4), 0.28, STEEL)
    for y in range(-20, 42, 6):
        mb.beam((-3, y, 33.4), (3, y, 33.4), 0.4, CRANE)
    mb.box((0, -15, 36.0), (7, 9, 4), STEEL_DARK, top=ROOF)
    mb.box((3.6, 14, 30.6), (2.6, 3.4, 3.0), WARM, skip_bottom=False)
    mb.beam((0, 22, 32.6), (0, 22, 14), 0.22, STEEL)
    mb.box((0, 22, 12.8), (2.6, 12.0, 2.4), Paint("#2f5f73"), turn=math.pi / 2, skip_bottom=False)
    for p in ((0, 0, 48.6), (-3, 42, 34.8), (3, 42, 34.8), (0, -22, 34.8)):
        mb.box(p, (0.9, 0.9, 0.9), RED, skip_bottom=False)
    for y in (-2, 10, 22, 34):
        for sx in (-3, 3):
            mb.box((sx, y, 34.35), (0.5, 2.2, 0.14), WARM)
    mb.bake_occlusion(strength=0.4, rays=16, reach=4.0)
    return mb


def blast_furnace():
    """The retired furnace, relit in amber as the track's landmark. About 50 m tall."""
    mb = MeshBuilder()
    mb.box((0, 0, 3), (34, 26, 6), BRICK, top=CONCRETE)
    prof = [(6, 7.5), (13, 9.2), (19, 8.4), (32, 5.4), (38, 3.2)]
    for (z0, r0), (z1, r1) in zip(prof, prof[1:]):
        mb.cylinder_z((0, 0, z0), r0, z1 - z0, 20, RUST, top_radius=r1)
        mb.cylinder_z((0, 0, z1 - 0.35), r1 + 0.7, 0.5, 20, STEEL_DARK, top=STEEL)
    mb.cylinder_z((0, 0, 12.4), 9.5, 0.5, 20, ORANGE)
    mb.cylinder_z((0, 0, 24.6), 7.6, 0.35, 20, WARM)
    # Uptakes joining over the top
    for a in range(4):
        t = a * math.pi / 2 + math.pi / 4
        mb.beam((3 * math.cos(t), 3 * math.sin(t), 37), (4.4 * math.cos(t), 4.4 * math.sin(t), 46), 1.3, RUST)
        mb.beam((4.4 * math.cos(t), 4.4 * math.sin(t), 46), (0, 0, 50), 1.3, RUST)
    mb.beam((0, 0, 50), (18, -4, 26), 1.8, RUST)
    # Three hot-air stoves
    for k in range(3):
        x = -21 - k * 8.5
        mb.cylinder_z((x, 2, 0), 3.5, 25, 16, RUST, top_radius=3.5)
        mb.cylinder_z((x, 2, 25), 3.5, 2.6, 16, RUST, top=STEEL_DARK, top_radius=1.2)
        mb.cylinder_z((x, 2, 24.6), 3.75, 0.4, 16, WARM_DIM)
    # Skip hoist, cast house and a chimney
    mb.beam((26, 0, 1), (4, 0, 40), 2.2, STEEL, height=1.4)
    for k in range(6):
        f = (k + 0.5) / 6
        mb.box((26 - 22 * f, 0, 2.2 + 39 * f), (0.6, 2.5, 0.3), WARM)
    mb.box((4, 20, 5), (26, 16, 10), BRICK, top=ROOF)
    for x in (-4, 4, 12):
        mb.box((x, 28.1, 3.4), (5.4, 0.2, 5.8), ORANGE)
    mb.cylinder_z((24, -14, 0), 2.6, 44, 14, BRICK, top_radius=1.7)
    mb.cylinder_z((24, -14, 43.4), 2.0, 0.7, 14, RED)
    mb.bake_occlusion(strength=0.5, rays=24, reach=6.0)
    return mb


def lighthouse():
    mb = MeshBuilder()
    mb.cylinder_z((0, 0, 0), 7, 2.4, 18, CONCRETE)
    r = [3.6, 3.2, 2.85, 2.5, 2.2, 1.95]
    for k in range(5):
        mb.cylinder_z((0, 0, 2.4 + k * 4.4), r[k], 4.4, 18, WHITE if k % 2 == 0 else Paint("#2f6d7c"),
                      top_radius=r[k + 1])
    mb.cylinder_z((0, 0, 24.4), 3.1, 0.5, 18, STEEL_DARK)
    mb.cylinder_z((0, 0, 24.9), 1.5, 2.8, 12, FLOOD)
    mb.cylinder_z((0, 0, 27.7), 2.2, 2.0, 18, Paint("#2f6d7c"), top_radius=0.2)
    mb.box((6.5, -1, 4.2), (6, 5, 3.6), WHITE, top=ROOF)
    mb.box((6.5, 1.56, 4.4), (1.2, 0.1, 1.4), WARM)
    mb.bake_occlusion(strength=0.4, rays=24, reach=3.0)
    return mb


def barge():
    mb = MeshBuilder()
    hull = [(-4.2, -20), (4.2, -20), (4.6, -17), (4.6, 14), (2.4, 21), (-2.4, 21), (-4.6, 14), (-4.6, -17)]
    mb.plate(hull, -0.6, 2.2, STEEL_DARK, edge=Paint("#6e3326"))
    mb.box((0, 2, 2.5), (6.6, 22, 0.8), CONCRETE, top=Paint("#262b33"))
    mb.box((0, -15, 4.4), (6, 6, 4.4), WHITE, top=ROOF)
    mb.box((0, -11.94, 5.4), (5, 0.12, 1.1), WARM)
    mb.box((0, -16, 8.6), (0.25, 0.25, 4.2), STEEL)
    mb.box((0, -16, 10.9), (0.5, 0.5, 0.5), FLOOD)
    for x, c in ((-4.4, RED), (4.4, Paint("#48e08a", glow=1.0))):
        mb.box((x, 12, 2.5), (0.4, 0.5, 0.5), c)
    mb.bake_occlusion(strength=0.4, rays=16, reach=3.0)
    return mb


def arrow_board_left():
    mb = MeshBuilder()
    mb.add(arrow_board(), mirror_x=True)
    return mb


PIECES = {
    "floodlight": floodlight, "grandstand": grandstand, "start_gantry": start_gantry,
    "arrow_board": arrow_board,
    "arrow_board_left": arrow_board_left, "marshal_post": marshal_post, "warehouse": warehouse,
    "tower_block": tower_block, "container_stack": container_stack, "dock_crane": dock_crane,
    "blast_furnace": blast_furnace, "lighthouse": lighthouse, "barge": barge,
}


def main(out_dir):
    reset()
    counts = {}
    for name, make in PIECES.items():
        mb = make()
        mb.to_object(name, "rl_prop")
        counts[name] = mb.triangles()
    export(f"{out_dir}/scenery/scenery.glb")
    return counts


if __name__ == "__main__":
    print(main(os.path.join(os.path.dirname(__file__), "../../assets/models")))
