"""Erzeugt die Landschaft des Chilkoot-Passes (2 x 2 km, stark verkürzt) samt Fernbergen.

Aufruf: python make_chilkoot.py <Zielordner> [Vorschaubild.png]
Nutzt Rauschen, Erosion und Dateiformat aus make_region.py. Der Weg läuft von Süden (Taiya-Schlucht) nach Norden
(Sheep Camp, Waage, Goldene Treppe, Passhöhe, Kratersee).
"""
import json
import os
import sys
import zlib

import numpy as np
from scipy.interpolate import PchipInterpolator
from scipy.ndimage import gaussian_filter

import make_region as m
from make_region import CELL, FAR_CELL, FAR_HALF, FAR_STEP, HALF, SEED, SNOW_MAX, DEPTH_MAX, grid, gradients, lerp, noise, rain, rgba, sample, save, step

# Höhe des Talbodens entlang des Wegs.
Z = np.array([-9000, -1100, -900, -660, -560, -430, -300, -262, -234, -224, -76, -62, 40, 150, 330, 440, 560, 700, 900, 1100, 2400, 9000.0])
Y = np.array([150, 176, 180, 180, 190, 228, 267, 271, 268, 263, 155, 150, 146, 116, 74, 50, 46, 36, 20, 10, 0, 0.0])
WZ = np.array([-9000, -1100, -900, -650, -430, -270, -225, -70, 20, 160, 330, 500, 620, 800, 1000, 2400, 9000.0])
WY = np.array([200, 180, 170, 125, 62, 34, 46, 72, 82, 50, 44, 88, 60, 27, 46, 300, 600.0])
AZ = np.array([-9000, -700, -260, 0, 500, 9000.0])
AY = np.array([260, 240, 150, 220, 270, 300.0])
_floor = PchipInterpolator(Z, Y)
STAIRS_X, CHUTE_X, TRAM_X = 0.0, 18.0, -24.0


def floor(z):
    y = _floor(z)
    # Die Treppenwand ist eine gerade Rampe.
    return np.where((z < -76) & (z > -224), 155.0 + (-76.0 - z) * (263.0 - 155.0) / 148.0, y)


def center(z):
    bend = 620.0 * np.sin(z * 0.0011) * step(1000.0, 3200.0, np.abs(z))
    return bend + (52.0 * np.sin(z * 0.0062 + 0.6) + 14.0 * np.sin(z * 0.017)) * step(60.0, 330.0, np.abs(z + 150.0) - 60.0)


def width(z):
    return np.interp(z, WZ, WY)


def trail_x(z):
    return center(z) - 0.22 * width(z) * step(60.0, 300.0, z)


def creek_path():
    z = np.arange(372.0, 2300.0, 1.0)
    x = center(z) + 0.5 * width(z) * step(372.0, 460.0, z) + 5.0 * np.sin(z * 0.031)
    return np.stack([x, z, floor(z) - 1.5], 1)


CREEK = creek_path()


def big(x, z):
    wx = x + 200.0 * noise(x, z, 1300.0, 41, 3)
    wz = z + 200.0 * noise(x, z, 1300.0, 42, 3)
    d = np.maximum(np.abs(x - center(z)) - width(z), 0.0)
    rise = 1.0 - np.exp(-(d / 190.0) ** 1.3)
    # Abseits des Tals verschwimmt das Höhenprofil, sonst laufen gerade Kämme quer durchs Land.
    away = step(20.0, 320.0, d)
    zz = z + away * 330.0 * noise(x, z, 560.0, 45, 3)
    broad = np.interp(zz, [-9000, -500, -150, 500, 2400, 9000], [170, 215, 225, 75, 20, 0])
    h = lerp(floor(z + away * 120.0 * noise(x, z, 240.0, 46, 2)), broad, away) + np.interp(z, AZ, AY) * rise * (0.85 + 0.5 * noise(x, z, 620.0, 43, 3))
    h += step(120.0, 1900.0, d) * 620.0 * (0.72 + 0.55 * noise(wx, wz, 2900.0, 44, 4, 0.45, True))
    return h, d


def build_far():
    x, z = grid(FAR_HALF, FAR_CELL)
    h, d = big(x, z)
    calm = 1.0 - step(0.0, 50.0, d)
    before = h.copy()
    half = rain(h[::2, ::2] / 32.0, calm[::2, ::2], 24000, 5, 3, 4.0) * 32.0
    h += sample(half - h[::2, ::2], FAR_HALF, 32.0, x, z, 3)
    h = rain(h / FAR_CELL, calm, 110000, 6, 3, 3.0) * FAR_CELL
    return gaussian_filter(np.minimum(h, before + 6.0), 0.7)


