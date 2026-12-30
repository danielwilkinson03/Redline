#!/usr/bin/env python3
"""Turns the short track sketches in track_specs.py into data/tracks/<id>.json.

Each sketch is a list of corners: where the two straights would meet, and the
radius of the curve that joins them. This script draws the real road through
them, measures it, checks it, and writes evenly spaced points for the race
simulation and the 3D view.

Run:  python3 tools/world/build_tracks.py            write every track
      python3 tools/world/build_tracks.py --check    fail if any file is stale
Needs only the Python standard library.
"""
import json
import math
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
from track_specs import TRACKS  # noqa: E402

OUT = Path(__file__).resolve().parents[2] / "data" / "tracks"
TARGET_SPACING = 8.0
MIN_RADIUS = 18.0
MIN_GAP = 45.0  # nearest two different parts of a track may come, centre to centre
MAX_SLOPE = 0.12
PIT_RAMP = 50.0
GRID_CARS = 20


def fillet(spec):
    """The road as fine points in map space (x east, y north), about 1 m apart.

    Returns the points and, for each corner, the indexes where it starts and ends.
    """
    verts = spec["corners"]
    n = len(verts)
    arcs = []
    for i, v in enumerate(verts):
        p, a, b = v["at"], verts[i - 1]["at"], verts[(i + 1) % n]["at"]
        din = math.atan2(p[1] - a[1], p[0] - a[0])
        dout = math.atan2(b[1] - p[1], b[0] - p[0])
        turn = math.remainder(dout - din, math.tau)
        cut = v["r"] * math.tan(abs(turn) / 2)
        arcs.append((p, din, dout, turn, cut, v["r"]))
    pts, spans = [], []
    for i, (p, din, dout, turn, cut, r) in enumerate(arcs):
        q, _, _, _, qcut, _ = arcs[i - 1]
        gap = math.dist(p, q) - cut - qcut
        if gap < 0:
            raise ValueError(f"{spec['id']}: corners {i or n} and {i + 1} overlap by {-gap:.0f} m")
        # straight up to this corner
        steps = max(1, round(gap))
        sx, sy = q[0] + math.cos(din) * qcut, q[1] + math.sin(din) * qcut
        pts += [(sx + math.cos(din) * gap * k / steps, sy + math.sin(din) * gap * k / steps)
                for k in range(steps)]
        start = len(pts)
        ax, ay = p[0] - math.cos(din) * cut, p[1] - math.sin(din) * cut
        side = math.copysign(1, turn)
        cx, cy = ax - math.sin(din) * r * side, ay + math.cos(din) * r * side
        steps = max(1, round(abs(turn) * r))
        for k in range(steps):
            t = din + turn * k / steps
            pts.append((cx + math.sin(t) * r * side, cy - math.cos(t) * r * side))
        spans.append((start, len(pts)))
    return pts, spans


def smooth(pts, reach):
    """Ease the joins between straights and curves, as real roads do."""
    n = len(pts)
    w = [math.exp(-0.5 * (k / (reach / 2)) ** 2) for k in range(-reach, reach + 1)]
    total = sum(w)
    return [tuple(sum(w[k + reach] * pts[(i + k) % n][c] for k in range(-reach, reach + 1)) / total
                  for c in (0, 1)) for i in range(n)]


def ease(t):
    t = min(1.0, max(0.0, t))
    return t * t * (3 - 2 * t)


def around(keys, s, length):
    """Value at distance s from (distance, value) pairs, eased, joined end to start."""
    keys = sorted(keys)
    if len(keys) == 1:
        return keys[0][1]
    for (s0, v0), (s1, v1) in zip(keys, keys[1:] + [(keys[0][0] + length, keys[0][1])]):
        for q in (s, s + length):
            if s0 <= q <= s1:
                return v0 + (v1 - v0) * ease((q - s0) / max(s1 - s0, 1e-9))
    raise AssertionError("distance outside the lap")


def running(pts):
    out = [0.0]
    for a, b in zip(pts, pts[1:] + pts[:1]):
        out.append(out[-1] + math.dist(a, b))
    return out


