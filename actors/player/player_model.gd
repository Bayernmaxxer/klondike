class_name PlayerModel
extends Node3D
## Zeigt das Figurenmodell und bewegt die Gelenke nach den Kurven aus Gait.

## Ein Fuß setzt auf (Weltposition der Sohle).
signal stepped(side: String, foot: Vector3)

const _ARM_DROP := 0.62
## Körperhaltungen: Neigung vorn, Hüfte, Knie, Oberarm, Ellbogen, Arme nach innen.
const POSES := {
	"stand": {"lean": 0.0, "hip": 0.0, "knee": 0.0, "arm": 0.0, "elbow": 0.0, "inward": 0.0},
	"pan": {"lean": 0.22, "hip": 1.85, "knee": 2.25, "arm": 0.80, "elbow": 0.42, "inward": 0.12},
	"dig": {"lean": 0.55, "hip": 0.35, "knee": 0.45, "arm": 0.75, "elbow": 0.55, "inward": 0.30},
	"warm": {"lean": 0.35, "hip": 1.80, "knee": 2.20, "arm": 0.80, "elbow": 0.75, "inward": 0.22},
	"counter": {"lean": 0.06, "hip": 0.0, "knee": 0.0, "arm": 0.42, "elbow": 0.75, "inward": 0.10},
}

## Farben der Kleidung je Teil. Leer = Farben der Spielfigur.
@export var look := {}

var _skeleton: Skeleton3D
var _bones := {}
var _rest := {}
var _phase := 0.0
var _speed := 0.0
var _time := 0.0
var _hips_rest := Vector3.ZERO
var _leg := Vector2.ZERO
var _pose := {"lean": 0.0, "hip": 0.0, "knee": 0.0, "arm": 0.0, "elbow": 0.0, "inward": 0.0}
var _pose_name := "stand"
## Zusätzliche Bewegung der Hände (x seitlich, y vor und zurück), etwa beim Schwenken.
var hand_sway := Vector2.ZERO


func _ready() -> void:
	var scene: Node3D = preload("res://assets/player/player.glb").instantiate()
	add_child(scene)
	_skeleton = scene.find_children("*", "Skeleton3D", true, false)[0]
	for i in _skeleton.get_bone_count():
		var bone := _skeleton.get_bone_name(i).replace(".", "_")
		_bones[bone] = i
		_rest[bone] = _skeleton.get_bone_global_rest(i).basis.get_rotation_quaternion()
	_hips_rest = _skeleton.get_bone_rest(_bones["Hips"]).origin
	var thigh := _skeleton.get_bone_global_rest(_bones["UpperLeg_L"]).origin
	var knee := _skeleton.get_bone_global_rest(_bones["LowerLeg_L"]).origin
	_leg = Vector2(thigh.distance_to(knee), knee.distance_to(_skeleton.get_bone_global_rest(_bones["Foot_L"]).origin))
	_dress(scene.find_children("*", "MeshInstance3D", true, false)[0])
	_apply()


func set_pose(pose_name: String) -> void:
	_pose_name = pose_name


## Punkt zwischen den Händen in Weltkoordinaten.
func hands() -> Vector3:
	var left := _skeleton.get_bone_global_pose(_bones["Hand_L"]).origin
	var right := _skeleton.get_bone_global_pose(_bones["Hand_R"]).origin
	return _skeleton.global_transform * ((left + right) * 0.5)


func bone_transform(bone: String) -> Transform3D:
	return _skeleton.global_transform * _skeleton.get_bone_global_pose(_bones[bone])


func advance(speed: float, delta: float) -> void:
	var goal: Dictionary = POSES[_pose_name]
	for key: String in goal:
		_pose[key] = lerpf(_pose[key], goal[key], 1.0 - exp(-5.0 * delta))
	_time += delta
	_speed = lerpf(_speed, speed, 1.0 - exp(-10.0 * delta))
	if _speed < 0.05:
		_speed = 0.0
	var before := _phase
	_phase = fposmod(_phase + _speed / Gait.stride(_speed) * delta, 1.0)
	_apply()
	# Ferse berührt den Boden kurz nach Beginn des Zyklus, rechts eine halbe Runde später.
	for side: String in ["L", "R"]:
		var contact := 0.04 if side == "L" else 0.54
		if fposmod(contact - before, 1.0) <= fposmod(_phase - before, 1.0) and _speed > 0.0:
			var foot := _skeleton.global_transform * _skeleton.get_bone_global_pose(_bones["Foot_" + side]).origin
			stepped.emit(side, Vector3(foot.x, global_position.y - position.y, foot.z))


