"""Baut Gebäude, Werkzeuge und Lagerdinge. Holz, Metall und Kleinteile stammen von Poly Haven (CC0).

Aufruf: python make_props.py <polyhaven-ordner> <zielordner> [name,name]   (mit Namen: nur diese Modelle)
Achsen wie in Godot: y nach oben, Vorderseite zeigt nach +z, Längen in Metern.
Die Materialnamen verbindet world/props/prop_materials.gd mit den Shadern.
"""
import math
import os
import random
import sys

import bpy
import numpy as np
from PIL import Image

SRC, OUT = sys.argv[1:3]
ONLY = sys.argv[3].split(",") if len(sys.argv) > 3 else []
os.makedirs(OUT, exist_ok=True)
random.seed(1897)
bpy.ops.wm.read_factory_settings(use_empty=True)

# Größe einer Bildkachel in Metern.
TILE = {"Planks": 1.6, "Grey": 1.5, "Wood": 1.0, "Bark": 0.9, "Metal": 1.2, "Canvas": 0.8, "Snow": 2.0, "Glass": 1.0,
        "Stone": 0.8, "Paint": 1.5, "Rope": 0.2, "Trim": 1.5, "Sign": 1.5, "Embers": 0.6, "Leather": 0.5, "Gravel": 1.2, "Dark": 1.0, "Quartz": 0.5, "Birch": 0.8, "White": 1.5, "Bone": 0.6, "Char": 0.9, "Nugget": 0.3,
        "Cloth#a3262b": 0.8, "Cloth#26345f": 0.8, "Dirt": 1.6, "Driftwood": 0.9, "Hide": 0.8, "Hull": 1.5, "Tar": 0.3}
for source, name, tint in (("weathered_planks", "planks", 1.25), ("wood_planks_grey", "grey", 1.45), ("rough_wood", "wood", 1.0),
                           ("metal_plate_02", "metal", 1.0), ("pine_bark", "bark", 0.8), ("rock_face_03", "stone", 0.9), ("ganges_river_pebbles", "gravel", 1.0)):
    image = Image.open(os.path.join(SRC, source, "diff.jpg")).convert("RGB").resize((512, 512), Image.LANCZOS)
    Image.fromarray(np.clip(np.asarray(image) * tint, 0, 255).astype("uint8")).save(os.path.join(OUT, name + ".jpg"), quality=88)


def rot(axis, angle):
    c, s = math.cos(angle), math.sin(angle)
    return np.array({"x": [[1, 0, 0], [0, c, -s], [0, s, c]], "y": [[c, 0, s], [0, 1, 0], [-s, 0, c]],
                     "z": [[c, -s, 0], [s, c, 0], [0, 0, 1]]}[axis])


