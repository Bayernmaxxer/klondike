class_name PlayerModel
extends Node3D
## Zeigt das Figurenmodell. Gehen, Rennen, Stehen und Reden kommen aus Aufnahmen echter Menschen (Gait), Arbeits- und
## Sitzhaltungen aus POSES. Dazu lehnt sich die Figur in Kurven und setzt die Füße auf den Boden auf.

## Ein Fuß setzt auf (Weltposition der Sohle).
signal stepped(side: String, foot: Vector3)

const _ARM_DROP := 0.62
## So weit ist der Unterarm im Modell schon vorgebeugt.
const _ELBOW_REST := 0.72
## Ab dieser Abweichung lohnt es sich, ein Bein an den Boden anzupassen.
const _UNEVEN := 0.015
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
	"mush": {"lean": 0.16, "hip": 0.26, "knee": 0.40, "arm": 0.55, "elbow": 0.95, "inward": 0.10},
	"load": {"lean": 0.42, "hip": 0.0, "knee": 0.0, "arm": 0.50, "elbow": 1.55, "inward": 0.16},
	"slide": {"lean": -0.30, "hip": 1.38, "knee": 0.30, "arm": -0.25, "elbow": 0.35, "inward": -0.10},
	"aim": {"lean": 0.02, "hip": 0.0, "knee": 0.0, "arm": 1.02, "elbow": 0.42, "inward": 0.40},
	"ride_aim": {"lean": 0.02, "hip": 1.15, "knee": 1.15, "arm": 1.02, "elbow": 0.42, "inward": 0.40, "spread": 0.42},
	"counter": {"lean": 0.06, "hip": 0.0, "knee": 0.0, "arm": 0.42, "elbow": 1.47, "inward": 0.10},
}

## Modell aus assets/player: player, man_old, man_heavy, man_dark, woman, woman_old.
@export var kind := "player"
## Aussehen, siehe Outfit. Leer = Ausgangskleidung der Spielfigur.
@export var look := {}
## Kopfdrehung zur Seite in Bogenmaß, etwa zum Gegenüber.
var head_turn := 0.0
## Bodenhöhe unter einem Punkt (x, z) in Weltkoordinaten. Nicht gesetzt = ebener Boden.
var ground := Callable()

var _skeleton: Skeleton3D
var _bones := {}
var _rest := {}
var _phase := 0.0
var _speed := 0.0
var _time := 0.0
var _hips_rest := Vector3.ZERO
var _leg := Vector2.ZERO
var _pose := {"lean": 0.0, "hip": 0.0, "knee": 0.0, "arm": 0.0, "elbow": 0.0, "inward": 0.0, "spread": 0.0, "hold": 0.0, "talk": 0.0}
var _pose_name := "stand"
## Eigenart der Person: andere Ruhehaltung und anderer Takt als der Nachbar.
var _habit := 0.0
var _order := {}
var _other := Gait.Pose.new()
## Neigung zur Seite und nach vorn aus der Bewegung.
var _tilt := Vector2.ZERO
var _last_yaw := 0.0
var _hip_gap := 0.0
var _hip_drop := 0.0
var _settle := 1.0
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
	# Gestreckte Beine reichen etwas weiter als die Ruhelage, in der sie leicht schräg stehen.
	_hip_gap = _leg.x + _leg.y - (thigh.y - _skeleton.get_bone_global_rest(_bones["Foot_L"]).origin.y)
	Gait.clip("walk")
	for i in Gait.names.size():
		_order[Gait.names[i]] = i
	_habit = fposmod(hash(kind + str(get_instance_id())) * 0.618, 1.0) if kind != "player" else 0.0
	_last_yaw = rotation.y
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
		var aim: float = goal.get(key, 0.0)
		if key == "hold":
			aim = 0.0 if _pose_name in ["stand", "talk"] else 1.0
		elif _pose_name == "talk":
			aim = 1.0 if key == "talk" else 0.0
		_pose[key] = lerpf(_pose[key], aim, 1.0 - exp(-5.0 * delta))
	_time += delta
	var before_speed := _speed
	_speed = lerpf(_speed, speed, 1.0 - exp(-10.0 * delta))
	if _speed < 0.05:
		_speed = 0.0
	_lean_into_motion(before_speed, delta)
	var before := _phase
	_phase = fposmod(_phase + _speed / Gait.stride(_speed, _leg.x + _leg.y) * delta, 1.0)
	_settle = 1.0 - exp(-14.0 * delta)
	_apply()
	# Ferse berührt den Boden kurz nach Beginn des Zyklus, rechts eine halbe Runde später.
	for side: String in ["L", "R"]:
		var contact := 0.04 if side == "L" else 0.54
		if fposmod(contact - before, 1.0) <= fposmod(_phase - before, 1.0) and _speed > 0.0:
			var foot := _skeleton.global_transform * _skeleton.get_bone_global_pose(_bones["Foot_" + side]).origin
			stepped.emit(side, Vector3(foot.x, global_position.y - position.y, foot.z))


