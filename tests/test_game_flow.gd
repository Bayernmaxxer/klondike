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
	var market := game._market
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
	game._open_shop()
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
	assert_eq(game._find_options()[0]["text"], "Mit dem Händler handeln")
