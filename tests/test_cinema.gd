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