## In Kurven nach innen, beim Anlaufen nach vorn, beim Bremsen nach hinten.
func _lean_into_motion(before_speed: float, delta: float) -> void:
	if delta <= 0.0:
		return
	var turning := wrapf(rotation.y - _last_yaw, -PI, PI) / delta
	_last_yaw = rotation.y
	var side := clampf(-turning * _speed * 0.022, -0.2, 0.2)
	var ahead := clampf((_speed - before_speed) / delta * 0.022, -0.14, 0.14)
	_tilt = _tilt.lerp(Vector2(side, ahead), 1.0 - exp(-6.0 * delta))


## Haltung im Stand: ruhig atmen, ab und zu das Gewicht verlagern, beim Reden mit den Händen erklären.
func _standing() -> Gait.Pose:
	var result := Gait.Pose.new()
	var own := Gait.clip("idle" if _habit < 0.5 else "wait")
	Gait.sample(own, _time / own.seconds + _habit, result)
	var restless := Gait.clip("fidget")
	var pause := 17.0 + 14.0 * _habit
	var into := fposmod(_time + 9.0 + _habit * pause, pause)
	if into < restless.seconds and _pose["hold"] < 0.5 and _speed < 0.05:
		Gait.sample(restless, into / restless.seconds, _other)
		Gait.blend(result, _other, smoothstep(0.0, 0.9, into) * (1.0 - smoothstep(restless.seconds - 0.9, restless.seconds, into)))
	if _pose["talk"] > 0.01:
		var chat := Gait.clip("talk" if _habit < 0.5 else "answer")
		Gait.sample(chat, _time / chat.seconds, _other)
		Gait.blend(result, _other, _pose["talk"])
	return result


