"""Baut aus den eingefrorenen Schritten (bake_climbers.gd) zwei sehr leichte Kletterer mit Gepäck.

Aufruf: python -I make_climbers.py <vorlage.json> <zielordner>
"""
import json
import sys

import bpy

COLORS = {"Coat": (0.62, 0.62, 0.62), "CoatTail": (0.62, 0.62, 0.62), "Trousers": (0.13, 0.12, 0.11), "Boots": (0.05, 0.04, 0.035),
          "Face": (0.42, 0.25, 0.18), "Hands": (0.16, 0.10, 0.06), "Hair": (0.08, 0.05, 0.03), "Hat": (0.10, 0.08, 0.065), "Cap": (0.10, 0.08, 0.065), "Scarf": (0.28, 0.09, 0.07)}
SHARE = {"Coat": 0.128, "CoatTail": 0.174, "Trousers": 0.162, "Boots": 0.104, "Face": 0.035, "Hands": 0.081, "Hair": 0.116, "Hat": 0.174, "Cap": 0.174, "Scarf": 0.174}


def add(name, points, faces, color):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata([(x, -z, y) for x, y, z in points], [], faces)
    layer = mesh.color_attributes.new("Color", "FLOAT_COLOR", "POINT")
    for entry in layer.data:
        entry.color = (*color, 1.0)
    thing = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(thing)
    return thing


def box(name, center, size, color, lean=0.42):
    import math
    points = []
    for i in range(8):
        x, y, z = [(1 if i >> k & 1 else -1) * size[k] / 2 for k in range(3)]
        y, z = y * math.cos(lean) - z * math.sin(lean), y * math.sin(lean) + z * math.cos(lean)
        points.append((center[0] + x, center[1] + y, center[2] + z))
    quads = [(0, 2, 3, 1), (4, 5, 7, 6), (0, 1, 5, 4), (2, 6, 7, 3), (0, 4, 6, 2), (1, 3, 7, 5)]
    return add(name, points, quads, color)


steps = json.load(open(sys.argv[-2]))
for number, parts in enumerate(steps):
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
    top = max(p[1] for p in parts["Coat"]["points"])
    chest = [p for p in parts["Coat"]["points"] if p[1] > top - 0.35]
    back = min(p[2] for p in chest)
    things += [box("Pack", (0, top - 0.24, back - 0.10), (0.42, 0.62, 0.28), (0.34, 0.28, 0.19)),
               box("Roll", (0, top + 0.10, back - 0.02), (0.54, 0.16, 0.18), (0.44, 0.40, 0.31))]
    material = bpy.data.materials.new("Climber")
    for thing in things:
        thing.data.materials.append(material)
        thing.select_set(True)
    bpy.context.view_layer.objects.active = things[0]
    bpy.ops.object.join()
    joined = bpy.context.view_layer.objects.active
    joined.data.calc_loop_triangles()
    print("climber", number, len(joined.data.loop_triangles), "Dreiecke")
    bpy.ops.export_scene.gltf(filepath=f"{sys.argv[-1]}/climber_{'ab'[number]}.glb", export_format="GLB", export_vertex_color="ACTIVE", export_all_vertex_colors=False, export_materials="EXPORT", use_selection=True)
