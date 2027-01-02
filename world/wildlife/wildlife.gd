class_name Wildlife
extends Node3D
## Setzt Tiere rund um die Figur in die Welt und räumt sie weit weg wieder auf. Nachts kommen Wölfe.

signal message(text: String)
signal howled
signal bitten(power: float)
signal harvested(animal: Animal)

const GONE := 260.0
const TOWN_DISTANCE := 260.0
const _WOLF_CHANCE: Array[float] = [0.10, 0.20, 0.34]

var state: GameState
var region: CreekRegion
var camp: Camp
var animals: Array[Animal] = []
## Tests schalten das zufällige Auftauchen ab.
var spawning := true

var _wait := 3.0
var _wolf_wait := 40.0
var _random := RandomNumberGenerator.new()


func setup(new_region: CreekRegion, new_state: GameState, new_camp: Camp) -> void:
	region = new_region
	state = new_state
	camp = new_camp
	_random.randomize()


func interactables() -> Array[Interactable]:
	var result: Array[Interactable] = []
	for animal in animals:
		if animal.mood == "dead":
			result.append(animal.interactable)
	return result


func add_animal(kind: String, place: Vector3) -> Animal:
	var animal := Animal.new()
	add_child(animal)
	animal.setup(region, camp, kind, place)
	animal.bitten.connect(bitten.emit)
	animal.harvested.connect(harvested.emit)
	animals.append(animal)
	return animal


func remove_animal(animal: Animal) -> void:
	animals.erase(animal)
	animal.queue_free()


## Ein Schuss erschreckt alles in der Nähe. Wölfe geben nicht immer gleich auf.
func alarm(place: Vector3, wolf_died: bool) -> void:
	for animal in animals:
		if animal.global_position.distance_to(place) < 170.0:
			if animal.kind != "wolf" or wolf_died or randf() < 0.55:
				animal.scare(place)


func hunters() -> int:
	return animals.filter(func(animal: Animal) -> bool: return animal.mood in ["stalk", "lunge"]).size()


func clear() -> void:
	for animal in animals:
		animal.queue_free()
	animals.clear()


func _process(delta: float) -> void:
	if state == null or region.underground:
		return
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = 4.0
	var here := region.player.global_position
	for animal: Animal in animals.duplicate():
		if animal.global_position.distance_to(here) > GONE or (animal.kind == "wolf" and animal.mood == "calm"):
			remove_animal(animal)
	if spawning:
		_spawn(here)


func _spawn(here: Vector3) -> void:
	var town := Vector2(here.x - region.data.places[1]["x"], here.z - region.data.places[1]["z"]).length()
	if town > TOWN_DISTANCE * 0.6 and _count("hare") < 2 and _random.randf() < 0.4:
		var spot := _find_spot(here, 40.0, 75.0, 2.0)
		if spot.is_finite():
			add_animal("hare", spot)
	var info := RegionStore.info(region.id)
	if info.has("foxes") and town > TOWN_DISTANCE * 0.5 and _count("fox") < 2 and _random.randf() < info["foxes"]:
		var spot := _find_spot(here, 50.0, 90.0, 2.0)
		if spot.is_finite():
			add_animal("fox", spot)
	if town > TOWN_DISTANCE and _count("caribou") == 0 and _random.randf() < info.get("caribou", 0.0) and not region.on_sea_ice(here):
		var spot := _find_spot(here, 110.0, 170.0, 5.0)
		if spot.is_finite():
			for i in _random.randi_range(3, 5):
				var near := spot + Vector3(_random.randf_range(-9, 9), 0, _random.randf_range(-9, 9))
				if region.data.water_depth_at(near.x, near.z) < 0.1:
					add_animal("caribou", near)
	_wolf_wait -= 4.0
	if state.clock.is_night() and town > TOWN_DISTANCE and _wolf_wait <= 0.0 and _count("wolf") == 0:
		_wolf_wait = 40.0
		if _random.randf() < _WOLF_CHANCE[state.difficulty]:
			call_pack(here, _random.randi_range(2, 3))
			_wolf_wait = 260.0


func call_pack(here: Vector3, amount: int) -> void:
	var spot := _find_spot(here, 55.0, 80.0, 1.5)
	if not spot.is_finite():
		return
	for i in amount:
		add_animal("wolf", spot + Vector3(i * 2.5, 0, i * 1.5)).slot = i
	howled.emit()
	message.emit("Wölfe! Feuer hält sie fern, ein Schuss vertreibt sie.")


func _count(kind: String) -> int:
	return animals.filter(func(animal: Animal) -> bool: return animal.kind == kind and animal.mood != "dead").size()


## Freie Stelle außerhalb des Blickfelds, sonst Vector3.INF.
func _find_spot(here: Vector3, near: float, far: float, room: float) -> Vector3:
	var view := -region.camera_rig.global_basis.z
	for attempt in 14:
		var angle := _random.randf() * TAU
		var way := Vector3(sin(angle), 0, cos(angle))
		var distance := _random.randf_range(near, far)
		if way.dot(view) > 0.35 and distance < 100.0:
			continue
		var spot := here + way * distance
		if maxf(absf(spot.x), absf(spot.z)) > RegionData.PLAY_RADIUS - 20.0 or region.data.water_depth_at(spot.x, spot.z) > 0.05:
			continue
		spot.y = region.data.height_at(spot.x, spot.z)
		var slope := absf(region.data.height_at(spot.x + 3, spot.z) - region.data.height_at(spot.x - 3, spot.z)) + absf(region.data.height_at(spot.x, spot.z + 3) - region.data.height_at(spot.x, spot.z - 3))
		if slope < 4.5 and not region.vegetation.nearest_tree(spot, room).is_finite():
			return spot
	return Vector3.INF
