class_name PassWorld
extends Node3D
## Der Chilkoot-Pass: Lasten gegen Lohn die Goldene Treppe hinauftragen und auf der Schneerinne wieder hinunterrutschen.
## Was auf dem Rücken ist, steht in state.flags["load"] ("light", "heavy" oder leer).

signal message(text: String)
signal paid
signal progress_worth_saving

const LOADS := {
	"light": {"name": "Leichte Last", "weight": 25, "cents": 150, "speed": 0.74, "strap": 0.86},
	"heavy": {"name": "Schwere Last", "weight": 45, "cents": 280, "speed": 0.55, "strap": 0.68},
}
const PICK_UP := Vector2(5.5, -56.0)
const DROP_OFF := Vector2(6.5, -249.0)
const CHUTE := Vector2(18.0, -238.0)
## Mit dem Tragriemen geht es leichter.
const STRAP := "tumpline"

var interactables: Array[Interactable] = []
var climbers := Climbers.new()
var stairs := Stairs.new()

var _region: CreekRegion
var _state: GameState
var _quests: QuestLog
var _pack := Node3D.new()
var _slid_from := 0.0


func setup(region: CreekRegion, state: GameState, quests: QuestLog) -> void:
	_region = region
	_state = state
	_quests = quests
	add_child(stairs)
	stairs.setup(region)
	add_child(climbers)
	climbers.setup(region)
	add_child(_pack)
	Props.spawn("crate_b", _pack, Vector3(0, -0.28, 0))
	Props.spawn("sack", _pack, Vector3(0, 0.30, 0.04), 0.4)
	_pack.hide()
	_add_goods(PICK_UP, 9)
	_add_goods(DROP_OFF, 6)
	interactables = [
		Interactable.new(_ground(PICK_UP), 3.4, _pick_up_options),
		Interactable.new(_ground(DROP_OFF), 3.4, _drop_off_options),
		Interactable.new(_ground(CHUTE), 3.0, _chute_options)]
	_sign(CHUTE + Vector2(3.2, -1.0), "ABWÄRTS")
	_sign(PICK_UP + Vector2(3.4, 2.4), "TRÄGER GESUCHT")
	region.player.slide_ended.connect(_slide_ended)
	_carry()


func is_loaded() -> bool:
	return _state != null and _state.flags.get("load", "") != ""


func pick_up(id: String) -> void:
	_state.flags["load"] = id
	_carry()
	message.emit("%d Kilo. Oben am Gipfel wartet das Geld." % LOADS[id]["weight"])
	progress_worth_saving.emit()


## Nimmt die Last ohne Lohn ab.
func drop_load() -> void:
	if is_loaded():
		_state.flags.erase("load")
		_carry()


func deliver() -> void:
	var cents: int = LOADS[_state.flags["load"]]["cents"]
	drop_load()
	_state.cents += cents
	_state.stats["earned"] += cents
	_state.stats["loads"] = _state.stats.get("loads", 0) + 1
	_state.changed.emit()
	paid.emit()
	message.emit("+ %s. %s" % [Market.money(cents), _count_for_quests()])
	progress_worth_saving.emit()


func slide() -> void:
	_slid_from = _region.player.global_position.y
	_region.player.start_slide()


func _count_for_quests() -> String:
	for id in _quests.active():
		var now := _quests.current(id)
		if now.has("loads"):
			var key := "loads_" + id
			var done := int(_state.flags.get(key, "0")) + 1
			_state.flags[key] = str(done)
			if done >= int(now["loads"]):
				_quests.advance(id)
				return str(now["found"])
			return "Noch %d für Emil." % (int(now["loads"]) - done)
	return "Der Weg hinunter ist der schönere."


func _slide_ended() -> void:
	var fall := _slid_from - _region.player.global_position.y
	if fall > 40.0:
		message.emit("%d Höhenmeter auf dem Hosenboden. Noch einmal?" % roundi(fall))


func _carry() -> void:
	var player := _region.player
	var id: String = _state.flags.get("load", "")
	_pack.visible = id != ""
	player.load_factor = 1.0
	if id != "":
		player.load_factor = LOADS[id]["strap" if _state.backpack.has(STRAP) else "speed"]
		_pack.scale = Vector3.ONE * (0.62 if id == "light" else 0.8)
	elif player.model._pose_name == "load":
		player.model.set_pose("stand")


func _process(_delta: float) -> void:
	if _state == null:
		return
	var hour := _state.clock.hour()
	climbers.set_open(hour > 6.5 and hour < 19.5 and _region.daylight.visible)
	if not is_loaded():
		return
	var model := _region.player.model
	if model._pose_name == "stand":
		model.set_pose("load")
	var chest := model.bone_transform("Chest")
	var facing := Basis(Vector3.UP, model.global_rotation.y) * Basis(Vector3.RIGHT, 0.38)
	_pack.global_transform = Transform3D(facing.scaled(_pack.scale), chest.origin + facing * Vector3(0, 0.12, -0.36))


func _pick_up_options() -> Array[Dictionary]:
	if is_loaded():
		return [{"text": "Last zurückstellen", "call": drop_load}]
	var found: Array[Dictionary] = []
	for id: String in LOADS:
		found.append({"text": "%s aufnehmen (%d kg, %s)" % [LOADS[id]["name"], LOADS[id]["weight"], Market.money(LOADS[id]["cents"])], "call": pick_up.bind(id)})
	return found


func _drop_off_options() -> Array[Dictionary]:
	if not is_loaded():
		return []
	return [{"text": "Last abliefern (%s)" % Market.money(LOADS[_state.flags["load"]]["cents"]), "call": deliver}]


func _chute_options() -> Array[Dictionary]:
	return [{"text": "Die Rinne hinunterrutschen", "call": slide, "enabled": not is_loaded(), "note": "Mit der Last auf dem Rücken? Lieber nicht." if is_loaded() else "Mit A und D lenkst du."}]


func _ground(spot: Vector2) -> Vector3:
	return Vector3(spot.x, _region.data.height_at(spot.x, spot.y) + 0.1, spot.y)


func _add_goods(spot: Vector2, count: int) -> void:
	for i in count:
		var at := spot + Vector2(1.5 + (i % 3) * 0.95 - (0.3 if i > 5 else 0.0), (i / 3 % 2) * 1.0 - 0.5)
		var place := _ground(at) + Vector3.UP * (0.62 if i > 5 else 0.0)
		Props.spawn(["crate_a", "sack", "crate_b", "barrel"][(i * 3 + count) % 4], self, place, i * 1.3)
	Props.block(self, _ground(spot + Vector2(2.4, 0)) + Vector3.UP * 0.5, Vector3(2.9, 1.3, 1.9))


func _sign(spot: Vector2, text: String) -> void:
	var post := Props.spawn("claim_post", self, _ground(spot))
	var label := Label3D.new()
	label.text = text
	label.font_size = 48
	label.pixel_size = 0.004
	label.modulate = Color(0.16, 0.10, 0.07)
	label.outline_modulate = Color(0.75, 0.66, 0.50)
	label.outline_size = 14
	label.position = Vector3(0, 1.75, 0.06)
	label.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	label.visibility_range_end = 45.0
	post.add_child(label)
