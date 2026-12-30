"""One-shot effects (buttons, alerts, pit stops, race moments) and the
looping background sounds (rain, crowd, pit lane)."""
import os

import numpy as np

import dsp
from dsp import bandpass, decay, glide, highpass, lowpass, noise, seconds, times, tone

# Notes used by the interface sounds, all from the E minor scale the race
# music uses, so an alert never clashes with it.
E4, G4, A4, B4, D5, E5, G5, A5, B5, E6 = (
    329.63, 392.00, 440.00, 493.88, 587.33, 659.26, 783.99, 880.00, 987.77, 1318.51)


def bell(freq, length=0.5, half_life=0.09, bright=1.5, ratio=2.0):
    """Clean electronic note whose brightness fades as it rings."""
    t = times(length)
    shimmer = bright * 0.5 ** (t / (half_life * 0.6))
    wave = np.sin(2 * np.pi * freq * t + shimmer * np.sin(2 * np.pi * freq * ratio * t))
    return wave * decay(length, half_life)


def notes(sequence, length, **shape):
    out = np.zeros(seconds(length))
    for at, freq, gain in sequence:
        dsp.add(out, bell(freq, length - at, **shape), at, gain)
    return out


def click(freq, length=0.03, seed=5):
    body = tone(freq, length) * decay(length, 0.004, 0.0005)
    return body + highpass(noise(length, seed), 2500) * decay(length, 0.0015, 0.0003) * 0.25


# --- interface -------------------------------------------------------------

def ui_tap():
    return click(1250)


def ui_toggle():
    out = np.zeros(seconds(0.1))
    dsp.add(out, click(1050), 0)
    dsp.add(out, click(1600), 0.045, 0.9)
    return out


def ui_confirm():
    return notes([(0, E5, 0.8), (0.07, B5, 1)], 0.4, half_life=0.07)


def ui_back():
    return notes([(0, B4, 0.8), (0.06, E4, 1)], 0.3, half_life=0.05, bright=0.9)


def ui_error():
    t = times(0.28)
    buzz = np.sign(np.sin(2 * np.pi * 185 * t)) + 0.4 * tone(277, 0.28)
    gate = ((t % 0.14) < 0.09).astype(float)
    gate = np.convolve(gate, np.ones(120) / 120, "same")
    return bandpass(buzz * gate, 350, 2600) * dsp.fade_tail(len(t))


def ui_money():
    return notes([(0, B5, 0.7), (0.05, E6, 1), (0.1, E6 * 1.5, 0.5)], 0.55,
                 half_life=0.08, bright=2.4, ratio=3.51)


def ui_upgrade():
    out = notes([(0.02, E4, 0.7), (0.1, B4, 0.8), (0.18, E5, 0.9), (0.26, G5, 1)], 0.95,
                half_life=0.14)
    ratchet = highpass(noise(0.02, 9), 1800) * decay(0.02, 0.004, 0.0005)
    for step in range(5):
        dsp.add(out, ratchet, step * 0.05, 0.3)
    return dsp.reverb(out, 0.8, mix=0.2)


# --- race alerts -----------------------------------------------------------

def alert_info():
    return notes([(0, B4, 0.9), (0.11, E5, 1)], 0.55, half_life=0.1, bright=0.8)


def alert_decision():
    """The one that matters: the race wants an answer from the player."""
    out = notes([(0, E5, 0.9), (0.12, G5, 0.95), (0.24, B5, 1),
                 (0.52, E5, 0.6), (0.64, G5, 0.65), (0.76, B5, 0.7)], 1.3, half_life=0.11)
    return dsp.reverb(out, 0.7, mix=0.15)


def alert_warning():
    return notes([(0, A5, 1), (0.16, D5, 1), (0.32, A5, 1), (0.48, D5, 1)], 0.95,
                 half_life=0.09, bright=2.2)


def alert_danger():
    length = 0.9
    t = times(length)
    pitch = np.where((t % 0.3) < 0.15, 740.0, 554.0)
    wave = dsp.soft_clip(tone(pitch), 3) + 0.4 * tone(pitch * 2)
    gate = np.convolve(((t % 0.15) < 0.12).astype(float), np.ones(200) / 200, "same")
    return lowpass(wave * gate, 4200) * dsp.fade_tail(len(t), 0.05)


def radio_open():
    length = 0.22
    hiss = bandpass(noise(length, 21), 700, 3000) * glide([(0, 1), (0.03, 0.35), (0.22, 0)], length)
    beep = bell(1450, 0.1, 0.04, 0.3)
    dsp.add(hiss, beep, 0.08, 0.6)
    return hiss


