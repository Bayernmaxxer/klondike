class_name Ravens
extends MultiMeshInstance3D
## Raben kreisen am Tag über dem nächsten unentdeckten Ort. Wer ihnen folgt, findet etwas.

signal called(distance: float)

const COUNT := 6
const REACH := 520.0
const HEIGHT := 24.0

## Mittelpunkt des Kreises oder INF, wenn keine Raben da sind.
var goal := Vector3.INF

var _center := Vector3.INF
var _time := 0.0
var _call := 4.0


func _ready() -> void:
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = _bird()
	multimesh.instance_count = COUNT
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://world/finds/ravens.gdshader")
	material_override = paint
	cast_shadow = SHADOW_CASTING_SETTING_OFF
	extra_cull_margin = 60.0


func update(player: Vector3, delta: float) -> void:
	visible = goal.is_finite()
	if not visible:
		_center = Vector3.INF
		return
	if not _center.is_finite():
		_center = goal
	_center = _center.move_toward(goal, delta * 14.0)
	global_position = _center + Vector3.UP * HEIGHT
	_time += delta
	for i in COUNT:
		var way := 1.0 if i % 3 else -1.0
		var turn := _time * (0.30 + i * 0.025) * way + i * 2.4
		var reach := 9.0 + i * 2.6 + sin(_time * 0.4 + i) * 2.0
		var at := Vector3(cos(turn) * reach, sin(_time * 0.5 + i * 1.3) * 2.5 + i * 0.9, sin(turn) * reach)
		var ahead := Vector3(-sin(turn), 0, cos(turn)) * way
		var side := Vector3.UP.cross(ahead)
		# In der Kurve legen sie sich nach innen.
		var up := (Vector3.UP - at.normalized() * Vector3(0.45, 0, 0.45)).normalized()
		multimesh.set_instance_transform(i, Transform3D(Basis(side, up, ahead).orthonormalized(), at))
	_call -= delta
	if _call <= 0.0:
		_call = randf_range(6.0, 16.0)
		called.emit(global_position.distance_to(player))


static func _bird() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nose := Vector3(0, 0, 0.36)
	var tail := [Vector3(-0.10, 0, -0.50), Vector3(0.10, 0, -0.50)]
	var faces: Array[Vector3] = [nose, Vector3(-0.09, 0, 0), Vector3(0.09, 0, 0), Vector3(-0.09, 0, 0), tail[0], Vector3(0.09, 0, 0), Vector3(0.09, 0, 0), tail[0], tail[1]]
	for sign: float in [-1.0, 1.0]:
		var root_front := Vector3(sign * 0.06, 0, 0.18)
		var root_back := Vector3(sign * 0.06, 0, -0.16)
		var bend_front := Vector3(sign * 0.38, 0, 0.24)
		var bend_back := Vector3(sign * 0.38, 0, -0.12)
		var tip := Vector3(sign * 0.78, 0, -0.10)
		faces.append_array([root_front, bend_front, root_back, root_back, bend_front, bend_back, bend_front, tip, bend_back])
	for point in faces:
		tool.set_normal(Vector3.UP)
		tool.add_vertex(point)
	return tool.commit()
