"""Shared mesh helpers for Redline's model scripts (Blender's `bpy` module).

Every model is stored the same way, so the whole game needs very few materials:

* vertex colour RGB = the surface colour in sRGB, already darkened by baked
  ambient occlusion and, on tracks, lit by baked floodlight pools.
* vertex colour A   = how strongly the surface glows (0 = not at all).
* UV1.x             = paint slot, see SLOTS. Slots 0 to 2 are tinted with the
  team's colours by the game; every other slot keeps its vertex colour.
* UV2.x             = wheel number (0 = not a wheel), so a shader can spin and
  steer all four wheels of a car without splitting it into extra draw calls.

Blender is z-up with the front of a model at +Y. The .glb exporter turns that
into Godot's y-up with the front at -Z.
"""
from __future__ import annotations

import math
import os

import bpy
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

PRIMARY, SECONDARY, RIBBON, FIXED = 0, 1, 2, 3


def rgb(hex_colour: str) -> tuple[float, float, float]:
    h = hex_colour.lstrip("#")
    return tuple(int(h[i:i + 2], 16) / 255 for i in (0, 2, 4))


WHITE = (1.0, 1.0, 1.0)


class Paint:
    """What a face looks like: colour, glow, and which team colour tints it."""

    __slots__ = ("colour", "glow", "slot")

    def __init__(self, colour=WHITE, glow=0.0, slot=FIXED):
        self.colour = rgb(colour) if isinstance(colour, str) else tuple(colour)
        self.glow = glow
        self.slot = slot


TEAM = Paint(slot=PRIMARY)
TEAM2 = Paint(slot=SECONDARY)
TEAM_GLOW = Paint(glow=1.0, slot=RIBBON)


