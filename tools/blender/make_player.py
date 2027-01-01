"""Baut die Spielfigur und die Bewohner aus dem MakeHuman-Grundmodell (CC0).

Aufruf: python make_player.py <makehuman/makehuman/data> <texturordner> <ziel.glb> <art> [vorschau.png]
Arten: player, man_old, man_heavy, man_dark, woman, woman_old, man_river, woman_river_old. Bewohner haben weniger Dreiecke.
Jedes Kleidungsstück ist ein eigenes Teil, damit das Spiel es zeigen, verstecken und färben kann.
Braucht das Paket bpy (Blender als Python-Modul) und pillow.
"""
import json
import math
import os
import sys

import bpy
import numpy as np

DATA, TEX, OUT = sys.argv[1:4]
KIND = sys.argv[4]
PREVIEW = sys.argv[5] if len(sys.argv) > 5 else None
WOMAN = KIND.startswith("woman")
DETAIL = 1.0 if KIND == "player" else 0.5
SEX = "female" if WOMAN else "male"
AGE = "old" if KIND.endswith("old") else "young"
BUILD = "maxweight" if KIND == "man_heavy" else "averageweight"
SKIN = {"man_river": (0.43, 0.315, 0.25), "woman_river_old": (0.42, 0.315, 0.255), "man_dark": (0.20, 0.115, 0.075), "man_old": (0.53, 0.395, 0.325)}.get(KIND, (0.55, 0.42, 0.35))
SCALE = 0.1  # MakeHuman rechnet in Dezimetern

KEEP = {
    "root": "Hips", "spine04": "Spine", "spine02": "Chest", "neck01": "Neck", "head": "Head",
    "clavicle.L": "Shoulder.L", "upperarm01.L": "UpperArm.L", "lowerarm01.L": "LowerArm.L", "wrist.L": "Hand.L",
    "clavicle.R": "Shoulder.R", "upperarm01.R": "UpperArm.R", "lowerarm01.R": "LowerArm.R", "wrist.R": "Hand.R",
    "upperleg01.L": "UpperLeg.L", "lowerleg01.L": "LowerLeg.L", "foot.L": "Foot.L",
    "upperleg01.R": "UpperLeg.R", "lowerleg01.R": "LowerLeg.R", "foot.R": "Foot.R",
}


def load_obj(path):
    verts, uvs, faces, group = [], [], {}, None
    for line in open(path):
        p = line.split()
        if not p:
            continue
        if p[0] == "v":
            verts.append([float(x) for x in p[1:4]])
        elif p[0] == "vt":
            uvs.append([float(x) for x in p[1:3]])
        elif p[0] == "g":
            group = p[1]
        elif p[0] == "f":
            corners = [c.split("/") for c in p[1:]]
            faces.setdefault(group, []).append(
                ([int(c[0]) - 1 for c in corners], [int(c[1]) - 1 for c in corners]))
    return np.array(verts), np.array(uvs), faces


def apply_target(verts, name, amount):
    for line in open(os.path.join(DATA, "targets", "macrodetails", name + ".target")):
        p = line.split()
        if len(p) == 4 and p[0] != "#":
            verts[int(p[0])] += amount * np.array([float(x) for x in p[1:]])


verts, uvs, groups = load_obj(os.path.join(DATA, "3dobjs", "base.obj"))
if "river" in KIND:
    # Gesichter für Menschen aus dem Yukon: Mischung aus zwei Grundformen, kein Abbild einer echten Person.
    apply_target(verts, "asian-%s-%s" % (SEX, AGE), 0.6)
    apply_target(verts, "caucasian-%s-%s" % (SEX, AGE), 0.4)
else:
    apply_target(verts, "%s-%s-%s" % ("african" if KIND == "man_dark" else "caucasian", SEX, AGE), 1.0)
apply_target(verts, "universal-%s-%s-averagemuscle-%s" % (SEX, AGE, BUILD), 0.65 if KIND == "man_heavy" else 1.0)

