"""Baut Tiere aus Kugelketten, die zu einer weichen Haut verschmelzen (eigene Arbeit).

Aufruf: python make_animals.py <zielordner> <art> [vorschau.png]   Arten: horse, caribou, wolf, hare, dog
Achsen: y oben, das Tier blickt nach +z, Längen in Metern. Die Gelenke bewegt actors/animals/animal_model.gd.
"""
import math
import os
import sys

import bpy
import numpy as np

OUT, KIND = sys.argv[1:3]
PREVIEW = sys.argv[3] if len(sys.argv) > 3 else None
os.makedirs(OUT, exist_ok=True)

# Kette: Punkte (x, y, z, Radius, Breite). Breite staucht die Kugel seitlich.
SPECIES = {
    "horse": {
        "voxel": 0.022, "tris": 5200,
        "body": [(0, 1.20, 0.55, 0.30, 0.80), (0, 1.16, 0.30, 0.335, 0.84), (0, 1.13, 0.0, 0.335, 0.92), (0, 1.17, -0.30, 0.33, 0.90), (0, 1.22, -0.55, 0.315, 0.86), (0, 1.20, -0.72, 0.22, 0.85)],
        "neck": [(0, 1.30, 0.62, 0.25, 0.62), (0, 1.55, 0.80, 0.20, 0.55), (0, 1.80, 0.98, 0.145, 0.58)],
        "head": [(0, 1.93, 1.08, 0.125, 0.72), (0, 1.86, 1.20, 0.115, 0.70), (0, 1.74, 1.34, 0.080, 0.78), (0, 1.63, 1.45, 0.068, 0.85)],
        "ears": [(0.052, 2.00, 1.03), (0.066, 2.14, 1.04), 0.032],
        "front": [(0.13, 1.08, 0.52, 0.16, 0.7), (0.15, 0.62, 0.50, 0.066, 0.9), (0.15, 0.20, 0.47, 0.045, 1.0), (0.15, 0.045, 0.52, 0.062, 1.0)],
        "hind": [(0.13, 1.14, -0.56, 0.24, 0.62), (0.16, 0.84, -0.48, 0.135, 0.75), (0.15, 0.56, -0.72, 0.062, 0.8), (0.15, 0.20, -0.66, 0.047, 1.0), (0.15, 0.045, -0.60, 0.062, 1.0)],
        "tail": [(0, 1.40, -0.84, 0.05, 1.0), (0, 1.15, -1.00, 0.075, 0.8), (0, 0.75, -1.02, 0.07, 0.8), (0, 0.55, -1.00, 0.03, 0.8)],
        "eye": (0.080, 1.90, 1.17, 0.018)},
    "caribou": {
        "voxel": 0.018, "tris": 4200,
        "body": [(0, 0.95, 0.42, 0.25, 0.78), (0, 0.92, 0.20, 0.265, 0.82), (0, 0.91, -0.05, 0.255, 0.90), (0, 0.95, -0.30, 0.25, 0.86), (0, 0.98, -0.48, 0.215, 0.82)],
        "neck": [(0, 1.02, 0.52, 0.19, 0.66), (0, 1.14, 0.72, 0.155, 0.70), (0, 1.27, 0.88, 0.115, 0.75)],
        "head": [(0, 1.36, 0.97, 0.095, 0.80), (0, 1.32, 1.07, 0.085, 0.80), (0, 1.25, 1.20, 0.060, 0.85), (0, 1.20, 1.28, 0.052, 0.95)],
        "ears": [(0.07, 1.42, 0.93), (0.15, 1.47, 0.90), 0.028],
        "front": [(0.10, 0.86, 0.40, 0.125, 0.7), (0.115, 0.48, 0.40, 0.046, 0.9), (0.115, 0.16, 0.37, 0.032, 1.0), (0.115, 0.035, 0.41, 0.048, 1.0)],
        "hind": [(0.10, 0.92, -0.44, 0.18, 0.62), (0.12, 0.68, -0.38, 0.095, 0.75), (0.115, 0.46, -0.58, 0.045, 0.8), (0.115, 0.16, -0.53, 0.033, 1.0), (0.115, 0.035, -0.49, 0.048, 1.0)],
        "tail": [(0, 1.08, -0.66, 0.045, 1.0), (0, 0.98, -0.72, 0.035, 0.8)],
        "eye": (0.066, 1.355, 1.04, 0.014)},
    "wolf": {
        "voxel": 0.013, "tris": 3600,
        "body": [(0, 0.60, 0.30, 0.165, 0.80), (0, 0.585, 0.14, 0.17, 0.82), (0, 0.58, -0.05, 0.150, 0.86), (0, 0.60, -0.22, 0.140, 0.86), (0, 0.61, -0.35, 0.135, 0.84)],
        "neck": [(0, 0.65, 0.35, 0.165, 0.88), (0, 0.72, 0.46, 0.145, 0.95)],
        "head": [(0, 0.80, 0.55, 0.102, 1.08), (0, 0.79, 0.61, 0.086, 1.0), (0, 0.755, 0.69, 0.048, 0.85), (0, 0.748, 0.755, 0.036, 0.85)],
        "ears": [(0.060, 0.855, 0.55), (0.074, 0.975, 0.545), 0.034],
        "front": [(0.075, 0.54, 0.29, 0.085, 0.7), (0.080, 0.30, 0.28, 0.034, 0.9), (0.080, 0.09, 0.27, 0.025, 1.0), (0.080, 0.022, 0.30, 0.032, 1.0)],
        "hind": [(0.070, 0.57, -0.32, 0.110, 0.65), (0.085, 0.42, -0.27, 0.062, 0.75), (0.080, 0.25, -0.42, 0.029, 0.8), (0.080, 0.08, -0.38, 0.025, 1.0), (0.080, 0.022, -0.35, 0.032, 1.0)],
        "tail": [(0, 0.63, -0.46, 0.036, 1.0), (0, 0.50, -0.58, 0.055, 0.9), (0, 0.34, -0.64, 0.045, 0.9), (0, 0.25, -0.66, 0.018, 0.9)],
        "eye": (0.050, 0.815, 0.655, 0.010)},
    "dog": {
        "voxel": 0.013, "tris": 2600,
        "body": [(0, 0.52, 0.27, 0.165, 0.86), (0, 0.505, 0.12, 0.17, 0.90), (0, 0.50, -0.05, 0.155, 0.92), (0, 0.52, -0.20, 0.145, 0.92), (0, 0.53, -0.31, 0.135, 0.88)],
        "neck": [(0, 0.58, 0.33, 0.160, 0.92), (0, 0.67, 0.42, 0.140, 0.98)],
        "head": [(0, 0.755, 0.49, 0.100, 1.08), (0, 0.745, 0.55, 0.082, 1.0), (0, 0.715, 0.625, 0.050, 0.90), (0, 0.708, 0.675, 0.040, 0.90)],
        "ears": [(0.056, 0.815, 0.485), (0.066, 0.915, 0.48), 0.030],
        "front": [(0.078, 0.47, 0.26, 0.085, 0.7), (0.084, 0.26, 0.25, 0.036, 0.9), (0.084, 0.08, 0.24, 0.028, 1.0), (0.084, 0.022, 0.265, 0.034, 1.0)],
        "hind": [(0.074, 0.49, -0.28, 0.108, 0.68), (0.088, 0.36, -0.24, 0.062, 0.78), (0.084, 0.215, -0.37, 0.031, 0.85), (0.084, 0.075, -0.33, 0.027, 1.0), (0.084, 0.022, -0.305, 0.034, 1.0)],
        "tail": [(0, 0.60, -0.40, 0.036, 1.0), (0, 0.72, -0.47, 0.058, 0.95), (0, 0.83, -0.43, 0.066, 0.95), (0, 0.85, -0.33, 0.045, 0.95), (0, 0.80, -0.27, 0.020, 0.95)],
        "eye": (0.049, 0.768, 0.592, 0.010)},
    "hare": {
        "voxel": 0.0075, "tris": 1500,
        "body": [(0, 0.165, 0.07, 0.066, 0.85), (0, 0.175, 0.0, 0.080, 0.88), (0, 0.165, -0.08, 0.086, 0.90), (0, 0.145, -0.13, 0.066, 0.95)],
        "neck": [(0, 0.20, 0.09, 0.052, 0.85), (0, 0.235, 0.125, 0.043, 0.9)],
        "head": [(0, 0.262, 0.145, 0.044, 0.9), (0, 0.252, 0.178, 0.034, 0.9), (0, 0.242, 0.200, 0.023, 0.95)],
        "ears": [(0.018, 0.280, 0.135), (0.028, 0.385, 0.095), 0.014],
        "front": [(0.034, 0.135, 0.075, 0.032, 0.7), (0.036, 0.075, 0.075, 0.015, 0.9), (0.036, 0.03, 0.085, 0.012, 1.0), (0.036, 0.010, 0.100, 0.014, 1.0)],
        "hind": [(0.045, 0.130, -0.09, 0.056, 0.7), (0.055, 0.085, -0.05, 0.034, 0.8), (0.052, 0.040, -0.125, 0.018, 0.9), (0.052, 0.018, -0.075, 0.016, 1.0), (0.052, 0.012, -0.03, 0.015, 1.0)],
        "tail": [(0, 0.17, -0.185, 0.024, 1.0), (0, 0.18, -0.20, 0.020, 1.0)],
        "eye": (0.034, 0.268, 0.160, 0.0065)},
}
D = SPECIES[KIND]
bpy.ops.wm.read_factory_settings(use_empty=True)


