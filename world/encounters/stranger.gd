class_name Stranger
extends Node3D
## Jemand, dem man unterwegs begegnet. Steht am Weg und schaut die Spielfigur an.

var id := ""
var info := {}
var partner: Node3D

var _model := PlayerModel.new()
var _time := 0.0


func setup(new_id: String, new_info: Dictionary) -> void:
	id = new_id
	info = new_info
	name = "Stranger"
	_model.kind = info["kind"]
	_model.look = info["look"]
	add_child(_model)
	Props.block(self, Vector3(0, 0.85, 0), Vector3(0.5, 1.7, 0.5))


func watch(player: Vector3, delta: float) -> void:
	_time += delta
	var to := player - global_position
	var near := to.length() < 28.0
	if near:
		_model.rotation.y = lerp_angle(_model.rotation.y, atan2(to.x, to.z), 1.0 - exp(-3.0 * delta))
	_model.set_pose("talk" if partner else info["pose"])
	_model.hand_sway = Vector2(sin(_time * 1.3) * 0.05, sin(_time * 1.9) * 0.10) if partner or info["pose"] == "talk" else Vector2.ZERO
	_model.advance(0.0, delta)
