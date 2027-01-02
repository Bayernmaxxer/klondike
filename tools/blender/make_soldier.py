"""Baut aus der eingefrorenen Figur (bake_soldier.gd) einen leichten Soldaten mit geschultertem Gewehr für ganze Kolonnen.

Aufruf: python -I make_soldier.py <vorlage.json> <zielordner>
Grau (Jacke) und reines Blau (Hose) sind Platzhalter, world/troops/soldier.gdshader färbt sie je Truppe ein.
"""
import json
import math
import sys

import bpy

COLORS = {"Coat": (0.62, 0.62, 0.62), "Trousers": (0.0, 0.0, 1.0), "Boots": (0.05, 0.035, 0.03), "Face": (0.42, 0.25, 0.18),
          "Hands": (0.16, 0.10, 0.06), "Hair": (0.08, 0.05, 0.03), "Hat": (0.27, 0.20, 0.13)}
SHARE = {"Coat": 0.26, "Trousers": 0.34, "Boots": 0.20, "Face": 0.09, "Hands": 0.14, "Hair": 0.2, "Hat": 0.3}


def add(name, points, faces, color):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata([(x, -z, y) for x, y, z in points], [], faces)
    layer = mesh.color_attributes.new("Color", "FLOAT_COLOR", "POINT")
    for entry in layer.data:
        entry.color = (*color, 1.0)
    thing = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(thing)
    return thing


def tube(name, rings, color, sides=6):
    """Ringe aus (Mitte, Radius x, Radius z)."""
    points, faces = [], []
    for (x, y, z), rx, rz in rings:
        points += [(x + math.cos(math.tau * i / sides) * rx, y, z + math.sin(math.tau * i / sides) * rz) for i in range(sides)]
    for r in range(len(rings) - 1):
        for i in range(sides):
            a, b = r * sides + i, r * sides + (i + 1) % sides
            faces.append((a, b, b + sides, a + sides))
    faces += [tuple(range(sides))[::-1], tuple(range(len(points) - sides, len(points)))]
    thing = add(name, points, faces, color)
    bpy.context.view_layer.objects.active = thing
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.mesh.normals_make_consistent(inside=False)
    bpy.ops.object.mode_set(mode="OBJECT")
    return thing


parts = json.load(open(sys.argv[-2]))
bpy.ops.wm.read_factory_settings(use_empty=True)
things = []
for name, part in parts.items():
    if name not in COLORS:
        continue
    flat = part["faces"]
    # Godot dreht Flächen im Uhrzeigersinn, Blender umgekehrt.
    thing = add(name, part["points"], [(flat[i], flat[i + 2], flat[i + 1]) for i in range(0, len(flat), 3)], COLORS[name])
    bpy.context.view_layer.objects.active = thing
    weld = thing.modifiers.new("weld", "WELD")
    weld.merge_threshold = 0.002
    less = thing.modifiers.new("less", "DECIMATE")
    less.ratio = SHARE[name]
    for modifier in ("weld", "less"):
        bpy.ops.object.modifier_apply(modifier=modifier)
    for polygon in thing.data.polygons:
        polygon.use_smooth = True
    things.append(thing)
dark, steel, wood = (0.05, 0.035, 0.025), (0.09, 0.09, 0.10), (0.20, 0.10, 0.05)
things += [tube("Belt", [((0, 0.985, 0.02), 0.185, 0.145), ((0, 1.035, 0.02), 0.18, 0.142)], dark, 10),
           tube("Stock", [((-0.285, 0.70, 0.13), 0.022, 0.05), ((-0.275, 0.95, 0.11), 0.022, 0.035), ((-0.25, 1.45, 0.05), 0.02, 0.022)], wood),
           tube("Barrel", [((-0.25, 1.40, 0.055), 0.013, 0.013), ((-0.225, 1.93, -0.01), 0.011, 0.011)], steel, 5)]
material = bpy.data.materials.new("Soldier")
bpy.ops.object.select_all(action="DESELECT")
for thing in things:
    thing.data.materials.append(material)
    thing.select_set(True)
bpy.context.view_layer.objects.active = things[0]
bpy.ops.object.join()
joined = bpy.context.view_layer.objects.active
joined.data.calc_loop_triangles()
print("soldier", len(joined.data.loop_triangles), "Dreiecke")
bpy.ops.export_scene.gltf(filepath=f"{sys.argv[-1]}/soldier.glb", export_format="GLB", export_vertex_color="ACTIVE", export_all_vertex_colors=False, export_materials="EXPORT", use_selection=True)
