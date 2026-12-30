"""Redline's music, written as code.

menu     calm night-drive theme for the menus and team screens
weekend  mid-tempo groove for scouting, preparation and qualifying
race     three layers of one piece, all the same length and played together:
         race_base always sounds, race_drive and race_tense fade in as the
         race gets closer to a decision
win, result   short closing pieces for a good and an ordinary finish

Notes are written as MIDI numbers (60 is middle C, 12 per octave).
"""
import os

import numpy as np

import dsp
from dsp import add, bandpass, decay, highpass, lowpass, noise, saw, seconds, times


def hz(note):
    return 440 * 2 ** ((note - 69) / 12)


def held(length, attack, release):
    """Envelope for a note held for `length` that rings on for `release`."""
    t = times(length + release)
    return np.minimum(1, t / attack) * np.where(t < length, 1, np.exp(-(t - length) / release * 5)) \
        * dsp.fade_tail(len(t))


# --- instruments -----------------------------------------------------------

def pad(note, length, seed, bright=1400, release=1.2):
    """Wide, soft chord note: detuned saws, half on each side."""
    total = length + release
    random = dsp.rng(seed)
    sides = []
    for _ in range(2):
        sides.append(sum(saw(hz(note + d), total, random.uniform())
                         for d in (-0.11, 0.02, 0.09)))
    out = lowpass(np.stack(sides, axis=1), bright)
    return out * held(length, min(0.6, length / 3), release)[:, None] * 0.1


def pluck(note, length=0.6, bright=1.0, half_life=0.1):
    t = times(length)
    f = hz(note)
    depth = 2.4 * bright * 0.5 ** (t / (half_life * 0.45))
    wave = np.sin(2 * np.pi * f * t + depth * np.sin(2 * np.pi * f * t))
    wave += 0.35 * np.sin(4 * np.pi * f * t + 0.5 * depth * np.sin(6 * np.pi * f * t))
    return wave * decay(length, half_life, 0.003) * 0.35


def bass(note, length, bright=1.0):
    """Saw and sub. The upper harmonics keep it audible on a phone speaker."""
    release = 0.06
    total = length + release
    t = times(total)
    raw = saw(hz(note), total) + 0.6 * saw(hz(note + 0.07), total, 0.3)
    dull, open_ = lowpass(raw, 260), lowpass(raw, 1500)
    sweep = bright * 0.5 ** (t / 0.09)
    out = dull * 0.8 + open_ * (0.18 + 0.6 * sweep) + 0.5 * np.sin(2 * np.pi * hz(note) * t)
    return dsp.soft_clip(out * 0.6, 1.4) * held(length, 0.004, release) * 0.42


def lead(note, length, slide_from=None, bright=2600):
    release = 0.25
    total = length + release
    t = times(total)
    start = note if slide_from is None else slide_from
    pitch = note + (start - note) * np.exp(-t / 0.03)
    pitch = pitch + 0.14 * np.sin(2 * np.pi * 5.2 * t) * np.clip((t - 0.25) / 0.3, 0, 1)
    phase = np.cumsum(hz(pitch)) / dsp.SR
    wave = sum(np.sin(2 * np.pi * phase * k) / k for k in (1, 2, 3, 4, 5, 7))
    wave += 0.5 * np.sin(2 * np.pi * phase * 1.004)
    return lowpass(wave, bright) * held(length, 0.015, release) * 0.2


def keys(note, length, touch=0.8):
    """Electric-piano-like note."""
    total = length + 0.4
    t = times(total)
    f = hz(note)
    tine = 1.1 * touch * np.exp(-t / 0.35)
    wave = np.sin(2 * np.pi * f * t + tine * np.sin(2 * np.pi * f * t))
    wave += 0.12 * touch * np.sin(2 * np.pi * f * 7 * t) * np.exp(-t / 0.05)
    return wave * held(length, 0.004, 0.4) * np.exp(-t / 1.6) * 0.28


