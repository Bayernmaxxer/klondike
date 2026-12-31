"""Baut Fichten, Felsen und Gras aus CC0-Material von Poly Haven.

Aufruf: python make_nature.py <polyhaven-ordner> <zielordner>
"""
import math
import os
import random
import sys

import bpy
import numpy as np
from PIL import Image, ImageFilter

SRC, OUT = sys.argv[1:3]
os.makedirs(OUT, exist_ok=True)
random.seed(1897)
rng = np.random.default_rng(1897)

# --- Zweigtextur: Zweige freistellen und zu einem Ast zusammensetzen ---
twigs = Image.open(os.path.join(SRC, "fir_tree_01/textures/fir_tree_01_twig_diff_1k.jpg")).convert("RGB")


def cut(box, lines):
    """Schneidet einen Zweig entlang seiner Achsen aus (Koordinaten im Originalbild)."""
    x0, y0, x1, y1 = box
    img = np.asarray(twigs.crop(box)).astype(float)
    yy, xx = np.mgrid[y0:y1, x0:x1].astype(float)
    dist = np.full(xx.shape, 1e9)
    for ax, ay, bx, by in lines:
        dx, dy = bx - ax, by - ay
        t = np.clip(((xx - ax) * dx + (yy - ay) * dy) / (dx * dx + dy * dy), 0, 1)
        dist = np.minimum(dist, np.hypot(xx - ax - t * dx, yy - ay - t * dy))
    lum = img @ [0.3, 0.59, 0.11]
    soft = np.asarray(Image.fromarray(lum.astype("uint8")).filter(ImageFilter.GaussianBlur(5))).astype(float)
    needles = np.clip((soft - lum) / 10 + 0.6, 0, 1)
    alpha = np.where(dist < 7, 1.0, np.where(dist < 26, needles * np.clip((28 - dist) / 14, 0, 1), 0))
    return Image.fromarray(np.dstack([img, alpha * 255]).astype("uint8"), "RGBA")


X = 180
big = cut((X + 130, 400, X + 490, 800), [(X + a, b, X + c, d) for a, b, c, d in [
    (315, 790, 305, 680), (305, 680, 305, 575), (305, 575, 332, 410), (305, 680, 145, 565),
    (305, 680, 475, 540), (305, 575, 205, 475), (305, 575, 410, 515), (255, 640, 215, 540)]])
small = cut((X + 480, 30, X + 790, 385), [(X + a, b, X + c, d) for a, b, c, d in [
    (648, 375, 655, 265), (655, 265, 675, 50), (655, 265, 495, 170), (655, 265, 770, 155)]])

W, H = 512, 512
branch = Image.new("RGBA", (W, H), (0, 0, 0, 0))


