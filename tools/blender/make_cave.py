"""Baut das Innere des alten Stollens: Kugelketten verschmelzen zu Gängen und Kammern (eigene Arbeit).

Aufruf: python make_cave.py <ziel.glb> <ziel.json>
Achsen: y oben, der Eingang liegt bei z = 0, hinein geht es nach -z.
"""
import json
import math
import sys

import bpy
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

OUT, INFO = sys.argv[1:3]
# x, y (Mitte), z, Radius, Boden
MAIN = [(0, 1.15, 2.0, 1.45, 0), (0, 1.15, -14, 1.45, 0), (2.5, 1.0, -22, 1.6, -0.3), (5, 1.9, -33, 5.0, -0.8)]
RIGHT = [(5, 1.0, -33, 2.4, -0.8), (13, 0.8, -36.5, 1.5, -0.9), (20, 0.4, -34, 1.45, -1.1), (26, 1.1, -31, 3.9, -1.3)]
LEFT = [(5, 1.0, -33, 2.4, -0.8), (0, 0.6, -42, 1.5, -1.2), (-6, -0.2, -50, 1.6, -2.0), (-10, 1.0, -60, 6.2, -2.6)]
bpy.ops.wm.read_factory_settings(use_empty=True)
rng = np.random.default_rng(1898)


def chain(points):
    result = []
    for a, c in zip(points, points[1:]):
        a, c = np.array(a, float), np.array(c, float)
        n = max(2, int(np.linalg.norm(c[:3] - a[:3]) / (min(a[3], c[3]) * 0.4)))
        for i in range(n):
            t = i / n
            p = a + (c - a) * t
            p[3] = a[3] + (c[3] - a[3]) * max(0.0, (t - 0.72) / 0.28 if c[3] > 3 else t) if c[3] > a[3] else c[3] + (a[3] - c[3]) * max(0.0, 1 - t / 0.35)
            result.append(p)
    return result + [np.array(points[-1], float)]


balls = np.array(chain(MAIN) + chain(RIGHT) + chain(LEFT))
bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=3, radius=1)
unit = bpy.context.object
co = np.array([v.co[:] for v in unit.data.vertices])
tri = [list(p.vertices) for p in unit.data.polygons]
bpy.data.objects.remove(unit)
verts, faces = [], []
for x, y, z, r, _ in balls:
    start = len(verts)
    wide = 1.0 if r < 2.6 else 1.15
    verts += (co * [r * wide, r * wide, r * (0.95 if r < 2.6 else 0.78)] + [x, -z, y]).tolist()
    faces += [[i + start for i in f] for f in tri]
mesh = bpy.data.meshes.new("Rock")
mesh.from_pydata(verts, [], faces)
rock = bpy.data.objects.new("Rock", mesh)
bpy.context.collection.objects.link(rock)
bpy.context.view_layer.objects.active = rock


def apply(kind, **setup):
    mod = rock.modifiers.new(kind, kind)
    for key, value in setup.items():
        setattr(mod, key, value)
    bpy.ops.object.modifier_apply(modifier=mod.name)


apply("REMESH", mode="VOXEL", voxel_size=0.24)
apply("SMOOTH", factor=0.5, iterations=3)
p = np.array([v.co[:] for v in rock.data.vertices])
n = np.array([v.normal[:] for v in rock.data.vertices])


def noise(q, scale, seed):
    k = np.random.default_rng(seed).normal(0, 1, (7, 3)) * scale
    f = np.random.default_rng(seed + 1).uniform(0, 6.28, 7)
    return np.sin(q @ k.T + f).mean(1) * 1.6


rough = noise(p, 0.55, 3) * 0.30 + np.abs(noise(p, 1.5, 5)) * 0.26 + noise(p, 3.4, 9) * 0.07
radius = np.array([balls[np.argmin(np.linalg.norm(balls[:, :3] - [q[0], q[2], -q[1]], axis=1)), 3] for q in p])
p += n * (rough * np.clip(radius / 2.2, 0.5, 1.4))[:, None]


def floor_height(x, z):
    w = 1 / (((balls[:, 0] - x) ** 2 + (balls[:, 2] - z) ** 2) + 1.5) ** 2
    return float((balls[:, 4] * w).sum() / w.sum())


low = np.array([floor_height(q[0], -q[1]) for q in p]) + noise(p * [1, 1, 0], 1.1, 21) * 0.05
p[:, 2] = np.where(p[:, 2] < low, low - 0.02 * (low - p[:, 2]), p[:, 2])
rock.data.vertices.foreach_set("co", p.ravel())
rock.data.update()
apply("DECIMATE", ratio=min(1.0, 11000 / (2 * len(rock.data.polygons))))
rock.data.flip_normals()
layer = rock.data.uv_layers.new(name="UVMap")
for poly in rock.data.polygons:
    poly.use_smooth = True
    a = int(np.argmax(np.abs(poly.normal)))
    u, v = [(1, 2), (0, 2), (0, 1)][a]
    for loop, i in zip(poly.loop_indices, poly.vertices):
        q = rock.data.vertices[i].co
        layer.data[loop].uv = (q[u] * 0.33, q[v] * 0.33)
mat = bpy.data.materials.new("Stone")
rock.data.materials.append(mat)

# Adern an den Kammerwänden
tree = BVHTree.FromPolygons([v.co[:] for v in rock.data.vertices], [list(f.vertices) for f in rock.data.polygons])
veins = []
for (x, y, z), turn, up in (((5, 0.9, -33), 0.5, 0.05), ((5, 0.9, -33), 2.0, 0.12), ((26, 0.4, -31), 0.2, 0.1), ((26, 0.4, -31), 1.6, 0.0), ((26, 0.4, -31), -1.2, 0.08),
                            ((-10, -0.9, -60), 2.6, 0.05), ((-10, -0.9, -60), -2.0, 0.1), ((-10, -0.9, -60), 1.3, 0.0)):
    way = Vector((math.sin(turn), -math.cos(turn), up)).normalized()
    hit, normal, _, _ = tree.ray_cast(Vector((x, -z, y)), way)
    veins.append({"at": [round(hit.x, 3), round(hit.z, 3), round(-hit.y, 3)], "normal": [round(-way.x, 3), round(-way.z, 3), round(way.y, 3)]})
beams = [[0, round(floor_height(0, z), 3), z] for z in (-1.0, -4.5, -8.0, -11.5)]
json.dump({"veins": veins, "beams": beams, "camp": [-10.0, round(floor_height(-10, -61), 3), -61.0]}, open(INFO, "w"), indent=1)
bpy.ops.object.select_all(action="SELECT")
bpy.ops.export_scene.gltf(filepath=OUT, export_format="GLB", export_yup=True, export_image_format="NONE", export_animations=False)
print("Dreiecke", sum(len(f.vertices) - 2 for f in rock.data.polygons), json.dumps(veins))
