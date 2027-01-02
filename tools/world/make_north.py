"""Erzeugt die Landschaft des hohen Nordens (2 x 2 km): eine Bucht auf Qikiqtaruk mit Nehrung, Kliff, Tundrahügeln und Meereis.

Aufruf: python make_north.py <Zielordner> [Vorschaubild.png]
Nutzt Rauschen, Erosion und Dateiformat aus make_region.py. Es gibt keine Bäume. Der Kanal „Wald“ trägt hier das blanke
Meereis, siehe sea_ice in world/terrain/ground.gdshader.
"""
import json
import os
import sys
import zlib

import numpy as np
from scipy.ndimage import gaussian_filter

import make_region as m
from make_region import CELL, FAR_CELL, FAR_HALF, FAR_STEP, HALF, SEED, SNOW_MAX, DEPTH_MAX, grid, gradients, lerp, noise, rain, rgba, sample, save, step

ISLAND = (-1700.0, -2000.0, 2480.0)
# Die Nehrung: flacher Kiesrücken, der die Bucht nach Osten abschließt. x, z, halbe Breite.
SPIT = np.array([(-150, -230, 60), (-20, -110, 50), (90, -40, 46), (150, 40, 48), (150, 160, 50), (150, 300, 46), (128, 380, 34), (80, 430, 18)], float)
# Offene Rinne im Eis weit draußen: x, z, halbe Breite.
LEAD = np.array([(560, 1100, 9), (610, 800, 11), (720, 600, 14), (700, 380, 10), (790, 160, 13), (880, -60, 9), (1100, -260, 8)], float)
SEA = 0.0


def dense(path):
    rows = []
    for a, b in zip(path[:-1], path[1:]):
        n = max(2, int(np.hypot(*(b - a)[:2]) / 2))
        rows += [a + (b - a) * i / n for i in range(n)]
    rows = np.array(rows + [path[-1]])
    for k in (0, 1, 2):
        rows[:, k] = gaussian_filter(rows[:, k], 14, mode="nearest")
    return rows


SPIT, LEAD = dense(SPIT), dense(LEAD)


def land(x, z):
    """Abstand zur Küste in Metern, an Land positiv."""
    cx, cz, r = ISLAND
    away = np.hypot(x - cx, (z - cz) * 1.04)
    return r - away + 70.0 * noise(x, z, 620.0, 61, 3) + 14.0 * noise(x, z, 130.0, 62, 2)


def big(x, z):
    d = land(x, z)
    steep = 0.35 + 0.65 * step(-0.25, 0.25, noise(x, z, 520.0, 63, 2))
    bluff = 13.0 * steep * step(14.0, 22.0 + 46.0 * (1.35 - steep), d)
    hills = 62.0 * (1.0 - np.exp(-np.maximum(d - 40.0, 0.0) / 620.0)) * (0.85 + 0.55 * noise(x, z, 900.0, 64, 3))
    roll = 9.0 * noise(x, z, 260.0, 65, 3) * step(40.0, 260.0, d)
    h = SEA + 1.5 * step(-4.0, 16.0, d) + bluff + hills + roll
    # Festland im Süden: Ebene, dahinter die Berge.
    shore = z - 3300.0 - 500.0 * noise(x, z, 3000.0, 66, 3)
    plain = 26.0 * step(0.0, 1400.0, shore)
    peaks = 900.0 * step(900.0, 4600.0, shore) * (0.45 + 0.75 * noise(x, z, 2600.0, 67, 5, 0.5, True))
    return np.maximum(h, 0.0) + np.maximum(plain + np.maximum(peaks, 0.0), 0.0), d, shore


def build_far():
    x, z = grid(FAR_HALF, FAR_CELL)
    h, d, shore = big(x, z)
    hold = np.where((d > 30.0) | (shore > 200.0), 0.0, 1.0)
    before = h.copy()
    half = rain(h[::2, ::2] / 32.0, hold[::2, ::2], 24000, 8, 3, 4.0) * 32.0
    h += sample(half - h[::2, ::2], FAR_HALF, 32.0, x, z, 3)
    h = rain(h / FAR_CELL, hold, 90000, 9, 3, 3.0) * FAR_CELL
    h = gaussian_filter(np.minimum(h, before + 6.0), 0.6)
    return np.where(hold > 0.5, np.maximum(before, 0.0), np.maximum(h, 0.3))


def ridges(x, z, d):
    """Pressrücken: aufgetürmte Schollen in langen Zügen, dazwischen ebenes Eis."""
    wander = noise(x, z, 340.0, 71, 2)
    line = np.abs(noise(x + 90.0 * wander, z, 560.0, 72, 2)) * 560.0
    blocks = np.maximum(0.0, 0.55 + 0.9 * noise(x, z, 9.0, 73, 2))
    far_out = step(120.0, 330.0, -d)
    far_out = far_out * step(-0.06, 0.10, noise(x, z, 150.0, 76, 2) + 0.12)      # Lücken zum Durchfahren
    return far_out * (1.0 - step(5.0, 17.0, line)) * 2.6 * blocks, line


