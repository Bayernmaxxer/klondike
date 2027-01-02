class_name Furniture
extends RefCounted
## Einrichtung: fertige Modelle aus Props und einfache Möbel aus Brettern, die hier zusammengesetzt werden.

## Platz, den man nicht betreten kann (Breite, Höhe, Tiefe).
const SOLID := {
	"table": Vector3(1.3, 0.8, 0.9), "barrel": Vector3(0.7, 0.9, 0.7), "crate_a": Vector3(0.8, 0.7, 0.8), "crate_b": Vector3(0.8, 0.7, 0.8),
	"stove": Vector3(0.8, 1.1, 0.8), "bench": Vector3(1.6, 0.5, 0.45), "chest": Vector3(0.9, 0.6, 0.6), "stool": Vector3(0.35, 0.45, 0.35),
	"lumber": Vector3(1.0, 0.7, 2.6), "stump": Vector3(0.6, 0.6, 0.6), "sled": Vector3(0.7, 0.8, 2.4), "sack": Vector3(0.6, 0.5, 0.5),
	"woodpile": Vector3(1.0, 0.7, 0.5), "bed": Vector3(1.1, 0.6, 2.0), "press": Vector3(1.3, 1.6, 1.1), "oven": Vector3(1.9, 2.0, 1.4),
	"cell": Vector3(2.8, 2.6, 3.2), "piano": Vector3(1.5, 1.3, 0.7), "altar": Vector3(1.6, 1.0, 0.7), "hearth": Vector3(2.0, 3.0, 0.9),
	"sofa": Vector3(1.9, 0.9, 0.85), "billiard": Vector3(2.5, 0.9, 1.4), "bath": Vector3(1.7, 0.75, 0.85), "gramophone": Vector3(0.6, 1.2, 0.5),
	"grand_piano": Vector3(1.6, 1.1, 2.0), "vault": Vector3(2.4, 2.6, 0.8),
}
const GOODS: Array[String] = ["Paint#8a4a36", "Paint#4f6277", "Paint#8f7a4e", "Tex_Bark", "Metal", "White", "Paint#3f5a44", "Canvas"]


