"""Small sound-making toolkit shared by the Redline audio scripts.

Everything is computed from math and seeded random noise. No recordings or
samples are used. Mono signals are 1-D arrays; stereo signals are shape (n, 2).
"""
import os
import subprocess
import tempfile

import numpy as np
from scipy import signal
from scipy.io import wavfile

SR = 44100


def seconds(length):
    return int(round(length * SR))


def times(length):
    return np.arange(seconds(length)) / SR


def rng(seed):
    return np.random.default_rng(seed)


def noise(length, seed):
    return rng(seed).standard_normal(seconds(length))


# --- filters ---------------------------------------------------------------

def lowpass(x, freq, order=2):
    return signal.sosfilt(signal.butter(order, freq, "low", fs=SR, output="sos"), x, axis=0)


def highpass(x, freq, order=2):
    return signal.sosfilt(signal.butter(order, freq, "high", fs=SR, output="sos"), x, axis=0)


def bandpass(x, low, high, order=2):
    return signal.sosfilt(signal.butter(order, [low, high], "band", fs=SR, output="sos"), x, axis=0)


def circular_filter(x, gain):
    """Filter a loop so its end still meets its start. gain maps Hz to level."""
    spectrum = np.fft.rfft(x, axis=0)
    level = gain(np.fft.rfftfreq(len(x), 1 / SR))
    if x.ndim == 2:
        level = level[:, None]
    return np.fft.irfft(spectrum * level, n=len(x), axis=0)


def band_gain(low, high, slope=2):
    """Smooth band shape for circular_filter."""
    def gain(f):
        f = np.maximum(f, 1e-3)
        return 1 / np.sqrt((1 + (low / f) ** (2 * slope)) * (1 + (f / high) ** (2 * slope)))
    return gain


def resonances(peaks, floor=0.12):
    """Sum of resonant peaks: (Hz, width in Hz, level)."""
    def gain(f):
        total = np.full_like(f, floor)
        for freq, width, level in peaks:
            total += level / (1 + ((f - freq) / width) ** 2)
        return total
    return gain


# --- shapes ----------------------------------------------------------------

def decay(length, half_life, attack=0.002):
    t = times(length)
    env = 0.5 ** (t / half_life)
    env *= np.minimum(1, t / attack) if attack > 0 else 1
    return env * fade_tail(len(t))


def fade_tail(n, length=0.01):
    k = min(n, seconds(length))
    env = np.ones(n)
    env[n - k:] = 0.5 + 0.5 * np.cos(np.linspace(0, np.pi, k))
    return env


def glide(points, length):
    """Curve through (time, value) points."""
    at, values = zip(*points)
    return np.interp(times(length), at, values)


def tone(freq, length=None):
    """Sine with a fixed pitch, or one that follows an array of pitches."""
    if np.ndim(freq) == 0:
        return np.sin(2 * np.pi * freq * times(length))
    return np.sin(2 * np.pi * np.cumsum(freq) / SR)


def saw(freq, length, phase=0.0):
    """Sawtooth with softened steps, so high notes do not ring harshly."""
    dt = freq / SR
    p = (phase + dt * np.arange(seconds(length))) % 1.0
    out = 2 * p - 1
    start = p < dt
    q = p[start] / dt
    out[start] -= 2 * q - q * q - 1
    end = p > 1 - dt
    q = (p[end] - 1) / dt
    out[end] -= q * q + 2 * q + 1
    return out


def soft_clip(x, drive=1.0):
    return np.tanh(x * drive) / np.tanh(drive)


# --- space and mixing ------------------------------------------------------

def stereo(x, pan=0.0):
    """Place a mono sound between left (-1) and right (1)."""
    angle = (pan + 1) * np.pi / 4
    return np.stack([x * np.cos(angle), x * np.sin(angle)], axis=1) * np.sqrt(2)


def reverb(x, length=1.6, seed=1, dark=4500, mix=0.3):
    """Add a room. The result is longer than the input by `length`."""
    if x.ndim == 1:
        x = stereo(x)
    t = times(length)
    tail = np.stack([noise(length, seed), noise(length, seed + 1)], axis=1)
    tail *= (10 ** (-3 * t / length))[:, None]
    tail = lowpass(highpass(tail, 220), dark)
    tail /= np.sqrt(np.sum(tail ** 2, axis=0))
    wet = signal.fftconvolve(x, tail, axes=0)
    dry = np.zeros_like(wet)
    dry[:len(x)] = x
    return dry * (1 - mix * 0.5) + wet * mix


def add(track, sound, at, gain=1.0):
    """Mix a sound into a track at a time in seconds."""
    start = seconds(at)
    end = min(len(track), start + len(sound))
    if end > start:
        track[start:end] += sound[:end - start] * gain


def wrap(x, length):
    """Fold everything after `length` back onto the start, making a loop."""
    n = seconds(length)
    out = x[:n].copy()
    rest = x[n:]
    while len(rest):
        k = min(n, len(rest))
        out[:k] += rest[:k]
        rest = rest[k:]
    return out


def rms(x):
    return float(np.sqrt(np.mean(np.square(x))))


def level(x, loudness_db, peak_db=-2.0):
    """Set average loudness, rounding off peaks that would pass the ceiling."""
    loud = np.abs(x) > 0.02 * np.max(np.abs(x))
    x = x * 10 ** (loudness_db / 20) / np.sqrt(np.mean(x[loud] ** 2))
    ceiling = 10 ** (peak_db / 20)
    knee = ceiling * 0.6
    over = np.abs(x) > knee
    x[over] = np.sign(x[over]) * (
        knee + (ceiling - knee) * np.tanh((np.abs(x[over]) - knee) / (ceiling - knee)))
    return x


# --- files -----------------------------------------------------------------

def save_wav(path, x):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    wavfile.write(path, SR, np.round(np.clip(x, -1, 1) * 32767).astype(np.int16))


def save_ogg(path, x, quality=3):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with tempfile.TemporaryDirectory() as folder:
        raw = os.path.join(folder, "raw.wav")
        save_wav(raw, x)
        subprocess.run(
            ["ffmpeg", "-v", "error", "-y", "-i", raw, "-map_metadata", "-1",
             "-c:a", "libvorbis", "-q:a", str(quality), "-serial_offset", "1",
             "-fflags", "+bitexact", "-flags:a", "+bitexact", path],
            check=True)
