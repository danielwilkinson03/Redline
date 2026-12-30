"""Turns a track's data file into its 3D model.

    python build_track.py cinder_quay

Everything follows from data/tracks/<id>.json: road, kerbs, run-off, barriers,
pit lane, garages, floodlights, scenery and the ground. Nothing is placed by
hand, so a changed or new track only needs this script run again.

The file holds the ground-level geometry. Repeated pieces (floodlights, stands,
garages...) are stored as a list of positions in the "track_data" node, and
assets/models/track_model.gd draws each kind in one go.

Works in the game's axes (x east, y up, z south, metres) and converts to
Blender's only when a vertex is stored.
"""
import json
import math
import os
import random
import runpy
import sys
import types

import numpy as np

from rl_mesh import MeshBuilder, Paint, empty, export, reset, rgb

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, "../.."))

STEP = 4                # model stations per data point: about 2 m apart
CHUNK = 96              # stations per piece, so off-screen road is skipped
VERGE = 8.0             # normal distance from the road edge to the barrier
VERGE_CORNER = 14.0     # the same on the outside of corners
WALL_H = 1.1
KERB_W = 1.3
PIT_WALL_OFFSET = 4.0   # road edge to pit wall
APRON = 1.6             # pit lane edge to garage door
GARAGE_DEPTH = 11.0
GARAGE_W = 15.0
CELL = 14.0             # ground grid
MARGIN = 260.0          # ground beyond the track
LAMP_GAP = 56.0
WATER_DROP = 4.0

# Ground footprint radius and how many of each filler to try to place.
RADIUS = {"grandstand": 20, "warehouse": 24, "tower_block": 14, "container_stack": 20, "dock_crane": 26,
          "blast_furnace": 42, "lighthouse": 12, "barge": 22, "floodlight": 1.5, "marshal_post": 2.5,
          "arrow_board": 4, "arrow_board_left": 4}
# Shared pieces with lamps that light the ground around them
LIT = ("blast_furnace", "container_stack", "dock_crane", "tower_block", "warehouse")


def load_theme(track_id):
    """The track's own look, from tracks/<id>.py. Every name in that file is optional."""
    theme = types.SimpleNamespace(
        VERGE="#1f3026", WATER=False, FILLER=(("warehouse", 1), ("container_stack", 1)), FILLER_COUNT=46,
        GROUND=None, PIECES={}, LANDMARKS={}, LIT=(), BOATS=0, SHORE="bank",
        ground_height=None, ground_colour=None, is_land=None, extras=None)
    path = os.path.join(HERE, "tracks", f"{track_id}.py")
    if os.path.exists(path):
        found = runpy.run_path(path)
        for name in vars(theme):
            if name in found:
                setattr(theme, name, found[name])
    else:
        print(f"  {track_id} has no file in tools/blender/tracks, so it gets a plain look")
    return theme