def b(p):
    return (p[0], -p[2], p[1])


def chain(points, step=0.35):
    """Kugeln entlang der Kette, dicht genug für eine glatte Haut."""
    result = []
    for a, c in zip(points, points[1:]):
        a, c = np.array(a, float), np.array(c, float)
        n = max(2, int(np.linalg.norm(c[:3] - a[:3]) / (min(a[3], c[3]) * step)))
        result += [a + (c - a) * i / n for i in range(n)]
    return result + [np.array(points[-1], float)]


def mirrored(points):
    return [(-p[0],) + tuple(p[1:]) for p in points]


balls = chain(D["body"]) + chain(D["body"][:1] + D["neck"]) + chain(D["neck"][-1:] + D["head"]) + chain(D["body"][-1:] + D["tail"][:1]) + chain(D["tail"])
for part in ("front", "hind"):
    balls += chain(D[part]) + chain(mirrored(D[part]))
bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=2, radius=1)
unit = bpy.context.object
co = np.array([v.co[:] for v in unit.data.vertices])
tri = [list(p.vertices) for p in unit.data.polygons]
bpy.data.objects.remove(unit)
verts, faces = [], []
for x, y, z, r, w in balls:
    start = len(verts)
    verts += (co * [r * w, r, r] + [x, -z, y]).tolist()
    faces += [[i + start for i in f] for f in tri]