def kick(weight=1.0):
    length = 0.32
    sweep = 48 + 130 * np.exp(-times(length) / 0.028)
    out = dsp.tone(sweep) * decay(length, 0.075, 0.001)
    out += bandpass(noise(length, 301), 1200, 5000) * decay(length, 0.004, 0.0003) * 0.4
    return dsp.soft_clip(out * weight, 1.8) * 0.62


def snare(seed=311):
    length = 0.28
    body = (dsp.tone(188, length) + 0.6 * dsp.tone(331, length)) * decay(length, 0.03, 0.001)
    wires = bandpass(noise(length, seed), 1400, 9000) * decay(length, 0.05, 0.001)
    return body * 0.3 + wires * 0.38


def clap():
    length = 0.3
    out = np.zeros(seconds(length))
    for index, at in enumerate((0, 0.011, 0.024)):
        burst = bandpass(noise(0.25, 320 + index), 900, 5200)
        add(out, burst * decay(0.25, 0.05 if index == 2 else 0.005, 0.0005), at, 0.45)
    return out


def hat(open_=False, seed=331):
    length = 0.3 if open_ else 0.07
    return highpass(noise(length, seed), 7500) * decay(length, 0.06 if open_ else 0.012, 0.0005) * 0.2


def tom(note):
    length = 0.4
    sweep = hz(note) * (1 + 0.7 * np.exp(-times(length) / 0.04))
    return dsp.tone(sweep) * decay(length, 0.09, 0.001) * 0.5


def riser(length, seed):
    t = times(length) / length
    low = bandpass(noise(length, seed), 500, 1500)
    high = bandpass(noise(length, seed + 1), 2000, 7000)
    return (low * (1 - t) + high * t) * t ** 2 * 0.3


def crash(seed=351):
    length = 2.2
    return highpass(noise(length, seed), 3500) * decay(length, 0.35, 0.002) * 0.2


# --- arranging -------------------------------------------------------------

class Song:
    """A set of mixing tracks measured in bars and beats, four beats to a bar."""

    def __init__(self, tempo, bars, loop=True):
        self.beat = 60 / tempo
        self.bars = bars
        self.length = bars * 4 * self.beat
        self.loop = loop
        self.tracks = {}

    def put(self, track, bar, beat, sound, gain=1.0, pan=0.0):
        if track not in self.tracks:
            self.tracks[track] = np.zeros((seconds(self.length + 6), 2))
        if sound.ndim == 1:
            sound = dsp.stereo(sound, pan)
        add(self.tracks[track], sound, (bar * 4 + beat) * self.beat, gain)

    def echo(self, track, beats, feedback=0.4, mix=0.35, repeats=5):
        """Repeats that bounce from side to side."""
        dry = self.tracks[track]
        wet = np.zeros_like(dry)
        for index in range(1, repeats + 1):
            shift = seconds(beats * self.beat * index)
            copy = dry[:len(dry) - shift]
            if index % 2:
                copy = copy[:, ::-1]
            wet[shift:] += copy * feedback ** (index - 1)
        self.tracks[track] = dry + lowpass(wet, 3800) * mix

    def room(self, track, length=2.0, mix=0.3, seed=7):
        n = len(self.tracks[track])
        self.tracks[track] = dsp.reverb(self.tracks[track], length, seed, mix=mix)[:n]

    def pump(self, track, amount=0.5, beats=1.0):
        """Dip on every beat, so the track breathes around the kick drum."""
        n = len(self.tracks[track])
        place = (np.arange(n) / dsp.SR / self.beat / beats) % 1
        dip = 1 - amount * np.exp(-place * beats * self.beat / 0.11)
        self.tracks[track] *= np.convolve(dip, np.ones(200) / 200, "same")[:, None]

    def mix(self, *names):
        total = sum(self.tracks[name] for name in names or self.tracks)
        total = highpass(total, 32)
        return dsp.wrap(total, self.length) if self.loop else total[:seconds(self.length)]


def master(x, loudness_db):
    return dsp.level(x, loudness_db, peak_db=-1.5)


# --- pieces ----------------------------------------------------------------

