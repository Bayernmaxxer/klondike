"""Erzeugt alle Geräusche rein rechnerisch (eigene Arbeit, keine Aufnahmen).

Aufruf: python make_sounds.py <zielordner>   (braucht numpy und scipy)
"""
import os
import sys
import wave

import numpy as np
from scipy.signal import butter, sosfilt

OUT = sys.argv[1]
os.makedirs(OUT, exist_ok=True)
RATE = 22050
rng = np.random.default_rng(1897)


def band(x, low, high, order=2):
    if low <= 0:
        return sosfilt(butter(order, high, "lowpass", fs=RATE, output="sos"), x)
    if high >= RATE / 2:
        return sosfilt(butter(order, low, "highpass", fs=RATE, output="sos"), x)
    return sosfilt(butter(order, [low, high], "bandpass", fs=RATE, output="sos"), x)


def noise(seconds):
    return rng.standard_normal(int(seconds * RATE))


def drift(seconds, speed, low=0.0):
    """Langsam schwankende Kurve zwischen low und 1."""
    n = int(seconds * RATE)
    knots = rng.random(max(4, int(seconds * speed)) + 3)
    x = np.linspace(0, len(knots) - 1.001, n)
    i = x.astype(int)
    f = x - i
    f = f * f * (3 - 2 * f)
    return low + (1 - low) * (knots[i] * (1 - f) + knots[i + 1] * f)


def save(name, x, peak, loop=False):
    if loop:
        # Ende in den Anfang überblenden, damit die Schleife nicht knackt.
        k = int(0.6 * RATE)
        fade = np.sqrt(np.linspace(0, 1, k))
        x[:k] = x[:k] * fade + x[-k:] * fade[::-1]
        x = x[:-k]
    x = x / np.abs(x).max() * peak
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(RATE)
        f.writeframes((np.clip(x, -1, 1) * 32767).astype("<i2").tobytes())
    print(name, round(len(x) / RATE, 2), "s")


def grains(seconds, per_second, length, low, high, power=2.0):
    """Viele kurze Knackser, wie knirschender Schnee oder Glut."""
    n = int(seconds * RATE)
    x = np.zeros(n)
    for _ in range(int(per_second * seconds)):
        size = int(length * rng.uniform(0.4, 1.6) * RATE)
        start = rng.integers(0, max(1, n - size))
        x[start:start + size] += rng.standard_normal(size) * np.exp(-np.linspace(0, 6, size)) * rng.random() ** power
    return band(x, low, high)


wind = sum(band(noise(16), low, high) * drift(16, speed, 0.15) * gain
           for low, high, speed, gain in ((60, 240, 0.5, 1.0), (240, 620, 0.8, 0.55), (620, 1100, 1.2, 0.16)))
save("wind", wind, 0.8, True)
storm = sum(band(noise(14), low, high, 3) * drift(14, speed, 0.3) * gain
            for low, high, speed, gain in ((50, 300, 0.8, 1.0), (300, 800, 1.3, 0.9), (800, 2200, 2.0, 0.4)))
save("storm", storm, 0.9, True)

# Bach: Rauschen plus viele kleine Blasen mit steigendem Ton.
creek = band(noise(12), 250, 1500) * 0.35 * drift(12, 5, 0.7)
for _ in range(900):
    size = int(rng.uniform(0.015, 0.07) * RATE)
    start = rng.integers(0, len(creek) - size)
    t = np.arange(size) / RATE
    pitch = rng.uniform(380, 1500)
    creek[start:start + size] += np.sin(2 * np.pi * (pitch * t + pitch * 2.2 * t * t)) * np.exp(-np.linspace(0, 5, size)) * rng.random() ** 3 * 1.2
save("creek", creek, 0.7, True)

fire = band(noise(10), 80, 420) * drift(10, 4, 0.4) * 0.35 + grains(10, 26, 0.012, 900, 6000, 4.0) * 1.6 + grains(10, 5, 0.03, 300, 2500, 3.0) * 1.2
save("fire", fire, 0.75, True)

for i in range(4):
    size = int(0.30 * RATE)
    envelope = np.minimum(np.linspace(0, 9, size), 1) * np.exp(-np.linspace(0, 4.5, size))
    crunch = grains(0.30, 420, 0.006, 700, 5200) * envelope + band(noise(0.30), 120, 480) * envelope * 0.25
    save(f"step_snow_{i}", crunch, 0.6)
    thud = band(noise(0.22), 70, 420) * np.exp(-np.linspace(0, 9, int(0.22 * RATE))) + grains(0.22, 90, 0.008, 900, 4500) * 0.35
    save(f"step_ground_{i}", thud, 0.5)
    splash = band(noise(0.45), 350, 3200) * np.exp(-np.linspace(0, 6, int(0.45 * RATE))) * drift(0.45, 30, 0.3)
    save(f"step_water_{i}", splash, 0.55)

