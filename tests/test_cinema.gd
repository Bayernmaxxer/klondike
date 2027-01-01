extends GutTest
## Kinomomente im echten Spiel: Vorspann, Ankunft, Kinokamera, Musik.

var game: Game


func before_all() -> void:
	SaveManager.folder = "user://test_cinema"
	SaveManager.start_new(1)
	Game.shows_films = true
	Game.is_fresh = true
	game = load("res://ui/game.tscn").instantiate()
	add_child(game)
	if not game.region or not game.region.is_built:
		await wait_until(func() -> bool: return game.region != null and game.region.is_built, 60.0)
	game.wildlife.spawning = false


func after_all() -> void:
	Game.shows_films = false
	Game.is_fresh = false
	game.free()
	SaveManager.delete(1)
	SaveManager.folder = SaveManager.FOLDER
	SaveManager.state = null


func test_1_intro_runs_with_the_figure_on_solid_ground() -> void:
	assert_true(game.cinema.is_playing)
	assert_false(Game.is_fresh, "nur einmal")
	assert_false(game.hud.visible)
	assert_true(game.cinema.camera.current)
	assert_eq(game.score.current, "title")
	var hours := game.state.clock.hours
	var warmth := game.state.vitals.warmth
	var place := game.region.player.global_position
	for i in 4:
		game.cinema._time = 99.0
		await wait_physics_frames(25)
		var camera := game.cinema.camera.global_position
		assert_gt(camera.y, game.region.terrain.top_at(camera.x, camera.z) + 1.0)
	assert_lt(game.region.player.global_position.distance_to(place), 1.0, "fällt nicht durch die Welt")
	assert_eq(game.state.clock.hours, hours, "die Zeit steht")
	assert_eq(game.state.vitals.warmth, warmth)
	assert_eq(game.cinema.shot()["title"], "Klondike")
	game.cinema.skip()
	await wait_process_frames(3)
	assert_false(game.cinema.is_playing)
	assert_true(game.hud.visible)
	assert_true(game.region.camera_rig.camera.current)
	assert_not_null(game.region.player.controls)
	assert_gt(game.state.clock.hours, hours)


func test_2_new_places_get_a_flight_once() -> void:
	game.region.travel_to(6)
	game._look_around = 0.0
	await wait_process_frames(3)
	assert_true(game.cinema.is_playing)
	assert_eq(game.cinema.shot()["title"], "Hochwiese")
	assert_eq(game.score.current, "vista")
	game.cinema.skip()
	game.region.travel_to_point(500, 200)
	await wait_process_frames(3)
	game.region.travel_to(6)
	game._look_around = 0.0
	await wait_process_frames(3)
	assert_false(game.cinema.is_playing)


func test_3_cinema_camera_keeps_the_figure_in_view() -> void:
	var player := game.region.player
	game.cinema.start_following()
	player.controls = null
	player.scripted_move = Vector3(1, 0, 0)
	for i in 8:
		game.cinema._view_left = 0.0
		await wait_physics_frames(15)
		assert_true(game.cinema.camera.current)
		assert_lt(game.cinema.camera.global_position.distance_to(player.global_position), 36.0)
		assert_true(game.cinema.camera.is_position_in_frustum(player.global_position + Vector3.UP))
	player.scripted_move = Vector3.ZERO
	player.controls = game.controls
	game._open_backpack()
	assert_false(game.cinema.is_following, "Fenster beenden die Kinokamera")
	assert_true(game.region.camera_rig.camera.current)
	game._window.close()
	await wait_process_frames(2)


func test_4_music_leaves_room_for_silence() -> void:
	var score := game.score
	score._player.finished.emit()
	assert_eq(score.current, "")
	assert_between(score.wait, Score.PAUSE.x, Score.PAUSE.y)
	score.wander(true, 1.0)
	assert_eq(score.current, "")
	score.wander(true, 999.0)
	assert_eq(score.current, "night")
	for piece: String in ["title", "wander", "night", "vista"]:
		assert_gt((load(Score.FOLDER + piece + ".ogg") as AudioStream).get_length(), 10.0)


func test_5_every_place_has_words() -> void:
	for place: Dictionary in game.region.data.places:
		assert_true(Scenes.WORDS.has(place["name"]), place["name"])