def radio_close():
    length = 0.2
    hiss = bandpass(noise(length, 22), 700, 3000) * glide(
        [(0, 0.3), (0.09, 0.3), (0.1, 1), (0.2, 0)], length)
    dsp.add(hiss, bell(980, 0.09, 0.035, 0.3), 0, 0.6)
    return hiss


def place_gained():
    return notes([(0, G4, 0.7), (0.06, B4, 0.85), (0.12, E5, 1)], 0.45, half_life=0.07)


def place_lost():
    return notes([(0, E5, 0.7), (0.07, B4, 0.85), (0.14, G4, 1)], 0.45, half_life=0.07, bright=0.8)


def fastest_lap():
    run = [(i * 0.045, f, 0.7 + i * 0.05) for i, f in enumerate([E5, G5, A5, B5, E6])]
    return dsp.reverb(notes(run + [(0.27, E6, 0.7)], 0.9, half_life=0.1), 0.9, mix=0.25)


# --- start and finish ------------------------------------------------------

def start_light():
    return tone(520, 0.32) * decay(0.32, 0.12) + 0.35 * bell(520, 0.32, 0.1, 1)


def start_go():
    length = 1.1
    out = (tone(1040, length) + 0.4 * tone(1560, length)) * decay(length, 0.16)
    rise = bandpass(noise(length, 31), 200, 2600) * glide([(0, 0), (0.25, 0.7), (1.1, 0)], length)
    return dsp.reverb(out + rise, 0.8, mix=0.2)


def finish():
    out = notes([(0, E5, 0.9), (0.14, B5, 1), (0.28, E6, 1), (0.28, G5, 0.7)], 1.4,
                half_life=0.22, bright=1.8)
    dsp.add(out, bandpass(noise(0.8, 33), 900, 7000) * decay(0.8, 0.15), 0.28, 0.35)
    return dsp.reverb(out, 1.6, mix=0.3)


# --- pit stops -------------------------------------------------------------

def pit_wheel_gun():
    """Air gun: a burst of hammer blows over a spinning motor."""
    length = 0.62
    speed = glide([(0, 300), (0.12, 900), (0.45, 820), (0.62, 350)], length)
    motor = dsp.soft_clip(tone(speed) + 0.5 * tone(speed * 2.02), 2.5)
    air = bandpass(noise(length, 41), 1800, 9000)
    blows = np.maximum(0, tone(glide([(0, 30), (0.62, 46)], length))) ** 4
    shape = glide([(0, 0), (0.02, 1), (0.5, 0.9), (0.62, 0)], length)
    out = (motor * 0.35 + air * 0.45) * (0.3 + blows) * shape
    clank = sum(tone(f, 0.12) for f in (1730, 2610, 3890)) * decay(0.12, 0.018, 0.0005)
    dsp.add(out, clank, 0.47, 0.3)
    return out


def pit_jack():
    length = 0.5
    out = tone(glide([(0, 170), (0.12, 62), (0.5, 50)], length)) * decay(length, 0.07) * 1.4
    out += bandpass(noise(length, 43), 250, 1400) * decay(length, 0.03, 0.0005)
    dsp.add(out, sum(tone(f, 0.2) for f in (640, 1130, 1980)) * decay(0.2, 0.03, 0.0005), 0.015, 0.25)
    dsp.add(out, highpass(noise(0.3, 44), 3000) * decay(0.3, 0.06, 0.03), 0.12, 0.2)
    return out


def pit_release():
    """Car dropped, green light, tires spin away."""
    length = 1.3
    out = np.zeros(seconds(length))
    dsp.add(out, pit_jack(), 0, 0.8)
    dsp.add(out, bell(E6, 0.35, 0.09, 0.8), 0.08, 0.6)
    dsp.add(out, screech(1.05, 45, 950), 0.2, 0.55)
    return out


# --- on track --------------------------------------------------------------

def screech(length, seed, freq):
    """Rubber sliding: several unsteady squeals inside a rush of noise."""
    out = np.zeros(seconds(length))
    for index, ratio in enumerate((1, 1.27, 1.93, 2.41)):
        wobble = lowpass(noise(length, seed + index), 35)
        wobble /= np.max(np.abs(wobble))
        out += tone(freq * ratio * (1 + 0.05 * wobble)) / (index + 1)
    out = dsp.soft_clip(out, 2) * 0.7 + bandpass(noise(length, seed + 9), 900, 5000) * 0.5
    return out * glide([(0, 0), (0.05, 1), (length * 0.6, 0.8), (length, 0)], length)


def tire_screech():
    return screech(0.8, 51, 820)