class MeshBuilder:
    def __init__(self):
        self.verts: list[tuple[float, float, float]] = []
        self.faces: list[tuple[int, ...]] = []
        self.paints: list[Paint] = []
        self.smooth: list[bool] = []
        self.wheels: list[int] = []
        # Optional light multiplier per vertex (used for floodlight pools).
        self.light: dict[int, float] = {}
        # Set by the road only: vertex number -> (u, v, u2, v2), written as is,
        # and vertex number -> alpha, which replaces the glow value.
        self.uvs: dict[int, tuple[float, float, float, float]] = {}
        self.alpha: dict[int, float] = {}

    # -- basics -----------------------------------------------------------
    def vert(self, x, y, z) -> int:
        self.verts.append((float(x), float(y), float(z)))
        return len(self.verts) - 1

    def face(self, idx, paint, smooth=False, wheel=0):
        self.faces.append(tuple(idx))
        self.paints.append(paint)
        self.smooth.append(smooth)
        self.wheels.append(wheel)

    def add(self, other: "MeshBuilder", offset=(0, 0, 0), turn=0.0, scale=1.0, mirror_x=False):
        """Copy another builder in, turned about z by `turn` radians."""
        base = len(self.verts)
        c, s = math.cos(turn), math.sin(turn)
        for x, y, z in other.verts:
            x, y, z = x * scale, y * scale, z * scale
            if mirror_x:
                x = -x
            self.verts.append((x * c - y * s + offset[0], x * s + y * c + offset[1], z + offset[2]))
        for i, f in enumerate(other.faces):
            f = tuple(base + k for k in (reversed(f) if mirror_x else f))
            self.face(f, other.paints[i], other.smooth[i], other.wheels[i])
        for k, v in other.light.items():
            self.light[base + k] = v

    # -- shapes -----------------------------------------------------------
    def box(self, centre, size, paint, turn=0.0, top=None, skip_bottom=True, taper=(1.0, 1.0)):
        """Axis-aligned box, optionally turned about z and tapered at the top."""
        cx, cy, cz = centre
        hx, hy, hz = size[0] / 2, size[1] / 2, size[2] / 2
        c, s = math.cos(turn), math.sin(turn)
        ids = []
        for z, tx, ty in ((-hz, 1, 1), (hz, *taper)):
            for x, y in ((-hx, -hy), (hx, -hy), (hx, hy), (-hx, hy)):
                x, y = x * tx, y * ty
                ids.append(self.vert(cx + x * c - y * s, cy + x * s + y * c, cz + z))
        a = ids
        for k in range(4):
            n = (k + 1) % 4
            self.face((a[k], a[n], a[4 + n], a[4 + k]), paint)
        self.face((a[4], a[5], a[6], a[7]), top or paint)
        if not skip_bottom:
            self.face((a[3], a[2], a[1], a[0]), paint)

    def beam(self, p0, p1, width, paint, height=None):
        """Thin rectangular bar between two points."""
        p0, p1 = Vector(p0), Vector(p1)
        d = (p1 - p0).normalized()
        side = d.cross(Vector((0, 0, 1)))
        if side.length < 1e-4:
            side = Vector((1, 0, 0))
        side.normalize()
        up = side.cross(d).normalized()
        w, h = width / 2, (height or width) / 2
        rings = []
        for p in (p0, p1):
            rings.append([self.vert(*(p + side * a * w + up * b * h))
                          for a, b in ((1, -1), (-1, -1), (-1, 1), (1, 1))])
        self.bridge(rings[0], rings[1], paint)
        self.face(tuple(reversed(rings[0])), paint)
        self.face(tuple(rings[1]), paint)

    def bridge(self, r0, r1, paint, smooth=False, closed=True, wheel=0):
        """Quads between two rings. Rings run anticlockwise seen from the far end (r1)."""
        n = len(r0)
        for k in range(n if closed else n - 1):
            m = (k + 1) % n
            p = paint(k) if callable(paint) else paint
            self.face((r0[k], r0[m], r1[m], r1[k]), p, smooth, wheel)

    def loft(self, stations, segments, paint, smooth=True, caps=True, start_angle=0.0):
        """Skin a tube through superellipse cross-sections along +y.

        A station is (y, centre_x, half_width, z_bottom, z_top, squareness).
        Squareness 2 is an ellipse; higher is boxier. `paint(i, k, n)` may pick
        a paint per face from the station and ring position.
        """
        rings = []
        for y, cx, hw, zb, zt, p in stations:
            zc, hz = (zb + zt) / 2, (zt - zb) / 2
            ring = []
            for k in range(segments):
                # Angle 0 is +x, increasing toward -z. Bridging along +y then faces outward.
                a = start_angle + 2 * math.pi * k / segments
                ca, sa = math.cos(a), -math.sin(a)
                ex = math.copysign(abs(ca) ** (2 / p), ca) if abs(ca) > 1e-9 else 0.0
                ez = math.copysign(abs(sa) ** (2 / p), sa) if abs(sa) > 1e-9 else 0.0
                ring.append(self.vert(cx + hw * ex, y, zc + hz * ez))
            rings.append(ring)
        for i in range(len(rings) - 1):
            pf = (lambda k, i=i: paint(i, k, segments)) if callable(paint) else paint
            self.bridge(rings[i], rings[i + 1], pf, smooth)
        if caps:
            p0 = paint(0, 0, segments) if callable(paint) else paint
            p1 = paint(len(rings) - 2, 0, segments) if callable(paint) else paint
            self.face(tuple(reversed(rings[0])), p0)
            self.face(tuple(rings[-1]), p1)

    def cylinder_x(self, centre, radius, width, segments, side_paint, face_paint, wheel=0,
                   profile=None):
        """Wheel-like solid turning about the x axis.

        `profile` is a list of (half_width_fraction, radius_fraction, paint)
        rings from the inner hub to the outer hub.
        """
        cx, cy, cz = centre
        profile = profile or [(-1, 1, face_paint), (1, 1, side_paint)]
        rings = []
        for hw, rf, _ in profile:
            x = cx + hw * width / 2
            rings.append([self.vert(x, cy + radius * rf * math.cos(2 * math.pi * k / segments),
                                    cz + radius * rf * math.sin(2 * math.pi * k / segments))
                          for k in range(segments)])
        for i in range(1, len(rings)):
            self.bridge(rings[i - 1], rings[i], profile[i][2], True, wheel=wheel)
        self.face(tuple(reversed(rings[0])), profile[0][2], wheel=wheel)
        self.face(tuple(rings[-1]), face_paint, wheel=wheel)

    def cylinder_z(self, centre, radius, height, segments, paint, top=None, top_radius=None):
        cx, cy, z = centre
        tr = radius if top_radius is None else top_radius
        lo = [self.vert(cx + radius * math.cos(2 * math.pi * k / segments),
                        cy + radius * math.sin(2 * math.pi * k / segments), z) for k in range(segments)]
        hi = [self.vert(cx + tr * math.cos(2 * math.pi * k / segments),
                        cy + tr * math.sin(2 * math.pi * k / segments), z + height) for k in range(segments)]
        self.bridge(lo, hi, paint, True)
        self.face(tuple(hi), top or paint)

    def plate(self, outline, z0, z1, paint, edge=None, z_of=None):
        """Flat plate from an anticlockwise (x, y) outline, with thickness."""
        f = z_of or (lambda x, y: 0.0)
        lo = [self.vert(x, y, z0 + f(x, y)) for x, y in outline]
        hi = [self.vert(x, y, z1 + f(x, y)) for x, y in outline]
        self.bridge(lo, hi, edge or paint)
        self.face(tuple(hi), paint)
        self.face(tuple(reversed(lo)), edge or paint)

    # -- finishing --------------------------------------------------------
    def bake_occlusion(self, strength=0.75, rays=48, reach=2.5, ground=True):
        """Darken creases and undersides once, here, instead of every frame on the phone."""
        if not self.faces:
            return
        verts = [Vector(v) for v in self.verts]
        tree = BVHTree.FromPolygons(verts, self.faces)
        normals = [Vector() for _ in verts]
        for f in self.faces:
            a, b, c = (verts[f[0]], verts[f[1]], verts[f[2]])
            n = (b - a).cross(c - a)
            for k in f:
                normals[k] += n
        golden = math.pi * (3 - math.sqrt(5))
        dirs = []
        for i in range(rays * 2):
            z = 1 - (i + 0.5) / rays
            r = math.sqrt(max(0, 1 - z * z))
            dirs.append(Vector((r * math.cos(golden * i), r * math.sin(golden * i), z)))
        for i, v in enumerate(verts):
            if normals[i].length < 1e-12:
                continue
            n = normals[i].normalized()
            start = v + n * 0.004
            total = hit = 0.0
            for d in dirs:
                w = d.dot(n)
                if w <= 0.05:
                    continue
                total += w
                loc, _, _, dist = tree.ray_cast(start, d, reach)
                if loc is not None:
                    hit += w * (1 - dist / reach)
                elif ground and d.z < -0.01 and start.z / -d.z < reach:
                    hit += w * 0.6
            occ = hit / total if total else 0
            self.light[i] = self.light.get(i, 1.0) * (1 - strength * occ)

    def triangles(self) -> int:
        return sum(len(f) - 2 for f in self.faces)

    def to_object(self, name, material_name, parent=None, sharp_angle=38.0):
        mesh = bpy.data.meshes.new(name)
        mesh.from_pydata(self.verts, [], self.faces)
        loops = [k for f in self.faces for k in f]
        per_loop = [i for i, f in enumerate(self.faces) for _ in f]
        light = np.ones(len(self.verts))
        for k, v in self.light.items():
            light[k] = v
        light = light[loops]
        colours = np.array([p.colour for p in self.paints])[per_loop]
        glow = np.array([p.glow for p in self.paints])[per_loop]
        shade = np.where(glow > 0, 1.0, light)
        data = np.column_stack([np.clip(colours * shade[:, None], 0, 1), glow])
        for i, k in enumerate(loops if self.alpha else ()):
            data[i, 3] = self.alpha.get(k, data[i, 3])
        attr = mesh.color_attributes.new("Col", "FLOAT_COLOR", "CORNER")
        attr.data.foreach_set("color", data.astype(np.float32).ravel())
        mesh.color_attributes.active_color = attr
        mesh.color_attributes.render_color_index = 0
        slots = np.array([p.slot for p in self.paints], float)[per_loop]
        wheels = np.array(self.wheels, float)[per_loop]
        # The exporter flips v, so v = 1 becomes 0.
        if self.uvs:
            uv = np.array([self.uvs[k] for k in loops], np.float32)
            for uv_name, col in (("Slot", 0), ("Wheel", 2)):
                layer = mesh.uv_layers.new(name=uv_name)
                layer.data.foreach_set("uv", np.column_stack([uv[:, col], 1 - uv[:, col + 1]]).ravel())
            slots = wheels = None
        for uv_name, u in (("Slot", slots), ("Wheel", wheels)):
            if u is None or uv_name == "Wheel" and not wheels.any():
                continue
            layer = mesh.uv_layers.new(name=uv_name)
            layer.data.foreach_set("uv", np.column_stack([u, np.ones(len(u))]).astype(np.float32).ravel())
        mesh.polygons.foreach_set("use_smooth", self.smooth)
        mesh.set_sharp_from_angle(angle=math.radians(sharp_angle))
        mesh.materials.append(material(material_name))
        mesh.validate()
        obj = bpy.data.objects.new(name, mesh)
        bpy.context.scene.collection.objects.link(obj)
        obj.parent = parent
        return obj


