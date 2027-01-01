class_name PlayerModel
extends Node3D
## Zeigt das Figurenmodell und bewegt die Gelenke nach den Kurven aus Gait.

## Ein Fuß setzt auf (Weltposition der Sohle).
signal stepped(side: String, foot: Vector3)

const _ARM_DROP := 0.62
## So weit ist der Unterarm im Modell schon vorgebeugt.
const _ELBOW_REST := 0.72
## Körperhaltungen: Neigung vorn, Hüfte, Knie, Oberarm, Ellbogen, Arme nach innen.
const POSES := {
	"stand": {"lean": 0.0, "hip": 0.0, "knee": 0.0, "arm": 0.0, "elbow": 0.0, "inward": 0.0},
	"pan": {"lean": 0.22, "hip": 1.85, "knee": 2.25, "arm": 0.80, "elbow": 1.14, "inward": 0.12},
	"dig": {"lean": 0.55, "hip": 0.35, "knee": 0.45, "arm": 0.75, "elbow": 1.27, "inward": 0.30},
	"warm": {"lean": 0.35, "hip": 1.80, "knee": 2.20, "arm": 0.80, "elbow": 1.47, "inward": 0.22},
	"talk": {"lean": 0.03, "hip": 0.0, "knee": 0.0, "arm": 0.30, "elbow": 1.10, "inward": 0.12},
	"sit": {"lean": -0.04, "hip": 1.45, "knee": 1.45, "arm": 0.45, "elbow": 0.75, "inward": 0.16},
	"ride": {"lean": 0.04, "hip": 1.15, "knee": 1.15, "arm": 0.30, "elbow": 0.95, "inward": 0.20, "spread": 0.42},
	"paddle": {"lean": 0.10, "hip": 1.75, "knee": 2.45, "arm": 0.72, "elbow": 0.95, "inward": 0.16},
	"load": {"lean": 0.42, "hip": 0.0, "knee": 0.0, "arm": 0.50, "elbow": 1.55, "inward": 0.16},
	"slide": {"lean": -0.30, "hip": 1.38, "knee": 0.30, "arm": -0.25, "elbow": 0.35, "inward": -0.10},
	"aim": {"lean": 0.02, "hip": 0.0, "knee": 0.0, "arm": 1.02, "elbow": 0.42, "inward": 0.40},
	"counter": {"lean": 0.06, "hip": 0.0, "knee": 0.0, "arm": 0.42, "elbow": 1.47, "inward": 0.10},
}

## Modell aus assets/player: player, man_old, man_heavy, man_dark, woman, woman_old.
@export var kind := "player"
## Aussehen, siehe Outfit. Leer = Ausgangskleidung der Spielfigur.
@export var look := {}
## Kopfdrehung zur Seite in Bogenmaß, etwa zum Gegenüber.
var head_turn := 0.0

var _skeleton: Skeleton3D
var _bones := {}
var _rest := {}
var _phase := 0.0
var _speed := 0.0
var _time := 0.0
var _hips_rest := Vector3.ZERO
var _leg := Vector2.ZERO
var _pose := {"lean": 0.0, "hip": 0.0, "knee": 0.0, "arm": 0.0, "elbow": 0.0, "inward": 0.0, "spread": 0.0}
var _pose_name := "stand"
## Zusätzliche Bewegung der Hände (x seitlich, y vor und zurück), etwa beim Schwenken.
var hand_sway := Vector2.ZERO


func _ready() -> void:
	var scene: Node3D = (load("res://assets/player/%s.glb" % kind) as PackedScene).instantiate()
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
	for part: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		# Beim Hocken und Sitzen liegen die Teile weit außerhalb ihrer Ruhelage.
		part.extra_cull_margin = 1.0
	Outfit.dress(self, look)
	_apply()


func wear(new_look: Dictionary) -> void:
	look = new_look
	if is_inside_tree():
		Outfit.dress(self, look)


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
	for key: String in _pose:
		_pose[key] = lerpf(_pose[key], goal.get(key, 0.0), 1.0 - exp(-5.0 * delta))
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
	_turn("Head", Quaternion(Vector3.UP, p["twist"] + head_turn) * Quaternion(Vector3.RIGHT, -p["lean"] * 0.8))
	for side: String in ["L", "R"]:
		var s := side.to_lower()
		var out := 1.0 if side == "L" else -1.0
		_turn("UpperLeg_" + side, Quaternion(Vector3.RIGHT, -p["hip_" + s] - hip) * Quaternion(Vector3.FORWARD, (0.05 - _pose["spread"]) * out))
		_turn("LowerLeg_" + side, Quaternion(Vector3.RIGHT, p["knee_" + s] + knee))
		_turn("Foot_" + side, Quaternion(Vector3.RIGHT, -p["foot_" + s] - knee + hip))
		var drop := Quaternion(Vector3.FORWARD, _ARM_DROP * out)
		var reach: float = p["arm_" + s] + _pose["arm"] + hand_sway.y
		var inward: float = -_pose["inward"] * out + hand_sway.x
		_turn("UpperArm_" + side, Quaternion(Vector3.UP, inward) * Quaternion(Vector3.RIGHT, -reach) * drop)
		# Der Ellbogen beugt im Raum des herabhängenden Arms nach vorn.
		_turn("LowerArm_" + side, drop.inverse() * Quaternion(Vector3.RIGHT, _ELBOW_REST - p["elbow_" + s] - _pose["elbow"]) * drop)


## Dreht ein Gelenk um eine Drehung, die in Modellachsen angegeben ist.
func _turn(bone: String, rotation_in_model: Quaternion) -> void:
	var i: int = _bones[bone]
	var rest: Quaternion = _rest[bone]
	var local := _skeleton.get_bone_rest(i).basis.get_rotation_quaternion()
	_skeleton.set_bone_pose_rotation(i, local * rest.inverse() * rotation_in_model * rest)