rig = json.load(open(os.path.join(DATA, "rigs", "default.mhskel")))
raw = json.load(open(os.path.join(DATA, "rigs", "default_weights.mhw")))["weights"]


def keeper(bone):
    while bone not in KEEP:
        bone = rig["bones"][bone]["parent"]
    return bone


BONES = list(KEEP)
weights = np.zeros((len(verts), len(BONES)))
for bone, pairs in raw.items():
    col = BONES.index(keeper(bone))
    for vertex, value in pairs:
        weights[int(vertex), col] += value
total = weights.sum(1)
weights[total > 0] /= total[total > 0][:, None]
owner = weights.argmax(1)


def joint(bone):
    return verts[rig["joints"][rig["bones"][bone]["head"]]].mean(0)


joints = {b: joint(b) for b in BONES}
floor_y = min(verts[i][1] for f, _ in groups["body"] for i in f)
for b in joints:
    joints[b] = (joints[b] - [0, floor_y, 0]) * SCALE
verts = (verts - [0, floor_y, 0]) * SCALE
head_y = joints["head"][1]
print("Hoehe %.2f m" % max(verts[i][1] for f, _ in groups["body"] for i in f))


def to_blender(v):
    return np.stack([v[:, 0], -v[:, 2], v[:, 1]], 1)


def material(name, color, texture=None, rough=0.9):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    bsdf = m.node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Roughness"].default_value = rough
    if texture:
        img = m.node_tree.nodes.new("ShaderNodeTexImage")
        img.image = bpy.data.images.load(texture)
        m.node_tree.links.new(img.outputs["Color"], bsdf.inputs["Base Color"])
    elif color == "vertex":
        vc = m.node_tree.nodes.new("ShaderNodeVertexColor")
        vc.layer_name = "Col"
        m.node_tree.links.new(vc.outputs["Color"], bsdf.inputs["Base Color"])
    else:
        bsdf.inputs["Base Color"].default_value = (*color, 1)
    m.use_backface_culling = False
    return m


def piece(name, face_list, mat, inflate=0.0, smooth=0, uv_scale=1.0, colors=None, target_tris=None, shape=None, rim_smooth=0):
    used = sorted({i for f, _ in face_list for i in f})
    index = {v: n for n, v in enumerate(used)}
    pos = verts[used].copy()
    faces = [[index[i] for i in f] for f, _ in face_list]
    near = [set() for _ in used]
    edge_count = {}
    for f in faces:
        for a, b in zip(f, f[1:] + f[:1]):
            near[a].add(b)
            near[b].add(a)
            key = (min(a, b), max(a, b))
            edge_count[key] = edge_count.get(key, 0) + 1
    border = {v for e, c in edge_count.items() if c == 1 for v in e}
    rim = [set() for _ in used]
    for (a, b), c in edge_count.items():
        if c == 1:
            rim[a].add(b)
            rim[b].add(a)
    for _ in range(rim_smooth):
        pos = np.array([pos[i] if not rim[i] else 0.4 * pos[i] + 0.6 * pos[list(rim[i])].mean(0) for i in range(len(pos))])
    for _ in range(smooth):
        pos = np.array([
            pos[i] if i in border or not near[i] else 0.5 * pos[i] + 0.5 * pos[list(near[i])].mean(0)
            for i in range(len(pos))])
    normal = np.zeros_like(pos)
    for f in faces:
        n = np.cross(pos[f[1]] - pos[f[0]], pos[f[2]] - pos[f[0]])
        for i in f:
            normal[i] += n
    normal /= np.linalg.norm(normal, axis=1)[:, None] + 1e-9
    amount = inflate(pos) if callable(inflate) else inflate
    pos = pos + normal * (amount[:, None] if isinstance(amount, np.ndarray) else amount)
    if shape:
        pos = shape(pos)
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(to_blender(pos).tolist(), [], faces)
    layer = mesh.uv_layers.new(name="UVMap")
    flat = [t for _, ts in face_list for t in ts]
    for loop, t in zip(layer.data, flat):
        loop.uv = uvs[t] * uv_scale
    if colors is not None:
        attr = mesh.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
        for i, c in enumerate(colors(pos, normal)):
            attr.data[i].color = tuple(c) if len(c) == 4 else (*c, 1)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    mesh.materials.append(mat)
    for col, bone in enumerate(BONES):
        g = obj.vertex_groups.new(name=KEEP[bone])
        for i, v in enumerate(used):
            if weights[v, col] > 0.01:
                g.add([i], float(weights[v, col]), "REPLACE")
    if target_tris:
        target_tris *= DETAIL
        tris = sum(len(f) - 2 for f in faces)
        if tris > target_tris:
            mod = obj.modifiers.new("Decimate", "DECIMATE")
            mod.ratio = target_tris / tris
            bpy.context.view_layer.objects.active = obj
            bpy.ops.object.modifier_apply(modifier=mod.name)
    for poly in obj.data.polygons:
        poly.use_smooth = True
    return obj