mesh = bpy.data.meshes.new("Body")
mesh.from_pydata(verts, [], faces)
body = bpy.data.objects.new("Body", mesh)
bpy.context.collection.objects.link(body)
bpy.context.view_layer.objects.active = body
for kind, setup in (("REMESH", {"mode": "VOXEL", "voxel_size": D["voxel"]}), ("SMOOTH", {"factor": 0.5, "iterations": 7})):
    mod = body.modifiers.new(kind, kind)
    for key, value in setup.items():
        setattr(mod, key, value)
    bpy.ops.object.modifier_apply(modifier=mod.name)
count = sum(len(p.vertices) - 2 for p in body.data.polygons)
mod = body.modifiers.new("D", "DECIMATE")
mod.ratio = min(1.0, D["tris"] / count)
bpy.ops.object.modifier_apply(modifier="D")


def noise(p):
    return math.sin(p[0] * 23 + p[2] * 11) * math.sin(p[1] * 19 - p[2] * 7)


def paint(p):
    """Fellfarbe an einem Punkt (linear)."""
    x, y, z = p
    n = 1 + 0.10 * noise(p)
    top = D["body"][1][1]
    if KIND == "horse":
        c = np.array([0.125, 0.066, 0.036])
        dark = np.clip((0.60 - y) / 0.25, 0, 1) if z < 1.0 else np.clip((1.75 - y) / 0.15, 0, 1) * 0.8
        dark = max(dark, 1.0 if z < -0.86 else 0.0)
        c = c * (1 - 0.85 * dark)
        if z > 1.05 and abs(x) < 0.035 and y > 1.72:
            c = np.array([0.55, 0.50, 0.45])
        if y < 0.10:
            c = np.array([0.03, 0.025, 0.02])
    elif KIND == "caribou":
        c = np.array([0.175, 0.130, 0.095])
        white = np.clip((z - 0.45) / 0.15, 0, 1) * np.clip((1.30 - z * 0.12 - 0.02 - y + 0.12) / 0.1, 0, 1) if z < 0.95 else 0.0
        c = c * (1 - white) + np.array([0.42, 0.38, 0.33]) * white
        if z < -0.60 or y < 0.07:
            c = np.array([0.45, 0.42, 0.38]) if z < -0.6 else np.array([0.03, 0.03, 0.03])
        if y < 0.6 and y >= 0.07:
            c = c * 0.6
    elif KIND == "wolf":
        c = np.array([0.17, 0.155, 0.135])
        back = np.clip((y - top - 0.03) / 0.12, 0, 1)
        c = c * (1 - 0.65 * back)
        pale = np.clip((top - 0.05 - y) / 0.12, 0, 1)
        c = c * (1 - 0.6 * pale) + np.array([0.42, 0.39, 0.34]) * 0.6 * pale
        muzzle = np.clip((z - 0.58) / 0.08, 0, 1) * np.clip((0.775 - y) / 0.03, 0, 1)
        c = c * (1 - muzzle) + np.array([0.42, 0.39, 0.35]) * muzzle
        if z > 0.775:
            c = np.array([0.01, 0.01, 0.01])
    elif KIND == "dog":
        # Dunkler Rücken, helle Beine, helle Maske mit dunklem Streifen auf der Stirn
        c = np.array([0.16, 0.15, 0.14])
        pale = np.clip((top - 0.02 - y) / 0.10, 0, 1)
        if z > 0.42:
            pale = max(pale, np.clip((z - 0.52) / 0.04, 0, 1) * np.clip((abs(x) - 0.012) / 0.012, 0, 1), np.clip((0.735 - y) / 0.03, 0, 1))
        if z < -0.36 and y > 0.74:
            pale = 0.6
        c = c * (1 - pale) + np.array([0.52, 0.50, 0.47]) * pale
        if z > 0.695:
            c = np.array([0.01, 0.01, 0.01])
    else:
        c = np.array([0.66, 0.67, 0.70])
        if z > 0.215:
            c = np.array([0.25, 0.16, 0.14])
    return np.clip(c * n, 0, 1)