def build_near(far16):
    x, z = grid(HALF, CELL)
    seam = sample(far16[::FAR_STEP, ::FAR_STEP], FAR_HALF, FAR_CELL * FAR_STEP, x, z)
    h, d, _ = big(x, z)
    mid, low = noise(x, z, 17.0, 54, 2), noise(x, z, 80.0, 53, 2)
    inland = step(30.0, 90.0, d)
    before = h.copy()
    h = rain(h / CELL, 1.0 - inland, 130000, 10, 4, 2.0) * CELL
    h = gaussian_filter(np.minimum(h, before + 0.5), 1.0)
    h += inland * (0.7 * low + 0.18 * mid)
    d_spit, wide = m.nearest(SPIT, x, z)
    spit = 1.9 * (1.0 - step(wide * 0.55, wide + 6.0, d_spit + 3.0 * low)) + 0.12 * mid * (d_spit < wide)
    h = np.maximum(h, spit)
    dry = np.maximum(step(-3.0, 5.0, d), 1.0 - step(wide + 1.0, wide + 7.0, d_spit + 3.0 * low))
    sea = 1.0 - dry
    d_ship = np.minimum(np.hypot(x + 10.0, z - 190.0), np.hypot(x - 40.0, z - 330.0))
    pressed, line = ridges(x, z, np.minimum(d, d_spit * -1.0 + wide))
    d_lead, lead_w = m.nearest(LEAD, x, z)
    pressed *= step(14.0, 46.0, d_lead) * step(170.0, 260.0, np.hypot(x - 90.0, z - 210.0))
    h = lerp(h, SEA + pressed + 0.05 * mid * step(20.0, 60.0, d_ship), sea)
    open_water = 1.0 - step(0.0, 3.0, d_lead - lead_w - 1.4 * mid)
    h = lerp(h, -1.7, open_water)
    edge = step(4.0, 60.0, HALF - np.maximum(np.abs(x), np.abs(z)))
    h = np.round(lerp(seam, h, edge) * 128.0) / 128.0
    nx, ny, nz = gradients(h, CELL)
    water = np.where(d_lead < lead_w + 5.0, np.maximum(-0.28 - h, 0.0), 0.0) * (edge > 0.3)
    rock = (1.0 - step(0.60, 0.76, ny + 0.06 * mid)) * dry * 0.55
    gravel = dry * (1.0 - step(2.0, 4.0, h + 0.6 * mid)) * step(0.1, 0.6, h)
    earth = (1.0 - step(0.80, 0.92, ny)) * dry
    hollow = np.clip((gaussian_filter(h, 5.0) - h) * 0.7, -0.6, 1.0)
    # Der Wind fegt Kuppen und Eis fast frei und füllt die Mulden.
    drift = 0.5 + 0.5 * noise(x * 0.35 + z * 0.2, z - x * 0.3, 42.0, 74, 2)
    snow_land = (0.10 + 0.22 * drift) * (1.0 + 1.3 * hollow) * step(0.50, 0.72, ny) * step(0.05, 0.9, h)
    bare = step(0.10, 0.34, noise(x, z, 120.0, 75, 3) + 0.10 * mid)
    snow_sea = lerp(0.05 + 0.13 * drift, 0.0, bare * step(25.0, 110.0, np.minimum(-d, d_spit - wide)))
    snow_sea = np.maximum(snow_sea, 0.24 * step(0.2, 1.0, pressed))
    snow = lerp(snow_land, snow_sea, sea) * (1.0 - open_water) * step(0.0, 5.0, d_lead - lead_w)
    snow = lerp(0.04, snow, step(3.0, 6.0, np.abs(x - 150.0) + 200.0 * ((z < 20.0) | (z > 330.0))))
    snow = np.clip(snow, 0.0, SNOW_MAX)
    return dict(x=x, z=z, h=h, n=(nx, ny, nz), water=water, rock=rock, gravel=gravel, earth=earth, snow=snow, forest=sea, pressed=pressed)


def make_rocks(near, rng):
    """Ein paar Steine unter dem Kliff. Die Eisblöcke baut das Spiel selbst."""
    d = land(near["x"], near["z"])
    beach = np.argwhere((d > 2) & (d < 26) & (np.maximum(np.abs(near["x"]), np.abs(near["z"])) < 980))
    rows = [(near["x"][r, c], near["z"][r, c], 0.35 + 1.3 * rng.random() ** 3) for r, c in beach[rng.integers(0, len(beach), 150)]]
    rows = np.array(sorted(rows, key=lambda q: -q[2]))
    y = sample(near["h"], HALF, CELL, rows[:, 0], rows[:, 1]) - 0.14 * rows[:, 2]
    data = np.stack([rows[:, 0], y, rows[:, 1], rows[:, 2], rng.uniform(0, 6.28, len(rows)), rng.integers(0, 2, len(rows))], 1)
    return (np.round(data * 64.0) / 64.0).astype("<f4")