## `cold`: Ofen und Kamin sind aus.
static func add(room: Node3D, thing: Array, cold := false) -> void:
	var kind: String = thing[0]
	var at := Vector3(thing[1], thing[5] if thing.size() > 5 else 0.0, thing[2])
	var length: float = thing[4] if thing.size() > 4 else 0.0
	var node := Node3D.new()
	node.position = at
	node.rotation.y = deg_to_rad(thing[3])
	room.add_child(node)
	var solid: Vector3 = SOLID.get(kind, Vector3.ZERO)
	match kind:
		"counter":
			box(node, Vector3(0, 0.5, 0), Vector3(length, 1.0, 0.55), "Planks")
			box(node, Vector3(0, 1.03, 0), Vector3(length + 0.16, 0.06, 0.72), "Wood")
			solid = Vector3(length, 1.1, 0.7)
		"shelf", "bottles":
			_shelf(node, length, kind == "bottles")
			solid = Vector3(length, 2.2, 0.45)
		"bed":
			_bed(node)
		"screen":
			for i in 3:
				box(node, Vector3((i - 1) * length / 3.0, 0.95, 0.06 * (i % 2)), Vector3(length / 3.0 - 0.02, 1.8, 0.03), "Canvas")
			solid = Vector3(length, 1.8, 0.1)
		"rug":
			box(node, Vector3(0, 0.012, 0), Vector3(length, 0.02, length * 0.62), "Cloth#7a2f28")
			box(node, Vector3(0, 0.02, 0), Vector3(length - 0.3, 0.02, length * 0.62 - 0.3), "Cloth#a98a55")
			box(node, Vector3(0, 0.028, 0), Vector3(length - 0.42, 0.02, length * 0.62 - 0.42), "Cloth#5e2a28")
		"platform":
			# Schlafplatz: Bretter auf Treibholz, darauf Felle
			box(node, Vector3(0, 0.2, 0), Vector3(length, 0.4, 1.4), "Driftwood")
			for i in int(length / 0.9):
				box(node, Vector3(-length / 2.0 + 0.5 + i * 0.9, 0.43, 0.04 * (i % 3) - 0.04), Vector3(0.95, 0.07, 1.34), "Hide" if i % 2 == 0 else "Cloth#8d7a62", 0.07 * (i % 3 - 1))
			box(node, Vector3(-length / 2.0 + 0.35, 0.53, -0.4), Vector3(0.5, 0.16, 0.34), "Hide", 0.2)
			solid = Vector3(length, 0.6, 1.4)
		"oil_lamp":
			box(node, Vector3(0, 0.25, 0), Vector3(0.36, 0.5, 0.3), "Driftwood")
			box(node, Vector3(0, 0.53, 0), Vector3(0.52, 0.07, 0.26), "Stone")
			for i in 5:
				box(node, Vector3(-0.18 + i * 0.09, 0.59, 0.09), Vector3(0.05, 0.05, 0.02), "Embers")
			_glow(node, Vector3(0, 0.85, 0.35), 4.6)
		"line":
			_laundry(node, length)
		"pole":
			box(node, Vector3(0, length / 2.0 - 0.2, 0), Vector3(0.11, length + 0.4, 0.11), "Wood")
		"loaves":
			for i in 7:
				box(node, Vector3(-1.2 + i * 0.4, 1.12, 0.05 * (i % 2)), Vector3(0.3, 0.13, 0.17), "Birch", 0.3 * (i % 3))
		"papers":
			for i in 5:
				box(node, Vector3(0.25 * (i % 2) - 0.1, 0.82 + 0.05 * (i / 2), 0.15 * (i % 3) - 0.1), Vector3(0.34, 0.05, 0.24), "White", i * 0.4)
		"scales":
			box(node, Vector3(0, 1.09, 0), Vector3(0.34, 0.05, 0.18), "Wood")
			box(node, Vector3(0, 1.28, 0), Vector3(0.03, 0.38, 0.03), "Nugget")
			box(node, Vector3(0, 1.46, 0), Vector3(0.5, 0.025, 0.025), "Nugget")
			for side: float in [-0.23, 0.23]:
				box(node, Vector3(side, 1.24, 0), Vector3(0.16, 0.015, 0.16), "Nugget")
				box(node, Vector3(side, 1.35, 0), Vector3(0.008, 0.2, 0.008), "Metal")
		"press":
			box(node, Vector3(0, 0.45, 0), Vector3(1.2, 0.12, 0.9), "Metal")
			for side: float in [-0.52, 0.52]:
				box(node, Vector3(side, 0.85, 0), Vector3(0.12, 1.7, 0.16), "Metal")
			box(node, Vector3(0, 1.65, 0), Vector3(1.2, 0.14, 0.2), "Metal")
			box(node, Vector3(0, 1.1, 0), Vector3(0.1, 1.0, 0.1), "Nugget")
			box(node, Vector3(0, 0.62, 0), Vector3(0.8, 0.1, 0.6), "Dark")
			box(node, Vector3(0.35, 1.3, 0.3), Vector3(0.05, 0.05, 0.7), "Wood")
		"oven":
			box(node, Vector3(0, 1.0, 0), Vector3(1.9, 2.0, 1.3), "Stone")
			box(node, Vector3(0, 1.0, 0.66), Vector3(0.8, 0.5, 0.03), "Dark")
			box(node, Vector3(0, 0.84, 0.68), Vector3(0.66, 0.12, 0.03), "Embers")
			_glow(node, Vector3(0, 1.0, 1.1), 3.2)
		"hearth":
			box(node, Vector3(0, 1.5, -0.1), Vector3(2.0, 3.4, 0.5), "Stone")
			box(node, Vector3(0, 0.12, 0.3), Vector3(2.1, 0.24, 0.5), "Stone")
			box(node, Vector3(0, 0.72, 0.16), Vector3(1.0, 0.95, 0.04), "Dark")
			box(node, Vector3(0, 1.45, 0.25), Vector3(2.2, 0.12, 0.4), "Wood")
			box(node, Vector3(0, 0.34, 0.24), Vector3(0.7, 0.14, 0.16), "Dark" if cold else "Embers")
			for i in 3:
				box(node, Vector3(-0.2 + i * 0.2, 0.46, 0.26), Vector3(0.12, 0.5, 0.1), "Tex_Bark", 0.0, 1.2 - i * 1.1)
			if not cold:
				_glow(node, Vector3(0, 0.7, 0.8), 6.0)
		"cell":
			for i in 15:
				box(node, Vector3(-1.35 + i * 0.193, 1.3, 1.6), Vector3(0.035, 2.6, 0.035), "Metal")
				box(node, Vector3(-1.4, 1.3, -1.6 + i * 0.228), Vector3(0.035, 2.6, 0.035), "Metal")
			for y: float in [0.06, 1.3, 2.55]:
				box(node, Vector3(0, y, 1.6), Vector3(2.8, 0.06, 0.06), "Metal")
				box(node, Vector3(-1.4, y, 0), Vector3(0.06, 0.06, 3.2), "Metal")
			var bunk := Node3D.new()
			bunk.position = Vector3(0.75, 0, -0.4)
			node.add_child(bunk)
			_bed(bunk)
		"flag":
			box(node, Vector3(0, 2.15, 0), Vector3(0.9, 0.55, 0.02), "Cloth#8f2a22")
			box(node, Vector3(-0.27, 2.28, 0.015), Vector3(0.36, 0.27, 0.02), "Cloth#2c3a5c")
		"piano":
			box(node, Vector3(0, 0.65, -0.1), Vector3(1.5, 1.3, 0.4), "Paint#3a2418")
			box(node, Vector3(0, 0.72, 0.2), Vector3(1.4, 0.08, 0.32), "Paint#3a2418")
			box(node, Vector3(0, 0.77, 0.24), Vector3(1.28, 0.03, 0.18), "White")
			for i in 18:
				if i % 7 not in [2, 6]:
					box(node, Vector3(-0.6 + i * 0.07, 0.795, 0.21), Vector3(0.03, 0.03, 0.1), "Dark")
			for side: float in [-0.65, 0.65]:
				box(node, Vector3(side, 0.34, 0.28), Vector3(0.09, 0.68, 0.09), "Paint#3a2418")
		"toboggan":
			for i in 5:
				box(node, Vector3((i - 2) * 0.105, 0.20, 0), Vector3(0.095, 0.03, 1.35), "Cloth#a3262b" if i % 2 == 0 else "Cloth#b9342f")
			for side: float in [-0.24, 0.24]:
				box(node, Vector3(side, 0.05, -0.05), Vector3(0.035, 0.05, 1.45), "Metal")
				box(node, Vector3(side, 0.24, 0.72), Vector3(0.035, 0.34, 0.04), "Metal")
				for z: float in [-0.45, 0.0, 0.45]:
					box(node, Vector3(side, 0.12, z), Vector3(0.04, 0.14, 0.05), "Wood")
			for z: float in [-0.45, 0.45]:
				box(node, Vector3(0, 0.175, z), Vector3(0.54, 0.03, 0.06), "Wood")
			box(node, Vector3(0, 0.40, 0.72), Vector3(0.52, 0.035, 0.035), "Wood")
		"snowshoes":
			for side: float in [-1.0, 1.0]:
				var shoe := Node3D.new()
				shoe.position = Vector3(side * 0.24, 0.48, 0)
				shoe.rotation = Vector3(0.08, side * 0.3, side * 0.1)
				node.add_child(shoe)
				for edge: float in [-1.0, 1.0]:
					box(shoe, Vector3(edge * 0.13, 0.05, 0), Vector3(0.03, 0.66, 0.035), "Wood")
					box(shoe, Vector3(edge * 0.072, 0.44, 0), Vector3(0.03, 0.18, 0.035), "Wood", 0.0, edge * 0.75)
					box(shoe, Vector3(edge * 0.07, -0.36, 0), Vector3(0.03, 0.22, 0.035), "Wood", 0.0, -edge * 0.62)
				for i in 7:
					box(shoe, Vector3(0, -0.22 + i * 0.09, 0), Vector3(0.24, 0.014, 0.014), "Hide", 0.0, 0.35 if i % 2 == 0 else -0.35)
				for x: float in [-0.06, 0.06]:
					box(shoe, Vector3(x, 0.05, 0), Vector3(0.014, 0.62, 0.014), "Hide")
				box(shoe, Vector3(0, 0.02, 0.02), Vector3(0.26, 0.06, 0.03), "Hide")
		"spyglass":
			for i in 3:
				var turn := TAU * i / 3.0
				var leg := Node3D.new()
				leg.position = Vector3(0, 1.15, 0)
				leg.rotation = Vector3(0, turn, 0)
				node.add_child(leg)
				var wood := Node3D.new()
				wood.rotation.x = 0.36
				leg.add_child(wood)
				box(wood, Vector3(0, -0.62, 0), Vector3(0.045, 1.3, 0.045), "Wood")
			box(node, Vector3(0, 1.2, 0), Vector3(0.12, 0.1, 0.12), "Metal")
			var tube := Node3D.new()
			tube.position = Vector3(0, 1.32, 0)
			tube.rotation.x = 0.14
			node.add_child(tube)
			for part: Array in [[0.26, 0.10, 0.42], [-0.06, 0.082, 0.3], [-0.3, 0.066, 0.26]]:
				box(tube, Vector3(0, 0, part[0]), Vector3(part[1], part[1], part[2]), "Nugget")
			box(tube, Vector3(0, 0, 0.475), Vector3(0.12, 0.12, 0.03), "Dark")
			box(tube, Vector3(0, 0, -0.44), Vector3(0.085, 0.085, 0.03), "Dark")
		"sofa":
			for part: Array in [[0.0, 0.32, 0.05, 1.9, 0.24, 0.8], [0.0, 0.72, -0.32, 1.9, 0.62, 0.16], [-0.88, 0.5, 0.05, 0.16, 0.42, 0.8], [0.88, 0.5, 0.05, 0.16, 0.42, 0.8]]:
				box(node, Vector3(part[0], part[1], part[2]), Vector3(part[3], part[4], part[5]), "Cloth#6e2430")
			for side: float in [-0.43, 0.43]:
				box(node, Vector3(side, 0.47, 0.1), Vector3(0.8, 0.1, 0.66), "Cloth#82303c")
			box(node, Vector3(0, 1.06, -0.32), Vector3(2.0, 0.07, 0.2), "Paint#3a2418")
			for corner: Vector2 in [Vector2(-0.85, -0.3), Vector2(0.85, -0.3), Vector2(-0.85, 0.38), Vector2(0.85, 0.38)]:
				box(node, Vector3(corner.x, 0.1, corner.y), Vector3(0.08, 0.2, 0.08), "Paint#3a2418")
		"billiard":
			box(node, Vector3(0, 0.74, 0), Vector3(2.4, 0.2, 1.3), "Paint#4a2a18")
			box(node, Vector3(0, 0.85, 0), Vector3(2.16, 0.02, 1.06), "Cloth#1f5a3a")
			for side: float in [-1.0, 1.0]:
				box(node, Vector3(0, 0.88, side * 0.59), Vector3(2.4, 0.08, 0.12), "Paint#4a2a18")
				box(node, Vector3(side * 1.14, 0.88, 0), Vector3(0.12, 0.08, 1.3), "Paint#4a2a18")
				for end: float in [-1.0, 1.0]:
					box(node, Vector3(side * 1.0, 0.33, end * 0.5), Vector3(0.16, 0.66, 0.16), "Paint#4a2a18")
			for i in 6:
				ball(node, Vector3(0.45 + 0.07 * (i % 3), 0.89, -0.12 + 0.11 * (i / 2)), 0.032, ["White", "Cloth#a3262b", "Nugget"][i % 3])
			ball(node, Vector3(-0.55, 0.89, 0.1), 0.032, "White")
			box(node, Vector3(-0.3, 0.94, 0.25), Vector3(1.4, 0.025, 0.025), "Birch", 0.25)
		"chandelier":
			box(node, Vector3(0, 0.62, 0), Vector3(0.03, 1.0, 0.03), "Nugget")
			for ring: Array in [[0.55, 0.1, 10], [0.3, 0.34, 6]]:
				for i in int(ring[2]):
					var angle: float = TAU * i / float(ring[2])
					var out := Vector3(sin(angle), 0, cos(angle)) * float(ring[0])
					box(node, out * 0.5 + Vector3.UP * ring[1], Vector3(0.025, 0.025, ring[0]), "Nugget", angle)
					box(node, out + Vector3.UP * (ring[1] + 0.07), Vector3(0.03, 0.12, 0.03), "White")
					box(node, out + Vector3.UP * (ring[1] + 0.15), Vector3(0.022, 0.05, 0.022), "Embers")
					box(node, out + Vector3.UP * (ring[1] - 0.09), Vector3(0.03, 0.12, 0.03), "Quartz", 0.7)
			ball(node, Vector3(0, 0.0, 0), 0.07, "Nugget")
			_glow(node, Vector3(0, -0.15, 0), 8.0, Color(1.0, 0.80, 0.50))
		"bath":
			for side: float in [-1.0, 1.0]:
				box(node, Vector3(0, 0.45, side * 0.38), Vector3(1.6, 0.5, 0.07), "Quartz")
				box(node, Vector3(side * 0.8, 0.5, 0), Vector3(0.07, 0.6, 0.8), "Quartz")
				for end: float in [-1.0, 1.0]:
					box(node, Vector3(side * 0.62, 0.1, end * 0.28), Vector3(0.12, 0.2, 0.12), "Nugget")
			box(node, Vector3(0, 0.23, 0), Vector3(1.6, 0.06, 0.76), "White")
			box(node, Vector3(0, 0.56, 0), Vector3(1.54, 0.02, 0.7), "Quartz")
			box(node, Vector3(0.84, 0.95, 0), Vector3(0.05, 0.36, 0.05), "Nugget")
			box(node, Vector3(0.74, 1.1, 0), Vector3(0.24, 0.05, 0.05), "Nugget")
		"gramophone":
			box(node, Vector3(0, 0.38, 0), Vector3(0.56, 0.76, 0.46), "Paint#3a2418")
			box(node, Vector3(0, 0.84, 0), Vector3(0.4, 0.15, 0.36), "Wood")
			box(node, Vector3(0, 0.925, 0), Vector3(0.28, 0.015, 0.28), "Dark")
			for i in 7:
				var wide := 0.05 + 0.065 * i
				box(node, Vector3(0.02 * i, 1.05 + 0.055 * i, -0.1 + 0.05 * i), Vector3(wide, wide, 0.055), "Nugget")
		"grand_piano":
			box(node, Vector3(0, 0.78, -0.1), Vector3(1.5, 0.3, 1.5), "Paint#16120f")
			box(node, Vector3(-0.28, 0.78, -1.05), Vector3(0.94, 0.3, 0.5), "Paint#16120f")
			box(node, Vector3(-0.5, 1.35, -0.3), Vector3(0.05, 1.2, 1.6), "Paint#16120f", 0.0, 0.62)
			box(node, Vector3(0, 0.74, 0.78), Vector3(1.5, 0.1, 0.34), "Paint#16120f")
			box(node, Vector3(0, 0.81, 0.8), Vector3(1.3, 0.03, 0.2), "White")
			for i in 18:
				if i % 7 not in [2, 6]:
					box(node, Vector3(-0.6 + i * 0.07, 0.835, 0.76), Vector3(0.03, 0.03, 0.11), "Dark")
			for leg: Vector2 in [Vector2(-0.62, 0.6), Vector2(0.62, 0.6), Vector2(-0.3, -1.1)]:
				box(node, Vector3(leg.x, 0.33, leg.y), Vector3(0.12, 0.66, 0.12), "Paint#16120f")
		"portrait":
			box(node, Vector3.ZERO, Vector3(0.95, 1.2, 0.05), "Nugget")
			box(node, Vector3(0, 0, 0.02), Vector3(0.78, 1.03, 0.04), "Cloth#3a3328")
			box(node, Vector3(0, -0.3, 0.035), Vector3(0.5, 0.42, 0.03), "Cloth#23262e")
			box(node, Vector3(0, -0.16, 0.045), Vector3(0.1, 0.14, 0.03), "White")
			box(node, Vector3(0, 0.07, 0.045), Vector3(0.2, 0.27, 0.03), "Birch")
			box(node, Vector3(0, 0.0, 0.055), Vector3(0.15, 0.07, 0.03), "Cloth#3b2a1d")
			box(node, Vector3(0, 0.22, 0.055), Vector3(0.42, 0.04, 0.03), "Cloth#1d1a18")
			box(node, Vector3(0, 0.3, 0.05), Vector3(0.24, 0.15, 0.03), "Cloth#1d1a18")
		"bear_rug":
			box(node, Vector3(0, 0.05, 0), Vector3(1.1, 0.07, 1.5), "Cloth#4a3020")
			box(node, Vector3(0, 0.055, 0.1), Vector3(0.7, 0.09, 1.7), "Cloth#543626")
			for side: float in [-1.0, 1.0]:
				box(node, Vector3(side * 0.66, 0.045, 0.6), Vector3(0.62, 0.06, 0.3), "Cloth#4a3020", -side * 0.5)
				box(node, Vector3(side * 0.62, 0.045, -0.62), Vector3(0.56, 0.06, 0.3), "Cloth#4a3020", side * 0.5)
				ball(node, Vector3(side * 0.16, 0.34, 0.98), 0.07, "Cloth#3e281a")
				ball(node, Vector3(side * 0.08, 0.27, 1.27), 0.018, "Dark")
			ball(node, Vector3(0, 0.18, 1.08), 0.2, "Cloth#543626")
			ball(node, Vector3(0, 0.14, 1.29), 0.1, "Cloth#7a5a40")
			ball(node, Vector3(0, 0.17, 1.385), 0.03, "Dark")
		"hides":
			box(node, Vector3(0, 2.1, 0), Vector3(length, 0.06, 0.06), "Wood")
			for i in int(length / 0.55):
				var tall := 1.0 + 0.25 * ((i * 5) % 3)
				box(node, Vector3(-length / 2.0 + 0.35 + i * 0.55, 2.08 - tall / 2.0, 0.05), Vector3(0.44, tall, 0.06), ["Hide", "Cloth#5c4632", "Cloth#8b8378", "Cloth#4a3020", "White"][i % 5])
		"stage":
			box(node, Vector3(0, 0.22, 0), Vector3(length, 0.44, 2.4), "Planks")
			box(node, Vector3(0, 0.46, 1.16), Vector3(length, 0.06, 0.12), "Nugget")
			for i in int(length / 0.34):
				box(node, Vector3(-length / 2.0 + 0.17 + i * 0.34, 2.0, -1.1 + 0.05 * (i % 2)), Vector3(0.34, 3.1, 0.06), "Cloth#7c1f2a" if i % 2 == 0 else "Cloth#651822")
			solid = Vector3(length, 0.9, 2.4)
		"bars":
			for i in int(length / 0.16):
				if absf(fposmod(i * 0.16, 2.1) - 1.05) > 0.3:
					box(node, Vector3(-length / 2.0 + 0.08 + i * 0.16, 1.62, 0), Vector3(0.025, 1.14, 0.025), "Nugget")
			for y: float in [1.1, 2.2]:
				box(node, Vector3(0, y, 0), Vector3(length, 0.07, 0.08), "Paint#4a2a18")
		"vault":
			box(node, Vector3(0, 1.3, 0), Vector3(2.4, 2.6, 0.6), "Stone")
			box(node, Vector3(0, 1.25, 0.33), Vector3(1.7, 2.1, 0.12), "Metal")
			for i in 10:
				var angle := TAU * i / 10.0
				box(node, Vector3(sin(angle) * 0.34, 1.3 + cos(angle) * 0.34, 0.44), Vector3(0.24, 0.05, 0.05), "Nugget", 0.0, -angle)
			for roll: float in [0.0, PI / 3.0, -PI / 3.0]:
				box(node, Vector3(0, 1.3, 0.44), Vector3(0.7, 0.035, 0.035), "Nugget", 0.0, roll)
			for y: float in [0.5, 1.3, 2.1]:
				box(node, Vector3(-0.86, y, 0.38), Vector3(0.12, 0.3, 0.16), "Nugget")
		"altar":
			box(node, Vector3(0, 0.5, 0), Vector3(1.5, 1.0, 0.6), "Wood")
			box(node, Vector3(0, 1.02, 0), Vector3(1.7, 0.04, 0.75), "White")
			box(node, Vector3(0, 2.3, -0.75), Vector3(0.12, 1.6, 0.08), "Wood")
			box(node, Vector3(0, 2.6, -0.75), Vector3(0.9, 0.12, 0.08), "Wood")
			for side: float in [-0.5, 0.5]:
				box(node, Vector3(side, 1.16, 0), Vector3(0.05, 0.24, 0.05), "White")
				box(node, Vector3(side, 1.31, 0), Vector3(0.025, 0.06, 0.025), "Embers")
		_:
			var model := Props.spawn(kind, node)
			if thing.size() > 6:
				model.scale = Vector3.ONE * thing[6]
				solid *= thing[6]
			if kind == "stove":
				box(node, Vector3(0, 2.0, -0.12), Vector3(0.14, 2.4, 0.14), "Metal")
				if not cold:
					_glow(node, Vector3(0, 0.55, 0.7), 4.2)
	if at.y < 0.3 and solid != Vector3.ZERO:
		Props.block(node, Vector3(0, solid.y / 2.0, 0), solid)