class Prop:
    """Sammelt Flächen und schreibt sie als ein Modell mit einem Teil je Material."""

    def __init__(self, name):
        self.name, self.v, self.f, self.uv, self.m, self.smooth, self.mats = name, [], [], [], [], [], []

    def face(self, points, uvs, mat, smooth=False):
        if mat not in self.mats:
            self.mats.append(mat)
        base = len(self.v)
        self.v += [list(p) for p in points]
        self.uv.append(uvs)
        self.f.append(list(range(base, base + len(points))))
        self.m.append(self.mats.index(mat))
        self.smooth.append(smooth)

    def box(self, center, size, mat, turn=None, along=None, faces="xXyYzZ"):
        """along: Achse der Holzfaser (0, 1, 2). Ohne Angabe die längste Seite."""
        center, half = np.array(center, float), np.array(size, float) / 2
        turn = np.eye(3) if turn is None else turn
        along = int(np.argmax(size)) if along is None else along
        shift = np.array([random.random(), random.random()])
        for axis in range(3):
            for sign in (-1, 1):
                if ("xyz", "XYZ")[sign > 0][axis] not in faces:
                    continue
                a, b = [(1, 2), (2, 0), (0, 1)][axis]
                corners = [(-1, -1), (1, -1), (1, 1), (-1, 1)]
                if sign < 0:
                    corners.reverse()
                points, uvs = [], []
                for ca, cb in corners:
                    p = np.zeros(3)
                    p[axis], p[a], p[b] = sign * half[axis], ca * half[a], cb * half[b]
                    grain, cross = (a, b) if a == along else (b, a)
                    points.append(center + turn @ p)
                    uvs.append(np.array([p[cross], p[grain]]) / TILE[mat] + shift)
                self.face(points, uvs, mat)

    def log(self, start, end, radius, mat="Bark", sides=8, cap="Wood", end_radius=None):
        start, end = np.array(start, float), np.array(end, float)
        end_radius = radius if end_radius is None else end_radius
        d = end - start
        length = np.linalg.norm(d)
        d /= length
        side = np.cross(d, [0, 1, 0] if abs(d[1]) < 0.9 else [1, 0, 0])
        side /= np.linalg.norm(side)
        up = np.cross(side, d)
        ring = [(math.cos(2 * math.pi * i / sides), math.sin(2 * math.pi * i / sides)) for i in range(sides + 1)]
        a = [start + (side * c + up * s) * radius for c, s in ring]
        b = [end + (side * c + up * s) * end_radius for c, s in ring]
        shift, around = random.random(), max(1, round(2 * math.pi * radius / TILE[mat] * 1.6))
        for i in range(sides):
            u0, u1 = i / sides * around, (i + 1) / sides * around
            self.face([a[i], a[i + 1], b[i + 1], b[i]],
                      [[u0, shift], [u1, shift], [u1, shift + length / TILE[mat]], [u0, shift + length / TILE[mat]]], mat, True)
        if cap:
            for points, r, flip in ((a, radius, True), (b, end_radius, False)):
                order = list(range(sides))
                if flip:
                    order.reverse()
                self.face([points[i] for i in order], [[0.5 + ring[i][0] * r, 0.5 + ring[i][1] * r] for i in order], cap)

    def sheet(self, rows, mat, smooth=True, both=False):
        """Gitter aus Punktreihen, etwa für Stoff und Blech."""
        rows = [[np.array(p, float) for p in r] for r in rows]
        for r in range(len(rows) - 1):
            for c in range(len(rows[r]) - 1):
                q = [rows[r][c], rows[r][c + 1], rows[r + 1][c + 1], rows[r + 1][c]]
                width = np.linalg.norm(rows[0][-1] - rows[0][0]) or 1.0
                n = len(rows[r]) - 1
                h = sum(np.linalg.norm(rows[k + 1][c] - rows[k][c]) for k in range(r))
                dh = np.linalg.norm(rows[r + 1][c] - rows[r][c])
                uvs = [[c / n * width, h], [(c + 1) / n * width, h], [(c + 1) / n * width, h + dh], [c / n * width, h + dh]]
                self.face(q, [np.array(u) / TILE[mat] for u in uvs], mat, smooth)

    def build(self):
        if ONLY and self.name not in ONLY:
            return
        v = np.array(self.v)
        mesh = bpy.data.meshes.new(self.name)
        mesh.from_pydata(np.stack([v[:, 0], -v[:, 2], v[:, 1]], 1).tolist(), [], self.f)
        for mat in self.mats:
            mesh.materials.append(bpy.data.materials.get(mat) or bpy.data.materials.new(mat))
        layer = mesh.uv_layers.new(name="UVMap")
        for polygon, uvs, mat, smooth in zip(mesh.polygons, self.uv, self.m, self.smooth):
            polygon.material_index, polygon.use_smooth = mat, smooth
            for loop, uv in zip(polygon.loop_indices, uvs):
                layer.data[loop].uv = [float(uv[0]), float(uv[1])]
        obj = bpy.data.objects.new(self.name, mesh)
        bpy.context.collection.objects.link(obj)
        # Gleiche Punkte verbinden, damit runde Teile weich wirken.
        bpy.context.view_layer.objects.active = obj
        obj.select_set(True)
        bpy.ops.object.mode_set(mode="EDIT")
        bpy.ops.mesh.select_all(action="SELECT")
        bpy.ops.mesh.remove_doubles(threshold=0.0005)
        bpy.ops.object.mode_set(mode="OBJECT")
        for edge_poly in mesh.polygons:
            edge_poly.select = False
        export(obj, self.name)


