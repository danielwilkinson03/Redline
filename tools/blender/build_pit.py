"""Pit lane pieces: garage, pit wall stand, crew figures and their equipment.

Pieces that belong to a team use the same paint slots as the car, so a garage
and its crew match the car parked in front. Each garage serves one team and is
15 m wide, so it fits pit boxes 16 m or more apart.
"""
import math
import os

from rl_mesh import (RIBBON, SECONDARY, TEAM, TEAM2, MeshBuilder, Paint, export, reset)

CONCRETE = Paint("#3a4048")
DARK = Paint("#20252d")
PANEL = Paint("#4c535e")
FLOOR = Paint("#8a8578", glow=0.22)
LAMP = Paint("#fff1d6", glow=1.0)
SCREEN = Paint("#6fd0ff", glow=0.8)
SCREEN2 = Paint("#ffb45e", glow=0.8)
STRIP = Paint(glow=1.0, slot=RIBBON)
VISOR = Paint("#11161e")
RUBBER = Paint("#17181b")
STEEL = Paint("#8d949f")


def garage():
    """Open toward -Y (Godot +Z), origin on the ground at the centre of the doorway."""
    mb = MeshBuilder()
    w, d, h = 15.0, 9.0, 5.2
    # Shell: floor, back, sides, roof
    mb.box((0, d / 2, 0.03), (w - 0.4, d, 0.06), FLOOR)
    mb.box((0, d - 0.15, h / 2), (w, 0.3, h), PANEL)
    for s in (-1, 1):
        mb.box((s * (w / 2 - 0.2), d / 2, h / 2), (0.4, d, h), PANEL)
    mb.box((0, d / 2 + 0.2, h + 0.15), (w + 0.2, d + 1.6, 0.3), CONCRETE, skip_bottom=False)
    # Roof plant and a wide stripe that reads from above
    mb.box((0, 1.0, h + 0.33), (w - 1.2, 1.1, 0.08), TEAM)
    mb.box((0, 2.0, h + 0.33), (w - 1.2, 0.5, 0.08), TEAM2)
    for x in (-4.6, 3.6):
        mb.box((x, 5.6, h + 0.8), (2.6, 2.0, 1.0), DARK, top=CONCRETE)
    mb.cylinder_z((0.5, 6.2, h + 0.3), 0.7, 0.7, 12, DARK, STEEL)
    # Sign band over the door with a glowing strip under it
    mb.box((0, -0.62, h - 0.35), (w, 0.25, 0.9), TEAM, skip_bottom=False)
    mb.box((0, -0.78, h - 0.86), (w, 0.10, 0.10), STRIP, skip_bottom=False)
    mb.box((0, -0.62, h + 0.34), (w, 0.16, 0.10), STRIP)
    # Centre divider makes two bays, one per car
    mb.box((0, d / 2 + 0.6, 1.3), (0.25, d - 1.6, 2.6), TEAM2)
    for s in (-1, 1):
        bay = s * w / 4
        for y in (2.2, 5.4):
            mb.box((bay, y, h - 0.12), (5.6, 0.22, 0.08), LAMP, skip_bottom=False)
        mb.box((bay, d - 0.36, 2.9), (3.6, 0.1, 1.5), SCREEN if s < 0 else SCREEN2)
        # Benches and a tool chest along the back wall
        mb.box((bay, d - 0.8, 0.5), (6.0, 0.8, 1.0), TEAM2, top=STEEL)
        for k in range(4):
            tire_stack(mb, (bay + s * 2.7, 2.0 + k * 0.95), 3)
        # Parking bay outline
        for x in (-1.5, 1.5):
            mb.box((bay + x, 3.2, 0.065), (0.10, 5.6, 0.012), TEAM)
    mb.bake_occlusion(strength=0.7, rays=48, reach=4.0)
    return mb


def tire(mb, centre, segments=12, band=True):
    x, y, z = centre
    r, w = 0.35, 0.36
    mb.cylinder_z((x, y, z), r, w, segments, RUBBER)
    if band:
        ring0 = [mb.vert(x + r * f * math.cos(a), y + r * f * math.sin(a), z + w + 0.006)
                 for f in (0.62, 0.80) for a in (2 * math.pi * k / segments for k in range(segments))]
        for k in range(segments):
            m = (k + 1) % segments
            mb.face((ring0[k], ring0[segments + k], ring0[segments + m], ring0[m]), STEEL)