def menu():
    """96 beats a minute in E minor. 40 bars, about 1:40."""
    song = Song(96, 40)
    # Each chord lasts two bars: bass note, then the notes above it.
    verse = [(40, (59, 62, 66, 67)), (36, (55, 59, 64, 66)),
             (45, (57, 60, 64, 71)), (38, (57, 62, 64, 69))]
    lift = [(43, (59, 62, 66, 69)), (42, (57, 61, 64, 69)),
            (36, (59, 62, 64, 67)), (47, (57, 62, 64, 66))]
    form = verse + verse + lift + verse + lift     # 5 sections of 8 bars
    for index, (root, chord) in enumerate(form):
        bar, section = index * 2, index // 4
        for voice, note in enumerate(chord):
            song.put("pad", bar, 0, pad(note, 7.6 * song.beat, 400 + index * 5 + voice,
                                        1100 if section in (0, 3) else 1600))
        order = (0, 2, 1, 3, 2, 1, 3, 2)
        for step in range(16):
            if section == 0 and step % 2:
                continue
            note = chord[order[step % 8]] + (12 if step % 8 in (3, 6) else 0) + 12
            song.put("pluck", bar, step / 2, pluck(note, 0.7, 0.55 + 0.3 * (section % 2)),
                     0.62 if step % 4 else 0.85, (-0.35, 0.35)[step % 2])
        if section:
            for beat, length, up in ((0, 1.4, 0), (1.5, 0.4, 0), (2.5, 1.2, 12), (4, 1.4, 0),
                                     (5.5, 0.4, 0), (6.5, 0.5, 12), (7.25, 0.6, 7)):
                song.put("bass", bar, beat, bass(root + up, length * song.beat, 0.5), 0.8)
        else:
            song.put("bass", bar, 0, bass(root, 6 * song.beat, 0.25), 0.7)
    # The Redline theme: rises a fifth, leans on the note above, falls back.
    theme = [(0, 1.5, 71), (1.5, 0.5, 74), (2, 2.5, 76), (5, 1, 78), (6, 1.5, 74), (7.5, 0.5, 71),
             (8, 3, 67), (11.5, 0.5, 69), (12, 2.5, 71), (15, 1, 66),
             (16, 1.5, 72), (17.5, 0.5, 74), (18, 2.5, 76), (21, 1, 79), (22, 2, 78),
             (24, 3, 74), (27.5, 0.5, 76), (28, 3, 69)]
    high = [(0, 3, 78), (3, 1, 74), (4, 3, 81), (7, 1, 78), (8, 3, 76), (11, 1, 73), (12, 3.5, 69),
            (16, 3, 79), (19, 1, 76), (20, 3, 74), (23, 1, 71), (24, 2, 71), (26, 2, 74), (28, 3.5, 78)]
    for start, melody in ((8, theme), (16, high), (24, theme), (32, high)):
        for beat, length, note in melody:
            if start == 24:
                song.put("melody", start, beat, keys(note, length * song.beat, 0.9), 0.75, 0.1)
            else:
                song.put("melody", start, beat, lead(note - 12 if start == 8 else note, length * song.beat,
                                                     bright=1700), 0.5, -0.1)
    for bar in range(8, 40):
        quiet = 24 <= bar < 28
        for beat in (0, 2.5) if bar % 2 else (0, 1.75):
            song.put("drums", bar, beat, kick(0.8), 0.6)
        if not quiet:
            for beat in (1, 3):
                song.put("drums", bar, beat, clap(), 0.4)
        for step in range(8):
            song.put("hats", bar, step / 2 + (0.03 if step % 2 else 0), hat(seed=340 + step % 3),
                     0.35 if step % 2 else 0.2, 0.25)
    song.echo("pluck", 0.75, 0.45, 0.4)
    song.echo("melody", 0.75, 0.35, 0.25)
    for track, mix in (("pad", 0.3), ("pluck", 0.3), ("melody", 0.35), ("drums", 0.12)):
        song.room(track, 2.4, mix)
    song.pump("pad", 0.25, 2)
    return master(song.mix(), -18)