func test_6_finds_lie_on_free_ground() -> void:
	assert_eq(game.finds.spots.size(), FindsWorld.data().values().filter(func(info: Dictionary) -> bool: return not info.has("region")).size())
	for id: String in game.finds.spots:
		var spot: Vector3 = game.finds.spots[id]
		assert_eq(game.region.data.water_depth_at(spot.x, spot.z), 0.0, id)
		assert_lt(maxf(absf(spot.x), absf(spot.z)), RegionData.PLAY_RADIUS - 20.0, id)
		assert_false(game.region.vegetation.nearest_tree(spot, 2.0).is_finite(), id + ": Baum im Weg")
		var info: Dictionary = FindsWorld.data()[id]
		if info.has("item"):
			assert_true(Backpack.exists(info["item"]), id)


func test_7_ravens_lead_to_a_find_and_map_pieces_to_the_treasure() -> void:
	var state := game.state
	var finds := game.finds
	state.clock.hours = 36.0
	state.vitals.load_state({"warmth": 90.0, "food": 90.0, "health": 100.0, "wet": 0.0})
	var sled: Vector3 = finds.spots["sled"]
	game.region.travel_to_point(sled.x + 60.0, sled.z)
	finds._look(game.region.player.global_position)
	assert_eq(finds.ravens.goal, sled)
	assert_eq(finds._options("treasure").size(), 0, "ohne Karte unsichtbar")
	game.region.travel_to_point(sled.x + 4.0, sled.z)
	finds._look(game.region.player.global_position)
	assert_true(FindsWorld.has_seen(state, "sled"))
	assert_true(game.cinema.is_playing)
	game.cinema.skip()
	state.backpack.add("shovel")
	for id: String in ["sled", "boat", "camp"]:
		assert_false(finds.is_open("treasure"))
		finds.search(id)
		assert_true(FindsWorld.is_done(state, id))
		assert_eq(finds._options(id).size(), 0, "nur einmal")
	assert_true(finds.is_open("treasure"))
	var gold := state.gold
	finds.search("treasure")
	assert_almost_eq(state.gold, gold + 62.0, 0.01)
	var copy := SaveManager.parse(JSON.stringify(state.to_dictionary()))
	assert_true(FindsWorld.is_done(copy, "treasure"))
	assert_eq(FindsWorld.map_pieces(copy), 3)


func test_8_ravens_sleep_at_night() -> void:
	game.state.clock.hours = 48.0
	game.finds._look(game.region.player.global_position)
	assert_false(game.finds.ravens.goal.is_finite())


func test_9_a_find_waits_until_the_other_film_is_over() -> void:
	game.state.clock.hours = 36.0
	var tree: Vector3 = game.finds.spots["tree"]
	game.region.travel_to_point(tree.x + 6.0, tree.z)
	game.finds.is_waiting = true
	game.finds._look(game.region.player.global_position)
	assert_false(FindsWorld.has_seen(game.state, "tree"))
	game.finds.is_waiting = false
	game.finds._look(game.region.player.global_position)
	assert_true(FindsWorld.has_seen(game.state, "tree"))
	assert_true(game.cinema.is_playing)
	assert_true(game.finds.is_waiting)
	var film := game.cinema.shot()
	game._arrive(0)
	assert_eq(game.cinema.shot(), film, "der laufende Film bleibt")
	game.cinema.skip()
	await wait_process_frames(2)
	assert_true(game.cinema.is_playing, "danach kommt der Ort")
	game.cinema.skip()


func test_a_moments_come_once_and_fit_the_sky() -> void:
	var state := GameState.new()
	var clear: Dictionary = Weather.TABLE["clear"]
	state.clock.hours = 24.0 + 13.0
	assert_eq(Moments.current(state, clear), "", "mittags nichts Besonderes")
	assert_eq(Moments.current(state, Weather.TABLE["storm"]), "storm")
	assert_eq(Moments.current(state, Weather.TABLE["snow"]), "snowfall")
	state.clock.hours = 24.0 + GameClock.SUNRISE + 0.4
	assert_eq(Moments.current(state, clear), "dawn")
	state.clock.hours = 24.0 + GameClock.SUNSET - 0.4
	assert_eq(Moments.current(state, clear), "dusk")
	state.flags["moment_dusk"] = "seen"
	assert_eq(Moments.current(state, clear), "")
	var nights := 0
	for day in 20:
		state.clock.hours = day * 24.0 + 23.0
		nights += int(Moments.current(state, clear) == "aurora")
	assert_between(nights, 5, 16)
	assert_eq(Moments.current(state, Weather.TABLE["storm"]), "", "kein Polarlicht im Sturm")


func test_b_films_keep_the_real_weather() -> void:
	game.cinema.skip()
	game.life.film_hour = -1.0
	var shots := Scenes.moment(game.region, "aurora", Moments.data()["aurora"])
	game._play_film(shots)
	assert_false(game.life.film_clear)
	game.cinema.skip()
	assert_eq(game.life.film_hour, -1.0)