static func _shelf(node: Node3D, length: float, only_bottles: bool) -> void:
	var chance := RandomNumberGenerator.new()
	chance.seed = int(length * 100.0) + int(node.position.x * 10.0)
	box(node, Vector3(0, 1.1, -0.18), Vector3(length, 2.2, 0.04), "Planks")
	for side: float in [-1.0, 1.0]:
		box(node, Vector3(side * length / 2.0, 1.1, 0), Vector3(0.06, 2.2, 0.4), "Wood")
	for level: float in [0.35, 0.95, 1.5, 2.05]:
		box(node, Vector3(0, level, 0), Vector3(length, 0.05, 0.38), "Wood")
		var x := -length / 2.0 + 0.2
		while x < length / 2.0 - 0.2 and level < 2.0:
			var wide := chance.randf_range(0.07, 0.1) if only_bottles else chance.randf_range(0.14, 0.36)
			var high := chance.randf_range(0.24, 0.34) if only_bottles else chance.randf_range(0.12, 0.38)
			var kind: String = ["Paint#3f5a44", "Paint#6b4220", "Glass", "Paint#8f7a4e"][chance.randi() % 4] if only_bottles else GOODS[chance.randi() % GOODS.size()]
			box(node, Vector3(x + wide / 2.0, level + 0.025 + high / 2.0, 0.02), Vector3(wide, high, 0.08 if only_bottles else 0.24), kind)
			if only_bottles:
				box(node, Vector3(x + wide / 2.0, level + 0.06 + high, 0.02), Vector3(0.03, 0.08, 0.03), kind)
			x += wide + chance.randf_range(0.04, 0.16)


