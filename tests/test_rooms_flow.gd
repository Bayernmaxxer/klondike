extends GutTest
## Häuser betreten, Leute darin, Haus kaufen, Truhe, Speichern.

var game: Game


func before_all() -> void:
	SaveManager.folder = "user://test_rooms"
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
	_set_hour(10.0)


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


func _option(at: Vector3, text: String) -> Dictionary:
	for spot in game.interiors.interactables + game.region.town.interactables:
		if spot.position.distance_to(at) < spot.radius:
			for option: Dictionary in spot.options.call():
				if (option["text"] as String).contains(text):
					return option
	return {}


func test_every_door_leads_into_a_room_with_free_floor() -> void:
	var rooms := Interiors.rooms()
	var player := game.region.player
	for key: String in rooms["doors"]:
		assert_true(rooms["rooms"].has(rooms["doors"][key]), key)
	# Auch volle Räume müssen begehbar sein: alle Geschäfte und der ganze Luxus.
	for id: String in Business.data():
		var shop := game.state.business.at(id)
		shop.owned = true
		shop.level = 2
		shop.staff = shop.max_staff()
		shop.stock = shop.capacity()
	game.state.stashes["villa"] = {}
	for group: Dictionary in Luxury.data().values():
		game.state.luxuries.append_array((group["items"] as Dictionary).keys())
	var seen := {}
	for key: String in rooms["doors"].keys() + ["house/eldorado", "house/west", "house/villa"] + Business.data().keys().map(func(id: String) -> String: return "biz/" + id) + game.finds.with_rooms().map(func(id: String) -> String: return "finds/" + id):
		var kind: String = Business.data()[key.get_slice("/", 1)]["room"] if key.begins_with("biz/") else FindsWorld.data()[key.get_slice("/", 1)]["room"] if key.begins_with("finds") else Interiors.houses()[key.get_slice("/", 1)]["room"] if key.begins_with("house") else rooms["doors"][key]
		if seen.has(kind):
			continue
		seen[kind] = true
		game.interiors.enter(key, Vector3(120, 0, 735), 0.0)
		await wait_physics_frames(8)
		var start := player.global_position
		assert_almost_eq(start.y, Interiors.DEPTH, 0.1, kind + ": steht auf dem Boden")
		if rooms["rooms"][kind].has("tunnel"):
			await _walk_tunnel(kind, rooms["rooms"][kind]["tunnel"])
			continue
		# Jede Stelle, an der es etwas zu tun gibt, muss zu Fuß erreichbar sein.
		for spot in game.interiors.interactables:
			player.global_position = start
			var reached := false
			for side: float in [0.0, 1.0, -1.0]:
				player.global_position = start
				for i in 260:
					var way := spot.position - player.global_position
					way.y = 0.0
					if way.length() < spot.radius:
						reached = true
						break
					player.scripted_move = (way.normalized() + Vector3(side, 0, 0) * (1.0 if i < 70 else 0.0)).normalized()
					await wait_physics_frames(1)
				if reached:
					break
			player.scripted_move = Vector3.ZERO
			assert_true(reached, "%s: %s" % [kind, spot.position - Vector3(120, Interiors.DEPTH, 735)])
	assert_eq(seen.size(), rooms["rooms"].size(), "alle Räume geprüft")
	game.interiors.leave()
	assert_false(game.region.underground)
	game.state.stashes.erase("villa")
	game.state.luxuries.clear()
	for id: String in Business.data():
		game.state.business.at(id).owned = false


## Läuft den Gang ab. Unterwegs muss jede Ader, die Fundstelle und der Ausgang in Reichweite kommen.
func _walk_tunnel(kind: String, points: Array) -> void:
	var player := game.region.player
	var base := game.interiors._room.global_position
	var near := {}
	for point: Array in points.slice(1):
		var goal := base + Vector3(point[0], 0, point[1])
		# Im letzten Raum endet der Gang an der Felswand.
		var close := 1.3 if point == points[-1] else 0.9
		var left := INF
		for i in 400:
			var way := goal - player.global_position
			way.y = 0.0
			left = way.length()
			for spot in game.interiors.interactables:
				if spot.position.distance_to(player.global_position) < spot.radius:
					near[spot] = true
			if left < close:
				break
			player.scripted_move = way.normalized()
			await wait_physics_frames(1)
		assert_lt(left, close, "%s: Gang bis %s" % [kind, point])
	player.scripted_move = Vector3.ZERO
	assert_eq(near.size(), game.interiors.interactables.size(), kind + ": alles erreichbar")


