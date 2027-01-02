extends GutTest
## Verlassene Häuser, alte Minen und Einsiedler in der Wildnis.

var game: Game


func before_all() -> void:
	SaveManager.folder = "user://test_wilds"
	SaveManager.start_new(1)
	game = load("res://ui/game.tscn").instantiate()
	add_child(game)
	if not game.region or not game.region.is_built:
		await wait_until(func() -> bool: return game.region != null and game.region.is_built, 60.0)
	game.wildlife.spawning = false
	game.encounters.enabled = false
	game.shows_films = false
	game.region.player.controls = null
	game.interiors.fade = func(action: Callable) -> void: action.call()
	game.battles.enabled = false


func after_all() -> void:
	game.free()
	SaveManager.delete(1)
	SaveManager.folder = SaveManager.FOLDER
	SaveManager.state = null


func _set_hour(hour: float) -> void:
	var clock := game.state.clock
	clock.hours = (floorf(clock.hours / 24.0) + 1.0) * 24.0 + hour
	for town: Town in game.region.towns():
		for resident: Resident in town.residents.values():
			resident.snap(clock.hours)


## Steht die Figur hier frei und in Reichweite?
func _stands_at(spot: Vector3, radius: float, words: String) -> void:
	var player := game.region.player
	player.global_position = spot + Vector3.UP * 0.25
	player.velocity = Vector3.ZERO
	await wait_physics_frames(20)
	assert_lt(player.global_position.distance_to(spot), radius, words)


func test_1_every_find_in_the_wild_can_be_reached() -> void:
	_set_hour(11.0)
	var count := 0
	for id: String in game.finds.spots:
		var info: Dictionary = FindsWorld.data()[id]
		if not info.has("turn"):
			continue
		count += 1
		var spot: Vector3 = game.finds.door(id) if info.has("room") else Vector3.INF
		if not info.has("room"):
			for entry in game.finds.interactables:
				if Vector2(entry.position.x - game.finds.spots[id].x, entry.position.z - game.finds.spots[id].z).length() < 6.0:
					spot = entry.position
		game.region.travel_to_point(spot.x, spot.z)
		await _stands_at(spot, 1.2, id)
		var texts := game._find_options().map(func(option: Dictionary) -> String: return option["text"])
		assert_has(texts, "In die Mine gehen" if info.has("mine") else "Hineingehen" if info.has("room") else info["action"], id)
	assert_eq(count, 21)


func test_2_rooms_can_be_searched_and_left() -> void:
	var state := game.state
	assert_false(game.interiors._ruin_options("widow")[0]["enabled"], "ohne Laterne nicht")
	state.backpack.add("lantern")
	state.backpack.add("pickaxe")
	for id: String in game.finds.with_rooms():
		var info: Dictionary = FindsWorld.data()[id]
		(game.interiors._ruin_options(id)[0]["call"] as Callable).call()
		assert_eq(game.interiors.inside, "finds/" + id)
		await wait_physics_frames(20)
		assert_almost_eq(game.region.player.global_position.y, Interiors.DEPTH, 0.5, id)
		var room: Dictionary = Interiors.rooms()["rooms"][info["room"]]
		var base := game.interiors._room.global_position
		for point: Array in room.get("tunnel", []).slice(1, -1):
			await _stands_at(base + Vector3(point[0], 0, point[1]), 1.1, "%s: Gang bei %s" % [id, point])
		for entry in game.interiors.interactables:
			await _stands_at(entry.position, entry.radius + 0.5, id)
		for entry: Interactable in game.interiors.interactables.filter(func(one: Interactable) -> bool: return not one.options.call().is_empty()):
			if entry.options.call()[0]["text"] == info["action"]:
				entry.options.call()[0]["call"].call()
		assert_true(FindsWorld.is_done(state, id), id)
		if room.has("veins"):
			var gold := state.gold
			game.interiors.break_vein(id, 0, Node3D.new())
			assert_gt(state.gold, gold + 2.0)
			assert_true(state.flags.has("vein_%s_0" % id))
		game.interiors.leave()
		await wait_physics_frames(3)
		assert_false(game.region.underground)
		assert_lt(game.region.player.global_position.distance_to(game.finds.door(id)), 3.0, id)
		for item: String in ["beans", "cartridges"]:
			state.backpack.remove(item, state.backpack.count(item))


func test_3_pickaxe_work_ends_with_gold() -> void:
	var state := game.state
	game.interiors.enter("finds/twelve", game.finds.door("twelve", 1.0), 0.0)
	await wait_physics_frames(5)
	var gold := state.gold
	for entry: Interactable in game.interiors.interactables:
		var options: Array = entry.options.call()
		if not options.is_empty() and options[0]["text"] == "Quarzader aufschlagen":
			options[0]["call"].call()
			break
	assert_true(game.cave.is_busy())
	await wait_until(func() -> bool: return state.gold > gold, 5.0)
	assert_gt(state.gold, gold)
	game.interiors.leave()


func test_4_hermits_live_their_day() -> void:
	var town := game.region.town_of("wilds")
	assert_eq(town.residents.size(), 6)
	_set_hour(9.0)
	for resident: Resident in town.residents.values():
		assert_eq(resident.spot_name, "work")
		game.region.travel_to_point(resident.global_position.x + 1.2, resident.global_position.z)
		await wait_physics_frames(10)
		assert_has(game._find_options().map(func(option: Dictionary) -> String: return option["text"]), "Mit %s sprechen" % resident.info["name"], resident.id)
	_set_hour(23.0)
	for resident: Resident in town.residents.values():
		assert_true(resident.is_inside, resident.id)


func test_5_the_cannon_fires_once() -> void:
	watch_signals(game.finds)
	game.state.backpack.add("cartridges", 2)
	var before := game.state.backpack.count("cartridges")
	game.finds.search("cannon")
	assert_signal_emitted(game.finds, "boomed")
	assert_eq(game.state.backpack.count("cartridges"), before - 1)
	assert_eq(game.finds.options("cannon").size(), 0)


func test_6_names_of_hermits_appear_once_explored() -> void:
	var labels := game.region.town_of("wilds").labels()
	assert_eq(labels.size(), 5, "Ned steht auf keiner Karte")
	game.state.explored.reveal(-650.0, -8.0, 60.0)
	game._open_map()
	await wait_process_frames(2)
	assert_has((game._window as MapWindow)._names.map(func(item: Dictionary) -> String: return item["name"]), "Tilda")
	game._window.close()