def select(source, test):
    return [(f, t) for f, t in groups[source] if test(verts[f].mean(0), np.bincount(owner[f]).argmax())]


def bone_is(*names):
    ids = {BONES.index(n) for n in names}
    return lambda b: b in ids


is_leg = bone_is("root", "upperleg01.L", "upperleg01.R", "lowerleg01.L", "lowerleg01.R", "foot.L", "foot.R")
is_arm = bone_is("upperarm01.L", "upperarm01.R", "lowerarm01.L", "lowerarm01.R", "wrist.L", "wrist.R")
is_hand = bone_is("wrist.L", "wrist.R")
is_head = bone_is("head", "neck01")
waist = joints["spine04"][1]
wrist = {s: joints["wrist." + s] for s in "LR"}
elbow = {s: joints["lowerarm01." + s] for s in "LR"}


def before_wrist(c, margin):
    """Abstand entlang des Unterarms bis zum Handgelenk, positiv = Richtung Ellbogen."""
    s = "L" if c[0] > 0 else "R"
    axis = elbow[s] - wrist[s]
    return np.dot(c - wrist[s], axis / np.linalg.norm(axis)) > margin


bpy.ops.wm.read_factory_settings(use_empty=True)
skin = material("Skin", "vertex", rough=0.65)
hair = material("Hair", (0.045, 0.026, 0.014), rough=0.8)
eye = material("Eye", "vertex", rough=0.2)
wool = material("Wool", (0.12, 0.10, 0.09))
coat = material("Coat", None, os.path.join(TEX, "vest.jpg"))
dress = material("Dress", None, os.path.join(TEX, "trousers.jpg"))
shirt = material("Shirt", None, os.path.join(TEX, "shirt.jpg"))
vest = material("Vest", None, os.path.join(TEX, "vest.jpg"))
trousers = material("Trousers", None, os.path.join(TEX, "trousers.jpg"))
leather = material("Leather", None, os.path.join(TEX, "leather.jpg"), 0.7)
felt = material("Felt", (0.075, 0.05, 0.032), rough=0.95)

face_center = joints["head"]
BROW = 0.018 if "river" in KIND else 0.024  # Höhe der Brauen über der Augenmitte