func test_door_talk_and_way_out() -> void:
	var town := game.region.town
	var door := town.door_of("store")
	game.region.travel_to_point(door.x, door.z)
	var enter := _option(door, "Hineingehen")
	assert_false(enter.is_empty())
	enter["call"].call()
	assert_eq(game.interiors.inside, "dawson/store")
	assert_almost_eq(float(game.life.surroundings()["temperature"]), 15.0, 0.01)
	var clerk: Resident = town.residents["caldwell"]
	var found := false
	for spot in game.interiors.interactables:
		for option: Dictionary in spot.options.call():
			if (option["text"] as String).contains(clerk.info["name"]):
				found = true
				option["call"].call()
	assert_true(found, "Kaufmann steht im Laden")
	await wait_process_frames(3)
	assert_not_null(game._conversation)
	game._conversation.close()
	await wait_process_frames(3)
	game.save()
	assert_lt(Vector2(game.state.position[0] - door.x, game.state.position[1] - door.z).length(), 3.0, "gespeichert wird vor der Tür")
	_option(game.region.player.global_position, "Hinausgehen")["call"].call()
	assert_eq(game.interiors.inside, "")
	assert_lt(Vector2(game.region.player.global_position.x - door.x, game.region.player.global_position.z - door.z).length(), 4.0)


func test_shops_close_at_night_but_the_saloon_stays_open() -> void:
	_set_hour(23.5)
	assert_true(_option(game.region.town.door_of("store"), "Hineingehen").is_empty())
	assert_false(_option(game.region.town.door_of("saloon"), "Hineingehen").is_empty())
	_set_hour(10.0)


func test_houses_stand_on_open_dry_ground() -> void:
	for id: String in Interiors.houses():
		var info: Dictionary = Interiors.houses()[id]
		var data := RegionData.load_from(RegionStore.info(info["region"])["data"])
		var low := INF
		var high := -INF
		for x in [-5.0, 0.0, 5.0]:
			for z in [-5.0, 0.0, 5.0]:
				var height := data.height_at(info["x"] + x, info["z"] + z)
				low = minf(low, height)
				high = maxf(high, height)
				assert_eq(data.water_depth_at(info["x"] + x, info["z"] + z), 0.0, id)
		assert_lt(high - low, 1.3, id)
		for i in range(0, data.trees.size(), 6):
			if Vector2(data.trees[i] - info["x"], data.trees[i + 2] - info["z"]).length() < 7.0:
				fail_test(id + ": Baum im Haus")


func test_buy_a_house_and_use_bed_stove_and_chest() -> void:
	var house: Node3D = game.interiors.get_node("west")
	var info: Dictionary = Interiors.houses()["west"]
	var door := house.to_global(Vector3(0, 0, 3.8))
	game.state.cents = 100
	assert_false(_option(door, "kaufen")["enabled"])
	game.interiors.buy("west")
	assert_false(Interiors.owns(game.state, "west"))
	game.state.cents = int(info["cents"]) + 50
	_option(door, "kaufen")["call"].call()
	assert_true(Interiors.owns(game.state, "west"))
	assert_eq(game.state.cents, 50)
	_option(door, "Nach Hause")["call"].call()
	assert_eq(game.interiors.inside, "house/west")
	game.state.backpack.add("beans", 3)
	var beans := game.state.backpack.count("beans")
	game.interiors.chest_requested.emit("west")
	var chest := game._window as StashWindow
	chest.store("beans", 99)
	assert_eq(game.state.backpack.count("beans"), 0)
	chest.take("beans", 1)
	assert_eq(game.state.backpack.count("beans"), 1)
	chest.close()
	await wait_process_frames(2)
	var copy := GameState.from_dictionary(JSON.parse_string(JSON.stringify(game.state.to_dictionary())))
	assert_eq(int(copy.stashes["west"]["beans"]), beans - 1)
	assert_eq(game.interiors.marks().filter(func(mark: Dictionary) -> bool: return mark["kind"] == "house").size(), 1)
	# Umfallen vor Kälte darf niemanden im Keller zurücklassen.
	game._pass_out()
	await wait_until(func() -> bool: return game.interiors.inside.is_empty(), 15.0)
	assert_false(game.region.indoors)
	assert_gt(game.region.player.global_position.y, -100.0)