def weekend():
    """108 beats a minute in A minor. 32 bars, about 1:11."""
    song = Song(108, 32)
    first = [(45, (60, 64, 67, 71)), (41, (60, 64, 67, 69)), (38, (60, 65, 69, 64)), (40, (59, 62, 67, 69))]
    second = [(41, (60, 64, 67, 72)), (43, (59, 62, 65, 69)), (45, (60, 64, 67, 71)), (40, (59, 62, 64, 67))]
    form = (first * 2 + second * 2) * 2            # one chord a bar
    for bar, (root, chord) in enumerate(form):
        for beat in (0, 1.5, 2.75) if bar % 2 == 0 else (0.5, 1.5, 3):
            for voice, note in enumerate(chord):
                song.put("keys", bar, beat, keys(note, 0.55 * song.beat, 0.75), 0.42, -0.45 + voice * 0.3)
        line = ((0, 0.6, 0), (0.75, 0.3, 0), (1.5, 0.4, 7), (2.25, 0.3, 10), (2.5, 0.5, 12), (3.5, 0.35, 7))
        for beat, length, up in line:
            song.put("bass", bar, beat, bass(root + up, length * song.beat, 0.8), 0.85)
        thin = bar < 4 or 16 <= bar < 20
        for beat in (0, 2.25) if bar % 2 == 0 else (0, 1.75, 2.5):
            song.put("drums", bar, beat, kick(0.9), 0.75)
        for beat in (1, 3):
            song.put("drums", bar, beat, snare(), 0.3 if thin else 0.55)
        for step in range(16):
            swing = 0.035 if step % 2 else 0
            song.put("hats", bar, step / 4 + swing, hat(open_=step == 14 and bar % 4 == 3, seed=360 + step % 4),
                     (0.5, 0.18, 0.34, 0.22)[step % 4], -0.25)
        if bar % 8 == 7:
            for index, note in enumerate((55, 52, 48, 43)):
                song.put("drums", bar, 2 + index / 2, tom(note), 0.6, -0.4 + index * 0.27)
        if not thin:
            order = (0, 3, 1, 2, 3, 1, 2, 3)
            for step in range(8):
                song.put("pluck", bar, step / 2 + 0.25, pluck(chord[order[step]] + 12, 0.4, 0.7, 0.05), 0.3,
                         0.5 * (-1) ** step)
    answer = [(0.5, 0.5, 76), (1, 1, 79), (2.5, 1, 76), (4.5, 0.5, 74), (5, 1.5, 72),
              (8.5, 0.5, 69), (9, 1, 72), (10.5, 1, 74), (12, 0.5, 71), (12.5, 2, 67)]
    for start in (8, 12, 24, 28):
        for beat, length, note in answer:
            song.put("melody", start, beat, lead(note + (0 if start % 8 else -12), length * song.beat, bright=2000),
                     0.5, 0.15)
    song.echo("melody", 0.75, 0.4, 0.3)
    song.echo("pluck", 0.75, 0.4, 0.35)
    for track, mix in (("keys", 0.2), ("melody", 0.25), ("pluck", 0.25), ("drums", 0.1)):
        song.room(track, 1.5, mix)
    return master(song.mix(), -18)


