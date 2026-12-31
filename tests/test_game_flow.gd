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


func test_riding_is_faster_and_ends_beside_the_horse() -> void:
	game.wildlife.spawning = false
	var player := game.region.player
	game.horse.buy()
	game.region.travel_to_point(600, 62)
	game.horse.global_position = player.global_position
	game.horse.mount()
	assert_eq(game._find_options()[0]["text"], "Absteigen")
	player.controls = null
	player.scripted_move = Vector3(1, 0, 0)
	var start := player.global_position
	await wait_physics_frames(200)
	assert_gt(player.global_position.x - start.x, 6.0)
	assert_almost_eq(player.heading, PI / 2.0, 0.2)
	player.scripted_move = Vector3.ZERO
	await wait_physics_frames(60)
	game._use(0)
	game._options = game._find_options()
	game.horse.dismount()
	await wait_physics_frames(3)
	assert_null(player.horse)
	assert_between(player.global_position.distance_to(game.horse.global_position), 0.7, 2.6)
	game.region.travel_to_point(560, 62)
	game.horse.whistle()
	await wait_until(func() -> bool: return not game.horse.is_coming, 20.0)
	assert_lt(game.horse._flat_distance(player.global_position), 4.0)
	player.controls = game.controls


func test_hunting_from_shot_to_meat() -> void:
	var state := game.state
	game.wildlife.clear()
	for id in state.backpack.ids():
		state.backpack.remove(id, state.backpack.count(id))
	state.backpack.add("rifle")
	state.backpack.add("cartridges", 10)
	game.region.travel_to_point(600, 62)
	await wait_physics_frames(4)
	var here := game.region.player.global_position
	var prey := game.wildlife.add_animal("caribou", here + Vector3(0, 0, -14))
	prey.set_physics_process(false)
	prey.rotation.y = 0.0
	await wait_physics_frames(2)
	var line := prey.body_line()
	var camera := game.region.camera_rig.camera
	assert_eq(game.hunting.aim_at(camera.global_position, camera.global_position.direction_to(line[1])), prey)
	assert_null(game.hunting.aim_at(camera.global_position, Vector3.UP))
	assert_true(prey.hit(Hunting.DAMAGE + Hunting.CHEST_BONUS), "Ein guter Treffer genügt")
	prey.set_physics_process(true)
	await wait_physics_frames(80)
	assert_eq(prey.mood, "dead")
	game.hunting.start_harvest(prey)
	await wait_until(func() -> bool: return not game.hunting.is_busy(), 6.0)
	assert_eq(state.backpack.count("meat"), 4)
	assert_eq(state.backpack.count("hide"), 1)
	assert_eq(game.wildlife.animals.size(), 0)


func test_wolves_bite_and_fear_fire() -> void:
	var state := game.state
	game.wildlife.clear()
	game.region.travel_to_point(600, 62)
	state.vitals.health = 100.0
	var here := game.region.player.global_position
	var wolf := game.wildlife.add_animal("wolf", here + Vector3(5, 0, 0))
	wolf.mood = "lunge"
	await wait_until(func() -> bool: return state.vitals.health < 95.0, 8.0)
	assert_lt(state.vitals.health, 95.0)
	assert_eq(wolf.mood, "stalk")
	state.backpack.add("firewood", 3)
	game.camp.place("fire")
	wolf.mood = "lunge"
	await wait_physics_frames(30)
	assert_eq(wolf.mood, "stalk", "Am Feuer greift er nicht an")
	assert_false(wolf.hit(45.0))
	assert_true(wolf.hit(45.0))
	game.wildlife.clear()


func test_old_mine_with_vein_chest_and_way_out() -> void:
	var state := game.state
	var cave := game.cave
	state.backpack.add("lantern")
	var spot := cave.outside()
	game.region.travel_to_point(spot.x, spot.z)
	await wait_physics_frames(4)
	assert_eq(game._find_options()[0]["text"], "In den Stollen gehen")
	cave.enter()
	await wait_physics_frames(60)
	var player := game.region.player
	assert_almost_eq(player.global_position.y, Cave.DEPTH, 1.0, "Die Figur steht auf dem Boden des Stollens")
	assert_eq(player.water_depth(), 0.0)
	for entry in cave.interactables.slice(2):
		player.global_position = entry.position + Vector3.UP * 0.2
		await wait_physics_frames(40)
		assert_lt(player.global_position.distance_to(entry.position), entry.radius + 0.6, "erreichbar")
	var gold := state.gold
	cave.break_vein(0)
	assert_gt(state.gold, gold + 1.5)
	game.quests.start("mine")
	cave._open_chest()
	assert_eq(game.quests.step("mine"), 1)
	game.save()
	assert_almost_eq(float(state.position[0]), spot.x, 0.1, "Gespeichert wird der Eingang")
	cave.leave()
	await wait_physics_frames(4)
	assert_false(game.region.underground)
	assert_gt(player.global_position.y, 0.0)
	assert_true(game.region.terrain.visible)


func test_map_shows_seen_country() -> void:
	game.region.travel_to_point(27, -40)
	game._look_around = 0.0
	await wait_process_frames(3)
	assert_true(game.state.explored.knows(27, -40))
	assert_true(game.state.explored.places.has(0))
	game._open_map()
	await wait_process_frames(2)
	assert_true(game._window is MapWindow)
	game._window.close()
	await wait_process_frames(2)
	assert_null(game._window)
