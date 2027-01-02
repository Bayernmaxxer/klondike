"""Erzeugt die Landschaft der Hauptregion (2 x 2 km) samt Fernbergen.

Aufruf: python make_region.py <Zielordner> [Vorschaubild.png]
Braucht: numpy, numba, scipy, pillow. Gleiche Startzahl ergibt immer die gleiche Welt.

Koordinaten in Metern: x nach Osten, z nach Süden, Ursprung in der Mitte.
"""
import json
import os
import sys
import zlib

import numpy as np
from numba import njit
from scipy.ndimage import gaussian_filter, map_coordinates
from scipy.spatial import cKDTree

OUT = sys.argv[1]
SEED = 1897
HALF, CELL = 1024.0, 2.0                 # begehbares Gebiet
FAR_HALF, FAR_CELL, FAR_STEP = 8192.0, 16.0, 2  # Fernberge, gespeichert mit 32 m
SNOW_MAX, DEPTH_MAX = 0.6, 2.55
RIVER_LEVEL = -16.0


# ---------- Rauschen ----------
@njit(cache=False)
def _hash(ix, iz, seed):
    h = (ix * 374761393 + iz * 668265263 + seed * 1274126177) & 0xFFFFFFFF
    h = ((h ^ (h >> 13)) * 1274126177) & 0xFFFFFFFF
    return (h ^ (h >> 16)) & 0xFFFFFFFF


@njit(cache=False)
def _perlin(xs, zs, seed):
    out = np.empty(xs.size, np.float64)
    for n in range(xs.size):
        x, z = xs[n], zs[n]
        ix, iz = int(np.floor(x)), int(np.floor(z))
        fx, fz = x - ix, z - iz
        u = fx * fx * fx * (fx * (fx * 6 - 15) + 10)
        v = fz * fz * fz * (fz * (fz * 6 - 15) + 10)
        c = np.empty(4)
        for k in range(4):
            dx, dz = k & 1, k >> 1
            a = _hash(ix + dx, iz + dz, seed) / 4294967296.0 * 6.283185307
            c[k] = np.cos(a) * (fx - dx) + np.sin(a) * (fz - dz)
        out[n] = 1.5 * ((c[0] * (1 - u) + c[1] * u) * (1 - v) + (c[2] * (1 - u) + c[3] * u) * v)
    return out


def noise(x, z, wavelength, seed, octaves=1, gain=0.5, ridged=False):
    total, amp, norm = np.zeros(x.shape), 1.0, 0.0
    for o in range(octaves):
        f = 2.03 ** o / wavelength
        n = _perlin((x * f + 17.3 * o).ravel(), (z * f - 9.1 * o).ravel(), SEED + seed * 31 + o).reshape(x.shape)
        total += amp * (1.0 - 2.0 * np.abs(n) if ridged else n)
        norm += amp
        amp *= gain
    return total / norm


