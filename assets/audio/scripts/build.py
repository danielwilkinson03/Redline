"""Rebuild every sound in assets/audio, or only some of it.

    pip install -r assets/audio/scripts/requirements.txt    (also needs ffmpeg)
    python3 assets/audio/scripts/build.py [engines] [effects] [music]
"""
import os
import sys
from concurrent.futures import ProcessPoolExecutor

import make_effects
import make_engines
import make_music

PARTS = {"music": make_music, "effects": make_effects, "engines": make_engines}

if __name__ == "__main__":
    folder = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    chosen = sys.argv[1:] or PARTS
    with ProcessPoolExecutor() as pool:
        running = [pool.submit(*job) for part in chosen for job in PARTS[part].jobs(folder)]
        for job in running:
            job.result()
    print(f"Made {len(running)} sounds")
