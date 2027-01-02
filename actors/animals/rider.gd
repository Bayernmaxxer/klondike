class_name Rider
extends Node3D
## Jemand zu Pferd. Wer ihn bewegt, setzt Ort und Drehung und ruft `advance`.

var horse := AnimalModel.new()
var model := PlayerModel.new()


func setup(kind: String, look: Dictionary, tint := Color(1.5, 1.5, 1.5)) -> void:
	horse.kind = "horse"
	horse.tint = tint
	add_child(horse)
	horse.show_saddle(true)
	model.kind = kind
	model.look = look
	add_child(model)
	model.set_pose("ride")


func advance(speed: float, delta: float) -> void:
	horse.advance(speed, delta)
	model.advance(0.0, delta)
	# Die Hüfte sitzt im Sattel, auch wenn der Rücken schwingt.
	var seat := horse.bone_transform("Body").origin + Vector3.UP * (Horse.SADDLE.y - horse.leg_length() - 0.02) - global_basis.z * 0.05
	model.global_position += seat - model.bone_transform("Hips").origin