def skin_colors(pos, normal):
    base = np.array(SKIN)
    out = np.tile(base, (len(pos), 1))
    rel = pos - face_center
    is_face = (rel[:, 1] > -0.1) & (np.abs(pos[:, 0]) < 0.12) & (rel[:, 1] < 0.3)
    front = np.clip(rel[:, 2] / 0.08, 0, 1)
    mouth_y = MOUTH[1]
    beard = is_face * np.clip((mouth_y + 0.03 + 0.25 * np.maximum(0, np.abs(pos[:, 0]) - 0.03) - pos[:, 1]) / 0.015, 0, 1) * np.clip((pos[:, 1] - mouth_y + 0.10) / 0.03, 0, 1) * np.clip((rel[:, 2] - 0.0) / 0.03, 0, 1)
    lips = np.exp(-(((pos - MOUTH) / [0.022, 0.007, 0.02]) ** 2).sum(1)) * front
    lip = base * [0.75, 0.55, 0.58] if not WOMAN else base * [0.80, 0.42, 0.42]
    out = out * (1 - lips[:, None]) + lip * lips[:, None]
    for x in (EYE_L, EYE_R):
        brow = np.exp(-(((pos - x - [0, BROW, 0.012]) / [0.022, 0.0055, 0.03]) ** 2).sum(1))
        out = out * (1 - 0.9 * brow[:, None]) + np.array([0.06, 0.035, 0.02]) * 0.9 * brow[:, None]
    cheek = np.exp(-(((np.abs(pos[:, 0]) - 0.045) / 0.022) ** 2 + ((pos[:, 1] - mouth_y - 0.04) / 0.02) ** 2)) * front * is_face
    out += cheek[:, None] * np.array([0.02, -0.02, -0.018]) * SKIN[0] / 0.56
    # Alpha 1 = Haut, kleiner = hier wächst Bart. Farbe und Stärke bestimmt das Spiel.
    moustache = np.exp(-(((pos - MOUTH - [0, 0.013, 0]) / [0.03, 0.008, 0.03]) ** 2).sum(1)) * front
    beard = np.zeros(len(pos)) if WOMAN else np.clip(np.maximum(beard * (1 - 0.85 * lips), moustache), 0, 1)
    return np.clip(np.column_stack([out, 1 - beard]), 0, 1)


def group_center(name):
    return verts[sorted({i for f, _ in groups[name] for i in f})].mean(0)


EYE_L, EYE_R = group_center("helper-l-eye"), group_center("helper-r-eye")
MOUTH = (group_center("helper-upper-teeth") + group_center("helper-lower-teeth")) / 2
MOUTH[2] = EYE_L[2] + 0.015


def eye_colors(pos, normal):
    out = np.tile([0.75, 0.72, 0.68], (len(pos), 1))
    for c in (EYE_L, EYE_R):
        r = np.hypot(pos[:, 0] - c[0], pos[:, 1] - c[1])
        front = pos[:, 2] > c[2]
        out[front & (r < 0.0065)] = [0.085, 0.045, 0.025] if "river" in KIND else [0.10, 0.17, 0.22]
        out[front & (r < 0.003)] = [0.01, 0.01, 0.01]
    return out


objects = [
    piece("Face", select("body", lambda c, b: is_head(b) or (c[1] > joints["neck01"][1] - 0.05 and abs(c[0]) < 0.11)),
          skin, colors=skin_colors, target_tris=4200),
    piece("Hands", select("body", lambda c, b: (is_hand(b) or is_arm(b)) and not before_wrist(c, 0.05)),
          skin, colors=skin_colors, target_tris=1500),
    piece("Eyes", groups["helper-l-eye"] + groups["helper-r-eye"], eye, colors=eye_colors),
]

hairline = EYE_L[1] + 0.045
objects.append(piece(
    "Hair", select("body", lambda c, b: is_head(b) and (
        c[1] > hairline or (c[2] < face_center[2] + 0.005 and c[1] > EYE_L[1] - 0.055 and abs(c[0]) < 0.074))),
    hair, inflate=0.006, smooth=3, target_tris=700, rim_smooth=6))

BOOT_TOP = 0.30


def boot_shape(pos):
    pos = pos.copy()
    pos[:, 1] = np.maximum(pos[:, 1], 0.0)
    low = pos[:, 1] < 0.03
    pos[low, 1] = 0.0
    return pos


objects.append(piece(
    "Boots", select("helper-tights", lambda c, b: is_leg(b) and c[1] < BOOT_TOP) or select("body", lambda c, b: is_leg(b) and c[1] < BOOT_TOP),
    leather, inflate=lambda p: 0.014 + 0.022 * np.clip((p[:, 1] - 0.16) / 0.1, 0, 1), smooth=10, uv_scale=6, target_tris=1400, shape=boot_shape, rim_smooth=8))