def paste(img, x, y, angle, size):
    k = size / img.height
    t = img.resize((max(1, int(img.width * k)), int(size)), Image.LANCZOS)
    pad = Image.new("RGBA", (t.width * 3, t.height * 3), (0, 0, 0, 0))
    pad.paste(t, (t.width, t.height // 2))  # Zweigansatz liegt in der Bildmitte
    r = pad.rotate(angle, Image.BICUBIC)
    branch.alpha_composite(Image.new("RGBA", (W, H)), (0, 0))
    layer = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    layer.paste(r, (int(x - r.width / 2), int(y - r.height / 2)))
    branch.alpha_composite(layer)


for i in range(11):
    f = i / 10
    y = H - 12 - f * (H * 0.72)
    size = 235 * (1 - 0.45 * f)
    for side in (-1, 1):
        paste(big if (i + side) % 3 else small, W / 2, y, -side * (62 - 22 * f + random.uniform(-7, 7)), size)
paste(big, W / 2, H * 0.36, 0, 175)
arr = np.asarray(branch).astype(float)
stem = np.abs(np.mgrid[0:H, 0:W][1] - W / 2) < 2.5
arr[stem & (np.mgrid[0:H, 0:W][0] > H * 0.3)] = [52, 40, 30, 255]
rgb, a = arr[..., :3], arr[..., 3]
# Farbe unter durchsichtigen Pixeln auffuellen, sonst entstehen helle Raender.
mean = rgb[a > 200].mean(0)
rgb = np.where(a[..., None] > 8, rgb, mean)
rgb = rgb * [0.80, 0.86, 0.92]
bark = Image.open(os.path.join(SRC, "pine_bark/diff.jpg")).convert("RGB").resize((128, 512), Image.LANCZOS)
atlas = np.zeros((512, 640, 4))
atlas[:, :512, :3], atlas[:, :512, 3] = rgb, a
gray = np.asarray(bark).astype(float)
atlas[:, 512:, :3] = (gray.mean(2, keepdims=True) * 0.6 + gray * 0.4) * 0.75
atlas[:, 512:, 3] = 255
atlas_img = Image.fromarray(np.clip(atlas, 0, 255).astype("uint8"), "RGBA").resize((512, 512), Image.LANCZOS)
atlas_img.save(os.path.join(OUT, "spruce.png"))
BR = 0.8  # Anteil des Astbilds an der Atlasbreite


def mesh_object(name, v, f, uv, normals, mat):
    m = bpy.data.meshes.new(name)
    v = np.array(v)
    m.from_pydata(np.stack([v[:, 0], -v[:, 2], v[:, 1]], 1).tolist(), [], f)
    layer = m.uv_layers.new(name="UVMap")
    for poly in m.polygons:
        poly.use_smooth = True
        for li in poly.loop_indices:
            layer.data[li].uv = uv[m.loops[li].vertex_index]
    if normals is not None:
        n = np.array(normals)
        n /= np.linalg.norm(n, axis=1)[:, None]
        m.normals_split_custom_set_from_vertices(np.stack([n[:, 0], -n[:, 2], n[:, 1]], 1).tolist())
    o = bpy.data.objects.new(name, m)
    bpy.context.collection.objects.link(o)
    m.materials.append(mat)
    return o


def textured(name, path, alpha=False):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    t = m.node_tree.nodes.new("ShaderNodeTexImage")
    t.image = bpy.data.images.load(path)
    b = m.node_tree.nodes["Principled BSDF"]
    m.node_tree.links.new(t.outputs["Color"], b.inputs["Base Color"])
    b.inputs["Roughness"].default_value = 0.95
    if alpha:
        m.node_tree.links.new(t.outputs["Alpha"], b.inputs["Alpha"])
    return m


def export(objs, name):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, name), export_format="GLB", use_selection=True,
                              export_materials="NONE", export_animations=False)


bpy.ops.wm.read_factory_settings(use_empty=True)
spruce_mat = textured("Spruce", os.path.join(OUT, "spruce.png"), True)


def spruce(name, height, width, whorls, per):
    v, f, uv, n = [], [], [], []
    sides = 6
    for ring, (y, r) in enumerate([(-0.3, 0.014), (height * 0.35, 0.009), (height * 0.99, 0.001)]):
        for s in range(sides + 1):
            a = 2 * math.pi * s / sides
            v.append([math.cos(a) * r * height, y, math.sin(a) * r * height])
            n.append([math.cos(a), 0.1, math.sin(a)])
            uv.append([BR + 0.01 + (1 - BR - 0.02) * s / sides, y / 3])
    for ring in range(2):
        for s in range(sides):
            i = ring * (sides + 1) + s
            f.append([i, i + sides + 1, i + sides + 2, i + 1])
    for w in range(whorls):
        k = (w + 0.3) / whorls
        y0 = height * (0.07 + 0.91 * k)
        length = width * ((1 - k) ** 0.75) * (0.75 + 0.25 * min(1, k * 8)) + 0.12
        for b in range(per if k < 0.85 else 3):
            a = 2 * math.pi * (b / per) + w * 2.4 + random.uniform(-0.25, 0.25)
            ln = length * random.uniform(0.75, 1.15)
            half = ln * 0.5 + 0.08
            d = np.array([math.cos(a), 0, math.sin(a)])
            side = np.array([-d[2], 0, d[0]])
            drop = ln * (0.75 - 0.75 * k)
            base = len(v)
            yb = y0 + random.uniform(-0.5, 0.5) * height / whorls
            for t in (0.0, 0.55, 1.0):
                mid = d * ln * t + [0, yb - drop * t ** 1.3 + 0.10 * ln * t * t, 0]
                for sgn in (-1, 0, 1):
                    v.append(mid + side * half * sgn - np.array([0, abs(sgn) * half * 0.95, 0]))
                    uv.append([BR * (0.5 + 0.5 * sgn), t * 0.98 + 0.01])
                    n.append(d * (0.35 + 0.5 * t) + side * sgn * 0.4 + [0, 0.75, 0])
            for r in range(2):
                for c in range(2):
                    i = base + r * 3 + c
                    f.append([i, i + 1, i + 4, i + 3])
    o = mesh_object(name, v, f, uv, n, spruce_mat)
    print(name, "Dreiecke", sum(len(x) - 2 for x in f))
    return o