def add_piece(name, points, polys, color, bone):
    m = bpy.data.meshes.new(name)
    m.from_pydata([b(p) for p in points], [], polys)
    o = bpy.data.objects.new(name, m)
    bpy.context.collection.objects.link(o)
    a = m.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
    for i in range(len(points)):
        a.data[i].color = (*color, 1)
    o["bone"] = bone
    return o


def tube(points, sides=6):
    """Röhre durch Punkte (x, y, z, Radius)."""
    v, f = [], []
    pts = [np.array(p[:3], float) for p in points]
    for i, p in enumerate(pts):
        d = pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]
        d /= np.linalg.norm(d)
        s = np.cross(d, [0.3, 0.1, 0.9])
        s /= np.linalg.norm(s)
        u = np.cross(s, d)
        for k in range(sides):
            a = 2 * math.pi * k / sides
            v.append((p + (s * math.cos(a) + u * math.sin(a)) * points[i][3]).tolist())
    for i in range(len(pts) - 1):
        for k in range(sides):
            n = (k + 1) % sides
            f.append([i * sides + k, i * sides + n, (i + 1) * sides + n, (i + 1) * sides + k])
    return v, f


pieces = []
low, high, r = D["ears"]
for s in (-1, 1):
    a, c = np.array([low[0] * s, low[1], low[2]]), np.array([high[0] * s, high[1], high[2]])
    mid = a * 0.45 + c * 0.55
    v, f = tube([(*a, r), (*mid, r * 1.05), (*c, r * 0.12)], 7)
    pieces.append(add_piece("Ear", v, f, tuple(paint(D["head"][0][:3]) * 0.75), "Head"))
    ex, ey, ez, er = D["eye"]
    v, f = [], []
    for q in range(len(co)):
        v.append((np.array([ex * s, ey, ez]) + co[q][[0, 2, 1]] * er).tolist())
    pieces.append(add_piece("Eye", v, [list(reversed(t)) for t in tri], (0.012, 0.008, 0.006), "Head"))
