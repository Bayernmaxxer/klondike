extends "res://tests/pass_case.gd"
## Goldene Treppe und Rutschbahn: die ganze Strecke zu Fuß und auf dem Hosenboden.


func test_2_a_load_goes_up_the_golden_stairs_for_money() -> void:
	var region := game.region
	var player := region.player
	region.travel_to_point(4.5, -56.0)
	await wait_physics_frames(10)
	var options := game._find_options()
	assert_eq(options.size(), 2)
	game.quests.start("tonne")
	options[0]["call"].call()
	assert_true(game.pass_world.is_loaded())
	assert_eq(game.pass_world._chute_options()[0]["enabled"], false)
	assert_true(SaveManager.parse(JSON.stringify(game.state.to_dictionary())).flags.has("load"))
	# Die ganze Treppe zu Fuß, im Zeitraffer der Tests.
	assert_true(await _walk(0.0, -66.0, 12.0), "zum Fuß der Treppe")
	Engine.time_scale = 10.0
	Engine.physics_ticks_per_second = 600
	Engine.max_physics_steps_per_frame = 40
	var up: bool = await _walk(0.0, -236.0, 900.0)
	Engine.time_scale = 1.0
	Engine.physics_ticks_per_second = 60
	Engine.max_physics_steps_per_frame = 8
	assert_true(up, "die Treppe ist begehbar, z = %.1f" % player.global_position.z)
	assert_gt(player.global_position.y, 262.0)
	assert_true(await _walk(5.2, -248.0, 20.0), "zur Abgabe")
	var before := game.state.cents
	game._find_options()[0]["call"].call()
	assert_eq(game.state.cents, before + 150)
	assert_false(game.pass_world.is_loaded())
	assert_eq(player.load_factor, 1.0)
	assert_eq(game.state.flags["loads_tonne"], "1")


func test_3_the_chute_brings_you_down_fast_and_safe() -> void:
	var player := game.region.player
	game.region.travel_to_point(18.0, -237.0)
	await wait_physics_frames(10)
	var top := player.global_position.y
	game._find_options()[0]["call"].call()
	assert_true(player.is_sliding)
	var fastest := 0.0
	var frames := 0
	while player.is_sliding and frames < 2400:
		await wait_physics_frames(1)
		fastest = maxf(fastest, player.ground_speed())
		frames += 1
	gut.p("Rutschbahn: %.1f s, %.1f m/s, %.0f m tief, z = %.0f" % [frames / 60.0, fastest, top - player.global_position.y, player.global_position.z])
	assert_false(player.is_sliding)
	assert_gt(top - player.global_position.y, 100.0)
	assert_between(fastest, 8.0, 16.0)
	assert_lt(frames, 1800)
	assert_eq(player.model.rotation.x, 0.0)
	await wait_physics_frames(20)
	assert_almost_eq(player.global_position.y, game.region.data.height_at(player.global_position.x, player.global_position.z), 0.6)