swirl = band(noise(5), 900, 4200) * drift(5, 6, 0.35) * 0.6 + grains(5, 260, 0.004, 1800, 7000) * 0.7
save("pan", swirl, 0.5, True)
dig = grains(0.6, 500, 0.008, 600, 5000) * np.exp(-((np.linspace(0, 1, int(0.6 * RATE)) - 0.3) / 0.22) ** 2)
save("dig", dig, 0.7)
chop = np.zeros(int(0.35 * RATE))
t = np.arange(len(chop)) / RATE
for f, d, g in ((165, 22, 1.0), (410, 34, 0.6), (930, 60, 0.35)):
    chop += np.sin(2 * np.pi * f * t) * np.exp(-t * d) * g
chop += band(noise(0.35), 600, 5000) * np.exp(-t * 70) * 1.3
save("chop", chop, 0.8)


def ring(freqs, seconds, decay):
    t = np.arange(int(seconds * RATE)) / RATE
    return sum(np.sin(2 * np.pi * f * t) * np.exp(-t * decay * (1 + i * 0.4)) / (i + 1) for i, f in enumerate(freqs))


coins = np.zeros(int(0.8 * RATE))
for start, f in ((0.0, 3150), (0.09, 3620), (0.17, 2890), (0.29, 3380)):
    hit = ring([f, f * 1.52, f * 2.31], 0.4, 14)
    a = int(start * RATE)
    coins[a:a + len(hit)] += hit * rng.uniform(0.6, 1)
save("coins", coins, 0.45)
gold = np.zeros(int(1.3 * RATE))
for start, f in ((0.0, 1318.5), (0.11, 1661.2), (0.22, 1975.5)):
    hit = ring([f, f * 2.0, f * 3.01], 1.0, 5)
    a = int(start * RATE)
    gold[a:a + len(hit)] += hit
save("gold", gold, 0.4)
anvil = ring([1870, 2790, 4210, 5630], 0.9, 9)
anvil[:300] += band(noise(0.1), 800, 6000)[:300] * 0.8
save("hammer", anvil, 0.5)
eat = np.zeros(int(0.9 * RATE))
for k in range(4):
    a = int((0.05 + 0.2 * k) * RATE)
    bite = grains(0.14, 300, 0.006, 500, 3000) * np.hanning(int(0.14 * RATE))
    eat[a:a + len(bite)] += bite
save("eat", eat, 0.45)
howl_t = np.arange(int(3.6 * RATE)) / RATE
pitch = 330 + 190 * np.clip(howl_t / 0.7, 0, 1) - 120 * np.clip((howl_t - 2.2) / 1.4, 0, 1) + 5 * np.sin(2 * np.pi * 4.6 * howl_t)
phase = 2 * np.pi * np.cumsum(pitch) / RATE
howl = (np.sin(phase) + 0.35 * np.sin(2 * phase) + 0.12 * np.sin(3 * phase)) * np.clip(howl_t / 0.4, 0, 1) * np.clip((3.6 - howl_t) / 1.2, 0, 1)
howl += band(noise(3.6), 300, 900) * 0.05
for delay, g in ((0.23, 0.35), (0.47, 0.2)):
    k = int(delay * RATE)
    howl[k:] += howl[:-k] * g
save("wolf", band(howl, 200, 1500), 0.4)
# Pfiff nach dem Pferd: kurz hoch, dann ein langer Bogen.
t = np.arange(int(1.1 * RATE)) / RATE
curve = np.where(t < 0.28, 1500 + 2200 * (t / 0.28), np.where(t < 0.36, 1750, 1750 + 900 * np.sin(np.clip((t - 0.36) / 0.7, 0, 1) * np.pi)))
whistle = np.sin(2 * np.pi * np.cumsum(curve) / RATE) * (np.clip(t / 0.03, 0, 1) * np.clip((0.29 - t) / 0.03, 0, 1) + np.clip((t - 0.36) / 0.05, 0, 1) * np.clip((1.06 - t) / 0.25, 0, 1))
save("whistle", whistle + band(noise(1.1), 1500, 5000) * 0.02 * np.abs(whistle), 0.4)
# Schuss: Knall mit tiefem Druck und Nachhall aus dem Tal.
t = np.arange(int(2.6 * RATE)) / RATE
shot = band(noise(2.6), 0, 7000) * np.exp(-t * 45) * 2.2 + np.sin(2 * np.pi * (95 * t - 40 * t * t)) * np.exp(-t * 16) * 1.4
for delay, g, d in ((0.19, 0.16, 7), (0.42, 0.13, 5), (0.80, 0.09, 4), (1.25, 0.05, 3)):
    k = int(delay * RATE)
    shot[k:] += band(noise(2.6), 0, 900)[:len(shot) - k] * np.exp(-t[:len(shot) - k] * d) * g * 6
