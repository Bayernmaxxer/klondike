extends "res://tests/pass_case.gd"
## Hoher Norden: Ankunft mit dem eigenen Gespann, Fahren, Rennen, Schiff, Eisangeln und Rückreise.


func prepare(state: GameState) -> void:
	state.sled = {"energy": 100.0, "x": 1.0, "z": 2.0, "turn": 0.0}
	state.move_to("north")


func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func test_1_arrives_with_the_team_on_the_ice() -> void:
	var region := game.region
	assert_lt(_flat(game.sled.global_position, region.player.global_position), 10.0)
	assert_eq(region.data.places.size(), 5)
	for place: Dictionary in region.data.places:
		assert_true(Scenes.WORDS.has(place["name"]), place["name"])
		assert_eq(region.data.water_depth_at(place["x"], place["z"]), 0.0)
	assert_true(region.on_sea_ice(region.player.global_position))
	assert_gt(region.data.ice.size(), 500)
	assert_eq(game.finds.spots.size(), 3)
	assert_eq(game.north.holes.size(), 3)
	game._open_map()
	game._window.close()
	await wait_process_frames(3)


func test_2_riding_turning_braking() -> void:
	var player := game.region.player
	game.sled.board()
	assert_true(game.sled.is_ridden)
	assert_eq(game._find_options()[0]["text"], "Absteigen")
	var start := player.global_position
	player.scripted_move = Vector3(1, 0, 0)
	await wait_physics_frames(300)
	assert_gt(_flat(player.global_position, start), 12.0)
	assert_almost_eq(wrapf(player.heading - PI / 2.0, -PI, PI), 0.0, 0.25)
	assert_lt(game.sled.energy(), 100.0)
	assert_gt(player.ground_speed(), 3.0)
	for dog in game.sled.dogs:
		assert_lt(_flat(dog.global_position, game.sled.global_position), 8.0)
		assert_almost_eq(dog.global_position.y, game.region.data.height_at(dog.global_position.x, dog.global_position.z), 0.6)
	player.scripted_move = Vector3(-1, 0, 0)
	await wait_physics_frames(50)
	player.scripted_move = Vector3.ZERO
	await wait_physics_frames(60)
	assert_lt(player.ground_speed(), 0.6, "Bremse")
	game.sled.leave()
	assert_null(player.sled)
	game.save()
	assert_lt(Vector2(game.state.sled["x"] - player.global_position.x, game.state.sled["z"] - player.global_position.z).length(), 4.0)


func test_3_team_stops_at_open_water() -> void:
	var player := game.region.player
	game.sled.global_position = Vector3(660, 0, 420)
	game.sled.rotation.y = PI / 2.0
	game.sled.board()
	player.scripted_move = Vector3(1, 0, 0)
	await wait_physics_frames(900)
	player.scripted_move = Vector3.ZERO
	assert_lt(game.region.data.water_depth_at(player.global_position.x, player.global_position.z), 0.1)
	assert_gt(player.global_position.x, 664.0)
	game.sled.leave()


func test_4_whistle_and_food() -> void:
	game.region.travel_to_point(-100, 560)
	game.sled.whistle()
	await wait_until(func() -> bool: return not game.sled.is_coming, 30.0)
	assert_lt(_flat(game.sled.global_position, game.region.player.global_position), 9.0)
	game.state.sled["energy"] = 10.0
	game.state.backpack.add("dried_fish", 2)
	game.sled.feed()
	assert_eq(game.sled.energy(), 70.0)
	assert_eq(game.state.backpack.count("dried_fish"), 1)


func test_5_race_measures_time() -> void:
	game.quests.start("race")
	for i in 6:
		var goal := game.quest_world.target("race")
		assert_eq(game.region.data.water_depth_at(goal.x, goal.z), 0.0)
		for side: float in [-4.5, 0.0, 4.5]:
			assert_almost_eq(game.region.data.height_at(goal.x + side, goal.z), 0.0, 0.4, "Tor %d steht frei" % i)
		assert_ne(game.quests.arrive(goal, "north"), "")
		if i == 0:
			assert_eq(game.north.race_time, 0.0)
			await wait_process_frames(30)
	assert_eq(game.quests.current("race")["npc"], "taktuk")
	assert_true(game.talk.race_won())
	assert_eq(game.north.race_time, -1.0)


func test_6_residents_stand_right_and_doors_work() -> void:
	var town := game.region.town_of("pauline")
	assert_eq(town.residents.size(), 6)
	for resident: Resident in town.residents.values():
		for hours: float in [34.0, 37.0, 46.5]:
			resident.snap(hours)
			assert_almost_eq(resident.global_position.y, game.region.data.height_at(resident.global_position.x, resident.global_position.z), 1.1, resident.id)
	game.state.clock.hours = 24.0 * 3 + 11.0
	for id: String in ["hotel", "shop", "kunak", "avik", "taktuk", "ship"]:
		game.interiors.enter("pauline/" + id, town.exit_of(id), 0.0)
		assert_true(game.region.indoors)
		game.interiors.leave()
		assert_lt(_flat(game.region.player.global_position, town.exit_of(id)), 1.0, id)
		await wait_process_frames(2)


func test_7_up_the_gangway_to_the_cabin_door() -> void:
	var ship := Vector3(-10, 0, 190)
	game.region.travel_to_point(ship.x + 5.9, ship.z + 0.2)
	assert_true(await _walk(ship.x + 5.9, ship.z + 9.7, 8.0), "Rampe")
	assert_true(await _walk(ship.x + 2.2, ship.z + 9.6, 5.0), "an Deck")
	assert_gt(game.region.player.global_position.y, 2.6)
	assert_true(await _walk(ship.x, ship.z + 7.6, 5.0), "zur Tür")
	var texts := game._find_options().map(func(option: Dictionary) -> String: return option["text"])
	assert_has(texts, "Hineingehen")


func test_8_fishing_through_the_ice() -> void:
	var hole := game.north.holes[0]
	game.region.travel_to_point(hole.x + 1.5, hole.z)
	assert_eq(game.river.fishing.options().size(), 0, "ohne Angelzeug")
	game.state.backpack.add("fishing_line")
	assert_eq(game.river.fishing.options()[0]["text"], "Im Eis angeln")
	game.river.fishing.start()
	assert_has(["char", "whitefish"], game.river.fishing.run.kind)
	game.river.fishing.stop()


func test_9_low_sun_cold_and_way_home() -> void:
	var sky := game.region.daylight
	assert_true(sky.polar)
	assert_gt(sky.elevation(GameClock.sun_at(12.0)), 0.0)
	assert_lt(sky.elevation(GameClock.sun_at(8.0)), sky.elevation(GameClock.sun_at(12.0)))
	assert_lt(sky.elevation(GameClock.sun_at(21.0)), 0.0)
	assert_lt(sky.elevation(1.0), 0.3, "auch mittags steht die Sonne tief")
	var state := game.state
	var hours := state.clock.hours
	game.sled.board()
	game.depart("klondike", 0)
	assert_almost_eq(state.clock.hours, hours + 120.0, 0.01)
	assert_eq(state.sled, {"energy": 100.0}, "das Gespann wartet am Ankunftsort")
	state.move_to("north")
