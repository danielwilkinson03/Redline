"""Measure every sound: length, loudness, peak, how much a phone speaker can
play (above 400 Hz), and whether loops join without a click. Exits with an
error if anything is distorted, silent or clicks.

    python3 assets/audio/scripts/check.py
"""
import glob
import os
import subprocess
import sys

import numpy as np

import dsp

FOLDER = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def load(path):
    channels = int(subprocess.run(
        ["ffprobe", "-v", "error", "-show_entries", "stream=channels", "-of", "csv=p=0", path],
        capture_output=True, text=True, check=True).stdout.strip().strip(","))
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", path, "-f", "f32le", "-ar", str(dsp.SR), "-"],
                         capture_output=True, check=True).stdout
    return np.frombuffer(raw, np.float32).reshape(-1, channels)


def seam(x):
    """Jump where the loop joins, against the biggest ordinary jumps nearby."""
    joined = np.concatenate([x[-2000:], x[:2000]])
    jumps = np.max(np.abs(np.diff(joined, 2, axis=0)), axis=1)
    return float(np.max(jumps[1995:2003]) / np.percentile(jumps, 99))


def main():
    problems = []
    for path in sorted(glob.glob(os.path.join(FOLDER, "*", "*.*g")) + glob.glob(os.path.join(FOLDER, "*", "*.wav"))):
        name = os.path.relpath(path, FOLDER)
        x = load(path)
        peak = np.max(np.abs(x))
        phone = dsp.rms(dsp.highpass(x, 400, 4)) / dsp.rms(x)
        loops = name.startswith(("loops", "engines", "music")) and "win" not in name and "result" not in name
        line = f"{name:32} {len(x) / dsp.SR:6.2f}s {20 * np.log10(dsp.rms(x)):6.1f} dB peak {peak:.2f} phone {phone:.0%}"
        if loops:
            line += f" seam {seam(x):.2f}"
        print(line)
        if peak > 0.99 or dsp.rms(x) < 0.003 or not np.isfinite(peak):
            problems.append(f"{name}: distorted or silent")
        if loops and seam(x) > 3:
            problems.append(f"{name}: clicks where it loops")
        if not loops and max(np.max(np.abs(x[0])), np.max(np.abs(x[-20:]))) > 0.05:
            problems.append(f"{name}: starts or ends abruptly")
    print("\n".join(problems) or "All sounds pass")
    sys.exit(bool(problems))


if __name__ == "__main__":
    main()