def race():
    """128 beats a minute in E minor. 48 bars, exactly 90 seconds, in three
    layers that must stay the same length and in step."""
    song = Song(128, 48)
    a = [(40, (59, 64, 66, 67)), (40, (59, 62, 66, 67)), (36, (55, 59, 64, 67)), (38, (57, 62, 64, 66))]
    b = [(45, (60, 64, 67, 71)), (47, (59, 62, 66, 69)), (36, (60, 64, 67, 71)), (38, (57, 62, 66, 69))]
    c = [(41, (57, 60, 64, 67)), (40, (59, 64, 67, 71)), (43, (59, 62, 67, 74)), (42, (57, 60, 64, 69))]
    form = a + a + b + a + c + b                   # one chord every two bars
    for index, (root, chord) in enumerate(form):
        bar, section = index * 2, index // 4
        for voice, note in enumerate(chord):
            song.put("pad", bar, 0, pad(note, 7.8 * song.beat, 500 + index * 5 + voice, 1300, 0.8), 0.8)
        for step in range(32):
            if step % 4 == 0:
                continue                            # leave room for the kick
            up = 12 if step % 16 in (7, 14) else 0
            song.put("bass", bar, step / 4, bass(root + up, 0.2 * song.beat, 0.5 + 0.4 * (step % 4 == 2)),
                     0.75 if step % 4 == 2 else 0.5)
        for step in range(8):
            song.put("pulse", bar, step, pluck(chord[(step * 3) % 4] + 12, 0.4, 0.5, 0.06), 0.4,
                     0.3 * (-1) ** step)
        # Drive: the running sixteenth-note pattern
        shape = (0, 2, 3, 1, 2, 3, 0, 2, 3, 2, 1, 3, 2, 0, 3, 1)
        for step in range(32):
            note = chord[shape[(step + section * 3) % 16]] + 12 + (12 if step % 8 == 6 else 0)
            song.put("arp", bar, step / 4, pluck(note, 0.3, 0.9 + 0.5 * (step % 32) / 32, 0.045),
                     0.55 if step % 4 == 0 else 0.36, 0.45 * np.sin(step))
        # Tense: short stabs off the beat
        for beat in (0, 0.75, 1.5, 4, 4.75, 5.5, 7):
            for voice, note in enumerate(chord):
                song.put("stab", bar, beat, pad(note + 12, 0.16 * song.beat, 700 + voice, 3200, 0.12), 0.95)
    for bar in range(48):
        for beat in range(4):
            song.put("kick", bar, beat, kick(0.9), 0.72)
            song.put("top", bar, beat + 0.5, hat(True, 370 + beat), 0.5, 0.15)
        for step in range(16):
            song.put("shaker", bar, step / 4, hat(seed=380 + step % 5), 0.32 if step % 2 == 0 else 0.2, -0.3)
            song.put("top", bar, step / 4, hat(seed=390 + step % 5), 0.3, 0.35)
        for beat in (1, 3):
            song.put("snare", bar, beat, snare(), 0.6)
            song.put("snare", bar, beat, clap(), 0.35)
        if bar % 8 == 7:
            for step in range(8):
                song.put("snare", bar, 2 + step / 4, snare(), 0.18 + 0.05 * step)
            song.put("tense_fx", bar - 1, 0, riser(8 * song.beat, 410 + bar), 0.8)
        if bar % 8 == 0:
            song.put("top", bar, 0, crash(), 0.7)
        for beat, note in ((0.75, 43), (1.75, 40), (2.75, 43), (3.25, 47), (3.75, 40)):
            song.put("toms", bar, beat, tom(note), 0.5, (note - 43) / 10)
    # The menu theme returns, faster, over sections B and C and the last B.
    for start, melody in (
            (16, [(0, 3, 76), (3, 1, 79), (4, 4, 78), (8, 3, 74), (11, 1, 78), (12, 4, 76),
                  (16, 3, 76), (19, 1, 79), (20, 3, 83), (23, 1, 79), (24, 6, 78)]),
            (32, [(0, 3, 72), (3, 1, 76), (4, 4, 79), (8, 3, 76), (11, 1, 74), (12, 4, 71),
                  (16, 3, 74), (19, 1, 79), (20, 4, 83), (24, 3, 81), (27, 1, 79), (28, 4, 76)]),
            (40, [(0, 3, 76), (3, 1, 79), (4, 4, 83), (8, 3, 81), (11, 1, 78), (12, 4, 74),
                  (16, 3, 76), (19, 1, 79), (20, 4, 83), (24, 3, 81), (27, 1, 78), (28, 3, 74)])):
        last = None
        for beat, length, note in melody:
            song.put("lead", start, beat, lead(note, length * song.beat * 0.95, last, 3000), 0.55, 0.05)
            last = note
    song.echo("arp", 0.75, 0.4, 0.3)
    song.echo("lead", 0.75, 0.4, 0.3)
    song.echo("pulse", 1.5, 0.4, 0.35)
    for track, mix in (("pad", 0.3), ("arp", 0.18), ("lead", 0.28), ("stab", 0.22),
                       ("snare", 0.1), ("toms", 0.15), ("tense_fx", 0.3)):
        song.room(track, 1.6, mix)
    for track in ("pad", "arp", "stab", "bass"):
        song.pump(track, 0.4)
    layers = {
        "race_base": song.mix("pad", "bass", "pulse", "kick", "shaker"),
        "race_drive": song.mix("arp", "snare", "top", "lead"),
        "race_tense": song.mix("stab", "toms", "tense_fx"),
    }
    # One shared gain keeps the balance; the sum of all three must not distort.
    peak = np.max(np.abs(sum(layers.values())))
    base = dsp.rms(layers["race_base"])
    gain = min(10 ** (-19.5 / 20) / base, 0.9 / peak)
    print(f"  race layers: gain {gain:.2f}, base {20 * np.log10(base * gain):.1f} dB, all peak {peak * gain:.2f}")
    return {name: layer * gain for name, layer in layers.items()}


