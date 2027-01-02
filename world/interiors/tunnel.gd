class_name Tunnel
extends RefCounted
## Gang einer alten Mine: ein Schlauch aus Fels entlang von Stützpunkten [x, z, halbe Breite], mit ebenem Boden und Balken.

const HEIGHT := 2.55
const RING := 16
const STEP := 0.55
const FRAME_EVERY := 3.4
const ROCK := preload("res://assets/props/stone.jpg")

static var _rock: ShaderMaterial


static func build(room: Node3D, points: Array, seed_number: int) -> void:
	var line := _line(points)
	var noise := FastNoiseLite.new()
	noise.seed = seed_number
	noise.frequency = 0.35
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in line.size():
		var side := _side(line, i)
		for k in RING:
			tool.add_vertex(_ring_point(line[i], side, k, noise))
	for i in line.size() - 1:
		for k in RING:
			var a := i * RING + k
			var b := i * RING + (k + 1) % RING
			for index: int in [a, a + RING, b, b, a + RING, b + RING]:
				tool.add_index(index)
	# Beide Enden sind zu: vorn das Brett am Eingang, hinten der Fels.
	for end: int in [0, line.size() - 1]:
		tool.add_vertex(Vector3(line[end].x, 1.1, line[end].y))
		var middle := line.size() * RING + (0 if end == 0 else 1)
		for k in RING:
			var a := end * RING + k
			var b := end * RING + (k + 1) % RING
			for index: int in ([middle, a, b] if end == 0 else [middle, b, a]):
				tool.add_index(index)
	tool.generate_normals()
	var part := MeshInstance3D.new()
	part.mesh = tool.commit()
	part.set_surface_override_material(0, _stone())
	room.add_child(part)
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var solid := part.mesh.create_trimesh_shape()
	solid.backface_collision = true
	shape.shape = solid
	body.add_child(shape)
	room.add_child(body)
	var left := 1.4
	for i in range(1, line.size() - 1):
		left -= STEP
		if left > 0.0 or line[i].z > 2.0:
			continue
		left = FRAME_EVERY
		var side := _side(line, i)
		var frame := Props.spawn("mine_frame", room, Vector3(line[i].x, 0, line[i].y), atan2(-side.z, side.x))
		frame.scale.x = line[i].z / 1.45


## Gleichmäßig verteilte Punkte (x, z, halbe Breite) auf einer weichen Kurve.
static func _line(points: Array) -> Array[Vector3]:
	var curve := Curve3D.new()
	for i in points.size():
		var here := Vector3(points[i][0], points[i][2], points[i][1])
		var before: Array = points[maxi(i - 1, 0)]
		var after: Array = points[mini(i + 1, points.size() - 1)]
		var along := Vector3(after[0] - before[0], after[2] - before[2], after[1] - before[1]) / 6.0
		curve.add_point(here, -along, along)
	var count := ceili(curve.get_baked_length() / STEP)
	var line: Array[Vector3] = []
	for i in count + 1:
		var at := curve.sample_baked(curve.get_baked_length() * i / count, true)
		line.append(Vector3(at.x, at.z, at.y))
	return line


static func _side(line: Array[Vector3], i: int) -> Vector3:
	var from := line[maxi(i - 1, 0)]
	var to := line[mini(i + 1, line.size() - 1)]
	return Vector3(-(to.y - from.y), 0, to.x - from.x).normalized()


static func _ring_point(here: Vector3, side: Vector3, k: int, noise: FastNoiseLite) -> Vector3:
	var turn := TAU * k / RING
	var out := cos(turn)
	var up := sin(turn)
	# Unten flach und breit, oben gewölbt.
	var wide := here.z * signf(out) * pow(absf(out), 0.7)
	var high := 1.15 + up * (HEIGHT - 1.15) if up >= 0.0 else 1.15 * (1.0 - pow(-up, 0.55))
	var point := Vector3(here.x, maxf(high, 0.0), here.y) + side * wide
	var rough := noise.get_noise_3d(point.x * 2.0, point.y * 2.0, point.z * 2.0)
	if high > 0.25:
		point += side * signf(out) * rough * 0.45 + Vector3.UP * maxf(rough, -0.2) * 0.35 * clampf(up, 0.0, 1.0)
	else:
		point.y = rough * 0.05
	return point


static func _stone() -> ShaderMaterial:
	if _rock == null:
		_rock = ShaderMaterial.new()
		_rock.shader = preload("res://world/cave/rock.gdshader")
		_rock.set_shader_parameter("albedo", ROCK)
	return _rock
