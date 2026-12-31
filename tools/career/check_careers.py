#!/usr/bin/env python3
"""Plays many whole careers and sums up how hard the game is for different kinds of player.

  python3 tools/career/check_careers.py                          all four kinds, 40 careers of 10 seasons each
  python3 tools/career/check_careers.py careful --careers 12     one kind, fewer careers
  python3 tools/career/check_careers.py average --set sponsors=safe --set sponsors=bold
                                                                 the same careers with one habit changed
  --quick        decides races from ratings instead of running them: far faster, less true
  --save FILE    keeps every season as JSON lines

Kinds of player and their habits are in career_player.gd. About 1 second a race on one processor.
"""
import argparse
import json
import os
import statistics
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
KINDS = ["careful", "average", "beginner", "reckless"]


def play(job):
    kind, seed, count, seasons, changes = job
    run = subprocess.run(
        ["tools/godot.sh", "--headless", "--script", "res://tools/career/careers.gd", "--",
         kind, str(seed), str(count), str(seasons), *changes],
        cwd=ROOT, capture_output=True, text=True, timeout=60 + count * seasons * 60)
    found = [json.loads(line[7:]) for line in run.stdout.splitlines() if line.startswith("CAREER ")]
    if len(found) != count or "SCRIPT ERROR" in run.stderr:
        sys.exit("A career did not finish:\n" + run.stderr[-3000:])
    return found


def middle(values):
    return statistics.median(values) if values else float("nan")


def first(career, test):
    """The season in which something first happened, or None."""
    return next((s["season"] for s in career["seasons"] if test(s)), None)


def spread(values, total):
    """Middle value, counting those that never happened as latest."""
    known = sorted(v if v is not None else 99 for v in values)
    mid = known[(total - 1) // 2]
    return "never" if mid == 99 else str(mid)


def progress(season):
    """One number for how well a season went: 10 places a series."""
    return (season["tier"] - 1) * 10 + 11 - season["position"]


def report(name, careers, seasons):
    n = len(careers)
    up = [first(c, lambda s: s["next_tier"] > s["tier"]) for c in careers]
    top = [first(c, lambda s: s["next_tier"] == 3) for c in careers]
    title = [first(c, lambda s: s["tier"] == 3 and s["position"] == 1) for c in careers]
    every = [s for c in careers for s in c["seasons"]]
    print(f"\n== {name}: {n} careers of {seasons} seasons")
    print(f"   first promotion: middle season {spread(up, n)}, {sum(u is not None for u in up)} of {n} made it; "
          f"by season " + " ".join(f"{y}:{sum(u is not None and u <= y for u in up)}" for y in range(1, seasons + 1)))
    print(f"   World Title series: middle season {spread(top, n)}, {sum(u is not None for u in top)} of {n}; "
          f"champion: {sum(u is not None for u in title)} of {n}, middle season {spread(title, n)}; "
          f"titles won per career {sum(s['tier'] == 3 and s['position'] == 1 for s in every) / n:.1f}")
    print("   series by season (1 lowest): " + " ".join(
        f"{y + 1}:{statistics.mean(c['seasons'][y]['tier'] for c in careers):.1f}" for y in range(seasons)))
    broke = [sum(s["lost_teams"] for s in c["seasons"]) for c in careers]
    print(f"   lost a team: {sum(b > 0 for b in broke)} of {n} careers, {sum(broke)} times; "
          f"seasons with a debt warning {100 * sum(s['warnings'] > 0 for s in every) / len(every):.0f}%; "
          f"mean progress {statistics.mean(progress(s) for s in every):.1f}")
    for tier in (1, 2, 3):
        here = [s for s in every if s["tier"] == tier]
        if not here:
            continue
        unit = [0, 1.0, 2.5, 6.5][tier] * 1e6
        ledger = {}
        for s in here:
            for key, amount in s["ledger"].items():
                ledger[key] = ledger.get(key, 0) + amount / unit / len(here)
        same = sum(s["next_tier"] == tier for s in here)
        print(f"   series {tier}: {len(here)} seasons, place {statistics.mean(s['position'] for s in here):.1f} "
              f"(strength at start {statistics.mean(s['start_rank'] for s in here):.1f}), "
              f"up {100 * sum(s['next_tier'] > tier for s in here) // len(here)}%, down {100 * sum(s['next_tier'] < tier for s in here) // len(here)}%, stay {100 * same // len(here)}%; "
              f"cars expect {statistics.mean(s['expected'] for s in here):.1f}, start {statistics.mean(s['grid'] for s in here):.1f}, finish {statistics.mean(s['finish'] for s in here):.1f}")
        print(f"      money at season end, in millions/scale: middle {middle([s['money'] / unit for s in here]):.2f}, "
              f"highest {max(s['money'] / unit for s in here):.2f}, lowest point {min(s['low'] / unit for s in here):.2f}")
        goals = {}
        for s in here:
            for level, (met, asked) in s["goals"].items():
                seen = goals.setdefault(level, [0, 0])
                seen[0] += met
                seen[1] += asked
        if goals:
            print("      sponsor goals met: " + ", ".join(
                f"{level} {100 * met / asked:.0f}% of {asked}" for level, (met, asked) in sorted(goals.items())))
        print("      " + ", ".join(f"{k} {v:+.2f}" for k, v in sorted(ledger.items(), key=lambda kv: -kv[1])))


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("kinds", nargs="*", default=KINDS, metavar="kind")
    parser.add_argument("--careers", type=int, default=40)
    parser.add_argument("--seasons", type=int, default=10)
    parser.add_argument("--seed", type=int, default=100)
    parser.add_argument("--set", action="append", default=[], metavar="name=value")
    parser.add_argument("--quick", action="store_true")
    parser.add_argument("--save")
    args = parser.parse_args()
    unknown = [k for k in args.kinds if k not in KINDS]
    if unknown:
        parser.error(f"no such kind of player: {', '.join(unknown)}")
    # Several changes to one habit are compared; use commas to change more than one habit together.
    variants = [v.split(",") for v in args.set] or [[]]
    workers = os.cpu_count() or 1
    batch = max(1, min(5, args.careers // workers)) if not args.quick else max(1, args.careers // workers)
    names, jobs = [], []
    for kind in args.kinds:
        for variant in variants:
            names.append(" ".join([kind, *variant]))
            extra = variant + (["quick=1"] if args.quick else [])
            for at in range(0, args.careers, batch):
                jobs.append((len(names) - 1, (kind, args.seed + at, min(batch, args.careers - at), args.seasons, extra)))
    found = [[] for _ in names]
    with ThreadPoolExecutor(workers) as pool:
        for (which, _), careers in zip(jobs, pool.map(play, [job for _, job in jobs])):
            found[which] += careers
    for name, careers in zip(names, found):
        report(name, careers, args.seasons)
    if args.save:
        with open(args.save, "w") as out:
            for careers in found:
                for career in careers:
                    out.write(json.dumps(career) + "\n")


if __name__ == "__main__":
    main()
