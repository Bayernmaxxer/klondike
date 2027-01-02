"""Ebnet in der fertigen Hauptregion Bauplätze ein und rodet sie. Der Rest der Landschaft bleibt Punkt für Punkt gleich.

Aufruf: python clear_ground.py <datenordner>   (nach make_region.py; mehrfaches Ausführen ändert nichts mehr)
"""
import json
import sys
import zlib

import numpy as np

DATA = sys.argv[1]
HALF, CELL, SIDE = 1024.0, 2.0, 1025
# Name, Mitte, ebener Radius, Radius für den Ortsnamen, festgetretene Flächen (x, z, Breite, Tiefe, Schnee)
SITES = [
    ("Fort Halloran", -396.0, 618.0, 58.0, 62.0, [(-417, 606, 48, 24, 0.03), (-366, 614, 54, 8, 0.05)]),
    ("Camp Garrett", 470.0, -760.0, 54.0, 60.0, [(446, -772, 52, 24, 0.03), (478, -744, 76, 8, 0.05)]),
    ("Winterlager am Steinbach", -318.0, -598.0, 30.0, 36.0, [(-334, -603, 32, 9, 0.05)]),
]
# Kleine Lichtungen in der Wildnis: Kennung, Mitte, Radius, einebnen. Die Kennungen merkt sich region.json in "cleared".
WILD = [
    ("ghost", -784, -612, 21, True), ("chapel", 688, 636, 13, True), ("table", 292, -584, 11, True),
    ("tilda", -648, -4, 12, True), ("amos", 708, -460, 12, True), ("wirth", 896, 12, 11, True),
    ("favre", -174, 444, 10, True), ("ned", 820, -908, 9, True), ("ada", -800, 814, 13, True),
    ("piano", -652, 308, 6, True), ("sawpit", -936, 268, 10, True), ("cannon", 688, -588, 7, True),
    ("lookout", 172, -760, 7, True), ("wreck", 256, -284, 7, True), ("whiskey", -436, 356, 6, True),
    ("survey", 924, 424, 8, True), ("hunters", -912, -144, 8, True), ("claim13", 274, -188, 7, True),
    ("stable", 880, 816, 8, True), ("chimney", -428, -404, 7, True), ("dog", -904, 640, 5, True),
    ("canoe", 236, 448, 6, True), ("laundry", 268, 208, 6, True), ("dinner", -240, 60, 5, True),
    ("hope", -538, -802, 9, False), ("widow", 926, -466, 9, False), ("twelve", 514, 248, 9, False),
]


def read(name, kind, shape):
    return np.frombuffer(zlib.decompress(open(f"{DATA}/{name}", "rb").read()), kind).reshape(shape).copy()


def write(name, array):
    open(f"{DATA}/{name}", "wb").write(zlib.compress(array.tobytes(), 9))


