extends GutTest
## Spielt den Kern einmal durch: schürfen, verkaufen, einkaufen, Rinne aufstellen, speichern, laden.

var game: Game


func before_all() -> void:
	SaveManager.folder = "user://test_flow"
	SaveManager.start_new(1)
	game = load("res://ui/game.tscn").instantiate()
	add_child(game)
	if not game.region or not game.region.is_built:
		await wait_until(func() -> bool: return game.region != null and game.region.is_built, 60.0)


func after_all() -> void:
	game.free()
	SaveManager.delete(1)
	SaveManager.folder = SaveManager.FOLDER
	SaveManager.state = null


func _go_to_creek() -> void:
	var data := game.region.data
	for i in 400:
		var x := 13.0 + i * 0.1
		if data.water_depth_at(x, -40.0) < 0.3 and data.water_depth_at(x, -40.0) > 0.1:
			game.region.travel_to_point(x, -40.0)
			return


func test_the_whole_loop() -> void:
	var state := game.state
	var work := game.gold_work
	assert_eq(game.region.post.interactable.radius, 2.8)
	_go_to_creek()
	await wait_physics_frames(5)
	assert_eq(game._find_options()[0]["text"], "Gold waschen")
	game._use(0)
	await wait_process_frames(2)
	game._options = game._find_options()
	game._use(0)
	assert_not_null(work.run)
	work.run.grams = 40.0
	Input.action_press("steady")
	await wait_until(func() -> bool: return work.is_pan_finished(), 40.0)
	Input.action_release("steady")
	assert_true(work.is_pan_finished(), "Schwenken mit der Leertaste wird fertig")
	assert_gt(state.gold, 36.0, "und verliert fast nichts")
	assert_eq(state.stats["pans"], 1)
	game._use(1)
	assert_null(work.run)
	var market := Market.load_from("res://data/prices/trading_post.json")
	assert_gt(market.sell_gold(state), 1800)
	state.cents += 2000
	assert_eq(market.buy(state, "shovel"), "")
	assert_eq(market.buy(state, "sluice"), "")
	work.place_sluice()
	assert_eq(state.sluices.size(), 1, "Rinne steht")
	assert_eq(state.backpack.count("sluice"), 0)
	var options := work.interactables[0].options.call() as Array
	options[0]["call"].call()
	await wait_until(func() -> bool: return state.sluices[0].loads.size() == 1, 5.0)
	assert_eq(state.sluices[0].loads.size(), 1)
	state.sluices[0].update(SluiceRun.SECONDS_PER_LOAD)
	assert_gt(state.sluices[0].caught, 0.0)
	game.save()
	var loaded := SaveManager.read(1)
	assert_eq(loaded.sluices.size(), 1)
	assert_eq(loaded.cents, state.cents)
	work._collect(state.sluices[0])
	work._take_sluice(state.sluices[0])
	assert_eq(work.interactables.size(), 0, "Rinne ist abgebaut")


func test_windows_pause_and_resume_the_world() -> void:
	game._open_shop("trading_post")
	assert_eq(game.region.process_mode, Node.PROCESS_MODE_DISABLED)
	game._window.close()
	await wait_process_frames(2)
	assert_null(game._window)
	assert_eq(game.region.process_mode, Node.PROCESS_MODE_INHERIT)


func test_trader_is_reachable_on_foot() -> void:
	var post := game.region.post
	game.region.player.global_position = post.to_global(Vector3(-1.3, 0.3, 6.5))
	game.region.player.scripted_move = (post.global_basis * Vector3(0, 0, -1)).normalized()
	await wait_physics_frames(110)
	game.region.player.scripted_move = Vector3.ZERO
	assert_eq(game._find_options()[0]["text"], "Mit Ole sprechen")