func _apply() -> void:
	var leg := _leg.x + _leg.y
	var p := Gait.pose(_phase, _speed, _standing(), leg)
	var breath := sin(_time * 1.7) * 0.012
	var hip: float = _pose["hip"]
	var knee: float = _pose["knee"]
	var hold: float = _pose["hold"]
	# Beim Hocken und Sitzen kommen die Beine ganz aus der Haltung.
	var bent := clampf(hip / 0.35, 0.0, 1.0)
	var sink := leg - _leg.x * cos(hip) - _leg.y * cos(knee - hip)
	var back := _leg.x * sin(hip) - _leg.y * sin(knee - hip)
	var lean: float = _pose["lean"] + _tilt.y
	var calm := 1.0 - 0.6 * bent
	var shift := p.hips * leg
	shift.y += _hip_gap
	shift *= 1.0 - bent
	var roll := Quaternion(Vector3.BACK, _tilt.x)
	_turn("Hips", roll * Quaternion(Vector3.RIGHT, lean * 0.4) * _part(p, "Hips", 1.0 - bent))
	_skeleton.set_bone_pose_position(_bones["Hips"], _hips_rest + shift + Vector3(0, -sink, -back))
	_turn("Spine", Quaternion(Vector3.RIGHT, lean * 0.6 + breath) * _part(p, "Spine", calm))
	_turn("Chest", Quaternion(Vector3.RIGHT, -breath) * _part(p, "Chest", calm))
	_turn("Neck", _part(p, "Neck", calm))
	_turn("Head", Quaternion(Vector3.UP, head_turn) * Quaternion(Vector3.RIGHT, -lean * 0.8) * _part(p, "Head", calm * (1.0 - 0.7 * minf(1.0, absf(head_turn) * 3.0))))
	for side: String in ["L", "R"]:
		var out := 1.0 if side == "L" else -1.0
		var spread := Quaternion(Vector3.FORWARD, (0.05 - _pose["spread"]) * out * bent)
		_turn("UpperLeg_" + side, Quaternion(Vector3.RIGHT, -hip) * spread * _part(p, "UpperLeg_" + side, 1.0 - bent))
		_turn("LowerLeg_" + side, Quaternion(Vector3.RIGHT, knee) * _part(p, "LowerLeg_" + side, 1.0 - bent))
		_turn("Foot_" + side, Quaternion(Vector3.RIGHT, hip - knee) * _part(p, "Foot_" + side, 1.0 - bent))
		var drop := Quaternion(Vector3.FORWARD, _ARM_DROP * out)
		var reach: float = _pose["arm"] + hand_sway.y
		var inward: float = -_pose["inward"] * out + hand_sway.x
		_turn("Shoulder_" + side, _part(p, "Shoulder_" + side, 1.0 - hold))
		var upper := Quaternion(Vector3.UP, inward) * Quaternion(Vector3.RIGHT, -reach) * drop
		_turn("UpperArm_" + side, _bone_turn(p, "UpperArm_" + side).slerp(upper, hold))
		# Der Ellbogen beugt im Raum des herabhängenden Arms nach vorn.
		var lower := drop.inverse() * Quaternion(Vector3.RIGHT, _ELBOW_REST - _pose["elbow"]) * drop
		_turn("LowerArm_" + side, _bone_turn(p, "LowerArm_" + side).slerp(lower, hold))
		_turn("Hand_" + side, _part(p, "Hand_" + side, 1.0 - hold))
	if ground.is_valid() and bent < 0.5 and is_inside_tree():
		_plant_feet()
	else:
		_hip_drop = 0.0


func _bone_turn(p: Gait.Pose, bone: String) -> Quaternion:
	return p.turns[_order[bone]]


func _part(p: Gait.Pose, bone: String, share: float) -> Quaternion:
	return Quaternion.IDENTITY.slerp(p.turns[_order[bone]], share)


## Am Hang steht ein Fuß höher als der andere: Hüfte senken und beide Beine so beugen, dass die Sohlen aufliegen.
func _plant_feet() -> void:
	var to_world := _skeleton.global_transform
	var middle: float = ground.call(global_position.x, global_position.z)
	var lifts := {}
	var lowest := 0.0
	for side: String in ["L", "R"]:
		var foot := to_world * _skeleton.get_bone_global_pose(_bones["Foot_" + side]).origin
		lifts[side] = clampf(ground.call(foot.x, foot.z) - middle, -0.4, 0.4)
		lowest = minf(lowest, lifts[side])
	_hip_drop = lerpf(_hip_drop, lowest, _settle)
	if absf(_hip_drop) < _UNEVEN and maxf(lifts["L"], lifts["R"]) < _UNEVEN:
		return
	var hips: int = _bones["Hips"]
	var feet := {}
	for side: String in ["L", "R"]:
		feet[side] = _skeleton.get_bone_global_pose(_bones["Foot_" + side])
	_skeleton.set_bone_pose_position(hips, _skeleton.get_bone_pose_position(hips) + Vector3(0, _hip_drop, 0))
	for side: String in ["L", "R"]:
		_reach_with_leg(side, feet[side], (feet[side] as Transform3D).origin + Vector3(0, lifts[side], 0))


