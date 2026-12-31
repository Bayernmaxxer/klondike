"""Komponiert und berechnet die Musik (eigene Arbeit): gezupfte Gitarre, tiefe Streicher, viel Raum.

Aufruf: python make_music.py <zielordner> <stück>   (braucht numpy, scipy und ffmpeg)
"""
import os
import subprocess
import sys

import numpy as np
from scipy.signal import butter, fftconvolve, lfilter, sosfilt

OUT, PIECE = sys.argv[1], sys.argv[2]
RATE = 32000
rng = np.random.default_rng(1898)
NAMES = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}


def hz(note):
    step = NAMES[note[0]] + (1 if "#" in note else 0) - (1 if "b" in note else 0)
    return 440.0 * 2 ** ((step + 12 * int(note[-1]) - 57) / 12)


def low(x, cut, order=2):
    return sosfilt(butter(order, cut, "lowpass", fs=RATE, output="sos"), x)


def high(x, cut, order=2):
    return sosfilt(butter(order, cut, "highpass", fs=RATE, output="sos"), x)


def pluck(note, seconds, force):
    """Saite nach Karplus und Strong mit weichem Anschlag und Korpus."""
    f = hz(note)
    n = int(seconds * RATE)
    period = RATE / f - 1.0
    whole = int(period)
    part = period - whole
    soft = 0.16
    loop = np.convolve([1 - part, part], [soft, 1 - 2 * soft, soft]) * 0.9965 ** (110.0 / f * 1.2)
    a = np.zeros(whole + len(loop) + 1)
    a[0] = 1.0
    a[whole:whole + len(loop)] -= loop
    burst = np.zeros(n)
    k = whole + 1
    x = low(rng.uniform(-1, 1, k * 3), 900 + 3400 * force)[k:2 * k]
    # Anschlagpunkt nahe dem Schallloch dämpft einige Obertöne.
    burst[:k] = x - np.roll(x, int(k * 0.22)) * 0.7
    y = lfilter([1.0], a, burst)
    y = y + 0.5 * sosfilt(butter(2, [90, 240], "bandpass", fs=RATE, output="sos"), y)
    y /= np.abs(y).max() + 1e-9
    y *= force * np.minimum(1, np.arange(n) / 30.0) * np.minimum(1, (n - np.arange(n)) / (0.25 * RATE))
    return y


def bowed(note, seconds, force, cut=1100, attack=1.1, vibrato=0.003):
    """Streicher: mehrere leicht verstimmte Sägezähne, weich gefiltert."""
    f = hz(note)
    n = int((seconds + 1.4) * RATE)
    t = np.arange(n) / RATE
    y = np.zeros(n)
    for _ in range(6):
        wobble = 1 + rng.normal(0, 0.0022) + vibrato * np.minimum(1, t / 1.5) * np.sin(2 * np.pi * rng.uniform(4.6, 5.5) * t + rng.uniform(0, 6))
        phase = np.cumsum(f * wobble) / RATE + rng.random()
        saw = np.zeros(n)
        for k in range(1, min(14, int(4500 / f)) + 1):
            saw += np.sin(2 * np.pi * k * phase) / k
        y += saw
    y = low(y, cut) + 0.012 * low(rng.standard_normal(n), 2500) * 2
    swell = np.minimum(1, t / attack) ** 1.5 * np.minimum(1, np.maximum(0, (seconds + 1.4 - t) / 1.4)) ** 1.5
    return y / 6 * swell * force