def tire_stack(mb, xy, count):
    for k in range(count):
        tire(mb, (xy[0], xy[1], k * 0.37), 10, band=k == count - 1)


def pit_stand():
    """Where the player's strategists sit. Faces the track along +Y."""
    mb = MeshBuilder()
    mb.box((0, 0, 0.25), (6.4, 2.4, 0.5), DARK, top=CONCRETE)
    mb.box((0, 0.75, 1.05), (5.8, 0.6, 1.1), TEAM2)
    for k in range(5):
        x = -2.2 + k * 1.1
        mb.box((x, 0.86, 1.95), (0.92, 0.06, 0.6), DARK)
        q = [mb.vert(x - 0.40, 0.825, 1.70), mb.vert(x + 0.40, 0.825, 1.70),
             mb.vert(x + 0.40, 0.825, 2.20), mb.vert(x - 0.40, 0.825, 2.20)]
        mb.face(q, SCREEN if k % 2 else SCREEN2)
    for x in (-3.0, 3.0):
        mb.box((x, -0.2, 1.75), (0.12, 1.4, 2.5), STEEL)
    mb.box((0, -0.1, 3.05), (6.8, 2.7, 0.14), TEAM, skip_bottom=False)
    mb.box((0, 1.28, 3.05), (6.8, 0.08, 0.18), STRIP)
    mb.box((0, 0.3, 2.95), (5.2, 0.12, 0.05), LAMP, skip_bottom=False)
    for x in (-1.65, 0.0, 1.65):
        person(mb, (x, -0.15, 0.5), "stand")
    mb.bake_occlusion(strength=0.65, rays=32, reach=1.8)
    return mb


def limb(mb, p0, p1, w0, paint):
    mb.beam(p0, p1, w0, paint)


def person(mb, at, pose, carry=False):
    """Low-poly crew member in team overalls and a helmet, facing +Y."""
    m = MeshBuilder()
    if pose == "kneel":
        hip, chest, head = (0, -0.10, 0.42), (0, 0.10, 0.86), (0, 0.17, 1.12)
        limb(m, (0.13, -0.10, 0.42), (0.15, 0.32, 0.46), 0.15, TEAM2)
        limb(m, (0.15, 0.32, 0.46), (0.15, 0.28, 0.05), 0.13, TEAM2)
        limb(m, (-0.13, -0.10, 0.42), (-0.14, 0.10, 0.08), 0.15, TEAM2)
        limb(m, (-0.14, 0.10, 0.08), (-0.14, -0.32, 0.08), 0.13, TEAM2)
        hands = ((0.10, 0.62, 0.52), (-0.10, 0.62, 0.52))
    else:
        hip, chest, head = (0, 0, 0.86), (0, 0.03, 1.36), (0, 0.05, 1.66)
        spread = 0.16 if pose == "ready" else 0.11
        for s in (-1, 1):
            limb(m, (s * 0.10, 0, 0.88), (s * spread, 0.05, 0.46), 0.16, TEAM2)
            limb(m, (s * spread, 0.05, 0.46), (s * spread, -0.02, 0.05), 0.13, TEAM2)
            m.box((s * spread, 0.05, 0.05), (0.12, 0.28, 0.10), DARK)
        hands = {"stand": ((0.24, 0.30, 1.12), (-0.24, 0.30, 1.12)),
                 "ready": ((0.30, 0.42, 1.10), (-0.30, 0.42, 1.10)),
                 "signal": ((0.30, 0.50, 1.50), (-0.52, 0.10, 1.85))}[pose]
    m.beam(hip, chest, 0.36, TEAM, height=0.22)
    m.beam((chest[0], chest[1], chest[2]), (chest[0], chest[1] + 0.02, chest[2] + 0.12), 0.30, TEAM, height=0.18)
    for (hx, hy, hz) in hands:
        s = 1 if hx > 0 else -1
        shoulder = (s * 0.22, chest[1], chest[2] + 0.06)
        elbow = ((shoulder[0] + hx) / 2 + s * 0.07, (shoulder[1] + hy) / 2, (shoulder[2] + hz) / 2 - 0.10)
        limb(m, shoulder, elbow, 0.12, TEAM)
        limb(m, elbow, (hx, hy, hz), 0.10, TEAM)
        m.box((hx, hy, hz), (0.10, 0.10, 0.10), DARK, skip_bottom=False)
    x, y, z = head
    m.loft([(y - 0.15, x, 0.07, z - 0.07, z + 0.09, 2), (y - 0.08, x, 0.135, z - 0.13, z + 0.14, 2),
            (y + 0.03, x, 0.145, z - 0.14, z + 0.155, 2), (y + 0.11, x, 0.115, z - 0.12, z + 0.11, 2),
            (y + 0.15, x, 0.06, z - 0.07, z + 0.05, 2)], 8,
           lambda i, k, n: VISOR if i >= 2 and 0.0 < -math.sin(2 * math.pi * (k + 0.5) / n) < 0.8 else TEAM)
    mb.add(m, at)