func _reach_with_leg(side: String, foot: Transform3D, goal: Vector3) -> void:
	var upper: int = _bones["UpperLeg_" + side]
	var lower: int = _bones["LowerLeg_" + side]
	var thigh := _skeleton.get_bone_global_pose(upper)
	var shin := _skeleton.get_bone_global_pose(lower)
	var ankle := _skeleton.get_bone_global_pose(_bones["Foot_" + side]).origin
	var a := thigh.origin.distance_to(shin.origin)
	var b := shin.origin.distance_to(ankle)
	var way := goal - thigh.origin
	var d := clampf(way.length(), absf(a - b) + 0.05, a + b - 0.002)
	var u := way.normalized()
	# Das Knie bleibt in seiner Ebene und zeigt nach vorn.
	var hinge := (shin.origin - thigh.origin).cross(ankle - shin.origin)
	hinge = (hinge.normalized() + Vector3.RIGHT * 0.3).normalized()
	var front := u.cross(hinge).normalized()
	var cosine := (a * a + d * d - b * b) / (2.0 * a * d)
	var knee := thigh.origin + a * (u * cosine + front * sqrt(maxf(0.0, 1.0 - cosine * cosine)))
	var new_thigh := Quaternion((shin.origin - thigh.origin).normalized(), (knee - thigh.origin).normalized()) * thigh.basis.get_rotation_quaternion()
	var end := thigh.origin + u * d
	var new_shin := Quaternion((ankle - shin.origin).normalized(), (end - knee).normalized()) * shin.basis.get_rotation_quaternion()
	var hips := _skeleton.get_bone_global_pose(_skeleton.get_bone_parent(upper)).basis.get_rotation_quaternion()
	_skeleton.set_bone_pose_rotation(upper, hips.inverse() * new_thigh)
	_skeleton.set_bone_pose_rotation(lower, new_thigh.inverse() * new_shin)
	_skeleton.set_bone_pose_rotation(_bones["Foot_" + side], new_shin.inverse() * foot.basis.get_rotation_quaternion())


## Die Hand greift an eine Stelle in der Welt, der Ellbogen zeigt nach unten und etwas nach außen.
func grip(side: String, place: Vector3) -> void:
	var upper: int = _bones["UpperArm_" + side]
	var lower: int = _bones["LowerArm_" + side]
	var arm := _skeleton.get_bone_global_pose(upper)
	var forearm := _skeleton.get_bone_global_pose(lower)
	var hand := _skeleton.get_bone_global_pose(_bones["Hand_" + side]).origin
	var a := arm.origin.distance_to(forearm.origin)
	var b := forearm.origin.distance_to(hand)
	var way := _skeleton.global_transform.affine_inverse() * place - arm.origin
	var d := clampf(way.length(), absf(a - b) + 0.05, a + b - 0.005)
	var u := way.normalized()
	var outward := Vector3(signf(arm.origin.x) * 0.55, -1.0, 0.0)
	var down := (outward - u * outward.dot(u)).normalized()
	var cosine := (a * a + d * d - b * b) / (2.0 * a * d)
	var elbow := arm.origin + a * (u * cosine + down * sqrt(maxf(0.0, 1.0 - cosine * cosine)))
	var new_arm := Quaternion((forearm.origin - arm.origin).normalized(), (elbow - arm.origin).normalized()) * arm.basis.get_rotation_quaternion()
	var new_forearm := Quaternion((hand - forearm.origin).normalized(), (arm.origin + u * d - elbow).normalized()) * forearm.basis.get_rotation_quaternion()
	var parent := _skeleton.get_bone_global_pose(_skeleton.get_bone_parent(upper)).basis.get_rotation_quaternion()
	_skeleton.set_bone_pose_rotation(upper, parent.inverse() * new_arm)
	_skeleton.set_bone_pose_rotation(lower, new_arm.inverse() * new_forearm)


## Dreht ein Gelenk um eine Drehung, die in Modellachsen angegeben ist.
func _turn(bone: String, rotation_in_model: Quaternion) -> void:
	var i: int = _bones[bone]
	var rest: Quaternion = _rest[bone]
	var local := _skeleton.get_bone_rest(i).basis.get_rotation_quaternion()
	_skeleton.set_bone_pose_rotation(i, local * rest.inverse() * rotation_in_model * rest)