if KIND == "horse":
    # Mähne und Schopf aus schmalen Blättern
    mane = [(0, 2.05, 1.03), (0, 2.02, 0.93), (0, 1.88, 0.80), (0, 1.70, 0.66), (0, 1.55, 0.50)]
    for i in range(26):
        t = i / 25 * (len(mane) - 1)
        k = min(int(t), len(mane) - 2)
        p = np.array(mane[k]) + (np.array(mane[k + 1]) - np.array(mane[k])) * (t - k)
        drop = 0.24 + 0.05 * math.sin(i * 2.3)
        w = 0.045
        side = 0.085 + 0.02 * math.sin(i * 1.7)
        v = [p + [0.0, 0.02, w], p + [0.0, 0.02, -w], p + [side, -drop * 0.5, -w], p + [side, -drop * 0.5, w], p + [side * 1.25, -drop, -w * 0.3], p + [side * 1.25, -drop, w * 0.3]]
        pieces.append(add_piece("Mane", [q.tolist() for q in v], [[0, 1, 2, 3], [3, 2, 4, 5]], (0.012, 0.009, 0.007), "Head" if i < 4 else "Neck"))
    # Sattel, Decke, Gurt und Zaumzeug
    def arc(z, rx, top, low, n=9):
        return [(rx * math.sin(a), low + (top - low) * math.cos(a), z) for a in np.linspace(-math.pi / 2, math.pi / 2, n)]
    def cloth(rows, color, bone="Body"):
        v = [q for row in rows for q in row]
        n = len(rows[0])
        f = [[r * n + c, r * n + c + 1, (r + 1) * n + c + 1, (r + 1) * n + c] for r in range(len(rows) - 1) for c in range(n - 1)]
        pieces.append(add_piece("Tack", v, f, color, bone))
    cloth([arc(z, 0.345, 1.515, 1.10) for z in (0.30, 0.12, -0.10, -0.30)], (0.20, 0.035, 0.028))
    cloth([arc(z, 0.30, y, 1.20) for z, y in ((0.24, 1.67), (0.20, 1.60), (0.05, 1.555), (-0.12, 1.57), (-0.22, 1.66), (-0.26, 1.67))], (0.10, 0.045, 0.02))
    v, f = tube([(0.0, 1.62, 0.20, 0.03), (0, 1.72, 0.23, 0.022), (0, 1.75, 0.24, 0.03)], 7)
    pieces.append(add_piece("Tack", v, f, (0.10, 0.045, 0.02), "Body"))
    for s in (-1, 1):
        v, f = tube([(0.31 * s, 1.30, 0.04, 0.014), (0.37 * s, 1.0, 0.06, 0.012), (0.37 * s, 0.82, 0.06, 0.012)], 5)
        pieces.append(add_piece("Tack", v, f, (0.07, 0.03, 0.015), "Body"))
        v, f = tube([(0.37 * s, 0.82, 0.13, 0.013), (0.37 * s, 0.76, 0.06, 0.013), (0.37 * s, 0.82, -0.01, 0.013)], 5)
        pieces.append(add_piece("Tack", v, f, (0.16, 0.15, 0.14), "Body"))
        v, f = tube([(0.062 * s, 1.70, 1.37, 0.008), (0.10 * s, 1.72, 1.05, 0.008), (0.13 * s, 1.72, 0.75, 0.008), (0.05 * s, 1.70, 0.36, 0.008)], 4)
        pieces.append(add_piece("Tack", v, f, (0.05, 0.025, 0.012), "Neck"))
    ring = [(0.33 * math.sin(a) * 0.98, 1.13 + 0.365 * math.cos(a), 0.16) for a in np.linspace(0, 2 * math.pi, 20)]
    v, f = tube([(*q, 0.018) for q in ring], 4)
    pieces.append(add_piece("Tack", v, f, (0.07, 0.03, 0.015), "Body"))
    for y, z, rr in ((1.70, 1.38, 0.080), (1.88, 1.17, 0.125)):
        d = np.array([0, -0.62, 0.78])
        u = np.array([0, 0.78, 0.62])
        ring = [(rr * 0.80 * math.cos(a), *(np.array([0, y, z]) + u * rr * 1.02 * math.sin(a))[1:]) for a in np.linspace(0, 2 * math.pi, 15)]
        v, f = tube([(*q, 0.010) for q in ring], 4)
        pieces.append(add_piece("Tack", v, f, (0.05, 0.025, 0.012), "Head"))
