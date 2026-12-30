"""Engine sounds: three voices, each with a low-rev and a high-rev loop.

An engine is a train of exhaust pulses, one per cylinder firing. Small
differences between cylinders give each engine its own growl. The game speeds
each loop up and down with the car's revs and crossfades between the two.
"""
import os

import numpy as np

import dsp

# firing: when each cylinder fires, as a fraction of one engine cycle.
VOICES = [
    {   # Even six: smooth and singing.
        "firing": [0, 1 / 6, 2 / 6, 3 / 6, 4 / 6, 5 / 6],
        "power": [1.0, 0.86, 0.97, 0.82, 1.0, 0.88],
        "pipes": [(240, 90, 1.0), (690, 180, 0.9), (1500, 380, 0.55), (3100, 800, 0.25)],
        "whine": 23, "whine_level": 0.035,
    },
    {   # Uneven eight: deep and rumbling.
        "firing": [0, 0.11, 0.25, 0.39, 0.5, 0.64, 0.75, 0.86],
        "power": [1.0, 0.7, 0.95, 0.8, 0.9, 1.0, 0.72, 0.85],
        "pipes": [(170, 70, 1.2), (470, 140, 1.0), (1150, 300, 0.5), (2500, 700, 0.18)],
        "whine": 19, "whine_level": 0.02,
    },
    {   # Uneven five: raspy and high.
        "firing": [0, 0.21, 0.4, 0.61, 0.8],
        "power": [1.0, 0.8, 0.92, 0.74, 0.96],
        "pipes": [(320, 110, 0.9), (880, 220, 1.0), (1900, 450, 0.7), (3900, 1000, 0.32)],
        "whine": 27, "whine_level": 0.045,
    },
]
# Loop name: engine speed it was made at (turns per minute) and drive.
LOOPS = {"low": (4500, 1.6), "high": (9000, 2.6)}
LENGTH = 1.6


def engine_loop(voice, rpm, drive, seed):
    n = dsp.seconds(LENGTH)
    cycles = round(LENGTH * rpm / 120)  # one cycle is two turns
    random = dsp.rng(seed)
    pulses = np.zeros(n)
    for cycle in range(cycles):
        for fire, power in zip(voice["firing"], voice["power"]):
            at = (cycle + fire + random.normal(0, 0.0035)) * n / cycles
            whole = int(np.floor(at))
            part = at - whole
            strength = power * random.normal(1, 0.05)
            pulses[whole % n] += strength * (1 - part)
            pulses[(whole + 1) % n] += strength * part
    # Each pulse becomes a short pressure thump, then rings in the pipes.
    body = dsp.circular_filter(pulses, lambda f: 1 / (1 + (f / 900) ** 1.5))
    body -= body.mean()
    body /= dsp.rms(body)
    rush = dsp.circular_filter(random.standard_normal(n), dsp.band_gain(700, 5000))
    rush *= np.maximum(0, 0.35 + body * 0.5) / dsp.rms(rush)
    mix = dsp.soft_clip(body * 0.6 + rush * 0.16, drive)
    mix = dsp.circular_filter(mix, dsp.resonances(voice["pipes"]))
    mix = dsp.soft_clip(mix / dsp.rms(mix) * 0.45, 1.4)
    turn = np.arange(n) / n * cycles * 2 * np.pi
    whine = np.sin(turn * voice["whine"]) + 0.5 * np.sin(turn * (voice["whine"] + 8) + 1)
    mix += whine * voice["whine_level"]
    return dsp.circular_filter(mix, dsp.band_gain(60, 11000))


def save(out, index, name):
    rpm, drive = LOOPS[name]
    loop = engine_loop(VOICES[index], rpm, drive, seed=100 + index * 10 + rpm)
    dsp.save_wav(os.path.join(out, "engines", f"engine_{index}_{name}.wav"), dsp.level(loop, -17))


def jobs(out):
    return [(save, out, index, name) for index in range(len(VOICES)) for name in LOOPS]