objects.append(piece(
    "Trousers", select("helper-tights", lambda c, b: BOOT_TOP - 0.06 < c[1] < waist + 0.05 and not is_arm(b)),
    trousers, inflate=lambda p: 0.012 + 0.016 * np.exp(-((p[:, 1] - 0.45) / 0.10) ** 2), smooth=4, uv_scale=9, target_tris=1500, rim_smooth=4))
objects.append(piece(
    "Shirt", select("helper-tights", lambda c, b: c[1] > waist - 0.02 and before_wrist(c, 0.0) if is_arm(b) else c[1] > waist - 0.02),
    shirt, inflate=lambda p: 0.007 + 0.012 * np.clip((np.abs(p[:, 0]) - 0.25) / 0.1, 0, 1), smooth=4, uv_scale=9, target_tris=2000, rim_smooth=4))
shoulder_x = joints["upperarm01.L"][0]
objects.append(piece(
    "Vest", select("helper-tights", lambda c, b: not is_arm(b) and c[1] > waist - 0.05 and abs(c[0]) < shoulder_x - 0.012
                   and not (c[2] > 0.0 and abs(c[0]) < 0.10 * max(0.0, c[1] - waist - 0.16) / 0.25)),
    vest, inflate=0.029, smooth=6, uv_scale=9, target_tris=1200, rim_smooth=10))

def solid(name, points, faces, mat, bone):
    m = bpy.data.meshes.new(name)
    m.from_pydata(to_blender(np.array(points)).tolist(), [], faces)
    layer = m.uv_layers.new(name="UVMap")
    for poly in m.polygons:
        poly.use_smooth = True
        for loop, v in zip(poly.loop_indices, poly.vertices):
            layer.data[loop].uv = (points[v][0] * 6 + points[v][2] * 6, points[v][1] * 6)
    o = bpy.data.objects.new(name, m)
    bpy.context.collection.objects.link(o)
    m.materials.append(mat)
    o.vertex_groups.new(name=bone).add(list(range(len(points))), 1.0, "REPLACE")
    return o


# Mantel: Oberkörper, Ärmel und Schöße bis zum Knie.
knee_y = joints["lowerleg01.L"][1]
coat_end = knee_y + (0.08 if not WOMAN else 0.16)
objects.append(piece(
    "Coat", select("helper-tights", lambda c, b: c[1] > waist - 0.06 and (before_wrist(c, -0.005) if is_arm(b) else True)),
    coat, inflate=lambda p: 0.036 - 0.010 * np.clip((np.abs(p[:, 0]) - 0.2) / 0.1, 0, 1), smooth=6, uv_scale=8, target_tris=2300, rim_smooth=6))
objects.append(piece(
    "CoatTail", select("helper-skirt", lambda c, b: coat_end < c[1] < waist + 0.06), coat,
    inflate=lambda p: 0.034 + 0.02 * np.clip((waist - p[:, 1]) / 0.4, 0, 1), smooth=2, uv_scale=8, target_tris=700, rim_smooth=6))
coat_mesh = np.array([list(v.co) for v in objects[-2].data.vertices])
points, faces, where = [], [], []
for k in range(6):
    # Knöpfe: kleine Scheiben auf der Vorderseite.
    y = waist + 0.02 + k * (joints["neck01"][1] - waist - 0.10) / 5
    close = coat_mesh[(np.abs(coat_mesh[:, 0]) < 0.07) & (np.abs(coat_mesh[:, 2] - y) < 0.06) & (coat_mesh[:, 1] < 0)]
    if len(close) == 0:
        continue
    z = -close[:, 1].min() + 0.002
    start = len(points)
    for ring, depth in ((0.012, 0.0), (0.009, 0.006)):
        for q in range(8):
            points.append([0.03 + ring * math.cos(q * math.pi / 4), y + ring * math.sin(q * math.pi / 4), z + depth])
    faces += [[start + q, start + (q + 1) % 8, start + 8 + (q + 1) % 8, start + 8 + q] for q in range(8)] + [[start + 8 + q for q in range(8)]]