def lookup(pts, dist, s):
    """Point at distance s on the closed line pts with running distances dist."""
    s %= dist[-1]
    lo, hi = 0, len(pts)
    while hi - lo > 1:
        mid = (lo + hi) // 2
        if dist[mid] <= s:
            lo = mid
        else:
            hi = mid
    a, b = pts[lo], pts[(lo + 1) % len(pts)]
    t = (s - dist[lo]) / max(dist[lo + 1] - dist[lo], 1e-9)
    return tuple(x + (y - x) * t for x, y in zip(a, b))


def curvature_radius(pts, i, reach):
    n = len(pts)
    a, b, c = pts[(i - reach) % n], pts[i % n], pts[(i + reach) % n]
    area2 = abs((b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0]))
    return math.dist(a, b) * math.dist(b, c) * math.dist(a, c) / max(2 * area2, 1e-6)


def build(spec):
    fine, spans = fillet(spec)
    fine = smooth(fine, 10)
    # Turn the list so that index 0 is the start line, a set distance before corner 1.
    n = len(fine)
    shift = (spans[0][0] - round(spec["line_to_first_corner_m"])) % n
    fine = fine[shift:] + fine[:shift]
    spans = [((a - shift) % n, (b - shift) % n) for a, b in spans]

    flat = running(fine)
    corners = spec["corners"]
    mids = [flat[(a + ((b - a) % n) // 2) % n] for a, b in spans]
    heights = [(m, c.get("h", 0.0)) for m, c in zip(mids, corners)]
    line = [(x, y, around(heights, flat[i], flat[-1])) for i, (x, y) in enumerate(fine)]
    dist = running(line)
    length = dist[-1]
    count = round(length / TARGET_SPACING)
    spacing = length / count

    banks = [(0.0, 0.0)]
    for (a, b), c in zip(spans, corners):
        lean = c.get("bank", 2.0) * (-1 if turn_left(fine, a, b) else 1)
        banks += [(dist[a], lean * 0.6), (dist[(a + ((b - a) % n) // 2) % n], lean), (dist[b], lean * 0.6)]
        after = (dist[b] + 25) % length
        before = (dist[a] - 25) % length
        busy = [(dist[p], (dist[q] - dist[p]) % length) for p, q in spans]
        banks += [(s, 0.0) for s in (before, after)
                  if all((s - p) % length > extent for p, extent in busy)]
    widths = [(m, c.get("w", spec["width_m"])) for m, c in zip(mids, corners)]
    widths += [(0.0, spec["width_m"])]

    points = []
    for i in range(count):
        s = i * spacing
        x, y, h = lookup(line, dist, s)
        points.append([round(x, 2), round(h, 2), round(-y, 2),
                       round(around(widths, s, length), 2), round(around(banks, s, length), 2)])

    out_corners = []
    for number, ((a, b), c) in enumerate(zip(spans, corners), 1):
        inside = [(a + k) % n for k in range((b - a) % n + 1)]
        tight = min(curvature_radius(fine, i, 6) for i in inside)
        out_corners.append({
            "number": number, "name": c["name"],
            "entry_m": round(dist[a], 1),
            "apex_m": round(dist[inside[len(inside) // 2]], 1),
            "exit_m": round(dist[b], 1),
            "direction": "left" if turn_left(fine, a, b) else "right",
            "min_radius_m": round(tight, 1)})

    zones = []
    for number, before, after, how in spec["overtaking"]:
        entry = out_corners[number - 1]["entry_m"]
        zones.append({"start_m": round((entry - before) % length, 1),
                      "end_m": round((entry + after) % length, 1), "ease": how})

    # Landmarks may be placed by share of the lap instead of metres.
    marks = [{"name": m["name"], "at_m": m.get("at_m") or round(length * m["lap_share"], 1),
              "side": m["side"], "offset_m": m["offset_m"]} for m in spec["scenery"]["landmarks"]]

    track = {"format": 1}
    for key in ("id", "name", "place", "blurb", "strategy", "series_ids", "race_laps"):
        track[key] = spec[key]
    track.update({
        "length_m": round(length, 2), "spacing_m": round(spacing, 5),
        "sectors_m": [round(length * f, 1) for f in spec.get("sectors", (0.33, 0.67))],
        "corners": out_corners, "overtaking_zones": zones,
        "grid": {"first_slot_m": 10.0, "slot_gap_m": 8.0, "side_offset_m": 3.0},
        "pit_lane": pit_lane(spec, line, dist),
        "demands": spec["demands"], "safety_car_chance": spec["safety_car_chance"],
        "surface": spec["surface"], "weather": spec["weather"],
        "scenery": dict(spec["scenery"], landmarks=marks), "points": points})
    check(track)
    return track


def turn_left(fine, a, b):
    n = len(fine)
    p, q, r, s = fine[(a - 3) % n], fine[a], fine[b], fine[(b + 3) % n]
    return math.remainder(math.atan2(s[1] - r[1], s[0] - r[0])
                          - math.atan2(q[1] - p[1], q[0] - p[0]), math.tau) > 0


def pit_lane(spec, line, dist):
    pit = spec["pit"]
    length = dist[-1]
    entry, stop = -pit["before_line_m"], pit["after_line_m"]
    side = 1 if pit["side"] == "right" else -1
    fine = []
    steps = round((stop - entry))
    for k in range(steps + 1):
        s = entry + (stop - entry) * k / steps
        x, y, h = lookup(line, dist, s)
        x0, y0, _ = lookup(line, dist, s - 4)
        x1, y1, _ = lookup(line, dist, s + 4)
        d = math.hypot(x1 - x0, y1 - y0)
        off = side * pit["offset_m"] * min(ease((s - entry) / PIT_RAMP), ease((stop - s) / PIT_RAMP))
        fine.append((x + (y1 - y0) / d * off, y - (x1 - x0) / d * off, h))
    run = [0.0]
    for a, b in zip(fine, fine[1:]):
        run.append(run[-1] + math.dist(a, b))
    count = round(run[-1] / TARGET_SPACING)
    points, j = [], 0
    for i in range(count + 1):
        s = run[-1] * i / count
        while j < len(run) - 2 and run[j + 1] < s:
            j += 1
        t = (s - run[j]) / (run[j + 1] - run[j])
        x, y, h = (u + (v - u) * t for u, v in zip(fine[j], fine[j + 1]))
        points.append([round(x, 2), round(h, 2), round(-y, 2)])
    return {"side": pit["side"], "entry_m": round(entry % length, 1), "exit_m": round(stop, 1),
            "length_m": round(run[-1], 2), "speed_limit_kph": pit["speed_limit_kph"],
            "box_first_m": pit["box_first_m"], "box_gap_m": pit["box_gap_m"], "width_m": 10.0,
            "points": points}


def check(t):
    """Refuse to write a track that would break the race or the 3D model."""
    bad = []
    if not 24000 <= t["length_m"] * t["race_laps"] <= 29500 or t["race_laps"] < 10:
        bad.append("race distance should be 24 to 29.5 km over at least 10 laps")
    pts, length, step = t["points"], t["length_m"], t["spacing_m"]
    n = len(pts)
    for c in t["corners"]:
        if c["min_radius_m"] < MIN_RADIUS:
            bad.append(f"corner {c['number']} is too tight: {c['min_radius_m']} m")
    for i in range(n):
        a, b = pts[i], pts[(i + 1) % n]
        if abs(b[1] - a[1]) / step > MAX_SLOPE:
            bad.append(f"too steep at {i * step:.0f} m")
        if abs(math.dist(a[:3], b[:3]) - step) > 0.4:
            bad.append(f"uneven point spacing at {i * step:.0f} m")
        for j in range(i + 1, n):
            along = min(j - i, n - j + i) * step
            if along > 170 and math.dist((a[0], a[2]), (pts[j][0], pts[j][2])) < MIN_GAP:
                bad.append(f"road passes too close to itself at {i * step:.0f} m and {j * step:.0f} m")
                break
    pit = t["pit_lane"]
    if pit["box_first_m"] < PIT_RAMP + 10 or \
            pit["box_first_m"] + 9 * pit["box_gap_m"] > pit["length_m"] - PIT_RAMP - 10:
        bad.append("pit boxes do not fit on the straight part of the pit lane")
    if not 280 <= pit["length_m"] <= 650:
        bad.append("pit lane should be 280 to 650 m long")
    boxes_s = pit["entry_m"] + pit["box_first_m"] - 20, \
        pit["entry_m"] + pit["box_first_m"] + 9 * pit["box_gap_m"] + 20
    for c in t["corners"]:
        for s in (c["entry_m"], c["exit_m"], c["apex_m"]):
            if any(boxes_s[0] <= s + k * length <= boxes_s[1] for k in (0, 1)):
                bad.append(f"corner {c['number']} is beside the pit boxes")
    lo = pit["entry_m"] - 40
    pit_clear = [(i, p) for i, p in enumerate(pts)
                 if pit["exit_m"] + 40 < i * step < lo]
    for q in pit["points"]:
        for i, p in pit_clear:
            if math.dist((q[0], q[2]), (p[0], p[2])) < 30:
                bad.append(f"pit lane runs into the road at {i * step:.0f} m")
                break
    grid = t["grid"]["first_slot_m"] + GRID_CARS * t["grid"]["slot_gap_m"]
    if any(length - c["exit_m"] < grid for c in t["corners"] if c["exit_m"] > c["entry_m"]):
        bad.append("the grid reaches back into the last corner")
    for mark in t["scenery"]["landmarks"]:
        i = round(mark["at_m"] / step) % n
        (x0, _, z0), (x1, _, z1) = pts[i][:3], pts[(i + 1) % n][:3]
        side = 1 if mark["side"] == "right" else -1
        d = math.hypot(x1 - x0, z1 - z0)
        spot = x0 - (z1 - z0) / d * mark["offset_m"] * side, z0 + (x1 - x0) / d * mark["offset_m"] * side
        near = min(math.dist(spot, (p[0], p[2])) for p in pts + pit["points"])
        if near < 40:
            bad.append(f"landmark {mark['name']} is only {near:.0f} m from the road")
    if bad:
        raise ValueError(f"{t['id']}:\n  " + "\n  ".join(sorted(set(bad))[:12]))


def to_text(track):
    """Readable JSON: normal layout, but each point on one line."""
    slim = dict(track, points="@@P")
    slim["pit_lane"] = dict(track["pit_lane"], points="@@Q")
    text = json.dumps(slim, indent=2, ensure_ascii=False)
    for tag, rows, pad in (("@@P", track["points"], "    "),
                           ("@@Q", track["pit_lane"]["points"], "      ")):
        body = ",\n".join(pad + json.dumps(r) for r in rows)
        text = text.replace(f'"{tag}"', f"[\n{body}\n{pad[2:]}]")
    return text + "\n"


def main():
    checking = "--check" in sys.argv
    OUT.mkdir(parents=True, exist_ok=True)
    problems = []
    for spec in TRACKS:
        try:
            text = to_text(build(spec))
        except ValueError as e:
            problems.append(str(e))
            continue
        path = OUT / f"{spec['id']}.json"
        if checking:
            if not path.exists() or path.read_text() != text:
                problems.append(f"{path.name} is out of date: run tools/world/build_tracks.py")
        else:
            path.write_text(text)
            t = json.loads(text)
            print(f"{t['id']:20} {t['length_m']:7.0f} m  {len(t['corners']):2} corners  "
                  f"{t['race_laps']:2} laps = {t['length_m'] * t['race_laps'] / 1000:.1f} km")
    known = {s["id"] + ".json" for s in TRACKS}
    problems += [f"{p.name} has no sketch in track_specs.py" for p in OUT.glob("*.json") if p.name not in known]
    if problems:
        sys.exit("\n".join(problems))


if __name__ == "__main__":
    main()