def export(obj, name):
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    triangles = sum(len(p.vertices) - 2 for p in obj.data.polygons)
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, name + ".glb"), export_format="GLB", use_selection=True,
                              export_image_format="NONE", export_animations=False, export_apply=True)
    print(name, triangles, "Dreiecke", os.path.getsize(os.path.join(OUT, name + ".glb")) // 1024, "KB")


def gable_roof(p, half_x, half_z, eave, rise, over, mat="Grey", snow=True):
    """Satteldach, First in z-Richtung."""
    run = half_x + over
    slope = math.atan2(rise, half_x)
    length = run / math.cos(slope)
    drop = eave - math.tan(slope) * over
    for sign in (-1, 1):
        turn = rot("z", -sign * slope)
        mid = [sign * run / 2, drop + math.tan(slope) * run / 2, 0]
        normal = turn @ np.array([0, 1, 0])
        p.box(np.array(mid) + normal * 0.03, [length, 0.06, 2 * (half_z + over)], mat, turn, along=0)
        if snow:
            rows = []
            for i in range(7):
                t = i / 6
                row = []
                for k in range(9):
                    z = (k / 8 * 2 - 1) * (half_z + over + 0.04)
                    edge = min(1, min(t, 1.05 - t) * 7 + 0.15, (1 - abs(k / 8 * 2 - 1)) * 7 + 0.15) if i else 0.1
                    h = 0.07 + 0.15 * edge + 0.02 * math.sin(k * 2.1 + i * 1.7 + sign)
                    along = (0.5 - t) * (length + 0.06) * -1
                    row.append(np.array(mid) + turn @ np.array([-sign * along, h, 0]) + [0, 0, z])
                rows.append(row if sign < 0 else row[::-1])
            p.sheet(rows, "Snow")
            for t_edge in (0, 8):
                for i in range(6):
                    index = t_edge if sign < 0 else 8 - t_edge
                    q = [rows[i][index], rows[i + 1][index]]
                    low = [np.array([x[0], 0, x[2]]) + [0, drop + math.tan(slope) * (run - abs(x[0])) + 0.05, 0] for x in q]
                    face = [q[0], q[1], low[1], low[0]]
                    if t_edge == 8:
                        face.reverse()
                    p.face(face, [[0, 0], [1, 0], [1, 0.1], [0, 0.1]], "Snow")


def log_walls(p, half_x, half_z, height, radius=0.13, door=None, windows=()):
    """Blockwände. door und windows: (Seite, Mitte, Breite, unten, oben), Seite z = vorn."""
    count = int(height / (radius * 1.78))
    step = height / count
    for i in range(count + 1):
        y = radius + i * step
        for sign in (-1, 1):
            for axis in ("z", "x"):
                offset = step / 2 if axis == "x" else 0
                if axis == "x" and i == count:
                    continue
                long, fixed = (half_x, half_z) if axis == "z" else (half_z, half_x)
                spans = [(-long - 0.28, long + 0.28)]
                for side, mid, width, low, high in list(windows) + ([door] if door else []):
                    if side != axis + ("+" if sign > 0 else "-") or not low - radius * 0.5 < y + offset < high + radius * 0.5:
                        continue
                    cut = []
                    for a, b in spans:
                        cut += [(a, min(b, mid - width / 2))] if a < mid - width / 2 else []
                        cut += [(max(a, mid + width / 2), b)] if b > mid + width / 2 else []
                    spans = cut
                for a, b in spans:
                    r = radius * random.uniform(0.95, 1.06)
                    ends = [[a, y + offset, sign * fixed], [b, y + offset, sign * fixed]]
                    if axis == "x":
                        ends = [[sign * fixed, e[1], e[0]] for e in ends]
                    p.log(ends[0], ends[1], r, "Bark", 7, end_radius=r * 0.94)
    # Lehm in den Fugen: glatte Wand hinter den Stämmen.
    return count * step + radius


def opening(p, side, mid, width, low, high, fixed, kind):
    """Rahmen mit Tür oder Fenster in der Vorder- (z) oder Seitenwand (x)."""
    sign = 1 if side[1] == "+" else -1
    turn = {"z+": np.eye(3), "z-": rot("y", math.pi), "x+": rot("y", math.pi / 2), "x-": rot("y", -math.pi / 2)}[side]
    local = {"z": lambda x, y, z: [x, y, sign * fixed + z * sign], "x": lambda x, y, z: [sign * fixed + z * sign, y, x]}[side[0]]

    def b(x, y, z, sx, sy, sz, mat, along=None):
        p.box(local(x, y, z), [sx, sy, sz], mat, turn, along)
    w = 0.12
    b(mid - width / 2 - w / 2 + 0.03, (low + high) / 2, 0.06, w, high - low + 2 * w, 0.24, "Wood")
    b(mid + width / 2 + w / 2 - 0.03, (low + high) / 2, 0.06, w, high - low + 2 * w, 0.24, "Wood")
    b(mid, high + w / 2 - 0.02, 0.07, width + 2 * w, w, 0.26, "Wood")
    if kind == "door":
        b(mid, (low + high) / 2, 0.02, width, high - low, 0.07, "Planks", 1)
        for y in (low + 0.35, high - 0.35):
            b(mid, y, 0.07, width - 0.1, 0.14, 0.04, "Wood")
        b(mid + width / 2 - 0.14, (low + high) / 2, 0.09, 0.03, 0.16, 0.05, "Metal")
    else:
        b(mid, low - w / 2 + 0.02, 0.08, width + 2 * w, w, 0.3, "Wood")
        b(mid, (low + high) / 2, 0.0, width, high - low, 0.03, "Glass")
        b(mid, (low + high) / 2, 0.03, 0.04, high - low, 0.04, "Wood")
        b(mid, (low + high) / 2, 0.03, width, 0.04, 0.04, "Wood")


def gable(p, half_x, z, base, rise, mat="Planks", sign=1):
    """Bretterdreieck unter dem Dach."""
    pts = [[-half_x, base, z], [half_x, base, z], [0, base + rise, z]]
    if sign < 0:
        pts = [pts[1], pts[0], pts[2]]
    p.face(pts, [np.array([q[0], q[1]]) / TILE[mat] for q in pts], mat)


# --- Handelsposten: Blockhaus mit Vordach ---
p = Prop("trading_post")
door, window = ("z+", 0.0, 1.05, 0.1, 2.05), ("z+", 1.95, 0.9, 1.0, 1.85)
side_window = ("x+", -0.3, 0.8, 1.05, 1.8)
top = log_walls(p, 3.1, 2.4, 2.45, 0.13, door, [window, side_window])
opening(p, *door, 2.4, "door")
opening(p, *window, 2.4, "window")
opening(p, *side_window, 3.1, "window")
gable(p, 3.1, 2.42, top - 0.05, 1.55, "Planks", 1)
gable(p, 3.1, -2.42, top - 0.05, 1.55, "Planks", -1)
gable_roof(p, 3.1, 2.4, top, 1.55, 0.55)
p.box([0, 0.05, 3.35], [6.2, 0.12, 1.8], "Grey", along=2)          # Veranda
p.box([0, -0.45, 0], [6.3, 1.0, 4.9], "Stone", along=0, faces="xXzZ")  # Sockel für schrägen Boden
p.box([0, -0.5, 3.35], [6.1, 1.0, 1.7], "Planks", along=1, faces="xXzZ")
for i in range(3):                                                  # Stufen
    p.box([0, -0.09 - i * 0.17, 4.4 + i * 0.28], [1.8, 0.05, 0.3], "Wood", along=0)
for x in (-2.95, 2.95):
    p.log([x, 0, 4.1], [x, 2.3, 4.1], 0.075, "Wood", 7)
p.log([-3.2, 2.35, 4.1], [3.2, 2.35, 4.1], 0.08, "Wood", 7)
turn = rot("x", math.atan2(0.35, 1.75))
p.box([0, 2.62, 3.35], [6.5, 0.05, 1.95], "Grey", turn, along=2)
p.sheet([[[x / 4 * 3.3, 2.62 + 0.10 + 0.05 * math.sin(x * 1.3 + t) * (0 < t < 3) + (0.5 - t / 3) * 0.37, 3.35 + (t / 3 - 0.5) * 2.0]
          for x in range(-4, 5)] for t in range(4)], "Snow")
p.box([0, 3.05, 4.32], [3.6, 0.55, 0.06], "Paint", along=0)         # Schild
for x in (-1.5, 1.5):
    p.box([x, 2.72, 4.24], [0.07, 0.75, 0.07], "Wood")
p.box([-1.85, 0.93, 3.15], [1.9, 0.07, 0.62], "Planks", along=0)    # Tresen mit Waage
for x in (-2.7, -1.0):
    p.box([x, 0.5, 3.15], [0.1, 0.8, 0.5], "Wood")
p.box([-1.85, 0.5, 3.4], [1.75, 0.72, 0.04], "Planks", along=1)
p.log([-1.4, 0.97, 3.15], [-1.4, 1.3, 3.15], 0.012, "Metal", 5, None)
p.log([-1.62, 1.3, 3.15], [-1.18, 1.3, 3.15], 0.009, "Metal", 5, None)
for x in (-1.62, -1.18):
    p.log([x, 1.09, 3.15], [x, 1.1, 3.15], 0.075, "Metal", 10, "Metal")
    p.log([x, 1.1, 3.15], [x, 1.3, 3.15], 0.003, "Metal", 4, None)
p.log([-2.0, 2.3, -1.3], [-2.0, 5.0, -1.3], 0.09, "Metal", 8, "Metal")
p.build()

# --- Waschrinne: steht im Bach, fällt nach -z ab ---
p = Prop("sluice")
turn = rot("x", -0.10)


def tilted(c):
    return turn @ np.array(c, float) + [0, 0.62, 0]


p.box(tilted([0, 0, 0]), [0.46, 0.035, 3.4], "Planks", turn, along=2)
for x in (-0.24, 0.24):
    p.box(tilted([x, 0.13, 0]), [0.035, 0.28, 3.4], "Planks", turn, along=2)
for i in range(11):
    p.box(tilted([0, 0.035, -1.55 + i * 0.27]), [0.44, 0.04, 0.035], "Wood", turn)
p.box(tilted([0, 0.12, 1.95]), [0.85, 0.035, 0.7], "Planks", turn, along=2)
for x in (-0.42, 0.42):
    p.box(tilted([x, 0.27, 1.95]), [0.035, 0.3, 0.7], "Planks", turn, along=2)
p.box(tilted([0, 0.27, 2.3]), [0.85, 0.3, 0.035], "Planks", turn, along=0)
for z in (-1.4, 0.2, 1.8):
    for x in (-0.33, 0.33):
        p.log([x * 1.25, -0.5, z], [x * 0.9, 0.62 + z * 0.1 + 0.12, z], 0.032, "Wood", 6)
    p.log([-0.42, 0.56 + z * 0.1, z], [0.42, 0.56 + z * 0.1, z], 0.03, "Wood", 6)
p.build()

# --- Goldpfanne: Blech, 40 cm ---
p = Prop("pan")
profile = [(0.0, 0.0), (0.115, 0.0), (0.125, 0.004), (0.198, 0.062), (0.205, 0.064), (0.205, 0.058), (0.129, -0.002), (0.0, -0.003)]
rows = [[[r * math.cos(a), y, r * math.sin(a)] for a in [2 * math.pi * i / 28 for i in range(29)]] for r, y in profile]
for r in range(len(rows) - 1):
    for c in range(28):
        q = [rows[r][c], rows[r + 1][c], rows[r + 1][c + 1], rows[r][c + 1]]
        q = q[1:] if profile[r][0] == 0 else q[:3] if profile[r + 1][0] == 0 else q
        p.face(q, [[x[0] * 2, x[2] * 2] for x in q], "Metal", True)
p.build()

# --- Schaufel ---
p = Prop("shovel")
p.log([0, 0.30, 0], [0, 1.30, 0], 0.016, "Wood", 7)
p.log([-0.06, 1.31, 0], [0.06, 1.31, 0], 0.015, "Wood", 7)
p.sheet([[[x * w, y, 0.02 * abs(x) + b] for x in (-1, -0.5, 0, 0.5, 1)] for w, y, b in
         ((0.012, 0.36, 0), (0.105, 0.27, 0.0), (0.115, 0.13, 0.012), (0.08, 0.03, 0.03), (0.01, 0.0, 0.035))], "Metal")
p.build()

# --- Zelt: Firstzelt aus Segeltuch ---
p = Prop("tent")
for sign in (-1, 1):
    rows = []
    for i in range(6):
        t = i / 5
        row = []
        for k in range(9):
            z = (k / 8 - 0.5) * 2.7
            sag = 0.09 * math.sin(math.pi * t) * (0.6 + 0.4 * math.cos(z * 2.3)) + 0.05 * math.sin(k / 8 * math.pi) * (1 - t)
            row.append([sign * (1.15 * t - sag * 0.7), 1.75 * (1 - t) - sag, z])
        rows.append(row if sign > 0 else row[::-1])
    p.sheet(rows, "Canvas")
p.sheet([[[-1.15 * (1 - t), 1.75 * t, -1.35], [1.15 * (1 - t), 1.75 * t, -1.35]][::-1] for t in (0, 0.5, 0.999)], "Canvas")
for sign in (-1, 1):                                                    # aufgeschlagene Eingangsklappen
    p.sheet([[[sign * (1.12 * (1 - t)), 1.72 * t, 1.35], [sign * (0.55 + 0.1 * (1 - t)) * (1 - t), 1.72 * t, 1.42 - 0.05 * t]][::sign] for t in (0, 0.5, 0.999)], "Canvas")
for z in (-1.32, 1.32):
    p.log([0, 0, z], [0, 1.85, z], 0.03, "Wood", 6)
p.log([0, 1.76, -1.4], [0, 1.76, 1.4], 0.025, "Wood", 6)
for x in (-1, 1):
    for z in (-1.3, 0, 1.3):
        p.log([x * 1.1, 0.1, z], [x * 1.65, -0.05, z * 1.12], 0.006, "Rope", 4, None)
        p.log([x * 1.65, -0.1, z * 1.12], [x * 1.7, 0.14, z * 1.12], 0.018, "Wood", 5)
p.box([-0.45, 0.06, -0.1], [0.75, 0.1, 1.9], "Canvas")
p.build()

# --- Lagerfeuer: Steinring mit Holz ---
p = Prop("campfire")
for i in range(11):
    a = 2 * math.pi * i / 11
    size = random.uniform(0.08, 0.12)
    turn = rot("y", a + random.uniform(-0.4, 0.4)) @ rot("x", random.uniform(-0.4, 0.4))
    c = np.array([math.cos(a) * 0.46, size * 0.4, math.sin(a) * 0.46])
    ring = [[c + turn @ (np.array([math.cos(u) * math.sin(w) * 1.2, math.cos(w) * 0.8, math.sin(u) * math.sin(w)]) * size)
             for u in [2 * math.pi * k / 7 for k in range(8)]] for w in (0.02, 0.9, 1.7, 2.6)]
    p.sheet([r[::-1] for r in ring], "Stone")
for i in range(6):
    a = 2 * math.pi * i / 6 + 0.3
    p.log([math.cos(a) * 0.36, 0.04, math.sin(a) * 0.36], [math.cos(a) * 0.03, 0.27 + 0.02 * i, math.sin(a) * 0.03], 0.035, "Bark", 6)
p.build()

# --- Holzstapel und Mehlsack ---
p = Prop("woodpile")
for row in range(4):
    for i in range(7 - row):
        x = (i - (6 - row) / 2) * 0.19
        p.log([x, 0.09 + row * 0.165, -0.3 + random.uniform(-0.04, 0.04)], [x, 0.09 + row * 0.165, 0.3], 0.09, "Bark", 7)
p.build()
p = Prop("sack")
rows = []
for y, w in ((0.0, 0.12), (0.02, 0.2), (0.14, 0.24), (0.32, 0.23), (0.46, 0.17), (0.52, 0.07), (0.60, 0.10)):
    rows.append([[math.cos(a) * w * (1 + 0.05 * math.sin(3 * a + y * 9)), y, math.sin(a) * w * 0.72] for a in [-2 * math.pi * k / 12 for k in range(13)]])
p.sheet(rows, "Canvas")
p.build()

exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "town_props.py")).read())
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "north_props.py")).read())
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "fort_props.py")).read())
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "rich_props.py")).read())
if ONLY:
    sys.exit()