if KIND == "dog":
    # Zuggeschirr aus Lederbändern
    for z, y, rx, ry in ((0.30, 0.56, 0.165, 0.19), (-0.02, 0.50, 0.158, 0.172)):
        ring = [(rx * math.sin(a), y + ry * math.cos(a), z + 0.05 * math.cos(a)) for a in np.linspace(0, 2 * math.pi, 15)]
        v, f = tube([(*q, 0.012) for q in ring], 4)
        pieces.append(add_piece("Tack", v, f, (0.16, 0.035, 0.022), "Body"))
    for s in (-1, 1):
        v, f = tube([(0.150 * s, 0.58, 0.31, 0.010), (0.156 * s, 0.53, 0.0, 0.010), (0.140 * s, 0.56, -0.26, 0.010), (0.02 * s, 0.60, -0.50, 0.010)], 4)
        pieces.append(add_piece("Tack", v, f, (0.16, 0.035, 0.022), "Body"))
if KIND == "caribou":
    for s in (-1, 1):
        def m(points):
            return [(p[0] * s, p[1], p[2], p[3]) for p in points]
        for branch in (
                [(0.045, 1.43, 0.95, 0.020), (0.13, 1.60, 0.80, 0.018), (0.27, 1.82, 0.66, 0.016), (0.32, 2.05, 0.74, 0.014), (0.26, 2.24, 0.90, 0.008)],
                [(0.07, 1.47, 0.91, 0.015), (0.10, 1.56, 1.08, 0.012), (0.05, 1.60, 1.20, 0.006)],
                [(0.15, 1.63, 0.78, 0.013), (0.20, 1.74, 0.96, 0.011), (0.16, 1.80, 1.06, 0.005)],
                [(0.31, 1.95, 0.70, 0.012), (0.36, 2.10, 0.60, 0.006)],
                [(0.315, 2.08, 0.76, 0.012), (0.38, 2.24, 0.78, 0.006)]):
            v, f = tube(m(branch), 5)
            pieces.append(add_piece("Antler", v, f, (0.30, 0.21, 0.13), "Head"))

# Gelenke: Name, Elternteil, Anfang, Ende
f, h = D["front"], D["hind"]
JOINTS = [("Body", None, D["body"][2], D["body"][1]), ("Rump", "Body", D["body"][2], D["body"][-1]), ("Neck", "Body", D["neck"][0], D["neck"][-1]), ("Head", "Neck", D["head"][0], D["head"][-1]),
          ("Tail", "Rump", D["tail"][0], D["tail"][-1])]
for side, s in (("L", 1), ("R", -1)):
    def q(p):
        return (p[0] * s,) + tuple(p[1:])
    JOINTS += [("Front1" + side, "Body", q(f[0]), q(f[1])), ("Front2" + side, "Front1" + side, q(f[1]), q(f[2])), ("Front3" + side, "Front2" + side, q(f[2]), q(f[3])),
               ("Hind1" + side, "Rump", q(h[0]), q(h[1])), ("Hind2" + side, "Hind1" + side, q(h[1]), q(h[2])), ("Hind3" + side, "Hind2" + side, q(h[2]), q(h[3])), ("Hind4" + side, "Hind3" + side, q(h[3]), q(h[4]))]

arm = bpy.data.objects.new("Armature", bpy.data.armatures.new("Armature"))
bpy.context.collection.objects.link(arm)
bpy.context.view_layer.objects.active = arm
bpy.ops.object.mode_set(mode="EDIT")
made = {}
for name, parent, a, _ in JOINTS:
    e = arm.data.edit_bones.new(name)
    e.head = b(a)
    e.tail = (e.head[0], e.head[1], e.head[2] + 0.1)
    if parent:
        e.parent = made[parent]
    made[name] = e
bpy.ops.object.mode_set(mode="OBJECT")

points = np.array([v.co[:] for v in body.data.vertices])
points = np.stack([points[:, 0], points[:, 2], -points[:, 1]], 1)
near = []
for name, _, a, c in JOINTS:
    a, c = np.array(a, float), np.array(c, float)
    d = c[:3] - a[:3]
    t = np.clip(((points - a[:3]) @ d) / (d @ d), 0, 1)
    radius = a[3] + (c[3] - a[3]) * t
    near.append(np.maximum(np.linalg.norm(points - (a[:3] + d * t[:, None]), axis=1) - radius * 0.75, 0.001) / (radius + 0.02))
