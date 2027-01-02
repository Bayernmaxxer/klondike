class_name AnimalModel
extends Node3D
## Zeigt ein Tier aus assets/animals und bewegt es nach AnimalGait.

## Ein Huf oder eine Pfote setzt auf (Weltposition).
signal stepped(side: String, foot: Vector3)

const LEGS: Array[String] = ["Front%dL", "Front%dR", "Hind%dL", "Hind%dR"]
const BEND := {"horse": 1.0, "caribou": 1.0, "wolf": 0.9, "hare": 0.7, "dog": 0.9}

@export var kind := "horse"
@export var tint := Color(1.5, 1.5, 1.5)
## Einfarbiges Winterfell, 0 bis 1.
var even := 0.0

## 0 = Kopf oben, 1 = Kopf am Boden (Grasen, Schnüffeln).
var head_down := 0.0
## Blick zur Seite in Bogenmaß.
var head_turn := 0.0
var is_dead := false
## Liegt zusammengerollt im Schnee, 0 bis 1.
var lying := 0.0
## Größe im Vergleich zum Modell. Wer das Tier hinstellt, setzt auch `scale`.
var size := 1.0

var _skeleton: Skeleton3D
var _bones := {}
var _rest := {}
var _phase := randf()
var _speed := 0.0
var _time := randf() * 20.0
var _leg := 1.0
var _body_rest := Vector3.ZERO
var _fall := 0.0
var _down := 0.0
var _scene: Node3D
var _width := 0.3


func _ready() -> void:
	_scene = (load("res://assets/animals/%s.glb" % kind) as PackedScene).instantiate()
	add_child(_scene)
	_skeleton = _scene.find_children("*", "Skeleton3D", true, false)[0]
	for i in _skeleton.get_bone_count():
		var bone := _skeleton.get_bone_name(i)
		_bones[bone] = i
		_rest[bone] = _skeleton.get_bone_global_rest(i).basis.get_rotation_quaternion()
	_leg = _skeleton.get_bone_global_rest(_bones["Front1L"]).origin.y
	_body_rest = _skeleton.get_bone_rest(_bones["Body"]).origin
	var fur := ShaderMaterial.new()
	fur.shader = preload("res://actors/animals/fur.gdshader")
	fur.set_shader_parameter("strands", preload("res://assets/player/cloth.jpg"))
	fur.set_shader_parameter("tint", tint)
	fur.set_shader_parameter("even", even)
	for part: MeshInstance3D in _scene.find_children("*", "MeshInstance3D", true, false):
		part.material_override = fur
		part.extra_cull_margin = 0.6
		part.visibility_range_end = 260.0
		_width = maxf(_width if part.name != "Hide" else 0.0, part.get_aabb().size.x * 0.4)
	_apply()


func leg_length() -> float:
	return _leg * size


func show_saddle(value: bool) -> void:
	var saddle := _scene.find_child("Saddle", true, false) as Node3D
	if saddle:
		saddle.visible = value


func bone_transform(bone: String) -> Transform3D:
	return _skeleton.global_transform * _skeleton.get_bone_global_pose(_bones[bone])


func advance(speed: float, delta: float) -> void:
	speed /= size
	_time += delta
	_speed = lerpf(_speed, speed, 1.0 - exp(-8.0 * delta))
	if _speed < 0.03:
		_speed = 0.0
	_down = lerpf(_down, head_down, 1.0 - exp(-2.5 * delta))
	_fall = move_toward(_fall, 1.0 if is_dead else 0.0, delta * 1.7)
	var before := _phase
	_phase = fposmod(_phase + _speed / AnimalGait.stride(_speed, _leg) * delta, 1.0)
	_apply()
	if _speed <= 0.0 or is_dead:
		return
	var share := AnimalGait.shares(_speed, _leg, kind == "hare")
	var offsets: Array[float] = AnimalGait._WALK if share.x > 0.5 else (AnimalGait._TROT if share.y > 0.5 else AnimalGait._GALLOP)
	for i in 4:
		var contact := fposmod(-offsets[i], 1.0)
		if fposmod(contact - before, 1.0) <= fposmod(_phase - before, 1.0):
			var foot := bone_transform((LEGS[i] % (3 if i < 2 else 4))).origin
			stepped.emit("L" if i % 2 == 0 else "R", Vector3(foot.x, global_position.y, foot.z))