static func _bed(node: Node3D) -> void:
	box(node, Vector3(0, 0.28, 0), Vector3(1.0, 0.1, 1.95), "Wood")
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		box(node, Vector3(corner.x * 0.48, 0.3 if corner.y > 0 else 0.45, corner.y * 0.95), Vector3(0.08, 0.6 if corner.y > 0 else 0.9, 0.08), "Wood")
	box(node, Vector3(0, 0.62, -0.95), Vector3(0.95, 0.4, 0.05), "Planks")
	box(node, Vector3(0, 0.41, 0), Vector3(0.94, 0.16, 1.85), "Canvas")
	box(node, Vector3(0, 0.49, 0.28), Vector3(1.0, 0.08, 1.35), "Cloth#8a3a30")
	box(node, Vector3(0, 0.50, 0.62), Vector3(1.01, 0.075, 0.12), "Cloth#d8c8a0")
	box(node, Vector3(0, 0.55, -0.66), Vector3(0.62, 0.13, 0.34), "Cloth#e8e4da")


static func _laundry(node: Node3D, length: float) -> void:
	box(node, Vector3(0, 2.25, 0), Vector3(length, 0.02, 0.02), "Rope")
	for i in int(length / 0.85):
		var high := 0.7 + 0.35 * ((i * 7) % 3) / 2.0
		box(node, Vector3(-length / 2.0 + 0.55 + i * 0.85, 2.24 - high / 2.0, 0), Vector3(0.62, high, 0.02), ["Cloth#e8e4da", "Canvas", "Cloth#7c3a32", "Cloth#5c7286"][i % 4])