def impact():
    length = 1.2
    out = tone(glide([(0, 150), (0.2, 45), (1.2, 35)], length)) * decay(length, 0.1, 0.001) * 1.3
    out += lowpass(noise(length, 61), 2600) * decay(length, 0.05, 0.0005)
    random = dsp.rng(62)
    for _ in range(26):   # pieces scattering
        piece = tone(random.uniform(1200, 5200), 0.12) * decay(0.12, random.uniform(0.008, 0.03), 0.0005)
        dsp.add(out, piece, random.exponential(0.22), random.uniform(0.05, 0.22))
    return dsp.reverb(out, 1.0, mix=0.2)


def car_pass():
    length = 1.5
    t = times(length)
    near = 1 / (1 + ((t - 0.65) / 0.16) ** 2)
    pitch = 235 * (1 - 0.17 * np.tanh((t - 0.65) / 0.13))
    phase = np.cumsum(pitch) / dsp.SR
    engine = sum(np.sin(2 * np.pi * phase * k) / k ** 0.8 for k in (1, 1.5, 2, 3, 4, 6, 8))
    air = bandpass(noise(length, 71), 350, 5000)
    out = (dsp.soft_clip(engine, 0.8) * 0.8 + air * 0.6) * near * dsp.fade_tail(len(t), 0.2)
    pan = np.clip((t - 0.65) / 0.4, -1, 1) * np.pi / 4 + np.pi / 4
    return np.stack([out * np.cos(pan), out * np.sin(pan)], axis=1)


def thunder():
    length = 4.0
    random = dsp.rng(81)
    out = np.zeros(seconds(length))
    for _ in range(14):
        at = random.gamma(1.6, 0.45)
        roll = random.uniform(0.5, 1.4)
        rumble = lowpass(noise(roll, int(random.integers(1e6))), random.uniform(160, 700))
        rumble *= glide([(0, 0), (0.04, 1), (roll, 0)], roll) ** 1.5
        dsp.add(out, rumble / dsp.rms(rumble), at, random.uniform(0.3, 1) * 0.6 ** at)
    dsp.add(out, bandpass(noise(0.5, 82), 500, 3500) * decay(0.5, 0.05), 0.02, 0.7)
    return dsp.reverb(out * dsp.fade_tail(len(out), 1.0), 1.8, dark=1500, mix=0.35)


def crowd_cheer():
    length = 3.2
    shape = glide([(0, 0), (0.35, 1), (1.6, 0.85), (3.2, 0)], length)
    lift = 1 + 0.14 * glide([(0, 0), (0.5, 1), (3.2, 0.1)], length)
    return crowd_voices(length, 91, lift, 170) * shape[:, None] ** 1.3


def crowd_voices(length, seed, lift=None, people=140):
    """Many overlapping "ah" voices spread left to right, plus clapping."""
    random = dsp.rng(seed)
    n = seconds(length)
    out = np.zeros((n, 2))
    lift = np.ones(n) if lift is None else lift
    t = np.arange(n) / dsp.SR
    for _ in range(people):
        pitch = random.uniform(130, 420)
        wobble = 1 + 0.02 * np.sin(2 * np.pi * random.uniform(3, 7) * t + random.uniform(0, 6))
        phase = np.cumsum(pitch * wobble * lift) / dsp.SR + random.uniform()
        voice = 2 * (phase % 1) - 1
        swell = 0.55 + 0.45 * np.sin(2 * np.pi * random.uniform(0.2, 0.9) * t + random.uniform(0, 6))
        out += dsp.stereo(voice * swell, random.uniform(-1, 1)) * random.uniform(0.4, 1)
    out = (bandpass(out, 600, 1100) + 0.6 * bandpass(out, 1200, 1900)
           + 0.25 * bandpass(out, 2400, 3300))
    out /= dsp.rms(out)
    breath = np.stack([noise(length, seed + 1), noise(length, seed + 2)], axis=1)
    out += 0.45 * bandpass(breath, 500, 3500)
    claps = np.zeros((n, 2))
    for _ in range(int(length * 90)):
        clap = bandpass(random.standard_normal(700), 900, random.uniform(2500, 6000))
        clap *= 0.5 ** (np.arange(700) / 130)
        dsp.add(claps, dsp.stereo(clap, random.uniform(-1, 1)), random.uniform(0, length),
                random.uniform(0.2, 0.8))
    return out + claps * 0.7


# --- loops -----------------------------------------------------------------