func _apply() -> void:
	var p := Gait.pose(_phase, _speed)
	var breath := sin(_time * 1.7) * 0.012
	var hip: float = _pose["hip"]
	var knee: float = _pose["knee"]
	# So weit sinkt die Hüfte, damit die Füße am Boden bleiben.
	var sink := _leg.x + _leg.y - _leg.x * cos(hip) - _leg.y * cos(knee - hip)
	var back := _leg.x * sin(hip) - _leg.y * sin(knee - hip)
	p["lean"] += _pose["lean"]
	_turn("Hips", Quaternion(Vector3.UP, p["twist"]) * Quaternion(Vector3.RIGHT, p["lean"] * 0.4))
	_skeleton.set_bone_pose_position(_bones["Hips"], _hips_rest + Vector3(0, p["bob"] - sink, -back))
	_turn("Spine", Quaternion(Vector3.RIGHT, p["lean"] * 0.6 + breath))
	_turn("Chest", Quaternion(Vector3.UP, -2.0 * p["twist"]) * Quaternion(Vector3.RIGHT, -breath))
	_turn("Head", Quaternion(Vector3.UP, p["twist"]) * Quaternion(Vector3.RIGHT, -p["lean"] * 0.8))
	for side: String in ["L", "R"]:
		var s := side.to_lower()
		var out := 1.0 if side == "L" else -1.0
		_turn("UpperLeg_" + side, Quaternion(Vector3.RIGHT, -p["hip_" + s] - hip) * Quaternion(Vector3.FORWARD, 0.05 * out))
		_turn("LowerLeg_" + side, Quaternion(Vector3.RIGHT, p["knee_" + s] + knee))
		_turn("Foot_" + side, Quaternion(Vector3.RIGHT, -p["foot_" + s] - knee + hip))
		var drop := Quaternion(Vector3.FORWARD, _ARM_DROP * out)
		var reach: float = p["arm_" + s] + _pose["arm"] + hand_sway.y
		var inward: float = -_pose["inward"] * out + hand_sway.x
		_turn("UpperArm_" + side, Quaternion(Vector3.UP, inward) * Quaternion(Vector3.RIGHT, -reach) * drop)
		# Der Ellbogen beugt im Raum des herabhängenden Arms nach vorn.
		_turn("LowerArm_" + side, drop.inverse() * Quaternion(Vector3.RIGHT, -p["elbow_" + s] - _pose["elbow"]) * drop)


## Dreht ein Gelenk um eine Drehung, die in Modellachsen angegeben ist.
func _turn(bone: String, rotation_in_model: Quaternion) -> void:
	var i: int = _bones[bone]
	var rest: Quaternion = _rest[bone]
	var local := _skeleton.get_bone_rest(i).basis.get_rotation_quaternion()
	_skeleton.set_bone_pose_rotation(i, local * rest.inverse() * rotation_in_model * rest)


func _dress(body: MeshInstance3D) -> void:
	var textures := {
		"Shirt": preload("res://assets/player/shirt.jpg"), "Vest": preload("res://assets/player/vest.jpg"),
		"Trousers": preload("res://assets/player/trousers.jpg"), "Leather": preload("res://assets/player/leather.jpg"),
	}
	var plain := {"Hair": Color(0.045, 0.026, 0.014), "Felt": Color(0.075, 0.05, 0.032)}
	for surface in body.mesh.get_surface_count():
		var part := body.mesh.surface_get_material(surface).resource_name
		var material := StandardMaterial3D.new()
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
		material.roughness = 0.9
		if textures.has(part):
			material.albedo_texture = textures[part]
			if part == "Shirt":
				material.albedo_color = Color(0.80, 0.77, 0.70)
		elif plain.has(part):
			material.albedo_color = (plain[part] as Color).linear_to_srgb()
		else:
			material.vertex_color_use_as_albedo = true
			material.roughness = 0.6 if part == "Skin" else 0.25
		if look.has(part):
			material.albedo_color = look[part]
		body.set_surface_override_material(surface, material)
