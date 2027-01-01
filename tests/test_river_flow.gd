extends GutTest
## Kanu, Dampfer, Angeln und das andere Ufer in der Spielwelt.

var game: Game


func before_all() -> void:
	SaveManager.folder = "user://test_river"
	SaveManager.start_new(1)
	game = load("res://ui/game.tscn").instantiate()
	add_child(game)
	if not game.region or not game.region.is_built:
		await wait_until(func() -> bool: return game.region != null and game.region.is_built, 60.0)
	game.wildlife.spawning = false
	game.encounters.enabled = false


func after_all() -> void:
	game.free()
	SaveManager.delete(1)
	SaveManager.folder = SaveManager.FOLDER
	SaveManager.state = null


func test_1_canoe_waits_at_the_shore_and_belongs_to_elias() -> void:
	var canoe := game.river.canoe
	assert_lt(Vector2(canoe.global_position.x, canoe.global_position.z).distance_to(Vector2(-109, 834)), 70.0)
	assert_gt(game.region.data.water_depth_at(canoe.global_position.x, canoe.global_position.z), 0.4)
	assert_eq(canoe._options()[0]["text"], "Das Kanu ansehen")
	game.state.cents = 2000
	game.talk.take_canoe(Canoe.PRICE)
	assert_true(canoe.is_owned())
	assert_eq(game.state.cents, 200)
	assert_eq(canoe._options()[0]["text"], "Einsteigen")


func test_2_paddling_crosses_the_river_and_lands_on_the_far_side() -> void:
	var canoe := game.river.canoe
	var player := game.region.player
	canoe.board()
	player.controls = null
	player.global_position = Vector3(-121, canoe.surface(Vector3(-121, 0, 900)), 900)
	assert_false(game._is_calm())
	await wait_physics_frames(5)
	assert_false(canoe.landing().is_finite(), "mitten im Fluss kein Ausstieg")
	player.scripted_move = Vector3(0, 0, 1)
	await wait_physics_frames(260)
	assert_gt(player.global_position.z, 905.0)
	assert_almost_eq(player.global_position.y, -16.0, 0.3)
	player.global_position.z = 935.0
	for i in 20:
		await wait_physics_frames(60)
		if canoe.landing().is_finite():
			break
	player.scripted_move = Vector3.ZERO
	assert_true(canoe.landing().is_finite())
	canoe.leave()
	assert_null(player.canoe)
	assert_gt(player.global_position.z, 940.0)
	assert_lt(game.region.data.water_depth_at(player.global_position.x, player.global_position.z), 0.25)
	await wait_physics_frames(40)
	assert_true(player.is_on_floor())


func test_3_saving_afloat_brings_you_back_into_the_canoe() -> void:
	var canoe := game.river.canoe
	canoe.board()
	game.save()
	var copy := SaveManager.parse(JSON.stringify(game.state.to_dictionary()))
	assert_true(copy.canoe["aboard"])
	assert_almost_eq(float(copy.canoe["x"]), canoe.global_position.x, 0.1)
	canoe.leave()
	assert_false(game.state.canoe["aboard"])


func test_4_ship_can_be_climbed_from_the_shore_to_the_bell() -> void:
	var player := game.region.player
	var ship := game.river.ship
	var goals: Array[Vector3] = [Vector3(3.15, 0, 5.5), Vector3(2.5, 0, 10.4), Vector3(0, 0, 15.2), Vector3(0, 0, 10.7)]
	var shore := ship.to_global(Vector3(16.5, 0, 5.5))
	game.region.travel_to_point(shore.x, shore.z)
	await wait_physics_frames(10)
	player.controls = null
	for goal in goals:
		var at := ship.to_global(goal)
		for i in 420:
			var way := Vector3(at.x - player.global_position.x, 0, at.z - player.global_position.z)
			if way.length() < 0.25:
				break
			player.scripted_move = way.normalized()
			await wait_physics_frames(1)
		player.scripted_move = Vector3.ZERO
		assert_lt(Vector2(at.x - player.global_position.x, at.z - player.global_position.z).length(), 0.5, str(goal))
	assert_almost_eq(player.global_position.y, RiverWorld.SHIP.y + RiverWorld.UPPER, 0.25)
	assert_eq(game._find_options()[0]["text"], "Die Glocke läuten")
	watch_signals(game.river)
	game.river._ring()
	assert_signal_emitted(game.river, "bell_rung")


func test_5_fishing_from_first_cast_to_fish() -> void:
	var player := game.region.player
	var fishing := game.river.fishing
	var home := game.river.canoe._home()
	game.region.travel_to_point(home.x, home.z - 2.5)
	await wait_physics_frames(5)
	assert_eq(fishing.options().size(), 0, "ohne Angelzeug")
	game.state.backpack.add("fishing_line")
	assert_eq(fishing.options().size(), 1)
	fishing.start()
	assert_true(game._is_working())
	fishing.run.phase = FishRun.LANDED
	var kind := fishing.run.kind
	await wait_process_frames(3)
	assert_false(fishing.is_busy())
	assert_true(is_nan(player.work_facing))
	assert_eq(game.state.backpack.count(kind), 1)
	assert_eq(fishing.caught_today(), 1)


func test_6_sounding_quest_reads_the_river() -> void:
	game.quests.start("sounding")
	for i in 3:
		var goal := game.quest_world.target("sounding")
		assert_gt(game.region.data.water_depth_at(goal.x, goal.z), 2.0)
		assert_ne(game.quests.arrive(goal), "")
	assert_eq(game.quests.current("sounding")["npc"], "daniel")
	assert_true(game.quest_world.target("sounding").is_finite())
	game.quests.advance("sounding")
	assert_eq(game.quest_world.target("sounding"), (game.region.landing.residents["reed"] as Resident).global_position)


func test_7_far_shore_finds_need_the_canoe() -> void:
	for id: String in ["across", "drift"]:
		var spot: Vector3 = game.finds.spots[id]
		assert_gt(spot.z, 945.0, id)
		assert_lt(spot.z, 1000.0, id)
		assert_lt(game.region.data.water_depth_at(spot.x, spot.z), 0.05, id)
	assert_string_contains(game.finds.hint(game.finds.spots["across"] + Vector3(5, 0, 0)), "Kanu")