def build_near(far16):
    x, z = grid(HALF, CELL)
    seam = sample(far16[::FAR_STEP, ::FAR_STEP], FAR_HALF, FAR_CELL * FAR_STEP, x, z)
    d = np.maximum(np.abs(x - center(z)) - width(z), 0.0)
    hill = step(0.0, 90.0, d)
    h = sample(far16, FAR_HALF, FAR_CELL, x, z, 3)
    h += hill * (15.0 * noise(x, z, 210.0, 51, 3, 0.45) + 9.0 * noise(x, z, 95.0, 52, 2, 0.4, True))
    before = h.copy()
    h = rain(h / CELL, 1.0 - hill, 150000, 7, 4, 2.4) * CELL
    h = gaussian_filter(np.minimum(h, before + 0.6), 1.2)
    low, mid = noise(x, z, 80.0, 53, 2), noise(x, z, 17.0, 54, 2)
    wall = step(-250.0, -222.0, z) * (1.0 - step(-80.0, -60.0, z))
    plain = floor(z) + (1.5 * low + 0.35 * mid) * (1.0 - 0.75 * wall)
    lake = (1.0 - step(-675.0, -650.0, z)) * (1.0 - step(0.72, 0.95, np.abs(x - center(z)) / width(z) + 0.12 * low)) * step(-985.0, -950.0, z)
    plain = lerp(plain, 179.2, lake)
    h = lerp(plain, np.maximum(h, plain - 2.0), step(-14.0, 30.0, d + (np.abs(x - center(z)) - width(z) < 0) * (np.abs(x - center(z)) - width(z))))
    # Trampelpfad und Lager liegen eben im Hang.
    d_trail = np.abs(x - trail_x(z))
    h = lerp(floor(z) + 0.15 * mid, h, step(3.0, 13.0, d_trail + 2.0 * low))
    for cx, cz, r in ((trail_x(500.0), 500.0, 44.0), (0.0, 8.0, 32.0), (0.0, -264.0, 15.0), (0.0, -630.0, 24.0)):
        h = lerp(floor(z) + 0.10 * mid, h, step(r * 0.8, r * 1.35, np.hypot((x - cx), (z - cz) * 1.1)))
    chute = (1.0 - step(1.0, 3.6, np.abs(x - CHUTE_X))) * step(-242.0, -232.0, z) * (1.0 - step(-66.0, -40.0, z))
    h -= 0.9 * chute
    d_creek, level = m.nearest(CREEK, x, z)
    bank = step(1.9, 9.0, d_creek + 1.3 * mid)
    h = lerp(np.minimum(h, level - 0.7 + 0.12 * mid), h, np.where(z < 366.0, 1.0, bank))
    edge = step(4.0, 75.0, HALF - np.maximum(np.abs(x), np.abs(z)))
    h = np.round(lerp(seam, h, edge) * 128.0) / 128.0
    nx, ny, nz = gradients(h, CELL)
    water = np.where((d_creek < 7.0) & (z > 372.0), np.maximum(level - h, 0.0), 0.0) * (edge > 0.35)
    wet = np.where(z > 368.0, d_creek - 4.0, 50.0)
    rock = (1.0 - step(0.62, 0.78, ny + 0.06 * mid)) * step(6.0, 30.0, d + 12.0 * low)
    gravel = (1.0 - step(1.0, 5.0, wet + 2.0 * mid)) * (1.0 - rock)
    earth = (1.0 - step(0.80, 0.90, ny)) * (1.0 - rock) * (1.0 - wall) * 0.6
    hollow = np.clip((gaussian_filter(h, 6.0) - h) * 0.5, -0.5, 1.0)
    snow = 0.34 * (1.0 + 0.4 * noise(x, z, 34.0, 56, 2) + 0.7 * hollow) * step(0.3, 3.6, wet + 1.2 * mid) * lerp(step(0.55, 0.74, ny), 1.0, wall)
    path = 1.0 - step(0.9, 2.6, d_trail + 0.6 * mid)
    path = np.maximum(path, wall * (1.0 - step(0.9, 2.2, np.abs(x + 5.0))))
    snow = lerp(snow, 0.09, np.maximum(path, chute))
    snow = np.clip(snow, 0.0, SNOW_MAX)
    patch = step(-0.25, 0.25, noise(x, z, 190.0, 57, 3))
    forest = patch * step(0.60, 0.76, ny) * (1.0 - step(70.0, 128.0, h + 22.0 * low)) * step(4.0, 10.0, wet) * step(200.0, 330.0, z + 60.0 * low)
    forest *= lerp(0.35, 1.0, step(0.0, 40.0, d)) * step(3.0, 8.0, d_trail)
    return dict(x=x, z=z, h=h, n=(nx, ny, nz), water=water, rock=rock, gravel=gravel, earth=earth, snow=snow, forest=forest)