class Mix:
    def __init__(self, seconds):
        self.n = int(seconds * RATE)
        self.dry = np.zeros((2, self.n))
        self.wet = np.zeros((2, self.n))

    def add(self, x, at, pan=0.0, gain=1.0, room=0.35):
        a = int(at * RATE)
        x = x[:max(0, self.n - a)] * gain
        for side, g in ((0, np.sqrt((1 - pan) / 2)), (1, np.sqrt((1 + pan) / 2))):
            self.dry[side, a:a + len(x)] += x * g
            self.wet[side, a:a + len(x)] += x * g * room

    def save(self, name, peak=0.7, fade=3.0):
        t = np.arange(int(3.4 * RATE)) / RATE
        out = []
        for side in range(2):
            tail = low(high(rng.standard_normal(len(t)), 180), 3800) * np.exp(-t * 2.0) * np.minimum(1, t / 0.02)
            tail /= np.sqrt((tail ** 2).sum())
            out.append(self.dry[side] + fftconvolve(self.wet[side], tail)[:self.n])
        y = high(np.array(out), 35)
        k = int(fade * RATE)
        y[:, -k:] *= np.linspace(1, 0, k) ** 1.5
        y = np.tanh(y / np.abs(y).max() * 1.25)
        y = y / np.abs(y).max() * peak
        path = os.path.join(OUT, name + ".ogg")
        raw = (y.T * 32767).astype("<i2").tobytes()
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-f", "s16le", "-ar", str(RATE), "-ac", "2", "-i", "-",
                        "-map_metadata", "-1", "-c:a", "libvorbis", "-q:a", "1", path], input=raw, check=True)
        print(name, round(self.n / RATE, 1), "s", os.path.getsize(path) // 1024, "KB", "RMS", round(float(np.sqrt((y ** 2).mean())), 3))


CHORDS = {
    "Em": ["E2", "B2", "E3", "G3", "B3", "E4"], "C": ["C3", "G3", "C4", "E4", "G4", "C3"], "G": ["G2", "D3", "G3", "B3", "D4", "G4"],
    "D": ["D3", "A3", "D4", "F#4", "A3", "D3"], "Am": ["A2", "E3", "A3", "C4", "E4", "A3"], "B": ["B2", "F#3", "B3", "D#4", "F#4", "B3"],
    "Dm": ["D3", "A3", "D4", "F4", "A3", "D3"], "F": ["F2", "C3", "F3", "A3", "C4", "F4"], "D/F#": ["F#2", "D3", "A3", "D4", "F#4", "A3"],
    "Cadd9": ["C3", "G3", "D4", "E4", "G4", "C3"], "Em7": ["E2", "B2", "D3", "G3", "B3", "E4"],
}


def human(x, much):
    return x + rng.normal(0, much)


def picking(mix, chords, start, beat, pattern, force, pan=-0.25):
    """Zerlegte Akkorde: je Takt acht Achtel, Zahl = Saite, -1 = Pause."""
    at = start
    for name in chords:
        for i, string in enumerate(pattern):
            if string >= 0:
                accent = 1.0 if i == 0 else (0.82 if i % 4 == 0 else 0.62)
                mix.add(pluck(CHORDS[name][string], 3.4 if i else 4.4, force * accent * human(1, 0.07)), max(0, human(at + i * beat / 2, 0.009)), pan, 0.55)
        at += beat * 4
    return at


def tune(mix, notes, start, beat, force, player, pan=0.25, gain=0.6, room=0.6):
    """Melodie: (Note oder None, Länge in Schlägen)."""
    at = start
    for note, length in notes:
        if note:
            mix.add(player(note, length * beat, force * human(1, 0.05)), max(0, human(at, 0.012)), pan, gain, room)
        at += length * beat
    return at


def strings(mix, chords, start, beat, force, bars=1, cut=900):
    at = start
    for name in chords:
        notes = CHORDS[name]
        for note, pan in ((notes[0], 0.0), (notes[1], -0.5), (notes[2], 0.5)):
            mix.add(bowed(note, beat * 4 * bars, force, cut, attack=1.6), max(0, at - 0.5), pan, 0.30, 0.7)
        at += beat * 4 * bars


guitar = lambda note, seconds, force: pluck(note, max(2.2, seconds + 1.4), force)
cello = lambda note, seconds, force: bowed(note, seconds, force, 1500, attack=0.45, vibrato=0.006)

if PIECE == "title":
    beat = 60 / 72
    mix = Mix(76)
    first = ["Em", "C", "G", "D"]
    second = ["Em", "C", "Am", "B"]
    strings(mix, ["Em"], 0, beat, 0.5, 2)
    at = picking(mix, first, 2 * beat, beat, [0, 2, 3, 4, 5, 4, 3, 2], 0.55)
    turn = at
    at = picking(mix, first + second, at, beat, [0, 2, 3, 4, 5, 4, 3, 2], 0.68)
    strings(mix, first + second, turn, beat, 0.75)
    tune(mix, [("B3", 1.5), ("E4", 0.5), ("G4", 2), ("F#4", 1), ("E4", 1), ("C4", 2), ("D4", 1.5), ("B3", 0.5), ("G3", 2), ("A3", 3), (None, 1),
               ("B3", 1.5), ("E4", 0.5), ("G4", 2), ("A4", 1), ("G4", 1), ("E4", 2), ("E4", 1), ("C4", 1), ("A3", 2), ("B3", 4)], turn, beat, 0.85, cello, 0.2, 0.34, 0.8)
    last = at
    at = picking(mix, first + ["Em", "C", "D", "Em"], at, beat, [0, 2, 3, 4, 5, 4, 3, 2], 0.82)
    strings(mix, first + ["Em", "C", "D", "Em"], last, beat, 1.0, cut=1300)
    tune(mix, [("E4", 1), ("G4", 1), ("B4", 2), ("A4", 1), ("G4", 1), ("E4", 2), ("D4", 1), ("G4", 1), ("B4", 2), ("A4", 4),
               ("G4", 1), ("A4", 1), ("B4", 2), ("G4", 1), ("E4", 1), ("C4", 2), ("D4", 2), ("F#4", 2), ("E4", 4)], last, beat, 1.0, cello, 0.2, 0.40, 0.8)
    mix.save("title")
elif PIECE == "wander":
    beat = 60 / 84
    mix = Mix(80)
    a, b = ["G", "D/F#", "Em7", "Cadd9"], ["Am", "Cadd9", "G", "D"]
    pattern = [0, 3, 2, 4, 1, 3, 2, 4]
    at = picking(mix, a, 0.2, beat, pattern, 0.6)
    turn = at
    at = picking(mix, a + b, at, beat, pattern, 0.62)
    tune(mix, [(None, 1), ("D4", 1), ("G4", 1), ("B4", 1), ("A4", 2), ("F#4", 2), ("G4", 1.5), ("E4", 0.5), ("D4", 2), ("E4", 4),
               (None, 1), ("E4", 1), ("A4", 1), ("C5", 1), ("B4", 2), ("G4", 2), ("D4", 1), ("G4", 1), ("B4", 1), ("G4", 1), ("A4", 4)], turn, beat, 0.75, guitar, 0.35, 0.55)
    strings(mix, a + b, turn, beat, 0.45)
    last = at
    at = picking(mix, a + ["Em7", "Cadd9", "G", "G"], at, beat, pattern, 0.6)
    strings(mix, a + ["Em7", "Cadd9", "G", "G"], last, beat, 0.6)
    tune(mix, [("B3", 3), ("D4", 1), ("A3", 4), ("G3", 2), ("B3", 2), ("C4", 4), ("B3", 3), ("G3", 1), ("E3", 4), ("G3", 6)], last, beat, 0.7, cello, 0.1, 0.30, 0.8)
    mix.save("wander")
elif PIECE == "night":
    beat = 60 / 54
    mix = Mix(78)
    chords = ["Am", "F", "C", "Em", "Am", "F", "Dm", "Em"]
    strings(mix, chords, 0.6, beat, 0.55, 2, 650)
    at = 0.6
    for name in chords:
        for i, string in ((0, 0), (1.5, 2), (2.5, 3), (4, 4), (6, 3)):
            mix.add(pluck(CHORDS[name][string], 5.0, 0.5 if i else 0.62), human(at + i * beat, 0.02), -0.2, 0.5, 0.7)
        at += beat * 8
    tune(mix, [(None, 8), ("C5", 3), ("B4", 1), ("A4", 4), ("G4", 3), ("E4", 5), (None, 8), ("E4", 2), ("A4", 2), ("C5", 4), ("B4", 3), ("A4", 1), ("F4", 4), (None, 8)], 0.6, beat, 0.6, guitar, 0.45, 0.4, 0.9)
    mix.save("night", 0.6, 5.0)
elif PIECE == "vista":
    # Aufblühen, wenn ein neuer Ort auftaucht.
    beat = 60 / 72
    mix = Mix(13)
    for name, at in (("C", 0.0), ("D", 2.4), ("Em", 4.8)):
        for note, pan in zip(CHORDS[name][:4], (0, -0.5, 0.5, 0.2)):
            mix.add(bowed(note, 2.6 if name != "Em" else 4.2, 0.8, 1500, attack=0.9), at, pan, 0.34, 0.9)
        for i, note in enumerate(CHORDS[name][:5]):
            mix.add(pluck(note, 5.0, 0.7), at + 0.5 + i * 0.045, -0.2, 0.55, 0.6)
    tune(mix, [("E4", 1.5), ("G4", 1.5), ("F#4", 1.5), ("A4", 1.5), ("B4", 5)], 0.5, 0.8, 1.0, cello, 0.2, 0.45, 0.9)
    mix.save("vista", 0.65, 4.0)