specs = [("spruce_a", 13.0, 1.75, 22, 5), ("spruce_b", 9.0, 1.5, 17, 5), ("spruce_c", 4.2, 1.05, 11, 5)]
trees = [spruce(*s) for s in specs]
for o, s in zip(trees, specs):
    export([o], s[0] + ".glb")

# --- Fernbilder der Baeume ---
scene = bpy.context.scene
scene.render.engine = "CYCLES"
scene.cycles.samples = 48
scene.cycles.use_denoising = False
scene.render.film_transparent = True
scene.view_settings.view_transform = "Standard"
scene.render.resolution_x, scene.render.resolution_y = 256, 512
world = bpy.data.worlds.new("W")
world.use_nodes = True
world.node_tree.nodes["Background"].inputs[0].default_value = (1, 1, 1, 1)
scene.world = world
cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam"))
bpy.context.collection.objects.link(cam)
cam.data.type = "ORTHO"
scene.camera = cam
sheet = Image.new("RGBA", (768, 512))
for i, (o, s) in enumerate(zip(trees, specs)):
    for t in trees:
        t.hide_render = t is not o
    cam.data.ortho_scale = s[1] * 1.02
    cam.location = (0, -40, s[1] * 0.5)
    cam.rotation_euler = (math.pi / 2, 0, 0)
    scene.render.filepath = os.path.join(OUT, "_tmp.png")
    bpy.ops.render.render(write_still=True)
    im = np.asarray(Image.open(scene.render.filepath).convert("RGBA")).astype(float)
    mean = im[im[..., 3] > 128][:, :3].mean(0)
    im[..., :3] = np.where(im[..., 3:] > 60, im[..., :3], mean)
    sheet.paste(Image.fromarray(im.astype("uint8"), "RGBA"), (i * 256, 0))
os.remove(os.path.join(OUT, "_tmp.png"))
sheet.resize((768, 512)).save(os.path.join(OUT, "spruce_far.png"))

# --- Felsen verkleinern ---
for name, tris in (("rock_07", 420), ("rock_09", 260)):
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=os.path.join(SRC, name, name + ".gltf"))
    new = [o for o in bpy.data.objects if o not in before and o.type == "MESH"]
    bpy.ops.object.select_all(action="DESELECT")
    for o in new:
        o.select_set(True)
    bpy.context.view_layer.objects.active = new[0]
    if len(new) > 1:
        bpy.ops.object.join()
    o = bpy.context.view_layer.objects.active
    bpy.ops.object.parent_clear(type="CLEAR_KEEP_TRANSFORM")
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    size = max(o.dimensions)
    co = np.array([v.co[:] for v in o.data.vertices])
    c = (co.max(0) + co.min(0)) / 2
    for v in o.data.vertices:
        v.co = [(v.co[0] - c[0]) / size, (v.co[1] - c[1]) / size, (v.co[2] - co[:, 2].min()) / size]
    mod = o.modifiers.new("d", "DECIMATE")
    mod.ratio = tris / sum(len(p.vertices) - 2 for p in o.data.polygons)
    bpy.ops.object.modifier_apply(modifier="d")
    print(name, "Dreiecke", len(o.data.polygons), "Groesse", round(size, 2))
    export([o], name + ".glb")
    img = Image.open(os.path.join(SRC, name, "textures", name + "_diff_1k.jpg")).convert("RGB").resize((512, 512), Image.LANCZOS)
    a = np.asarray(img).astype(float)
    a = (a.mean(2, keepdims=True) * 0.75 + a * 0.25) * [1.0, 0.99, 0.95]
    Image.fromarray(np.clip(a, 0, 255).astype("uint8")).save(os.path.join(OUT, name + ".jpg"), quality=88)