save("shot", shot, 0.9)
click = np.zeros(int(0.5 * RATE))
for start, f, g in ((0.0, 2100, 0.8), (0.17, 1500, 1.0), (0.30, 2500, 0.7)):
    hit = ring([f, f * 1.7, f * 2.6], 0.15, 60) * g
    a = int(start * RATE)
    click[a:a + len(hit)] += hit
save("reload", click, 0.4)
t = np.arange(int(0.9 * RATE)) / RATE
growl = np.sign(np.sin(2 * np.pi * np.cumsum(62 + 14 * np.sin(2 * np.pi * 1.4 * t)) / RATE)) * np.sin(np.clip(t / 0.9, 0, 1) * np.pi)
save("growl", band(growl + noise(0.9) * 0.4 * np.sin(np.clip(t / 0.9, 0, 1) * np.pi), 90, 900), 0.5)
drip = ring([1250, 1890], 0.6, 16) * 0.8
k = int(0.13 * RATE)
drip[k:] += drip[:-k] * 0.4
save("drip", drip, 0.3)
# Rabe: drei raue Rufe.
raven = np.zeros(int(1.7 * RATE))
for start, length, f in ((0.0, 0.34, 560), (0.52, 0.30, 540), (0.98, 0.40, 505)):
    t = np.arange(int(length * RATE)) / RATE
    pitch = f * (1 + 0.10 * np.sin(np.pi * t / length)) * (1 + 0.05 * band(noise(length + 0.01), 0, 90)[:len(t)] * 6)
    rough = np.sign(np.sin(2 * np.pi * np.cumsum(pitch) / RATE)) * (0.55 + 0.45 * np.sign(np.sin(2 * np.pi * 74 * t)))
    call = band(rough + noise(length + 0.01)[:len(t)] * 0.5, 850, 2100) * np.sin(np.pi * np.clip(t / length, 0, 1)) ** 0.5
    a = int(start * RATE)
    raven[a:a + len(call)] += call
for delay, g in ((0.31, 0.22), (0.66, 0.12)):
    k = int(delay * RATE)
    raven[k:] += band(raven, 0, 1400)[:-k] * g
save("raven", raven, 0.4)

# Schiffsglocke: unharmonische Teiltöne, die verschieden schnell verklingen, dazu ein Echo vom anderen Ufer.
t = np.arange(int(3.4 * RATE)) / RATE
bell = sum(g * np.sin(2 * np.pi * 620 * r * t + r) * np.exp(-t * d) for r, g, d in ((0.5, 0.5, 0.9), (1.0, 1.0, 1.3), (1.19, 0.7, 1.7), (1.5, 0.4, 2.2), (2.0, 0.6, 2.8), (2.74, 0.35, 4.5), (4.1, 0.2, 8.0)))
bell[:len(t) // 2] += 0.0
k = int(0.62 * RATE)
bell[k:] += band(bell, 0, 1500)[:-k] * 0.25
save("bell", bell * np.clip((3.4 - t) / 0.5, 0, 1), 0.5)

# Paddelschlag oder Fisch: kurzes Gluckern und Spritzen.
t = np.arange(int(0.7 * RATE)) / RATE
drops = grains(0.7, 90, 0.02, 700, 4200) * np.exp(-t * 4)
gulp = np.sin(2 * np.pi * np.cumsum(150 + 190 * t) / RATE) * np.exp(-((t - 0.09) / 0.07) ** 2)
save("splash", band(noise(0.7), 250, 2400) * np.exp(-t * 9) * np.clip(t / 0.02, 0, 1) + drops * 0.5 + gulp * 0.8, 0.5)

# Bellen: zwei kurze, raue Stöße mit fallender Tonhöhe.
bark = np.zeros(int(0.62 * RATE))
for start, f, g in ((0.0, 430, 1.0), (0.29, 390, 0.75)):
    t = np.arange(int(0.2 * RATE)) / RATE
    tone = f * (1 + 0.55 * np.exp(-((t - 0.045) / 0.035) ** 2)) * np.exp(-t * 1.2)
    phase = 2 * np.pi * np.cumsum(tone) / RATE
    voice = sum(np.sin(phase * k + 0.4 * k) / k ** 0.7 for k in range(1, 9)) + noise(0.21)[:len(t)] * 1.6
    voice *= np.clip(t / 0.012, 0, 1) * np.exp(-np.maximum(0, t - 0.06) * 26)
    a = int(start * RATE)
    bark[a:a + len(t)] += band(voice, 320, 3600) * g
save("bark", bark, 0.55)

# Kufen auf Schnee und Eis: gleichmäßiges Zischen mit feinem Knirschen.
glide = band(noise(2.2), 900, 5200) * (0.7 + 0.3 * drift(2.2, 3.0)) + band(noise(2.2), 120, 420) * 0.8 + grains(2.2, 60, 0.01, 1500, 5000) * 0.35
save("glide", glide, 0.5, True)