## Kleine Kugel.
static func ball(parent: Node3D, center: Vector3, radius: float, kind: String) -> void:
	var shape := SphereMesh.new()
	shape.radius = radius
	shape.height = radius * 2.0
	shape.radial_segments = 12
	shape.rings = 6
	var part := MeshInstance3D.new()
	part.mesh = shape
	part.set_surface_override_material(0, Props.material(kind))
	part.position = center
	parent.add_child(part)


static func _glow(node: Node3D, at: Vector3, reach: float, color := Color(1.0, 0.50, 0.20)) -> void:
	var light := OmniLight3D.new()
	light.light_color = color
	light.light_energy = 1.3
	light.omni_range = reach
	light.position = at
	light.add_to_group("flicker")
	node.add_child(light)


## Brett oder Kiste. Die Maserung behält überall dieselbe Größe.
static func box(parent: Node3D, center: Vector3, size: Vector3, kind: String, turn := 0.0, roll := 0.0) -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for axis in 3:
		for way: float in [-1.0, 1.0]:
			var normal := Vector3.ZERO
			normal[axis] = way
			var u := (axis + 1) % 3
			var v := (axis + 2) % 3
			# Entlang der längeren Seite läuft die Faser.
			if size[u] < size[v]:
				var swap := u
				u = v
				v = swap
			var corners: Array[Vector3] = []
			for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				var point := normal * size[axis] / 2.0
				point[u] = corner.x * size[u] / 2.0
				point[v] = corner.y * size[v] / 2.0
				corners.append(point)
			var order := [0, 1, 2, 0, 2, 3]
			if (corners[1] - corners[0]).cross(corners[2] - corners[0]).dot(normal) > 0.0:
				order = [0, 2, 1, 0, 3, 2]
			for i: int in order:
				tool.set_normal(normal)
				tool.set_uv(Vector2(corners[i][u] + center[u], corners[i][v] + center[v]) * 0.55)
				tool.add_vertex(corners[i])
	# Mit Index wie die fertigen Modelle, sonst gehen die Bretter beim Zusammenfassen verloren.
	tool.index()
	var part := MeshInstance3D.new()
	part.mesh = tool.commit()
	part.set_surface_override_material(0, Props.material(kind))
	part.position = center
	part.rotation = Vector3(0, turn, roll)
	parent.add_child(part)