def smooth(a, b, v):
    t = np.clip((v - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def height_at(h, x, z):
    c, r = (x + HALF) / CELL, (z + HALF) / CELL
    i, j = np.clip(c.astype(int), 0, SIDE - 2), np.clip(r.astype(int), 0, SIDE - 2)
    u, v = c - i, r - j
    return (h[j, i] * (1 - u) + h[j, i + 1] * u) * (1 - v) + (h[j + 1, i] * (1 - u) + h[j + 1, i + 1] * u) * v


height = read("height.z", "<f4", (SIDE, SIDE))
ground = read("ground.z", "u1", (SIDE, SIDE, 4))
relief = read("relief.z", "u1", (SIDE, SIDE, 4))
trees = read("trees.z", "<f4", (-1, 6))
rocks = read("rocks.z", "<f4", (-1, 6))
info = json.load(open(f"{DATA}/region.json"))
done = {p["name"] for p in info["places"]}
SITES = [site for site in SITES if site[0] not in done]
WILD = [site for site in WILD if site[0] not in info.get("cleared", [])]
if not SITES and not WILD:
    sys.exit("Alle Plätze sind schon eingeebnet.")
axis = np.arange(SIDE) * CELL - HALF
gx, gz = np.meshgrid(axis, axis)
old = height.copy()
for name, x, z, flat, radius, treads in SITES:
    d = np.hypot(gx - x, gz - z)
    edge = flat + 46.0
    assert relief[..., 3][d < edge].max() == 0, f"{name}: Wasser im Weg"
    level = float(height[d < flat].mean())
    blend = smooth(flat, edge, d)
    height = (level + (height - level) * blend).astype("<f4")
    bare = d < flat + 4.0
    ground[..., 0][bare] = 0
    ground[..., 1][bare] = 0
    relief[..., 2] = np.round(relief[..., 2] * smooth(flat, flat + 14.0, d)).astype("u1")
    info["places"] = [p for p in info["places"] if p["name"] != name] + [{"name": name, "x": x, "z": z, "radius": radius}]
    for tx, tz, w, deep, snow in treads:
        entry = {"x": tx, "z": tz, "width": w, "depth": deep, "snow": snow}
        if entry not in info["streets"]:
            info["streets"].append(entry)
for name, x, z, flat, level_it in WILD:
    d = np.hypot(gx - x, gz - z)
    if level_it:
        edge = flat + 14.0
        assert relief[..., 3][d < edge].max() == 0, f"{name}: Wasser im Weg"
        level = float(height[d < flat].mean())
        height = (level + (height - level) * smooth(flat, edge, d)).astype("<f4")
        relief[..., 2] = np.round(relief[..., 2] * smooth(flat, flat + 8.0, d)).astype("u1")
    bare = d < flat + 2.0
    ground[..., 0][bare] = 0
    ground[..., 1][bare] = 0
    info.setdefault("cleared", []).append(name)
height = np.round(height * 128.0) / 128.0
changed = np.abs(height - old) > 0.004
dz, dx = np.gradient(height.astype(float), CELL)
inv = 1.0 / np.sqrt(dx * dx + dz * dz + 1.0)
near = changed | np.roll(changed, 1, 0) | np.roll(changed, -1, 0) | np.roll(changed, 1, 1) | np.roll(changed, -1, 1)
for channel, n in ((0, -dx * inv), (1, -dz * inv)):
    packed = np.round((np.sign(n) * np.sqrt(np.abs(n)) * 0.5 + 0.5) * 255).astype("u1")
    relief[..., channel][near] = packed[near]


def settle(rows, room, inner=None):
    """Entfernt Bäume oder Felsen auf den Plätzen und setzt die am Rand auf die neue Höhe."""
    keep = np.ones(len(rows), bool)
    for _name, x, z, flat, *_rest in SITES + WILD:
        keep &= np.hypot(rows[:, 0] - x, rows[:, 2] - z) > flat + room
    inside = np.maximum(np.abs(rows[:, 0]), np.abs(rows[:, 2])) < HALF - 3
    rows[inside, 1] += (height_at(height, rows[inside, 0], rows[inside, 2]) - height_at(old, rows[inside, 0], rows[inside, 2])).astype("<f4")
    left = int(keep[:inner].sum()) if inner else 0
    return (np.round(rows[keep] * 64.0) / 64.0).astype("<f4"), left


trees, info["inner_trees"] = settle(trees, 3.0, info["inner_trees"])
rocks, _ = settle(rocks, 2.0)
write("height.z", height.astype("<f4"))
write("ground.z", ground)
write("relief.z", relief)
write("trees.z", trees)
write("rocks.z", rocks)
json.dump(info, open(f"{DATA}/region.json", "w"), ensure_ascii=False, separators=(",", ":"))
print("geändert:", int(changed.sum()), "Punkte, größte Änderung %.1f m" % np.abs(height - old).max(), "Bäume:", info["inner_trees"])