def ice_blocks(near, rng):
    """Schollen auf den Pressrücken: x, z, Größe, Drehung, Neigung."""
    found = np.argwhere((near["pressed"] > 0.55) & (np.maximum(np.abs(near["x"]), np.abs(near["z"])) < 990))
    picked = found[rng.choice(len(found), min(len(found), 900), replace=False)]
    return [[round(float(near["x"][r, c] + rng.uniform(-1, 1)), 1), round(float(near["z"][r, c] + rng.uniform(-1, 1)), 1), round(float(rng.uniform(0.7, 2.3)), 2),
             round(float(rng.uniform(0, 6.28)), 2), round(float(rng.uniform(0.1, 1.0)), 2)] for r, c in picked]


def main():
    os.makedirs(m.OUT, exist_ok=True)
    rng = np.random.default_rng(SEED + 2)
    far16 = np.round(build_far() * 32.0) / 32.0
    near = build_near(far16)
    places = [
        dict(name="Eisstraße", x=-250.0, z=640.0, radius=60.0),
        dict(name="Pauline Cove", x=150.0, z=170.0, radius=120.0),
        dict(name="Tundrahöhe", x=-560.0, z=-560.0, radius=70.0),
        dict(name="Pressrücken", x=330.0, z=660.0, radius=70.0),
        dict(name="Die offene Rinne", x=660.0, z=420.0, radius=65.0),
    ]
    top = np.where((near["x"] > -900) & (near["x"] < -250) & (near["z"] > -900) & (near["z"] < -250), near["h"], 0)
    r, c = np.unravel_index(np.argmax(top), top.shape)
    places[2].update(x=float(near["x"][r, c]), z=float(near["z"][r, c]))
    fx, fz = grid(FAR_HALF, FAR_CELL)
    fnx, fny, fnz = gradients(far16, FAR_CELL)
    far_rock = 1.0 - step(0.66, 0.84, fny)
    _, fd, shore = big(fx, fz)
    far_ice = ((fd < 0) & (shore < 0)).astype(float)
    rocks = make_rocks(near, rng)
    k = slice(None, None, FAR_STEP)
    save("height.z", near["h"].astype("<f4"))
    save("far_height.z", far16[k, k].astype("<f4"))
    save("ground.z", rgba(near["gravel"], near["rock"], near["earth"], near["snow"] / SNOW_MAX))
    save("relief.z", rgba(m.pack_normal(near["n"][0]), m.pack_normal(near["n"][2]), near["forest"], near["water"] / DEPTH_MAX))
    save("far_relief.z", rgba(m.pack_normal(fnx[k, k]), m.pack_normal(fnz[k, k]), far_ice[k, k], far_rock[k, k]))
    save("rocks.z", rocks)
    # Ein einzelner Baum weit außerhalb, damit das Format gleich bleibt.
    save("trees.z", np.array([[2290.0, -60.0, 2290.0, 0.1, 0.0, 2.0]], "<f4"))
    files = {n: os.path.getsize(os.path.join(m.OUT, n)) for n in ("height.z", "far_height.z", "ground.z", "relief.z", "far_relief.z", "trees.z", "rocks.z")}
    stamp = 0
    for name in files:
        stamp = zlib.crc32(open(os.path.join(m.OUT, name), "rb").read(), stamp)
    lead = np.stack([LEAD[:, 0], LEAD[:, 1], np.full(len(LEAD), -0.28)], 1)
    info = dict(inner_trees=0, files=files, stamp="%08x" % stamp,
                places=[{q: (round(v, 1) if isinstance(v, float) else v) for q, v in p.items()} for p in places],
                waters=[m.water_rows(lead, 4, 24.0, 0, 0)], streets=[], ice=ice_blocks(near, rng))
    with open(os.path.join(m.OUT, "region.json"), "w") as f:
        json.dump(info, f, ensure_ascii=False, separators=(",", ":"))
    h = near["h"]
    print("Höhen", h.min(), h.max(), "fern", far16.min(), far16.max(), "Land", float((near["forest"] < 0.5).mean()), "Schollen", len(info["ice"]))
    for p in places:
        r, c = int((p["z"] + HALF) / CELL), int((p["x"] + HALF) / CELL)
        print(p["name"], round(p["x"]), round(p["z"]), "Höhe", round(float(h[r, c]), 1), "Wasser", float(near["water"][r, c]))
    if len(sys.argv) > 2:
        near["rock"] = np.maximum(near["rock"], 0)
        m.preview(sys.argv[2], near, far16, np.zeros((0, 6)) + 0.0, places)


main()