def crew(pose, prop=None):
    mb = MeshBuilder()
    person(mb, (0, 0, 0), pose)
    if prop == "gun":
        mb.beam((0, 0.52, 0.50), (0, 0.98, 0.42), 0.11, STEEL)
        mb.beam((0, 0.62, 0.50), (0, 0.60, 0.30), 0.07, DARK)
    elif prop == "tire":
        mb.cylinder_x((0, 0.66, 1.02), 0.35, 0.34, 14, RUBBER, STEEL,
                      profile=[(-0.9, 0.62, STEEL), (-1, 0.70, RUBBER), (-0.9, 1, RUBBER), (0.9, 1, RUBBER),
                               (1, 0.70, RUBBER), (0.9, 0.62, STEEL)])
    elif prop == "jack":
        mb.beam((0, 0.42, 1.08), (0, 1.55, 0.14), 0.06, STEEL)
        mb.box((0, 1.70, 0.12), (0.62, 0.42, 0.16), TEAM2)
    elif prop == "board":
        mb.beam((-0.52, 0.10, 1.4), (-0.52, 0.10, 2.5), 0.05, STEEL)
        mb.box((-0.52, 0.10, 2.55), (0.62, 0.06, 0.62), Paint("#ff4030", glow=0.9), skip_bottom=False)
    mb.bake_occlusion(strength=0.6, rays=24, reach=0.6)
    return mb


def loose_wheel():
    """One wheel with its centre at the origin, turning about x, to carry on or off a car."""
    mb = MeshBuilder()
    mb.cylinder_x((0, 0, 0), 0.35, 0.36, 16, RUBBER, STEEL,
                  profile=[(-0.8, 0.60, STEEL), (-1, 0.70, RUBBER), (-0.85, 1, RUBBER), (0.85, 1, RUBBER),
                           (1, 0.70, RUBBER), (0.8, 0.60, STEEL)])
    return mb


def tire_cart():
    mb = MeshBuilder()
    mb.box((0, 0, 0.22), (1.9, 0.9, 0.10), TEAM2, skip_bottom=False)
    for x in (-0.5, 0.5):
        for k in range(2):
            tire(mb, (x, 0, 0.27 + k * 0.37), 14, band=k == 1)
    mb.beam((-0.95, 0, 0.25), (-1.35, 0, 1.0), 0.05, STEEL)
    for x in (-0.75, 0.75):
        for y in (-0.42, 0.42):
            mb.box((x, y, 0.10), (0.18, 0.08, 0.20), DARK)
    mb.bake_occlusion(strength=0.6, rays=24, reach=0.8)
    return mb


PIECES = {
    "garage": garage,
    "pit_stand": pit_stand,
    "crew_wheel_gun": lambda: crew("kneel", "gun"),
    "crew_tire": lambda: crew("ready", "tire"),
    "crew_jack": lambda: crew("ready", "jack"),
    "crew_board": lambda: crew("signal", "board"),
    "crew_ready": lambda: crew("stand"),
    "tire_cart": tire_cart,
    "loose_wheel": loose_wheel,
}


def main(out_dir):
    reset()
    counts = {}
    for name, make in PIECES.items():
        mb = make()
        mb.to_object(name, "rl_prop")
        counts[name] = mb.triangles()
    export(f"{out_dir}/pit/pit.glb")
    return counts


if __name__ == "__main__":
    print(main(os.path.join(os.path.dirname(__file__), "../../assets/models")))