near = np.array(near).T
# Beine gehören nur zu ihrer Seite.
for i, (name, *_rest) in enumerate(JOINTS):
    if name[:-1] in ("Front1", "Front2", "Front3", "Hind1", "Hind2", "Hind3", "Hind4"):
        wrong = points[:, 0] * (1 if name.endswith("L") else -1) < -0.004
        near[wrong, i] = 1e3
weight = (near + 0.08) ** -3.0
keep = np.argsort(-weight, 1)[:, :3]
mask = np.zeros_like(weight)
np.put_along_axis(mask, keep, 1, 1)
weight *= mask
weight /= weight.sum(1)[:, None]
for i, (name, *_rest) in enumerate(JOINTS):
    g = body.vertex_groups.new(name=name)
    for v in np.nonzero(weight[:, i] > 0.02)[0]:
        g.add([int(v)], float(weight[v, i]), "REPLACE")
attr = body.data.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
for i, p in enumerate(points):
    attr.data[i].color = (*paint(p), 1)
for o in pieces:
    o.vertex_groups.new(name=o["bone"]).add(list(range(len(o.data.vertices))), 1.0, "REPLACE")

# Sattelzeug bleibt ein eigenes Teil, alles andere wird eins.
fur = bpy.data.materials.new("Fur")
tack = bpy.data.materials.new("Tack")
for m in (fur, tack):
    m.use_nodes = True
    m.use_backface_culling = False
    vc = m.node_tree.nodes.new("ShaderNodeVertexColor")
    vc.layer_name = "Col"
    m.node_tree.links.new(vc.outputs["Color"], m.node_tree.nodes["Principled BSDF"].inputs["Base Color"])


def join(items, name, mat):
    bpy.ops.object.select_all(action="DESELECT")
    for o in items:
        o.select_set(True)
    bpy.context.view_layer.objects.active = items[0]
    if len(items) > 1:
        bpy.ops.object.join()
    o = items[0]
    o.name = o.data.name = name
    o.data.materials.clear()
    o.data.materials.append(mat)
    layer = o.data.uv_layers.new(name="UVMap")
    for poly in o.data.polygons:
        poly.use_smooth = True
        for loop, v in zip(poly.loop_indices, poly.vertices):
            p = o.data.vertices[v].co
            layer.data[loop].uv = ((p[1] + p[0] * 0.3) * 1.5, p[2] * 1.5)
    o.data.color_attributes.active_color_name = "Col"
    o.data.color_attributes.render_color_index = o.data.color_attributes.find("Col")
    o.parent = arm
    o.modifiers.new("Armature", "ARMATURE").object = arm
    return o


names = [o.name.split(".")[0] for o in pieces]
main = join([body] + [o for o, n in zip(pieces, names) if n != "Tack"], "Hide", fur)
if "Tack" in names:
    join([o for o, n in zip(pieces, names) if n == "Tack"], "Saddle", tack)
main.data.calc_loop_triangles()
print(KIND, "Dreiecke", len(main.data.loop_triangles))
bpy.ops.object.select_all(action="SELECT")
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, KIND + ".glb"), export_format="GLB", export_yup=True, export_animations=False,
                          export_image_format="NONE", export_vertex_color="ACTIVE", export_all_vertex_colors=False)

if PREVIEW:
    from mathutils import Vector
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 10
    scene.cycles.use_denoising = False
    scene.render.resolution_x, scene.render.resolution_y = 640, 520
    world = bpy.data.worlds.new("W")
    scene.world = world
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs[0].default_value = (0.55, 0.62, 0.7, 1)
    sun = bpy.data.objects.new("Sun", bpy.data.lights.new("Sun", "SUN"))
    sun.data.energy = 3
    sun.rotation_euler = (0.9, 0.2, 0.6)
    bpy.context.collection.objects.link(sun)
    cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam"))
    bpy.context.collection.objects.link(cam)
    scene.camera = cam
    size = D["body"][1][1]
    cam.location = (size * 3.0, -size * 1.9, size * 1.35)
    cam.data.lens = 46
    cam.rotation_euler = (Vector((0, -size * 0.1, size * 0.85)) - cam.location).to_track_quat("-Z", "Y").to_euler()
    scene.render.filepath = PREVIEW
    bpy.ops.render.render(write_still=True)