objects.append(solid("Buttons", points, faces, leather, "Chest"))
if WOMAN:
    objects.append(piece("Dress", select("helper-skirt", lambda c, b: c[1] < waist + 0.05), dress,
                         inflate=lambda p: 0.012 + 0.03 * np.clip((waist - p[:, 1]) / 0.8, 0, 1), uv_scale=9, target_tris=900, rim_smooth=2))


def collar_ring(name, mat, radius, thick, height, y):
    """Schal oder Kragen: ein weicher Wulst um den Hals."""
    seg, sides = 20, 8
    c = joints["neck01"] * 0.35 + joints["head"] * 0.65
    cv, cf = [], []
    for k in range(seg):
        a = 2 * math.pi * k / seg
        for q in range(sides):
            t = 2 * math.pi * q / sides
            wobble = 1 + 0.12 * math.sin(a * 5 + q)
            rr = radius + thick * math.cos(t) * wobble
            cv.append([c[0] + math.cos(a) * rr, y + height * math.sin(t) * wobble - 0.028 * math.sin(a), c[2] - 0.004 + math.sin(a) * rr * 1.08])
    for k in range(seg):
        for q in range(sides):
            n, m = (k + 1) % seg, (q + 1) % sides
            cf.append([k * sides + q, k * sides + m, n * sides + m, n * sides + q])
    return solid(name, cv, cf, mat, "Neck")


objects.append(collar_ring("Scarf", wool, 0.066 if WOMAN else 0.073, 0.022, 0.036, joints["head"][1] - (0.052 if WOMAN else 0.055)))
if WOMAN:
    bun, bf = [], []
    back = verts[sorted({i for f, _ in select("body", lambda c, b: is_head(b) and c[1] > EYE_L[1] - 0.02) for i in f})]
    at = np.array([0, EYE_L[1] + 0.035, back[:, 2].min() - 0.012])
    for a in range(7):
        for k in range(12):
            t, u = math.pi * a / 6, 2 * math.pi * k / 12
            bun.append((at + np.array([math.sin(t) * math.cos(u) * 0.043, math.sin(t) * math.sin(u) * 0.043, math.cos(t) * 0.034])).tolist())
    for a in range(6):
        for k in range(12):
            n = (k + 1) % 12
            bf.append([a * 12 + k, a * 12 + n, (a + 1) * 12 + n, (a + 1) * 12 + k])
    objects.append(solid("Bun", bun, bf, hair, "Head"))
# Pelzmütze über Kopf und Ohren, bei Frauen dünn wie ein Kopftuch
objects.append(piece(
    "Cap", select("body", lambda c, b: is_head(b) and (c[1] > hairline - 0.004 or (c[2] < face_center[2] + 0.03 and c[1] > EYE_L[1] - 0.045))),
    material("Fur", (0.09, 0.06, 0.04)), inflate=0.026 if not WOMAN else 0.013, smooth=7, target_tris=700, rim_smooth=9))

# Hut: Ovale Ringe von der Krempe bis zur Krone.
skull = verts[sorted({i for f, _ in select("body", lambda c, b: is_head(b) and c[1] > hairline) for i in f})]
center = (skull.max(0) + skull.min(0)) / 2
rx, rz = (skull.max(0) - skull.min(0))[[0, 2]] / 2 + 0.012
base_y, top_y = hairline + 0.012, skull[:, 1].max() + 0.035
rings = [(0.0, 0.0, base_y + 0.004), (1.0, 0, base_y + 0.004), (1.0, 0.072, base_y + 0.002), (1.0, 0.076, base_y + 0.008), (1.0, 0.0, base_y + 0.012),
         (0.985, 0, base_y + 0.05), (0.93, 0, top_y - 0.03), (0.84, 0, top_y), (0.6, 0, top_y + 0.003), (0.3, 0, top_y - 0.012), (0.0, 0, top_y - 0.018)]