func _apply() -> void:
	var share := AnimalGait.shares(_speed, _leg, kind == "hare")
	var move := clampf(AnimalGait.relative(_speed, _leg) / 0.18, 0.0, 1.0)
	var wave := TAU * _phase
	var bob := (cos(2.0 * wave) * (0.012 * share.x + 0.035 * share.y) + sin(wave) * 0.07 * share.z) * _leg * move
	var pitch := cos(wave) * (0.012 * share.x + 0.10 * share.z) * move
	var breath := sin(_time * 1.3) * 0.006
	_skeleton.set_bone_pose_position(_bones["Body"], _body_rest + Vector3(0, bob - lying * _leg * 0.66, 0))
	_turn("Body", Quaternion(Vector3.RIGHT, pitch))
	_turn("Rump", Quaternion(Vector3.RIGHT, -pitch * 1.6 + breath))
	var nod := cos(wave * (2.0 if share.x > 0.5 else 1.0) + 0.6) * (0.05 * share.x + 0.02 * share.y + 0.09 * share.z) * move
	var graze := _down * (1.35 if kind in ["horse", "caribou"] else 0.75)
	_turn("Neck", Quaternion(Vector3.UP, head_turn * 0.5) * Quaternion(Vector3.RIGHT, nod - pitch + graze + 0.22 * share.z * move + breath * 2.0))
	_turn("Head", Quaternion(Vector3.UP, head_turn * 0.5) * Quaternion(Vector3.RIGHT, -nod * 0.5 - _down * 0.35 - 0.1 * share.z * move))
	_turn("Tail", Quaternion(Vector3.UP, sin(_time * 1.1) * 0.12) * Quaternion(Vector3.RIGHT, 0.12 + 0.55 * share.z * move + 0.2 * share.y * move))
	var flex: float = BEND[kind]
	for i in 4:
		var side := "L" if i % 2 == 0 else "R"
		var leg := AnimalGait.leg_pose(i, _phase, _speed, _leg, kind == "hare")
		if is_dead:
			leg = Vector2(-0.25 if i < 2 else 0.2, 0.18 + 0.1 * (i % 2))
		if lying > 0.0:
			leg = leg.lerp(Vector2(-0.95 if i < 2 else -0.75, 1.15 if i < 2 else 1.5), lying)
		var bend := leg.y * flex * (0.75 + 0.45 * share.z + 0.2 * share.y)
		if i < 2:
			_turn("Front1" + side, Quaternion(Vector3.RIGHT, leg.x - bend * 0.35 - pitch))
			_turn("Front2" + side, Quaternion(Vector3.RIGHT, bend * 1.25))
			_turn("Front3" + side, Quaternion(Vector3.RIGHT, bend * 0.8 - leg.x * 0.4))
		else:
			_turn("Hind1" + side, Quaternion(Vector3.RIGHT, leg.x - bend * 0.45 + pitch * 0.6))
			_turn("Hind2" + side, Quaternion(Vector3.RIGHT, bend * 0.95))
			_turn("Hind3" + side, Quaternion(Vector3.RIGHT, -bend * 0.9))
			_turn("Hind4" + side, Quaternion(Vector3.RIGHT, bend * 0.9 - leg.x * 0.4))
	var tipped := smoothstep(0.0, 1.0, _fall)
	_scene.rotation.z = tipped * PI * 0.5
	_scene.position.y = tipped * _width


func _turn(bone: String, rotation_in_model: Quaternion) -> void:
	var i: int = _bones[bone]
	var rest: Quaternion = _rest[bone]
	var local := _skeleton.get_bone_rest(i).basis.get_rotation_quaternion()
	_skeleton.set_bone_pose_rotation(i, local * rest.inverse() * rotation_in_model * rest)