def make_rocks(near, rng):
    rows = []
    for i in rng.integers(20, 700, 170):
        rows.append((CREEK[i, 0] + rng.normal(0, 7), CREEK[i, 1] + rng.normal(0, 5), 0.35 + 1.9 * rng.random() ** 3))
    steep = np.argwhere((near["rock"] > 0.3) & (np.maximum(np.abs(near["x"]), np.abs(near["z"])) < 980))
    for r, c in steep[rng.integers(0, len(steep), 420)]:
        rows.append((near["x"][r, c], near["z"][r, c], 0.8 + 2.9 * rng.random() ** 2))
    rows = [q for q in rows if abs(q[0] - trail_x(q[1])) > 6.0 + q[2]]
    # „The Scales“: große Felsblöcke rund um die Mulde.
    for _ in range(40):
        a, r = rng.uniform(0, 6.28), rng.uniform(46, 70)
        px, pz = np.sin(a) * r, 8.0 + np.cos(a) * r * 0.8
        if abs(px) > 34:
            rows.append((px, pz, 1.0 + 2.4 * rng.random()))
    rows = np.array(sorted(rows, key=lambda q: -q[2]))
    y = sample(near["h"], HALF, CELL, rows[:, 0], rows[:, 1]) - 0.14 * rows[:, 2]
    data = np.stack([rows[:, 0], y, rows[:, 1], rows[:, 2], rng.uniform(0, 6.28, len(rows)), rng.integers(0, 2, len(rows))], 1)
    return (np.round(data * 64.0) / 64.0).astype("<f4")


def main():
    os.makedirs(m.OUT, exist_ok=True)
    rng = np.random.default_rng(SEED + 1)
    far16 = np.round(build_far() * 32.0) / 32.0
    near = build_near(far16)
    places = [
        dict(name="Kratersee", x=0.0, z=-630.0, radius=60.0, clear=0.0),
        dict(name="Sheep Camp", x=float(trail_x(500.0)), z=500.0, radius=80.0, clear=62.0),
        dict(name="Die Waage", x=0.0, z=8.0, radius=55.0, clear=0.0),
        dict(name="Chilkoot-Pass", x=0.0, z=-262.0, radius=34.0, clear=0.0),
        dict(name="Taiya-Schlucht", x=float(trail_x(800.0)), z=800.0, radius=60.0, clear=14.0),
    ]
    for p in places:
        if p["clear"]:
            near["forest"] *= step(p["clear"] * 0.8, p["clear"] * 1.25, np.hypot(near["x"] - p["x"], near["z"] - p["z"]))
    fx, fz = grid(FAR_HALF, FAR_CELL)
    fnx, fny, fnz = gradients(far16, FAR_CELL)
    far_rock = 1.0 - step(0.66, 0.82, fny)
    far_forest = step(-0.3, 0.2, noise(fx, fz, 210.0, 57, 3)) * step(0.6, 0.78, fny) * (1.0 - step(70.0, 135.0, far16)) * step(250.0, 400.0, fz)
    trees, inner = m.make_trees(near, far16, far_forest, rng)
    rocks = make_rocks(near, rng)
    k = slice(None, None, FAR_STEP)
    save("height.z", near["h"].astype("<f4"))
    save("far_height.z", far16[k, k].astype("<f4"))
    save("ground.z", rgba(near["gravel"], near["rock"], near["earth"], near["snow"] / SNOW_MAX))
    save("relief.z", rgba(m.pack_normal(near["n"][0]), m.pack_normal(near["n"][2]), near["forest"], near["water"] / DEPTH_MAX))
    save("far_relief.z", rgba(m.pack_normal(fnx[k, k]), m.pack_normal(fnz[k, k]), far_forest[k, k], far_rock[k, k]))
    save("trees.z", trees)
    save("rocks.z", rocks)
    files = {n: os.path.getsize(os.path.join(m.OUT, n)) for n in ("height.z", "far_height.z", "ground.z", "relief.z", "far_relief.z", "trees.z", "rocks.z")}
    stamp = 0
    for name in files:
        stamp = zlib.crc32(open(os.path.join(m.OUT, name), "rb").read(), stamp)
    info = dict(
        inner_trees=inner, files=files, stamp="%08x" % stamp,
        places=[{q: (round(v, 1) if isinstance(v, float) else v) for q, v in p.items() if q != "clear"} for p in places],
        waters=[m.water_rows(CREEK[:1200], 3, 7.0, 10, 0)], streets=[])
    with open(os.path.join(m.OUT, "region.json"), "w") as f:
        json.dump(info, f, ensure_ascii=False, separators=(",", ":"))
    h = near["h"]
    print("Bäume", len(trees), "davon begehbar", inner, "Felsen", len(rocks), "Höhen", h.min(), h.max(), "fern", far16.min(), far16.max())
    col = int((STAIRS_X + HALF) / CELL)
    rows = [int((v + HALF) / CELL) for v in range(-260, 40, 20)]
    print("Treppe", [round(float(h[r, col]), 1) for r in rows])
    for p in places:
        print(p["name"], round(p["x"]), round(p["z"]))
    if len(sys.argv) > 2:
        m.preview(sys.argv[2], near, far16, trees, places)


main()