def win():
    """The theme as a fanfare, in E major. About 9 seconds."""
    song = Song(120, 5, loop=False)
    for bar, beat, length, chord in ((0, 0, 3, (52, 59, 64, 68)), (0, 3, 1, (54, 61, 66, 69)),
                                     (1, 0, 3, (57, 61, 64, 69)), (1, 3, 1, (59, 63, 66, 71)),
                                     (2, 0, 6, (52, 59, 64, 68, 71))):
        for voice, note in enumerate(chord):
            song.put("chords", bar, beat, pad(note, length * song.beat, 800 + voice, 2600, 0.9), 1.0)
        song.put("low", bar, beat, bass(chord[0] - 12, length * song.beat * 0.9, 0.7), 0.8)
        song.put("drums", bar, beat, kick(), 0.8)
        song.put("drums", bar, beat, crash(355), 0.6)
    for beat, length, note in ((0, 1, 71), (1, 0.5, 71), (1.5, 0.5, 76), (2, 1, 80), (3, 1, 78),
                               (4, 1.5, 76), (5.5, 0.5, 80), (6, 1, 81), (7, 1, 83), (8, 5, 88)):
        song.put("lead", 0, beat, lead(note, length * song.beat * 0.92, bright=4200), 0.75)
        song.put("lead", 0, beat, lead(note - 12, length * song.beat * 0.92, bright=2500), 0.45, -0.2)
    for step in range(8):
        song.put("drums", 1, 2 + step / 4, snare(), 0.25 + 0.06 * step)
    for track, mix in (("chords", 0.3), ("lead", 0.3), ("drums", 0.2)):
        song.room(track, 2.2, mix)
    out = song.mix()
    return master(out * dsp.fade_tail(len(out), 1.5)[:, None], -16)


def result():
    """Thoughtful close for an ordinary finish. About 8 seconds."""
    song = Song(90, 3, loop=False)
    for bar, beat, length, chord in ((0, 0, 4, (48, 59, 64, 67)), (1, 0, 4, (50, 57, 62, 66)),
                                     (2, 0, 3, (52, 59, 62, 67))):
        for voice, note in enumerate(chord):
            song.put("chords", bar, beat, pad(note, length * song.beat, 830 + voice, 1300, 1.2), 0.9)
            song.put("keys", bar, beat + voice * 0.12, keys(note, length * song.beat * 0.8), 0.6)
    for beat, length, note in ((0.5, 1, 71), (1.5, 0.5, 74), (2, 2, 76), (4.5, 1, 74), (5.5, 2, 69), (8, 3, 71)):
        song.put("melody", 0, beat, keys(note, length * song.beat, 0.9), 0.9)
    for track in ("chords", "keys", "melody"):
        song.room(track, 2.4, 0.35)
    out = song.mix()
    return master(out * dsp.fade_tail(len(out), 1.5)[:, None], -18)


def save(out, maker):
    """Make one piece and write its file, or one file per layer."""
    made = maker()
    layers = made if isinstance(made, dict) else {maker.__name__: made}
    for name, piece in layers.items():
        dsp.save_ogg(os.path.join(out, "music", name + ".ogg"), piece, 3)


def jobs(out):
    return [(save, out, maker) for maker in (race, menu, weekend, win, result)]
