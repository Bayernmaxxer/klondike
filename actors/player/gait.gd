class_name Gait
extends RefCounted
## Bewegungen echter Menschen (Aufnahmen der Carnegie Mellon University, umgerechnet mit tools/motion/make_motion.py).
## Gehen und Rennen sind ein Kreis aus zwei Schritten, die anderen Ausschnitte laufen nach der Uhr.
## Jede Drehung gilt gegen das Elterngelenk und ist die Abweichung von der Ruhelage des Skeletts.

const WALK_SPEED := 1.8
const RUN_SPEED := 5.2
const FILE := "res://data/motion/people.json"
const BONES := 19
## Beinlänge der Spielfigur, für Werte ohne Figur.
const LEG := 0.87


class Clip:
	var count := 0
	var seconds := 1.0
	## Strecke eines Kreises in Beinlängen.
	var length := 0.0
	var turns: Array[Quaternion] = []
	var hips := PackedVector3Array()


class Pose:
	var turns: Array[Quaternion] = []
	## Hüfte gegen die gestreckte Haltung, in Beinlängen.
	var hips := Vector3.ZERO

	func _init() -> void:
		turns.resize(BONES)
		turns.fill(Quaternion.IDENTITY)


static var names := PackedStringArray()
static var _clips := {}


static func clip(name: String) -> Clip:
	if _clips.is_empty():
		_read()
	return _clips[name]


## So schnell ist die Aufnahme selbst.
static func own_speed(name: String, leg := LEG) -> float:
	var it := clip(name)
	return it.length * leg / it.seconds


## Strecke in Metern, die ein ganzer Kreis zurücklegt. Passt zur Schrittweite aus `pose`, damit die Füße nicht rutschen.
static func stride(speed: float, leg := LEG) -> float:
	var walk := maxf(0.1, lerpf(clip("stroll").length, clip("walk").length, _brisk(speed, leg)) * leg * _step_share(speed, leg))
	return lerpf(walk, clip("run").length * leg * sqrt(maxf(speed, 1.0) / own_speed("run", leg)), _run_share(speed))


## Haltung aus Stehen, Gehen und Rennen. `still` ist die Haltung im Stand.
static func pose(phase: float, speed: float, still: Pose, leg := LEG) -> Pose:
	var result := Pose.new()
	var run := _run_share(speed)
	var step := _step_share(speed, leg)
	if run < 1.0:
		sample(clip("walk"), phase, result)
		var brisk := _brisk(speed, leg)
		if brisk < 1.0:
			var slow := Pose.new()
			sample(clip("stroll"), phase, slow)
			blend(result, slow, 1.0 - brisk)
		if step < 1.0:
			blend(result, still, 1.0 - step)
		elif step > 1.0:
			_stretch(result, step)
	if run > 0.0:
		var fast := Pose.new()
		sample(clip("run"), phase, fast)
		blend(result, fast, run)
	return result


## Liest eine Haltung aus dem Ausschnitt, `phase` von 0 bis 1.
static func sample(it: Clip, phase: float, into: Pose) -> void:
	var x := fposmod(phase, 1.0) * it.count
	var i := int(x) % it.count
	var j := (i + 1) % it.count
	var share := x - floorf(x)
	for bone in BONES:
		into.turns[bone] = it.turns[i * BONES + bone].slerp(it.turns[j * BONES + bone], share)
	into.hips = it.hips[i].lerp(it.hips[j], share)


static func blend(pose_a: Pose, pose_b: Pose, share: float) -> void:
	for bone in BONES:
		pose_a.turns[bone] = pose_a.turns[bone].slerp(pose_b.turns[bone], share)
	pose_a.hips = pose_a.hips.lerp(pose_b.hips, share)


## Etwas größere Schritte als in der Aufnahme: Nur die Oberschenkel schwingen weiter.
static func _stretch(it: Pose, step: float) -> void:
	for name: String in ["UpperLeg_L", "UpperLeg_R", "UpperArm_L", "UpperArm_R"]:
		var bone := names.find(name)
		it.turns[bone] = Quaternion(Vector3.RIGHT, it.turns[bone].get_euler().x * (step - 1.0)) * it.turns[bone]


## Schrittweite gegenüber der Aufnahme. Wer langsam geht, macht kürzere und weniger Schritte.
static func _step_share(speed: float, leg: float) -> float:
	return clampf(sqrt(maxf(speed, 0.0) / lerpf(own_speed("stroll", leg), own_speed("walk", leg), _brisk(speed, leg))), 0.0, 1.12)


## Vom Schlendern zum zügigen Gehen.
static func _brisk(speed: float, leg: float) -> float:
	return clampf(inverse_lerp(own_speed("stroll", leg), own_speed("walk", leg), speed), 0.0, 1.0)


static func _run_share(speed: float) -> float:
	return smoothstep(WALK_SPEED * 1.1, RUN_SPEED * 0.62, speed)


static func _read() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FILE))
	names = PackedStringArray(data["bones"])
	for name: String in data["clips"]:
		var source: Dictionary = data["clips"][name]
		var it := Clip.new()
		it.seconds = source["seconds"]
		it.length = source["length"]
		var turns: Array = source["turns"]
		var hips: Array = source["hips"]
		it.count = hips.size() / 3
		for i in range(0, turns.size(), 4):
			it.turns.append(Quaternion(turns[i], turns[i + 1], turns[i + 2], turns[i + 3]).normalized())
		for i in range(0, hips.size(), 3):
			it.hips.append(Vector3(hips[i], hips[i + 1], hips[i + 2]) / 999.0)
		_clips[name] = it