def step(a, b, x):
    t = np.clip((x - a) / (b - a), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def lerp(a, b, t):
    return a + (b - a) * t


# ---------- Gewässer ----------
def river_z(x):
    return 905.0 + 26.0 * np.sin(x * 0.0023 + 1.0) + 40.0 * step(900.0, 3000.0, np.abs(x))


def creek_x(z):
    return 70.0 * np.sin(z * 0.0041 + 0.6) + 30.0 * np.sin(z * 0.0135) + 11.0 * np.sin(z * 0.022 + 1.3)


def creek_level(z):
    return RIVER_LEVEL + 0.018 * (905.0 - z)


def make_paths():
    z = np.arange(-930.0, 878.0, 1.0)
    creek = np.stack([creek_x(z), z, np.maximum(creek_level(z), RIVER_LEVEL)], 1)
    join_z = -170.0
    join_x = creek_x(np.array(join_z))
    x = np.arange(930.0, join_x, -1.0)
    s = x - join_x
    fade = step(0.0, 120.0, s)
    tz = join_z - 0.34 * s + fade * (38.0 * np.sin(s * 0.0085) + 13.0 * np.sin(s * 0.027 + 0.7))
    trib = np.stack([x, tz, creek_level(join_z) + 0.030 * s], 1)
    rx = np.arange(-3400.0, 3400.0, 4.0)
    river = np.stack([rx, river_z(rx), np.full(rx.size, RIVER_LEVEL)], 1)
    gx = np.arange(-900.0, creek_x(np.array(330.0)), 1.0)
    gs = creek_x(np.array(330.0)) - gx
    gulch = np.stack([gx, 330.0 - 0.28 * gs + 34.0 * np.sin(gs * 0.0095) * step(0, 120, gs), creek_level(330.0) + 1.4 + 0.055 * gs], 1)
    return creek, trib, river, gulch


CREEK, TRIB, RIVER, GULCH = make_paths()
TOWN = np.array([creek_x(np.array(740.0)) + 205.0, 742.0])


def nearest(path, x, z):
    d, i = cKDTree(path[:, :2]).query(np.stack([x.ravel(), z.ravel()], 1), workers=-1)
    return d.reshape(x.shape), path[i, 2].reshape(x.shape)


# ---------- Erosion ----------
@njit(cache=False)
def rain(h, hold, drops, seed, radius, strength):
    """Regentropfen laufen bergab, nehmen Boden mit und lagern ihn in Senken ab.

    `h` ist in Zellbreiten angegeben, `hold` (0 bis 1) schützt Flächen vor Abtrag.
    """
    np.random.seed(seed)
    n = h.shape[0]
    brush = []
    total = 0.0
    for bz in range(-radius, radius + 1):
        for bx in range(-radius, radius + 1):
            w = radius + 0.5 - np.sqrt(bx * bx + bz * bz)
            if w > 0:
                brush.append((bz, bx, w))
                total += w
    for _ in range(drops):
        x, z = np.random.random() * (n - 3) + 1, np.random.random() * (n - 3) + 1
        dx = dz = soil = 0.0
        speed, water = 1.0, 1.0
        for _life in range(90):
            c, r = int(x), int(z)
            u, v = x - c, z - r
            a, b, d, e = h[r, c], h[r, c + 1], h[r + 1, c], h[r + 1, c + 1]
            gx = (b - a) * (1 - v) + (e - d) * v
            gz = (d - a) * (1 - u) + (e - b) * u
            here = a * (1 - u) * (1 - v) + b * u * (1 - v) + d * (1 - u) * v + e * u * v
            dx = dx * 0.12 - gx * 0.88
            dz = dz * 0.12 - gz * 0.88
            size = np.sqrt(dx * dx + dz * dz)
            if size < 1e-7:
                break
            dx, dz = dx / size, dz / size
            x, z = x + dx, z + dz
            if x < radius + 1 or z < radius + 1 or x >= n - radius - 2 or z >= n - radius - 2:
                break
            c2, r2 = int(x), int(z)
            u2, v2 = x - c2, z - r2
            there = (h[r2, c2] * (1 - u2) + h[r2, c2 + 1] * u2) * (1 - v2) + (h[r2 + 1, c2] * (1 - u2) + h[r2 + 1, c2 + 1] * u2) * v2
            fall = there - here
            capacity = max(-fall, 0.01) * speed * water * strength
            if soil > capacity or fall > 0:
                drop = min(fall, soil) if fall > 0 else (soil - capacity) * 0.25
                soil -= drop
                h[r, c] += drop * (1 - u) * (1 - v)
                h[r, c + 1] += drop * u * (1 - v)
                h[r + 1, c] += drop * (1 - u) * v
                h[r + 1, c + 1] += drop * u * v
            else:
                take = min((capacity - soil) * 0.3, -fall) * (1 - hold[r, c])
                for bz, bx, w in brush:
                    rr, cc = r + bz, c + bx
                    if 0 <= rr < n and 0 <= cc < n:
                        h[rr, cc] -= take * w / total
                soil += take
            speed = np.sqrt(max(0.0, speed * speed - fall * 4.0))
            water *= 0.985
    return h


def grid(half, cell):
    a = np.arange(-half, half + 0.5 * cell, cell)
    return np.meshgrid(a, a)  # x, z; Zeilen laufen nach Süden


def sample(field, half, cell, x, z, order=1):
    return map_coordinates(field, [(z + half) / cell, (x + half) / cell], order=order, mode="nearest")


def gradients(h, cell):
    gz, gx = np.gradient(h, cell)
    inv = 1.0 / np.sqrt(gx * gx + gz * gz + 1.0)
    return -gx * inv, inv, -gz * inv


# ---------- Großform ----------
def build_far():
    x, z = grid(FAR_HALF, FAR_CELL)
    wx = x + 260.0 * noise(x, z, 1500.0, 1, 3)
    wz = z + 260.0 * noise(x, z, 1500.0, 2, 3)
    d_creek, _ = nearest(CREEK, x, z)
    d_trib, _ = nearest(TRIB, x, z)
    d_gulch, _ = nearest(GULCH, x, z)
    d_river, _ = nearest(RIVER, x, z)
    d = np.minimum(np.minimum(d_creek - 34.0, d_trib - 20.0), np.minimum(d_gulch - 12.0, d_river - 75.0))
    d = np.maximum(d, 0.0)
    radius = np.hypot(x, z)
    rise = 1.0 - np.exp(-(d / 270.0) ** 1.35)
    amp = 135.0 * (0.85 + 0.6 * noise(x, z, 900.0, 3, 2))
    far = step(850.0, 3600.0, radius) * step(150.0, 1500.0, d_river)
    amp = amp + far * 760.0 * (0.62 + 0.55 * noise(wx, wz, 3400.0, 4, 4, 0.42, True))
    # Grundhöhe: Mischung der Talhöhen, damit kein Tal über seiner Umgebung schwebt.
    weight, ground = 0.0, 0.0
    for path in (CREEK, TRIB, GULCH, RIVER):
        dist, level = nearest(path, x, z)
        w = 1.0 / (dist + 25.0) ** 2
        weight, ground = weight + w, ground + w * level
    ground = ground / weight
    h = ground + 2.0 + amp * rise + 42.0 * rise * noise(wx, wz, 620.0, 5, 3, 0.4)
    # Gebirgszug auch hinter dem Fluss.
    south = step(300.0, 2600.0, z - river_z(x))
    h += south * 420.0 * (0.6 + 0.5 * noise(wx, wz, 3000.0, 6, 4, 0.42, True))
    # Zuerst grob, dann fein: große Täler und kleine Rinnen.
    calm = 1.0 - step(0.0, 60.0, d)
    before = h.copy()
    half = rain(h[::2, ::2] / 32.0, calm[::2, ::2], 24000, 1, 3, 4.0) * 32.0
    h += sample(half - h[::2, ::2], FAR_HALF, 32.0, x, z, 3)
    h = rain(h / FAR_CELL, calm, 110000, 2, 3, 3.0) * FAR_CELL
    h = np.minimum(h, before + 6.0)  # Täler nicht mit Geröll auffüllen
    h = gaussian_filter(h, 0.7)
    river_bed = RIVER_LEVEL - 2.2
    h = lerp(np.full(h.shape, river_bed), np.maximum(h, RIVER_LEVEL + 1.5), step(34.0, 66.0, d_river))
    return h


# ---------- Begehbares Gebiet ----------
def build_near(far16):
    far32 = far16[::FAR_STEP, ::FAR_STEP]
    x, z = grid(HALF, CELL)
    seam = sample(far32, FAR_HALF, FAR_CELL * FAR_STEP, x, z)
    d_creek, l_creek = nearest(CREEK, x, z)
    d_trib, l_trib = nearest(TRIB, x, z)
    d_gulch, l_gulch = nearest(GULCH, x, z)
    d_river, l_river = nearest(RIVER, x, z)
    away = np.minimum(np.minimum(d_creek, d_trib), np.minimum(d_gulch, d_river))
    hill = step(20.0, 160.0, away)
    h = sample(far16, FAR_HALF, FAR_CELL, x, z, 3)
    h += hill * (10.0 * noise(x, z, 230.0, 11, 3, 0.4) + 5.0 * noise(x, z, 130.0, 12, 2, 0.4, True))
    before = h.copy()
    h = rain(h / CELL, 1.0 - hill, 150000, 3, 4, 2.4) * CELL
    h = np.minimum(h, before + 0.6)
    h = gaussian_filter(h, 1.2)
    low = noise(x, z, 80.0, 13, 2)
    mid = noise(x, z, 17.0, 14, 2)
    # Bauplatz für Dawson: ebene Terrasse über dem Fluss.
    d_town = np.hypot(x - TOWN[0], z - TOWN[1])
    h = lerp(RIVER_LEVEL + 3.4 + 0.35 * low, h, step(150.0, 270.0, d_town))
    shore = RIVER_LEVEL + 1.6 + 0.5 * low
    h = lerp(np.minimum(h, RIVER_LEVEL - 2.4 + 0.2 * mid), np.maximum(h, shore), step(30.0, 47.0, d_river + 5.0 * low))
    # Talböden und Bachbetten.
    for d, level, bed, depth, floor, meadow in (
            (d_gulch, l_gulch, 0.0, 0.0, 9.0, 0.6),
            (d_trib, l_trib, 3.4, 0.65, 17.0, 1.15),
            (d_creek, l_creek, 5.0, 0.85, 34.0, 1.35)):
        plain = level + meadow + 0.75 * low + 0.22 * mid
        flat = lerp(plain, np.maximum(h, level + 0.4), step(floor * 0.55, floor * 2.1, d + 9.0 * low))
        if bed > 0.0:
            bank = step(bed * 0.5, bed * 2.2, d + 1.3 * mid)
            flat = lerp(level - depth + 0.12 * mid, flat, bank)
        shaped = lerp(flat, h, step(floor * 1.6, floor * 3.2, d))
        # An der Mündung schneidet der Bach nur noch ein, der Fluss behält sein Bett.
        h = lerp(np.minimum(h, shaped), shaped, step(44.0, 80.0, d_river))
    # Die Talwiese des einen Bachs darf das Bett des anderen nicht verschütten.
    for d, level, bed, depth in ((d_trib, l_trib, 3.4, 0.65), (d_creek, l_creek, 5.0, 0.85)):
        bank = step(bed * 0.5, bed * 2.2, d + 1.3 * mid)
        h = np.where(bank < 0.999, np.minimum(h, lerp(level - depth + 0.12 * mid, level + 1.2, bank)), h)
    h += 0.10 * noise(x, z, 6.0, 15, 2) * step(8.0, 20.0, away)
    edge = step(4.0, 75.0, HALF - np.maximum(np.abs(x), np.abs(z)))
    h = lerp(seam, h, edge)
    h = np.round(h * 128.0) / 128.0

    nx, ny, nz = gradients(h, CELL)
    water = np.zeros(h.shape)
    for d, level, reach in ((d_creek, l_creek, 9.0), (d_trib, l_trib, 6.5), (d_river, l_river, 56.0)):
        water = np.maximum(water, np.where(d < reach, level - h, 0.0))
    water *= edge > 0.35
    wet = np.minimum(np.minimum(d_creek - 5.0, d_trib - 3.4), d_river - 36.0)
    rock = 1.0 - step(0.66, 0.80, ny + 0.05 * mid)
    gravel = (1.0 - step(1.0, 6.0, wet + 2.6 * mid)) * (1.0 - rock)
    earth = np.maximum(step(0.05, 0.5, mid + 0.5 * low) * 0.8, 1.0 - step(0.82, 0.92, ny))
    earth = earth * (1.0 - gravel) * (1.0 - rock)
    # Schnee: Verwehungen, Senken füllen sich, Grate und Steilhänge sind dünn.
    hollow = np.clip((gaussian_filter(h, 6.0) - h) * 0.5, -0.5, 1.0)
    snow = 0.25 * (1.0 + 0.55 * noise(x, z, 34.0, 16, 2) + 0.8 * hollow)
    snow *= step(0.4, 4.2, wet + 1.6 * mid) * step(0.60, 0.80, ny)
    snow = np.clip(snow, 0.0, SNOW_MAX)
    # Wald: Hänge dicht, Talböden locker, Lichtungen an den besonderen Orten.
    patch = step(-0.30, 0.25, noise(x, z, 210.0, 17, 3))
    forest = patch * lerp(0.22, 1.0, step(8.0, 60.0, np.minimum(np.minimum(d_creek - 12, d_trib - 9), d_gulch)))
    forest *= step(0.62, 0.78, ny) * (1.0 - step(150.0, 215.0, h + 25.0 * low)) * step(5.0, 11.0, wet)
    forest *= step(12.0, 26.0, d_gulch + 8.0 * mid)
    return dict(x=x, z=z, h=h, n=(nx, ny, nz), water=water, rock=rock, gravel=gravel, earth=earth, snow=snow, forest=forest)


def find_places(near):
    """Besondere Orte: feste aus dem Plan, Gipfel und Hochwiese aus dem Gelände."""
    x, z, h, ny = near["x"], near["z"], near["h"], near["n"][1]
    inside = np.maximum(np.abs(x), np.abs(z)) < 800.0
    west = inside & (x < -250.0) & (z < 150.0)
    top = np.argmax(np.where(west, gaussian_filter(h, 4.0), -1e9))
    calm = gaussian_filter(ny, 14.0) - 0.0006 * np.abs(h - 75.0)
    east = inside & (x > 330.0) & (z > 60.0) & (z < 520.0)
    meadow = np.argmax(np.where(east, calm, -1e9))
    def at(i):
        return float(x.ravel()[i]), float(z.ravel()[i])
    j = TRIB[-60]
    e = TRIB[len(TRIB) // 2]
    g = GULCH[len(GULCH) // 2]
    return [
        dict(name="Goldbach", x=float(creek_x(np.array(-40.0)) + 14.0), z=-40.0, radius=60.0, clear=0.0),
        dict(name="Dawson City", x=float(TOWN[0]), z=float(TOWN[1]), radius=150.0, clear=160.0),
        dict(name="Eldorado-Mündung", x=float(j[0]), z=float(j[1] + 16.0), radius=45.0, clear=26.0),
        dict(name="Oberer Eldorado", x=float(e[0]), z=float(e[1] + 13.0), radius=60.0, clear=24.0),
        dict(name="Westschlucht", x=float(g[0]), z=float(g[1]), radius=60.0, clear=12.0),
        dict(name="Aussichtsgipfel", x=at(top)[0], z=at(top)[1], radius=45.0, clear=32.0),
        dict(name="Hochwiese", x=at(meadow)[0], z=at(meadow)[1], radius=70.0, clear=65.0),
        dict(name="Quelle des Goldbachs", x=float(CREEK[40][0] + 12.0), z=float(CREEK[40][1]), radius=45.0, clear=16.0),
    ]


def make_trees(near, far16, far_forest, rng):
    """Bäume je 256-m-Feld und darin je 32-m-Feld sortiert: x, y, z, Größe, Drehung, Art."""
    def scatter(half, cell, chance, inner):
        a = np.arange(-half, half, cell)
        gx, gz = np.meshgrid(a, a)
        gx = (gx + rng.random(gx.shape) * cell).ravel()
        gz = (gz + rng.random(gz.shape) * cell).ravel()
        keep = np.maximum(np.abs(gx), np.abs(gz)) >= inner
        gx, gz = gx[keep], gz[keep]
        keep = rng.random(gx.size) < chance(gx, gz)
        return gx[keep], gz[keep]
    inside = lambda px, pz: 0.46 * sample(near["forest"], HALF, CELL, px, pz)
    x1, z1 = scatter(HALF - 6.0, 5.0, inside, 0.0)
    y1 = sample(near["h"], HALF, CELL, x1, z1)
    f1 = sample(near["forest"], HALF, CELL, x1, z1)
    x2, z2 = scatter(2300.0, 11.0, lambda px, pz: 0.62 * sample(far_forest, FAR_HALF, FAR_CELL, px, pz), HALF)
    y2 = sample(far16[::FAR_STEP, ::FAR_STEP], FAR_HALF, FAR_CELL * FAR_STEP, x2, z2)
    x, z, y = np.r_[x1, x2], np.r_[z1, z2], np.r_[y1, y2]
    f = np.r_[f1, np.ones(x2.size)]
    kind = rng.choice(3, x.size, p=[0.42, 0.36, 0.22])
    kind = np.where((f < 0.4) & (kind == 0), 2, kind)
    kind = np.where((np.arange(x.size) >= x1.size) & (kind == 2), 1, kind)
    size = rng.uniform(0.7, 1.25, x.size)
    # Oben am Berg werden die Bäume kleiner.
    size *= lerp(1.0, 0.6, step(110.0, 200.0, y))
    big = np.floor(z / 256.0) * 1000 + np.floor(x / 256.0)
    small = np.floor(z / 32.0) * 1000 + np.floor(x / 32.0)
    order = np.lexsort((small, big, np.arange(x.size) >= x1.size))
    data = np.stack([x, y - 0.1, z, size, rng.uniform(0, 2 * np.pi, x.size), kind], 1)[order]
    data = np.round(data * 64.0) / 64.0
    return data.astype("<f4"), int(x1.size)


def make_rocks(near, rng):
    """x, y, z, Größe, Drehung, Art. Große Brocken zuerst."""
    rows = []
    for path, count, spread in ((CREEK, 250, 7.0), (TRIB, 130, 5.0), (GULCH, 60, 8.0)):
        for i in rng.integers(20, len(path) - 5, count):
            rows.append((path[i, 0] + rng.normal(0, spread), path[i, 1] + rng.normal(0, spread), 0.35 + 1.9 * rng.random() ** 3))
    steep = np.argwhere((near["rock"] > 0.3) & (np.maximum(np.abs(near["x"]), np.abs(near["z"])) < 980))
    for r, c in steep[rng.integers(0, len(steep), 260)]:
        rows.append((near["x"][r, c], near["z"][r, c], 0.8 + 2.6 * rng.random() ** 2))
    rows = np.array(sorted(rows, key=lambda q: -q[2]))
    y = sample(near["h"], HALF, CELL, rows[:, 0], rows[:, 1]) - 0.14 * rows[:, 2]
    data = np.stack([rows[:, 0], y, rows[:, 1], rows[:, 2], rng.uniform(0, 6.28, len(rows)), rng.integers(0, 2, len(rows))], 1)
    return (np.round(data * 64.0) / 64.0).astype("<f4")


def pack_normal(n):
    # Wurzel-Kodierung: mehr Stufen für flache Hänge, sonst sieht man Streifen im Schnee.
    return np.sign(n) * np.sqrt(np.abs(n)) * 0.5 + 0.5


def rgba(*channels):
    return np.round(np.clip(np.stack(channels, -1), 0.0, 1.0) * 255.0).astype(np.uint8)


def save(name, array):
    raw = array.tobytes()
    packed = zlib.compress(raw, 9)
    with open(os.path.join(OUT, name), "wb") as f:
        f.write(packed)
    print(f"{name}: {len(raw) // 1024} KB -> {len(packed) // 1024} KB")


def water_rows(path, stride, half_width, taper_start, taper_end):
    p = path[::stride]
    n = len(p)
    rows = []
    for i, (x, z, level) in enumerate(p):
        fade = min(1.0, (i + 0.0) / taper_start if taper_start else 1.0, (n - 1 - i) / taper_end if taper_end else 1.0)
        rows.append([round(float(x), 2), round(float(z), 2), round(float(level), 3), round(float(fade), 3)])
    return dict(half_width=half_width, points=rows)


def preview(path, near, far16, trees, places):
    from PIL import Image, ImageDraw
    def shade(h, cell):
        nx, ny, nz = gradients(h, cell)
        return np.clip(0.55 * ny + 0.55 * nx * -0.7 - 0.45 * nz + 0.12, 0, 1)
    s = shade(near["h"], CELL)
    img = np.stack([s * 235, s * 240, s * 250], -1)
    img = lerp(img, np.array([95, 85, 75.0]) * (0.4 + s[..., None]), near["rock"][..., None] * 0.8)
    img = lerp(img, np.array([30, 70, 110.0]), (near["water"] > 0.02)[..., None])
    inside = np.maximum(np.abs(trees[:, 0]), np.abs(trees[:, 2])) < HALF
    ti = ((trees[inside][:, [2, 0]] + HALF) / CELL).astype(int)
    img[ti[:, 0], ti[:, 1]] = [35, 60, 45]
    a = Image.fromarray(img.astype(np.uint8))
    draw = ImageDraw.Draw(a)
    for p in places:
        px, pz, r = (p["x"] + HALF) / CELL, (p["z"] + HALF) / CELL, p["radius"] / CELL
        draw.ellipse([px - r, pz - r, px + r, pz + r], outline=(220, 40, 30), width=2)
        draw.text((px - 30, pz - 5), p["name"], fill=(200, 0, 0))
    b = Image.fromarray((shade(far16, FAR_CELL) * 255).astype(np.uint8)).convert("RGB")
    sheet = Image.new("RGB", (2050, 1025))
    sheet.paste(a, (0, 0))
    sheet.paste(b, (1025, 0))
    sheet.save(path)


def main():
    os.makedirs(OUT, exist_ok=True)
    rng = np.random.default_rng(SEED)
    far16 = np.round(build_far() * 32.0) / 32.0
    near = build_near(far16)
    places = find_places(near)
    for p in places:
        if p["clear"]:
            d = np.hypot(near["x"] - p["x"], near["z"] - p["z"])
            near["forest"] = near["forest"] * step(p["clear"] * 0.8, p["clear"] * 1.25, d)
    fx, fz = grid(FAR_HALF, FAR_CELL)
    fnx, fny, fnz = gradients(far16, FAR_CELL)
    d_river, _ = nearest(RIVER, fx, fz)
    far_rock = 1.0 - step(0.70, 0.84, fny)
    far_forest = step(-0.35, 0.2, noise(fx, fz, 210.0, 17, 3)) * step(0.62, 0.8, fny) * (1.0 - step(150.0, 230.0, far16)) * step(52, 90, d_river)
    trees, inner = make_trees(near, far16, far_forest, rng)
    rocks = make_rocks(near, rng)
    k = slice(None, None, FAR_STEP)
    save("height.z", near["h"].astype("<f4"))
    save("far_height.z", far16[k, k].astype("<f4"))
    save("ground.z", rgba(near["gravel"], near["rock"], near["earth"], near["snow"] / SNOW_MAX))
    save("relief.z", rgba(pack_normal(near["n"][0]), pack_normal(near["n"][2]), near["forest"], near["water"] / DEPTH_MAX))
    save("far_relief.z", rgba(pack_normal(fnx[k, k]), pack_normal(fnz[k, k]), far_forest[k, k], far_rock[k, k]))
    save("trees.z", trees)
    save("rocks.z", rocks)
    info = dict(
        inner_trees=inner,
        places=[{q: (round(v, 1) if isinstance(v, float) else v) for q, v in p.items() if q != "clear"} for p in places],
        waters=[water_rows(CREEK, 3, 9.0, 12, 0), water_rows(TRIB, 3, 6.5, 12, 4), water_rows(RIVER, 2, 56.0, 0, 0)])
    # Straßen von Dawson: festgetretener Schnee, siehe RegionData._tread.
    info["streets"] = [{"x": 92, "z": 734, "width": 122, "depth": 16, "snow": 0.022}, {"x": 143, "z": 690, "width": 8, "depth": 46, "snow": 0.05}, {"x": 96, "z": 732, "width": 84, "depth": 2, "snow": 0.05}, {"x": 96, "z": 750, "width": 84, "depth": 2, "snow": 0.05},
        {"x": 38, "z": 734, "width": 54, "depth": 16, "snow": 0.022}, {"x": 52, "z": 732, "width": 44, "depth": 2, "snow": 0.05}, {"x": 52, "z": 750, "width": 44, "depth": 2, "snow": 0.05}]
    with open(os.path.join(OUT, "region.json"), "w") as f:
        json.dump(info, f, ensure_ascii=False, separators=(",", ":"))
    print("Bäume", len(trees), "davon begehbar", inner, "Felsen", len(rocks))
    print("Höhen", near["h"].min(), near["h"].max(), "fern", far16.min(), far16.max(), "steil (>45 Grad):", float((near["n"][1] < 0.707).mean()))
    for p in places:
        print(p["name"], round(p["x"]), round(p["z"]))
    if len(sys.argv) > 2:
        preview(sys.argv[2], near, far16, trees, places)


if __name__ == "__main__":
    main()