def material(name):
    """Named placeholder. Godot swaps in the real material by this name on import."""
    mat = bpy.data.materials.get(name)
    if not mat:
        mat = bpy.data.materials.new(name)
        mat.use_backface_culling = True
    return mat


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def empty(name, location=(0, 0, 0), parent=None):
    obj = bpy.data.objects.new(name, None)
    obj.location = location
    obj.parent = parent
    bpy.context.scene.collection.objects.link(obj)
    return obj


def export(path):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=path, export_format="GLB", export_yup=True, export_apply=False,
        export_materials="EXPORT", export_vertex_color="ACTIVE",
        export_all_vertex_colors=False, export_active_vertex_color_when_no_material=True,
        export_animations=False, export_extras=True, export_image_format="NONE")


def smooth_stations(stations, count):
    """Catmull-Rom resample of loft stations to `count` sections, even in y."""
    pts = np.array(stations, float)
    ys = np.linspace(pts[0, 0], pts[-1, 0], count)
    out = []
    for y in ys:
        i = int(np.clip(np.searchsorted(pts[:, 0], y) - 1, 0, len(pts) - 2))
        p1, p2 = pts[i], pts[i + 1]
        h = p2[0] - p1[0]
        t = (y - p1[0]) / h
        m1 = (p2 - pts[i - 1]) / (p2[0] - pts[i - 1][0]) if i else (p2 - p1) / h
        m2 = (pts[i + 2] - p1) / (pts[i + 2][0] - p1[0]) if i + 2 < len(pts) else (p2 - p1) / h
        v = ((2 * t**3 - 3 * t**2 + 1) * p1 + (t**3 - 2 * t**2 + t) * h * m1
             + (-2 * t**3 + 3 * t**2) * p2 + (t**3 - t**2) * h * m2)
        v[0] = y
        out.append(tuple(v))
    return out