def seamless(x, length, overlap=1.5):
    """Loop by crossfading the extra tail into the start at equal power."""
    n, k = seconds(length), seconds(overlap)
    out = x[:n].copy()
    ramp = np.linspace(0, np.pi / 2, k)
    if x.ndim == 2:
        ramp = ramp[:, None]
    out[:k] = x[:k] * np.sin(ramp) + x[n:n + k] * np.cos(ramp)
    return out


def rain(length, seed, drops, wash, low, high):
    n = seconds(length)
    random = dsp.rng(seed)
    bed = dsp.circular_filter(random.standard_normal((n, 2)), dsp.band_gain(low, high, 1))
    out = np.concatenate([bed / dsp.rms(bed) * wash, np.zeros((4000, 2))])
    for _ in range(int(length * drops)):
        size = random.uniform(0, 1)
        freq = 4200 - 3100 * size
        k = np.arange(900) / dsp.SR
        drop = np.sin(2 * np.pi * freq * (1 + 6 * k) * k) * 0.5 ** (k / (0.001 + 0.002 * size))
        drop[:20] *= np.linspace(0, 1, 20)
        dsp.add(out, dsp.stereo(drop, random.uniform(-1, 1)), random.uniform(0, length),
                min(1.2, random.pareto(3) * 0.8 + 0.1))
    return dsp.wrap(out, length)


def pit_lane(length, seed):
    """Generators, distant tools and voices."""
    n = seconds(length)
    random = dsp.rng(seed)
    t = np.arange(n) / dsp.SR
    hum = sum(np.sin(2 * np.pi * f * t + p) * g for f, p, g in
              ((100, 0, 0.5), (200, 1, 0.5), (300, 2, 0.3), (400, 1, 0.2), (700, 0, 0.08)))
    air = dsp.circular_filter(random.standard_normal((n, 2)), dsp.band_gain(250, 1800, 1))
    out = np.concatenate([dsp.stereo(hum) * 0.35 + air / dsp.rms(air) * 0.3,
                          np.zeros((seconds(3), 2))])
    gun = lowpass(pit_wheel_gun(), 2200)
    for _ in range(5):
        dsp.add(out, dsp.reverb(dsp.stereo(gun, random.uniform(-0.8, 0.8)), 1.2, mix=0.6),
                random.uniform(0, length), random.uniform(0.15, 0.35))
    for _ in range(14):
        ting = tone(random.uniform(1100, 3200), 0.2) * decay(0.2, 0.025, 0.0005)
        dsp.add(out, dsp.reverb(dsp.stereo(ting, random.uniform(-0.8, 0.8)), 1.0, mix=0.6),
                random.uniform(0, length), random.uniform(0.05, 0.2))
    return dsp.wrap(out, length)


def crowd_loop(length, seed):
    return seamless(crowd_voices(length + 1.5, seed), length)


# Maker: loudness in dB. Quiet, frequent sounds sit lower.
EFFECTS = {
    ui_tap: -20, ui_toggle: -20, ui_confirm: -19, ui_back: -20, ui_error: -20,
    ui_money: -19, ui_upgrade: -18,
    alert_info: -18, alert_decision: -15, alert_warning: -16, alert_danger: -15,
    radio_open: -20, radio_close: -20, place_gained: -18, place_lost: -18, fastest_lap: -17,
    start_light: -16, start_go: -15, finish: -15,
    pit_wheel_gun: -17, pit_jack: -16, pit_release: -17,
    tire_screech: -20, impact: -14, car_pass: -17, thunder: -16, crowd_cheer: -17,
}


LOOPS = {
    "rain_light": (rain, (12, 201, 170, 0.11, 900, 7000), -25),
    "rain_heavy": (rain, (12, 202, 420, 0.4, 350, 6500), -20),
    "crowd": (crowd_loop, (12, 203), -22),
    "pit_lane": (pit_lane, (14, 204), -24),
}


def save_effect(out, maker, loudness):
    sound = maker()
    end = dsp.fade_tail(len(sound))
    sound = dsp.level(sound * (end if sound.ndim == 1 else end[:, None]), loudness)
    path = os.path.join(out, "sfx", maker.__name__)
    if len(sound) > dsp.SR:   # long sounds are compressed to keep the download small
        dsp.save_ogg(path + ".ogg", sound)
    else:
        dsp.save_wav(path + ".wav", sound)


def save_loop(out, name, maker, settings, loudness):
    dsp.save_ogg(os.path.join(out, "loops", name + ".ogg"), dsp.level(maker(*settings), loudness), 2)


def jobs(out):
    return ([(save_loop, out, name, *how) for name, how in LOOPS.items()]
            + [(save_effect, out, maker, loudness) for maker, loudness in EFFECTS.items()])