# --- Grasbueschel: Halme aus der Poly-Haven-Vorlage zu einem Bild verteilen ---
g = Image.open(os.path.join(SRC, "grass_medium_02/textures/grass_medium_02_diff_1k.jpg")).convert("RGB")
ga = np.asarray(g).astype(float)
gal = np.clip((ga.max(2) - 22) / 25, 0, 1) * 255
rgba = Image.fromarray(np.dstack([ga, gal]).astype("uint8"), "RGBA")
blades = [rgba.crop(b) for b in [(25, 15, 80, 990), (110, 150, 165, 780), (375, 230, 420, 740), (655, 160, 735, 910), (885, 15, 990, 1000)]]
tuft = Image.new("RGBA", (512, 256), (0, 0, 0, 0))
for i in range(80):
    b = random.choice(blades)
    h = int(random.triangular(90, 245, 150))
    t = b.resize((max(6, int(b.width * h / b.height * 1.1)), h), Image.LANCZOS)
    if random.random() < 0.5:
        t = t.transpose(Image.FLIP_LEFT_RIGHT)
    pad = Image.new("RGBA", (h * 2, h * 2), (0, 0, 0, 0))
    pad.paste(t, (h - t.width // 2, 0))
    pad = pad.rotate(random.uniform(-24, 24), Image.BICUBIC)
    layer = Image.new("RGBA", tuft.size, (0, 0, 0, 0))
    layer.paste(pad, (int(random.uniform(40, 472)) - h, 256 - h))
    tuft.alpha_composite(layer)
t = np.asarray(tuft).astype(float)
mean = t[t[..., 3] > 200][:, :3].mean(0)
t[..., :3] = np.where(t[..., 3:] > 20, t[..., :3], mean)
Image.fromarray(t.astype("uint8"), "RGBA").save(os.path.join(OUT, "grass.png"))

# --- Bodentexturen ---
for src, dst, size, gray_mix in (("leafy_grass", "grass", 1024, 0.15), ("forest_ground_04", "earth", 1024, 0.1),
                                 ("ganges_river_pebbles", "gravel", 1024, 0.2), ("rock_face_03", "rock", 1024, 0.72)):
    im = Image.open(os.path.join(SRC, src, "diff.jpg")).convert("RGB").resize((size, size), Image.LANCZOS)
    a = np.asarray(im).astype(float)
    a = a.mean(2, keepdims=True) * gray_mix + a * (1 - gray_mix)
    Image.fromarray(a.astype("uint8")).save(os.path.join(OUT, "ground_%s.jpg" % dst), quality=88)
    Image.open(os.path.join(SRC, src, "nor.jpg")).convert("RGB").resize((512, 512), Image.LANCZOS).save(
        os.path.join(OUT, "ground_%s_n.png" % dst))
Image.open(os.path.join(SRC, "snow_02/nor.jpg")).convert("RGB").resize((512, 512), Image.LANCZOS).save(os.path.join(OUT, "snow_n.png"))

# Bodenbilder nebeneinander in einem Bild: Godot macht daraus einen Texturstapel.
def strip(files, size, out, **options):
    sheet = Image.new("RGB", (size * len(files), size))
    for i, name in enumerate(files):
        sheet.paste(Image.open(os.path.join(OUT, name)).convert("RGB").resize((size, size), Image.LANCZOS), (i * size, 0))
    sheet.save(os.path.join(OUT, out), **options)


strip(["ground_grass.jpg", "ground_earth.jpg", "ground_gravel.jpg", "ground_rock.jpg"], 1024, "ground_colors.jpg", quality=92)
strip(["ground_grass_n.png", "ground_earth_n.png", "ground_gravel_n.png", "ground_rock_n.png", "snow_n.png"], 512, "ground_normals.png")
for name in ["ground_grass.jpg", "ground_earth.jpg", "ground_gravel.jpg", "ground_rock.jpg", "ground_grass_n.png", "ground_earth_n.png", "ground_rock_n.png"]:
    os.remove(os.path.join(OUT, name))