func test_camp_fire_tent_and_sleep() -> void:
	var state := game.state
	var player := game.region.player
	player.scripted_move = Vector3.ZERO
	# Eben und trocken: der Bauplatz von Dawson.
	game.region.travel_to(1)
	await wait_physics_frames(5)
	state.backpack.remove("sluice")
	state.backpack.add("firewood", 6)
	assert_true(state.backpack.add("tent"))
	state.clock.hours = 22.0
	game.camp.place("fire")
	assert_eq(state.camp.size(), 1)
	player.model.rotation.y += PI
	game.camp.place("tent")
	assert_eq(state.camp.size(), 2)
	assert_gt(game.camp.fire_near(player.global_position), 0.9)
	var before := state.clock.hours
	game._sleep()
	await wait_until(func() -> bool: return not game._resting and state.clock.hours > before + 5.0, 5.0)
	assert_almost_eq(state.clock.hour(), GameClock.WAKE_UP, 0.1)
	assert_eq(game.camp.interactables.size(), 1, "Das Feuer ist über Nacht niedergebrannt")
	var saved := SaveManager.read(1)
	assert_eq(saved.camp.size(), 1)
	assert_eq(saved.camp[0]["kind"], "tent")
	game.camp._pack_tent(state.camp[0])
	assert_eq(state.camp.size(), 0)


func test_wood_from_trees() -> void:
	var state := game.state
	var trees := game.region.data.trees
	var i := 0
	while maxf(absf(trees[i]), absf(trees[i + 2])) > 800.0:
		i += RegionData.STRIDE
	game.region.travel_to_point(trees[i] + 0.9, trees[i + 2] + 0.9)
	await wait_physics_frames(3)
	var options := game.camp.wood_options()
	assert_eq(options.size(), 1)
	var before := state.backpack.count("firewood")
	options[0]["call"].call()
	await wait_until(func() -> bool: return not game.camp.is_busy(), 5.0)
	assert_gt(state.backpack.count("firewood"), before)


func test_passing_out_costs_something_but_goes_on() -> void:
	var state := game.state
	state.cents = 1000
	state.gold = 10.0
	state.vitals.health = 0.0
	game._pass_out()
	await wait_until(func() -> bool: return not game._resting, 5.0)
	assert_eq(state.cents, 800)
	assert_almost_eq(state.gold, 8.0, 0.01)
	assert_gt(state.vitals.health, 30.0)
	assert_false(state.vitals.is_down())


func test_talking_to_a_resident_in_dawson() -> void:
	var state := game.state
	state.clock.hours = 33.5
	await wait_process_frames(3)
	var martha: Resident = game.region.town.residents["martha"]
	assert_eq(martha.spot_name, "work")
	assert_true(martha.can_talk())
	var spot := martha.global_position + Vector3(0, 0, 1.5)
	game.region.travel_to_point(spot.x, spot.z)
	await wait_physics_frames(4)
	var options := game._find_options()
	assert_eq(options[0]["text"], "Mit Martha Lindqvist sprechen")
	options[0]["call"].call()
	await wait_process_frames(4)
	assert_not_null(game._conversation)
	game._conversation.close()
	await wait_process_frames(2)
	assert_null(game._conversation)
	assert_true(is_nan(game.region.player.work_facing))


func test_residents_walk_to_their_next_place() -> void:
	var state := game.state
	var weber: Resident = game.region.town.residents["weber"]
	state.clock.hours = 41.9
	await wait_process_frames(2)
	assert_eq(weber.spot_name, "work")
	game.region.travel_to_point(135, 742)
	await wait_physics_frames(3)
	state.clock.hours = 42.01
	await wait_process_frames(3)
	assert_eq(weber.spot_name, "evening")
	assert_true(weber.is_walking())
	weber.snap(state.clock.hours)
	assert_false(weber.is_walking())


func test_hotel_night_costs_money_and_warms() -> void:
	var state := game.state
	state.cents = 500
	state.vitals.warmth = 20.0
	state.clock.hours = 46.0
	game._sleep_in_hotel()
	await wait_until(func() -> bool: return not game._resting, 5.0)
	assert_eq(state.cents, 500 - Game.ROOM_CENTS)
	assert_gt(state.vitals.warmth, 80.0)