# --- Kleinteile von Poly Haven, verkleinert ---
for source, name, tris, size in (("wine_barrel_01", "barrel", 700, 256), ("wooden_crate_01", "crate_a", 420, 256), ("wooden_crate_02", "crate_b", 300, 256),
                                 ("wooden_lantern_01", "lantern", 700, 256), ("wooden_axe_03", "axe", 400, 256), ("wooden_bucket_01", "bucket", 500, 256),
                                 ("barrel_stove", "stove", 900, 256), ("pot_enamel_01", "pot", 500, 256), ("wooden_table_02", "table", 400, 256),
                                 ("wooden_stool_01", "stool", 400, 256), ("tree_stump_01", "stump", 700, 256)):
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=os.path.join(SRC, source, source + ".gltf"))
    parts = [o for o in bpy.data.objects if o not in before and o.type == "MESH"]
    bpy.ops.object.select_all(action="DESELECT")
    for o in parts:
        o.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    if len(parts) > 1:
        bpy.ops.object.join()
    o = bpy.context.view_layer.objects.active
    bpy.ops.object.parent_clear(type="CLEAR_KEEP_TRANSFORM")
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    count = sum(len(q.vertices) - 2 for q in o.data.polygons)
    if count > tris:
        modifier = o.modifiers.new("d", "DECIMATE")
        modifier.ratio = tris / count
    images = [f for f in os.listdir(os.path.join(SRC, source, "textures")) if "diff" in f]
    Image.open(os.path.join(SRC, source, "textures", images[0])).convert("RGB").resize((size, size), Image.LANCZOS).save(os.path.join(OUT, name + ".jpg"), quality=88)
    o.data.materials.clear()
    o.data.materials.append(bpy.data.materials.new("Tex_" + name))
    print(source, "Teile", len(parts), "Bilder", images, "Maße", [round(d, 2) for d in o.dimensions])
    export(o, name)
