class_name QuestWorld
extends Node3D
## Verbindet Aufträge mit der Welt: Orte, die man erreichen muss, und Fundstücke.

signal message(text: String)

var interactables: Array[Interactable] = []

var _region: CreekRegion
var _state: GameState
var _quests: QuestLog
var _finds := {}
var _wait := 0.0


func setup(region: CreekRegion, state: GameState, quests: QuestLog) -> void:
	_region = region
	_state = state
	_quests = quests
	quests.changed.connect(_refresh)
	_refresh()


## Ziel eines Auftrags in der Welt oder INF, wenn es keines gibt.
func target(id: String) -> Vector3:
	var now := _quests.current(id)
	if now.has("x") and QuestLog.region(id) != _region.id:
		return Vector3.INF
	if now.has("x"):
		return Vector3(now["x"], 0, now["z"])
	if now.get("npc", "") == "ole" and _region.post:
		return _region.post.global_position
	if now.has("npc"):
		for town: Town in _region.towns():
			if town.residents.has(now["npc"]):
				return (town.residents[now["npc"]] as Resident).global_position
	return Vector3.INF


## "420 m nach Nordwesten" vom Ort der Figur aus.
static func direction_text(from: Vector3, to: Vector3) -> String:
	var way := Vector2(to.x - from.x, to.z - from.z)
	if way.length() < 12.0:
		return "ganz in der Nähe"
	var names: Array[String] = ["Osten", "Südosten", "Süden", "Südwesten", "Westen", "Nordwesten", "Norden", "Nordosten"]
	return "%d m nach %s" % [roundi(way.length() / 10.0) * 10, names[posmod(roundi(way.angle() / (PI / 4.0)), 8)]]


func _process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0 or _quests == null:
		return
	_wait = 0.5
	var found := _quests.arrive(_region.player.global_position, _region.id)
	if found:
		message.emit(found)


func _refresh() -> void:
	for id: String in QuestLog.data():
		if QuestLog.region(id) != _region.id:
			continue
		var now := _quests.current(id)
		if now.has("item") and not _finds.has(id):
			var ground := _region.terrain.top_at(now["x"], now["z"])
			var node := Props.spawn("bag", self, Vector3(now["x"], ground - 0.02, now["z"]), 0.7)
			node.rotation.z = 0.12
			var entry := Interactable.new(node.position, 2.6, func() -> Array[Dictionary]:
				return [{"text": "Arzttasche aufheben", "call": _pick_up.bind(id, now["item"])}])
			_finds[id] = {"node": node, "entry": entry}
			interactables.append(entry)
		elif not now.has("item") and _finds.has(id):
			(_finds[id]["node"] as Node).queue_free()
			interactables.erase(_finds[id]["entry"])
			_finds.erase(id)


func _pick_up(id: String, item: String) -> void:
	if not _state.backpack.add(item):
		message.emit("Dein Rucksack ist zu voll.")
		return
	_quests.advance(id)
	message.emit("Du hast die Tasche gefunden. Bring sie nach Dawson.")
