class_name PlayerModel
extends Node3D
## Zeigt das Figurenmodell und bewegt die Gelenke nach den Kurven aus Gait.

## Ein Fuß setzt auf (Weltposition der Sohle).
signal stepped(side: String, foot: Vector3)

const _ARM_DROP := 0.62

var _skeleton: Skeleton3D
var _bones := {}
var _rest := {}
var _phase := 0.0
var _speed := 0.0
var _time := 0.0
var _hips_rest := Vector3.ZERO


func _ready() -> void:
	var scene: Node3D = preload("res://assets/player/player.glb").instantiate()
	add_child(scene)
	_skeleton = scene.find_children("*", "Skeleton3D", true, false)[0]
	for i in _skeleton.get_bone_count():
		var bone := _skeleton.get_bone_name(i).replace(".", "_")
		_bones[bone] = i
		_rest[bone] = _skeleton.get_bone_global_rest(i).basis.get_rotation_quaternion()
	_hips_rest = _skeleton.get_bone_rest(_bones["Hips"]).origin
	_dress(scene.find_children("*", "MeshInstance3D", true, false)[0])
	_apply()


func advance(speed: float, delta: float) -> void:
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
	_turn("Hips", Quaternion(Vector3.UP, p["twist"]) * Quaternion(Vector3.RIGHT, p["lean"] * 0.4))
	_skeleton.set_bone_pose_position(_bones["Hips"], _hips_rest + Vector3(0, p["bob"], 0))
	_turn("Spine", Quaternion(Vector3.RIGHT, p["lean"] * 0.6 + breath))
	_turn("Chest", Quaternion(Vector3.UP, -2.0 * p["twist"]) * Quaternion(Vector3.RIGHT, -breath))
	_turn("Head", Quaternion(Vector3.UP, p["twist"]) * Quaternion(Vector3.RIGHT, -p["lean"] * 0.8))
	for side: String in ["L", "R"]:
		var s := side.to_lower()
		var out := 1.0 if side == "L" else -1.0
		_turn("UpperLeg_" + side, Quaternion(Vector3.RIGHT, -p["hip_" + s]) * Quaternion(Vector3.FORWARD, 0.05 * out))
		_turn("LowerLeg_" + side, Quaternion(Vector3.RIGHT, p["knee_" + s]))
		_turn("Foot_" + side, Quaternion(Vector3.RIGHT, -p["foot_" + s]))
		var drop := Quaternion(Vector3.FORWARD, _ARM_DROP * out)
		_turn("UpperArm_" + side, Quaternion(Vector3.RIGHT, -p["arm_" + s]) * drop)
		# Der Ellbogen beugt im Raum des herabhängenden Arms nach vorn.
		_turn("LowerArm_" + side, drop.inverse() * Quaternion(Vector3.RIGHT, -p["elbow_" + s]) * drop)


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
		body.set_surface_override_material(surface, material)