def smoothstep(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def blur(values, reach):
    """Circular moving average, applied twice."""
    k = np.ones(2 * reach + 1) / (2 * reach + 1)
    for _ in range(2):
        values = np.convolve(np.concatenate([values[-reach:], values, values[:reach]]), k, "valid")
    return values


class Track:
    def __init__(self, data):
        self.data = data
        pts = np.array(data["points"], float)
        n = len(pts)
        # Closed Catmull-Rom through every data point, so the drawn centre line
        # passes exactly through the points the simulation uses.
        out = []
        for i in range(n):
            p0, p1, p2, p3 = pts[i - 1], pts[i], pts[(i + 1) % n], pts[(i + 2) % n]
            for j in range(STEP):
                t = j / STEP
                out.append(0.5 * (2 * p1 + (p2 - p0) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t**2
                                  + (3 * p1 - p0 - 3 * p2 + p3) * t**3))
        s = np.array(out)
        self.n = len(s)
        self.pos = s[:, :3]
        self.half = s[:, 3] / 2
        self.bank = np.radians(s[:, 4])
        self.ds = data["length_m"] / self.n
        self.length = data["length_m"]
        tangent = np.roll(self.pos, -1, 0) - np.roll(self.pos, 1, 0)
        flat = tangent * [1, 0, 1]
        flat /= np.linalg.norm(flat, axis=1)[:, None]
        self.fwd = flat
        self.right = np.column_stack([-flat[:, 2], np.zeros(self.n), flat[:, 0]])
        heading = np.unwrap(np.arctan2(flat[:, 2], flat[:, 0]))
        turn = np.roll(heading, -1) - np.roll(heading, 1)
        turn = (turn + math.pi) % (2 * math.pi) - math.pi
        self.curve = blur(turn / (2 * self.ds), 3)      # 1/m, positive = right-hander
        self.xz = self.pos[:, [0, 2]]
        self.pit_side = 1 if data["pit_lane"]["side"] == "right" else -1
        self._pit()
        self._walls()

    def at(self, metres):
        return int(round(metres / self.ds)) % self.n

    def point(self, i, lateral, up=0.0):
        """World position `lateral` metres right of the centre line."""
        i %= self.n
        half = self.half[i] + 1.0
        # Banked across the road, level beyond its edges
        drop = -math.sin(self.bank[i]) * max(-half, min(half, lateral))
        p = self.pos[i] + self.right[i] * lateral
        return np.array([p[0], p[1] + drop + up, p[2]])

    def nearest(self, x, z):
        d = np.hypot(self.xz[:, 0] - x, self.xz[:, 1] - z)
        i = int(d.argmin())
        return i, d[i]

    def _pit(self):
        """Pit lane as a sideways distance from the road, per station."""
        pit = self.data["pit_lane"]
        self.pit_lat = np.full(self.n, np.nan)
        path = np.array(pit["points"], float)
        self.pit_path = path
        first, last = self.at(pit["entry_m"]), self.at(pit["exit_m"])
        count = (last - first) % self.n
        for k in range(count + 1):
            i = (first + k) % self.n
            # Where the pit path crosses this station's sideways line
            rel = (path[:, [0, 2]] - self.xz[i])
            along = rel @ self.fwd[i][[0, 2]]
            side = rel @ self.right[i][[0, 2]]
            best = None
            for a in range(len(path) - 1):
                if (along[a] <= 0 < along[a + 1]) or (along[a] < 0 <= along[a + 1]) or along[a] == 0:
                    t = 0 if along[a] == along[a + 1] else -along[a] / (along[a + 1] - along[a])
                    lat = side[a] + t * (side[a + 1] - side[a])
                    if abs(lat) < 60 and (best is None or abs(lat) < abs(best)):
                        best = lat
            if best is not None:
                self.pit_lat[i] = best * self.pit_side
        self.pit_half = pit["width_m"] / 2
        step = np.linalg.norm(np.diff(path, axis=0), axis=1)
        dist = np.concatenate([[0], np.cumsum(step)])
        self.boxes = []
        for b in range(10):
            d = pit["box_first_m"] + b * pit["box_gap_m"]
            p = np.array([np.interp(d, dist, path[:, a]) for a in range(3)])
            q = np.array([np.interp(d + 1, dist, path[:, a]) for a in range(3)])
            i, _ = self.nearest(p[0], p[2])
            self.boxes.append((i, p, (q - p) / np.linalg.norm(q - p)))
        reach = int((GARAGE_W / 2 + 2) / self.ds)
        a, b = self.boxes[0][0] - reach, self.boxes[-1][0] + reach
        self.garage_zone = np.zeros(self.n, bool)
        for k in range((b - a) % self.n + 1):
            self.garage_zone[(a + k) % self.n] = True

    def _walls(self):
        """Barrier distance from the centre line, per side. Index 0 = left, 1 = right."""
        corner = smoothstep(0.003, 0.012, np.abs(self.curve))
        self.wall = np.zeros((2, self.n))
        self.pit_edge = np.full(self.n, np.nan)
        for s, sign in enumerate((-1, 1)):
            outside = np.where(self.curve * sign < 0, corner, 0)
            reach = VERGE + (VERGE_CORNER - VERGE) * outside
            off = blur(self.half + reach, 8)
            if sign == self.pit_side:
                has = ~np.isnan(self.pit_lat)
                outer = np.where(has, self.pit_lat + self.pit_half + APRON, 0)
                outer = np.where(self.garage_zone, outer + GARAGE_DEPTH, outer)
                off = np.maximum(off, np.nan_to_num(outer))
            # Never cross to the far side of a hairpin or past the centre of a
            # tight bend: each barrier point must be closest to its own road.
            for i in range(self.n):
                for _ in range(40):
                    p = self.pos[i] + self.right[i] * sign * off[i]
                    if self.nearest(p[0], p[2])[1] >= off[i] - 0.6 or off[i] < self.half[i] + 1.5:
                        break
                    off[i] -= 0.8
            self.wall[s] = off
        # Pull in single stations that stick out next to clamped ones
        for s in range(2):
            w = self.wall[s]
            limited = np.minimum(np.minimum(np.roll(w, 1), np.roll(w, -1)) + 3.0, w)
            self.wall[s] = np.where(self.garage_zone, w, limited)

    def pit_gap(self, i):
        """Room between the road edge and the pit lane, or None away from the pits."""
        lat = self.pit_lat[i % self.n]
        return None if math.isnan(lat) else lat - self.pit_half - self.half[i % self.n]


class Builder:
    def __init__(self, data, theme):
        self.t = Track(data)
        self.theme = theme
        self.radius = {**RADIUS, **{name: radius for name, (_, radius) in theme.PIECES.items()}}
        self.data = data
        scenery = data["scenery"]
        self.palette = scenery["palette"]
        self.rng = random.Random(data["id"])
        self.water, self.filler = theme.WATER, theme.FILLER
        self.verge = rgb(theme.VERGE)
        self.accent = scenery["palette"][2]
        self.cool = scenery["palette"][-1]
        self.places: dict[str, list] = {}
        self.taken: list[tuple[float, float, float]] = []
        self.counts = {"triangles": 0}
        self._lamps()

    # -- light ------------------------------------------------------------
    def _lamps(self):
        t = self.t
        count = round(t.length / LAMP_GAP)
        self.pools = []
        for k in range(count):
            i = int(k * t.n / count)
            side = 1 if k % 2 else -1
            if side == t.pit_side and t.pit_gap(i) is not None:
                side = -side
            off = t.wall[(side + 1) // 2][i] + 1.8
            p = t.point(i, side * off)
            self.place("floodlight", p, -side * t.right[i])
            c = t.point(i, side * t.half[i] * 0.35)
            self.pools.append((c[0], c[2], 19.0, 1.0))
        for i, p, _ in t.boxes:
            q = t.point(i, t.pit_side * (t.pit_lat[i] + 2))
            self.pools.append((q[0], q[2], 9.0, 0.8))
        self.pool_array = np.array(self.pools)

    def ground_light(self, x, z):
        """Track light spilling out, plus lamps around the buildings and stacks."""
        extra = 0.0
        for kind in (*LIT, *self.theme.LIT):
            for px, _, pz, *_ in self.places.get(kind, ()):
                d2 = (px - x) ** 2 + (pz - z) ** 2
                if d2 < 6400:
                    extra += 0.55 * math.exp(-d2 / 900)
        return 0.42 + 0.58 * min(1.0, self.light(x, z) - 0.27 + extra)

    def light(self, x, z):
        d2 = (self.pool_array[:, 0] - x) ** 2 + (self.pool_array[:, 1] - z) ** 2
        s = float((self.pool_array[:, 3] * np.exp(-d2 / (2 * self.pool_array[:, 2] ** 2))).sum())
        return 0.27 + 0.73 * min(1.0, s)

    # -- helpers ----------------------------------------------------------
    def vert(self, mb, p):
        k = mb.vert(p[0], -p[2], p[1])
        mb.light[k] = self.light(p[0], p[2])
        return k

    def place(self, kind, pos, facing=None, turn=0.0, scale=1.0):
        """Put a piece down. Its front turns toward `facing`."""
        yaw = turn if facing is None else math.atan2(-facing[0], -facing[2])
        self.places.setdefault(kind, []).append(
            [round(float(v), 3) for v in (pos[0], pos[1], pos[2], yaw, scale)])
        if kind in self.radius:
            self.taken.append((pos[0], pos[2], self.radius[kind] * scale))

    def put(self, kind, x, z, facing=None, turn=0.0, scale=1.0):
        """Stand a piece on the ground. Use this from a theme's `extras`."""
        self.place(kind, (x, self.ground_at(x, z) - 0.05, z), facing, turn, scale)

    def ribbon(self, mb, stations, columns, paint, smooth=True):
        """Skin between sideways positions. `columns(i)` gives (lateral, height) pairs, left to right."""
        prev = None
        for i in stations:
            cols = columns(i)
            ring = None if cols is None else [self.vert(mb, self.t.point(i, a, h)) for a, h in cols]
            if prev is not None and ring is not None:
                for k in range(len(ring) - 1):
                    p = paint(i, k) if callable(paint) else paint
                    mb.face((prev[k], prev[k + 1], ring[k + 1], ring[k]), p, smooth)
            prev = ring

    def finish(self, mb, name, material, parent=None):
        if mb.faces:
            mb.to_object(name, material, parent)
            self.counts["triangles"] += mb.triangles()

    # -- road -------------------------------------------------------------
    def road(self):
        t = self.t
        cols = [-1.0, -0.62, -0.25, 0.25, 0.62, 1.0]
        # Where cars run: across to the inside at each apex, out wide between
        line = np.clip(blur(t.curve, 10) * 45, -0.62, 0.62)
        for c in range(math.ceil(t.n / CHUNK)):
            mb = MeshBuilder()
            prev = None
            for i in range(c * CHUNK, min((c + 1) * CHUNK, t.n) + 1):
                w = i % t.n
                gap = t.pit_gap(i)
                opening = gap is not None and gap < 1.0
                ring = []
                for u in cols:
                    k = self.vert(mb, t.point(i, u * t.half[w]))
                    # Distance keeps counting past the line so the last strip joins up
                    mb.uvs[k] = (u, i * t.ds, t.half[w], line[w])
                    mb.alpha[k] = 0.0 if opening and u * t.pit_side > 0.9 else 1.0
                    ring.append(k)
                if prev:
                    for k in range(len(cols) - 1):
                        mb.face((prev[k], prev[k + 1], ring[k + 1], ring[k]), Paint(), True)
                prev = ring
            self.finish(mb, f"road_{c:02d}", "rl_road")

    def pit_road(self):
        t, s = self.t, self.t.pit_side
        mb = MeshBuilder()
        first = t.at(self.data["pit_lane"]["entry_m"])
        count = int((~np.isnan(t.pit_lat)).sum())
        prev = None
        for k in range(count):
            i = first + k
            lat = t.pit_lat[i % t.n]
            lo = max(lat - t.pit_half, t.half[i % t.n])
            hi = lat + t.pit_half
            ring = None
            if hi > lo + 0.05:
                ring = []
                for a in ((lo, lat, hi) if lo < lat else (lo, (lo + hi) / 2, hi)):
                    v = self.vert(mb, t.point(i, a * s))
                    mb.uvs[v] = ((a - lat) / t.pit_half, k * t.ds, t.pit_half, 9.0)
                    mb.alpha[v] = 1.0
                    ring.append(v)
                if s < 0:
                    ring.reverse()
                if prev:
                    for q in range(2):
                        mb.face((prev[q], prev[q + 1], ring[q + 1], ring[q]), Paint(), True)
            prev = ring
        self.finish(mb, "pit_road", "rl_road")

    # -- beside the road --------------------------------------------------
    def edges(self):
        t = self.t
        verge = Paint(self.verge)
        apron = Paint(tuple(min(1, v * 1.35) for v in self.verge))
        wall_paint = Paint("#59626f")
        kerbs = (Paint(self.accent), Paint("#d8dce2"))
        kerb_at = self.kerbs()
        for c in range(math.ceil(t.n / CHUNK)):
            mb = MeshBuilder()
            stations = range(c * CHUNK, min((c + 1) * CHUNK, t.n) + 1)
            for s, sign in ((0, -1), (1, 1)):
                pit = sign == t.pit_side

                def ordered(cols, sign=sign):
                    cols = [(a * sign, h) for a, h in cols]
                    return cols if sign > 0 else cols[::-1]

                def verge_cols(i):
                    w = i % t.n
                    a, b = t.half[w], t.wall[s][w]
                    gap = t.pit_gap(i) if pit else None
                    if gap is not None:
                        if gap < 0.1:
                            return ordered([(a, -0.02), (a, -0.02), (a, -0.02)])
                        b = a + gap
                    return ordered([(a, 0), ((a + b) / 2, -0.02), (b, -0.02 if gap is None else 0)])

                self.ribbon(mb, stations[::2] if stations[-1] % 2 == 0 else [*stations[::2], stations[-1]],
                            verge_cols, lambda i, k: apron if (k == 0) == (sign > 0) else verge)
                if pit:
                    def far_cols(i):
                        w = i % t.n
                        if t.pit_gap(i) is None:
                            return None
                        a = max(t.pit_lat[w] + t.pit_half, t.half[w])
                        return ordered([(a, 0), (max(a + 0.05, t.wall[s][w]), 0)])
                    self.ribbon(mb, stations, far_cols, apron)

                def wall_cols(i):
                    w = i % t.n
                    b = t.wall[s][w]
                    # Reaches 5 m down, so the ground behind may sit lower
                    return ordered([(b, -0.05), (b, WALL_H), (b + 0.35, WALL_H), (b + 0.35, -5.0)])

                def wall_paint_at(i, k):
                    if k != 1:
                        return wall_paint
                    bend = abs(t.curve[i % t.n]) > 0.006
                    return Paint(self.accent if bend else self.cool, glow=0.75)

                self.ribbon(mb, stations, wall_cols, wall_paint_at, smooth=False)
                if pit:
                    def pit_wall_cols(i):
                        gap = t.pit_gap(i)
                        if gap is None or gap < PIT_WALL_OFFSET + 1.5:
                            return None
                        b = t.half[i % t.n] + PIT_WALL_OFFSET
                        return ordered([(b, 0), (b, WALL_H), (b + 0.4, WALL_H), (b + 0.4, 0)])
                    self.ribbon(mb, stations, pit_wall_cols,
                                lambda i, k: Paint(self.cool, glow=0.75) if k == 1 else wall_paint, smooth=False)

                def kerb_cols(i):
                    if not kerb_at[s][i % t.n]:
                        return None
                    a = t.half[i % t.n]
                    return ordered([(a - 0.25, 0.015), (a + KERB_W * 0.6, 0.07), (a + KERB_W, 0.0)])
                self.ribbon(mb, stations, kerb_cols, lambda i, k: kerbs[i % 2])
            self.finish(mb, f"edge_{c:02d}", "rl_prop")

    def kerbs(self):
        """Inside each corner, and outside where cars run wide on the way in and out."""
        t = self.t
        on = np.zeros((2, t.n), bool)
        for c in self.data["corners"]:
            inside = 1 if c["direction"] == "right" else 0
            a, b = c["entry_m"], c["exit_m"]
            if b < a:
                b += t.length
            for start, end, side in ((a, b, inside), (b - 6, b + 26, 1 - inside), (a - 22, a + 4, 1 - inside)):
                for k in range(int((end - start) / t.ds)):
                    i = t.at(start + k * t.ds)
                    if side == (t.pit_side + 1) // 2 and t.pit_gap(i) is not None and t.pit_gap(i) < 2:
                        continue
                    on[side][i] = True
        return on

    # -- pits -------------------------------------------------------------
    def pits(self):
        t, s = self.t, self.t.pit_side
        self.pit_boxes = []
        mb = MeshBuilder()
        for i, p, fwd in t.boxes:
            out = t.right[i] * s
            door = t.point(i, s * (t.pit_lat[i] + t.pit_half + APRON))
            self.place("garage", door, out)   # its door is at the back of the model
            self.place("pit_stand", t.point(i, s * (t.half[i] + PIT_WALL_OFFSET + 2.0)), -out)
            # Cars stop on the garage side, leaving the inner side of the lane clear
            stop = p + out * (t.pit_half - 2.0)
            yaw = math.atan2(-fwd[0], -fwd[2])
            self.pit_boxes.append([round(float(v), 3) for v in (*stop, yaw)])
            # Painted box: four thin bars
            for along, across, l, w in ((3.4, 0, 0.16, 2.9), (-3.4, 0, 0.16, 2.9), (0, 1.4, 6.8, 0.12),
                                        (0, -1.4, 6.8, 0.12)):
                q = []
                for a, b in ((-1, -1), (-1, 1), (1, 1), (1, -1)):
                    v = stop + fwd * (along + a * l / 2) + t.right[i] * (across + b * w / 2)
                    q.append(self.vert(mb, v + np.array([0, 0.025, 0])))
                mb.face(q, Paint("#ffd27a", glow=0.35))
        self.finish(mb, "pit_marks", "rl_prop")

    # -- scenery ----------------------------------------------------------
    def clear(self, x, z, radius, gap=4.0):
        """Is there room here, clear of the barriers, the pits and other pieces?"""
        t = self.t
        d = np.hypot(t.xz[:, 0] - x, t.xz[:, 1] - z)
        near = np.nonzero(d < radius + 60)[0]
        for i in near:
            side = 1 if (x - t.xz[i, 0]) * t.right[i, 0] + (z - t.xz[i, 1]) * t.right[i, 2] > 0 else 0
            if d[i] < t.wall[side][i] + radius + gap:
                return False
        return all(math.hypot(x - a, z - b) > radius + r + 1 for a, b, r in self.taken if r > 2)

    def scenery(self):
        t, rng = self.t, self.rng
        landmarks = []
        for mark in self.data["scenery"]["landmarks"]:
            kind = self.theme.LANDMARKS.get(mark["name"])
            if not kind:
                print(f"  no model yet for landmark '{mark['name']}'")
                continue
            sign = 1 if mark["side"] == "right" else -1
            spots = [mark["at_m"]]
            if mark["name"].lower().startswith("row of"):
                spots = [mark["at_m"] + d for d in (-66, 0, 66)]
            for m in spots:
                i = t.at(m)
                off = max(mark["offset_m"], t.wall[(sign + 1) // 2][i] + self.radius[kind] + 6)
                for _ in range(40):
                    p = t.point(i, sign * off)
                    if self.clear(p[0], p[2], self.radius[kind], 3):
                        landmarks.append((kind, p, t.right[i] * -sign))
                        self.taken.append((p[0], p[2], self.radius[kind]))
                        break
                    off += 4
                else:
                    print(f"  no room for {mark['name']} at {m:.0f} m")
        self.landmark_spots = [(p[0], p[2], self.radius[k]) for k, p, _ in landmarks]
        self.shape_ground()
        for kind, p, facing in landmarks:
            self.places.setdefault(kind, []).append(self.grounded(p[0], p[2], facing))

        # Start gantry over the line
        self.place("start_gantry", t.point(0, 0), t.fwd[0])
        # Stands along the main straight (away from the pits) and outside the first corners
        spots = [(m, -t.pit_side) for m in (-95, -52, 48, 91)]
        for c in self.data["corners"][:6:2]:
            spots.append((c["apex_m"], -1 if c["direction"] == "right" else 1))
        for m, sign in spots:
            i = t.at(m % t.length)
            self.try_place("grandstand", i, sign, 16)
        # Arrow boards outside each corner, marshal posts after it
        for c in self.data["corners"]:
            sign = -1 if c["direction"] == "right" else 1
            i = t.at(c["apex_m"])
            off = t.wall[(sign + 1) // 2][i] + 1.6
            p = t.point(i, sign * off)
            kind = "arrow_board" if c["direction"] == "right" else "arrow_board_left"
            self.place(kind, p, t.pos[t.at(c["entry_m"])] - p)
            i = t.at(c["exit_m"] + 30)
            off = t.wall[(sign + 1) // 2][i] + 3.4
            if not (sign == t.pit_side and t.pit_gap(i) is not None):
                self.place("marshal_post", t.point(i, sign * off), -t.right[i] * sign)
        if self.theme.extras:
            self.theme.extras(self)
        # Fill the rest
        lo, hi = t.xz.min(0) - 130, t.xz.max(0) + 130
        kinds = [k for k, w in self.filler for _ in range(w)]
        placed = 0
        for _ in range(2500):
            if placed >= self.theme.FILLER_COUNT:
                break
            x, z = rng.uniform(lo[0], hi[0]), rng.uniform(lo[1], hi[1])
            kind = rng.choice(kinds)
            r = self.radius[kind]
            if self.is_land(x, z, r) and self.clear(x, z, r, 8):
                i, _ = t.nearest(x, z)
                turn = math.atan2(t.right[i][0], t.right[i][2]) + rng.choice((0, math.pi / 2, math.pi))
                self.taken.append((x, z, r))
                self.places.setdefault(kind, []).append([*self.grounded(x, z)[:3], round(turn, 3), 1.0])
                placed += 1
        if self.water and self.theme.BOATS:
            boats = 0
            for _ in range(600):
                if boats >= self.theme.BOATS:
                    break
                x, z = rng.uniform(lo[0], hi[0]), rng.uniform(lo[1], hi[1])
                if self.is_water(x, z, 24) and all(math.hypot(x - a, z - b) > 24 + r for a, b, r in self.taken):
                    self.taken.append((x, z, 24))
                    self.places.setdefault("barge", []).append(
                        [round(x, 3), round(self.water_y, 3), round(z, 3), round(rng.uniform(0, 6.28), 3), 1.0])
                    boats += 1

    def try_place(self, kind, i, sign, extra):
        t = self.t
        # Rectangles need less room in front than their circle suggests
        off = t.wall[(sign + 1) // 2][i] + 3.0
        p = t.point(i, sign * off)
        c = t.point(i, sign * (off + 6))
        for j in range(0, t.n, 2):
            rel = t.xz[j] - c[[0, 2]]
            u, v = rel @ t.fwd[i][[0, 2]], rel @ t.right[i][[0, 2]] * sign
            side = 1 if rel @ t.right[j][[0, 2]] < 0 else 0
            if abs(u) < 19 + 2 and -6 - t.wall[side][j] + 0.5 < v < 8 + t.wall[side][j]:
                return False
        if any(math.hypot(c[0] - a, c[2] - b) < r + extra for a, b, r in self.taken if r > 2):
            return False
        g = self.grounded(p[0], p[2], -t.right[i] * sign)
        g[1] = round(max(g[1], float(p[1]) - 0.4), 3)
        self.places.setdefault(kind, []).append(g)
        self.taken.append((c[0], c[2], 17))
        return True

    # -- ground -----------------------------------------------------------
    def shape_ground(self):
        t = self.t
        lo, hi = t.xz.min(0) - MARGIN, t.xz.max(0) + MARGIN
        nx, nz = (int(math.ceil((hi[a] - lo[a]) / CELL)) for a in (0, 1))
        self.gx = lo[0] + np.arange(nx + 1) * CELL
        self.gz = lo[1] + np.arange(nz + 1) * CELL
        base = float(t.pos[:, 1].min())
        self.water_y = base - WATER_DROP
        self.height = np.zeros((nx + 1, nz + 1))
        self.dist = np.zeros((nx + 1, nz + 1))
        inside = np.zeros((nx + 1, nz + 1), bool)
        for a, x in enumerate(self.gx):
            for b, z in enumerate(self.gz):
                d = np.hypot(t.xz[:, 0] - x, t.xz[:, 1] - z)
                i = int(d.argmin())
                w = 1 / np.maximum(d, 1.0) ** 4
                h = float((t.pos[:, 1] * w).sum() / w.sum())
                h = base + (h - base) * (1 - float(smoothstep(60, 230, d[i])))
                side = 1 if (x - t.xz[i, 0]) * t.right[i, 0] + (z - t.xz[i, 1]) * t.right[i, 2] > 0 else 0
                clear = d[i] - t.wall[side][i]
                # Tucked under the road, near level with it past the barriers
                if self.theme.ground_height:
                    h = self.theme.ground_height(self, x, z, clear, h)
                self.height[a, b] = h - 0.35 - 1.6 * (1 - float(smoothstep(4, 22, clear)))
                self.dist[a, b] = d[i]
                poly = t.xz
                zj = np.roll(poly[:, 1], -1)
                xj = np.roll(poly[:, 0], -1)
                cross = (poly[:, 1] > z) != (zj > z)
                with np.errstate(divide="ignore", invalid="ignore"):
                    hits = cross & (x < (xj - poly[:, 0]) * (z - poly[:, 1]) / (zj - poly[:, 1]) + poly[:, 0])
                inside[a, b] = bool(hits.sum() % 2)
        ca, cb = self.gx[:-1] + CELL / 2, self.gz[:-1] + CELL / 2
        self.land = np.ones((nx, nz), bool)
        if self.water and self.theme.is_land:
            for a, x in enumerate(ca):
                for b, z in enumerate(cb):
                    d = min(self.dist[a, b], self.dist[a + 1, b + 1])
                    self.land[a, b] = bool(self.theme.is_land(self, x, z, d, inside[a, b]) or any(
                        math.hypot(x - u, z - v) < r + 8 for u, v, r in self.landmark_spots))
        elif self.water:
            # Docks: everything well outside the lap is water, in square steps
            for a, x in enumerate(ca):
                for b, z in enumerate(cb):
                    d = min(self.dist[a, b], self.dist[a + 1, b + 1])
                    block = random.Random((a // 5) * 971 + (b // 4) * 131 + 7).uniform(46, 92)
                    self.land[a, b] = bool(inside[a, b] or d < block or any(
                        math.hypot(x - u, z - v) < r + 8 for u, v, r in self.landmark_spots))
            self._fill_ponds()

    def _fill_ponds(self):
        """Keep only water that reaches the edge of the map, so no stray holes are left."""
        nx, nz = self.land.shape
        sea = np.zeros_like(self.land)
        todo = [(a, b) for a in range(nx) for b in range(nz) if a in (0, nx - 1) or b in (0, nz - 1)]
        while todo:
            a, b = todo.pop()
            if 0 <= a < nx and 0 <= b < nz and not self.land[a, b] and not sea[a, b]:
                sea[a, b] = True
                todo += [(a + 1, b), (a - 1, b), (a, b + 1), (a, b - 1)]
        self.land = ~sea

    def cell(self, x, z):
        a = int((x - self.gx[0]) // CELL)
        b = int((z - self.gz[0]) // CELL)
        return min(max(a, 0), self.land.shape[0] - 1), min(max(b, 0), self.land.shape[1] - 1)

    def _around(self, x, z, r):
        return [self.land[self.cell(x + r * math.cos(k * math.pi / 4), z + r * math.sin(k * math.pi / 4))]
                for k in range(8)] + [self.land[self.cell(x, z)]]

    def is_land(self, x, z, r):
        return all(self._around(x, z, r))

    def is_water(self, x, z, r):
        return not any(self._around(x, z, r))

    def ground_at(self, x, z):
        a, b = self.cell(x, z)
        u, v = (x - self.gx[a]) / CELL, (z - self.gz[b]) / CELL
        h = self.height
        return ((h[a, b] * (1 - u) + h[a + 1, b] * u) * (1 - v)
                + (h[a, b + 1] * (1 - u) + h[a + 1, b + 1] * u) * v)

    def grounded(self, x, z, facing=None):
        yaw = 0.0 if facing is None else math.atan2(-facing[0], -facing[2])
        return [round(float(v), 3) for v in (x, self.ground_at(x, z) - 0.05, z, yaw, 1.0)]

    def ground(self):
        dark, mid = (np.array(rgb(c)) for c in self.theme.GROUND or self.palette[:2])
        parts = {}
        rng = random.Random(1)
        rim = Paint(self.accent, glow=0.55)
        quay = Paint("#2c323b")
        lit_quay = self.theme.SHORE == "quay"
        nx, nz = self.land.shape
        for a in range(nx):
            for b in range(nz):
                if not self.land[a, b]:
                    continue
                mb = parts.setdefault((a // 32, b // 32), MeshBuilder())
                far = min(1.0, self.dist[a, b] / 320)
                shade = (0.60 + 0.22 * rng.random()) * (1 - 0.5 * far)
                colour = tuple(dark * (1 - shade) + mid * shade)
                if self.theme.ground_colour:
                    colour = self.theme.ground_colour(self, self.gx[a] + CELL / 2, self.gz[b] + CELL / 2, colour)
                paint = Paint(colour)
                corners = ((a, b), (a, b + 1), (a + 1, b + 1), (a + 1, b))
                q = []
                for u, v in corners:
                    k = mb.vert(self.gx[u], -self.gz[v], self.height[u, v])
                    mb.light[k] = self.ground_light(self.gx[u], self.gz[v])
                    q.append(k)
                mb.face(q, paint)
                if not self.water:
                    continue
                # An edge wherever land meets water: a lit quay wall, or a plain bank
                for (da, db), (c0, c1) in {(-1, 0): (0, 1), (0, 1): (1, 2), (1, 0): (2, 3), (0, -1): (3, 0)}.items():
                    na, nb = a + da, b + db
                    if 0 <= na < nx and 0 <= nb < nz and self.land[na, nb]:
                        continue
                    (u0, v0), (u1, v1) = corners[c0], corners[c1]
                    top0 = (self.gx[u0], -self.gz[v0], self.height[u0, v0])
                    top1 = (self.gx[u1], -self.gz[v1], self.height[u1, v1])
                    lo0 = mb.vert(top0[0], top0[1], self.water_y - 0.5)
                    lo1 = mb.vert(top1[0], top1[1], self.water_y - 0.5)
                    mb.face((lo0, lo1, mb.vert(*top1), mb.vert(*top0)), quay if lit_quay else paint)
                    if not lit_quay:
                        continue
                    inx, inz = -da * 0.7, -db * 0.7
                    mb.face((mb.vert(top0[0], top0[1], top0[2] + 0.12),
                             mb.vert(top1[0], top1[1], top1[2] + 0.12),
                             mb.vert(top1[0] + inx, top1[1] - inz, top1[2] + 0.12),
                             mb.vert(top0[0] + inx, top0[1] - inz, top0[2] + 0.12)), rim)
        for (a, b), mb in sorted(parts.items()):
            self.finish(mb, f"ground_{a}_{b}", "rl_prop")
        if self.water:
            mb = MeshBuilder()
            r = 2500.0
            cx, cz = self.t.xz.mean(0)
            q = [mb.vert(cx + x * r, -cz + y * r, self.water_y) for x, y in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
            mb.face(q, Paint(self.palette[0]))
            self.finish(mb, "water", "rl_water")

    def build(self):
        self.road()
        self.pit_road()
        self.edges()
        self.pits()
        self.scenery()
        self.ground()
        node = empty("track_data")
        node["redline"] = json.dumps({"id": self.data["id"], "places": self.places, "pit_boxes": self.pit_boxes},
                                     separators=(",", ":"))
        self.counts.update({k: len(v) for k, v in self.places.items()})
        return self.counts


def main(out_dir, track_id):
    with open(os.path.join(ROOT, "data/tracks", f"{track_id}.json"), encoding="utf-8") as f:
        data = json.load(f)
    theme = load_theme(track_id)
    reset()
    counts = Builder(data, theme).build()
    export(f"{out_dir}/tracks/{track_id}.glb")
    if theme.PIECES:
        reset()
        for name, (make, _) in theme.PIECES.items():
            piece = make()
            piece.to_object(name, "rl_prop")
            counts[f"{name} triangles"] = piece.triangles()
        export(f"{out_dir}/scenery/{track_id}.glb")
    return counts


if __name__ == "__main__":
    out = os.path.join(ROOT, "assets/models")
    for track in sys.argv[1:] or ["cinder_quay"]:
        print(track, main(out, track))