SEG = 28
hv, hf = [], []
for scale, extra, y in rings:
    for k in range(SEG):
        a = 2 * math.pi * k / SEG
        lift = 0.024 * math.cos(a) ** 2 if extra else 0
        dent = 0.012 * math.sin(a) ** 2 if y >= top_y else 0
        hv.append([center[0] + math.cos(a) * (rx * scale + extra), y + lift - dent, center[2] + math.sin(a) * (rz * scale + extra * 1.1)])
for r in range(1, len(rings) - 1):
    for k in range(SEG):
        n = (k + 1) % SEG
        hf.append([r * SEG + k, (r + 1) * SEG + k, (r + 1) * SEG + n, r * SEG + n])
mesh = bpy.data.meshes.new("Hat")
mesh.from_pydata(to_blender(np.array(hv)).tolist(), [], hf)
mesh.uv_layers.new(name="UVMap")
hat = bpy.data.objects.new("Hat", mesh)
bpy.context.collection.objects.link(hat)
mesh.materials.append(felt)
for p in mesh.polygons:
    p.use_smooth = True
hat.vertex_groups.new(name="Head").add(list(range(len(hv))), 1.0, "REPLACE")
objects.append(hat)

# Skelett
arm = bpy.data.objects.new("Armature", bpy.data.armatures.new("Armature"))
bpy.context.collection.objects.link(arm)
bpy.context.view_layer.objects.active = arm
bpy.ops.object.mode_set(mode="EDIT")
made = {}
for b in BONES:
    e = arm.data.edit_bones.new(KEEP[b])
    head = to_blender(joints[b][None])[0]
    e.head = head
    e.tail = head + np.array([0, 0, 0.08])
    parent = rig["bones"][b]["parent"]
    if parent:
        e.parent = made[keeper(parent)]
    made[b] = e
bpy.ops.object.mode_set(mode="OBJECT")

if WOMAN:
    # Unter dem Kleid ist die Hose nie zu sehen.
    hidden = next(o for o in objects if o.name == "Trousers")
    objects.remove(hidden)
    bpy.data.objects.remove(hidden)
total = 0
for body in objects:
    if "Col" in body.data.color_attributes:
        body.data.color_attributes.active_color_name = "Col"
        body.data.color_attributes.render_color_index = body.data.color_attributes.find("Col")
    body.parent = arm
    body.modifiers.new("Armature", "ARMATURE").object = arm
    body.data.calc_loop_triangles()
    total += len(body.data.loop_triangles)
print(KIND, "Dreiecke", total)

bpy.ops.object.select_all(action="SELECT")
bpy.ops.export_scene.gltf(filepath=OUT, export_format="GLB", export_yup=True, export_animations=False,
                          export_image_format="NONE", export_vertex_color="ACTIVE", export_all_vertex_colors=False)

if PREVIEW:
    for o in objects:
        o.hide_render = o.name in (("Cap", "Vest") if PREVIEW.endswith("a.png") else ("Coat", "CoatTail", "Scarf", "Hat"))
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 8
    scene.cycles.use_denoising = False
    scene.render.resolution_x, scene.render.resolution_y = 300, 540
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
    from mathutils import Vector
    for n, (loc, look, lens) in enumerate([((1.2, -3.6, 1.4), (0, 0, 0.95), 50), ((-1.2, 3.6, 1.6), (0, 0, 0.95), 50),
                                           ((0.35, -1.1, 1.75), (0, 0, head_y + 0.06), 70)]):
        cam.location = loc
        cam.data.lens = lens
        cam.rotation_euler = (Vector(look) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
        scene.render.filepath = PREVIEW.replace(".png", "_%d.png" % n)
        bpy.ops.render.render(write_still=True)
