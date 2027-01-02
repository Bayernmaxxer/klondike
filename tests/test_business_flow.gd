extends GutTest
## Im laufenden Spiel: Geschäft eröffnen und führen, Villa, Denkmal, Sturm und Schneeloch.

var game: Game


func before_all() -> void:
	SaveManager.folder = "user://test_business"
	SaveManager.start_new(1)
	game = load("res://ui/game.tscn").instantiate()
	add_child(game)
	if not game.region or not game.region.is_built:
		await wait_until(func() -> bool: return game.region != null and game.region.is_built, 60.0)
	game.wildlife.spawning = false
	game.encounters.enabled = false
	game.battles.enabled = false
	game.shows_films = false
	game.region.player.controls = null
	game.interiors.fade = func(action: Callable) -> void: action.call()


func after_all() -> void:
	game.free()
	SaveManager.delete(1)
	SaveManager.folder = SaveManager.FOLDER
	SaveManager.state = null


func _find(text: String) -> Dictionary:
	for option in game._find_options():
		if (option["text"] as String).contains(text):
			return option
	return {}


func test_a_open_and_run_a_diner() -> void:
	var town := game.region.town
	game.state.clock.hours = 24.0 * 2 + 9.0
	game.state.business.advance(game.state.clock.hours, game.state, game.life.weather)
	var door := town.door_of("biz_diner")
	game.region.travel_to_point(door.x, door.z)
	await wait_physics_frames(10)
	assert_false(_find("eröffnen").get("enabled", true), "zu arm")
	game.state.cents = 20000
	(_find("eröffnen")["call"] as Callable).call()
	assert_true(game.state.business.at("diner").owned)
	assert_eq(game.state.cents, 5000)
	assert_false((game.business._signs["diner"]["sale"] as Node3D).visible)
	(_find("Hineingehen")["call"] as Callable).call()
	assert_eq(game.interiors.inside, "biz/diner")
	assert_eq(game.interiors._people.size(), 3, "ein Koch und zwei Gäste")
	var desk: Array = Interiors.rooms()["rooms"]["biz_diner"]["desk"]
	game.region.player.global_position = game.interiors._room.global_position + Vector3(desk[0], 0.1, desk[1] + 0.3)
	var before := game.state.clock.hours
	(_find("anpacken")["call"] as Callable).call()
	await wait_until(func() -> bool: return not game._resting and game.state.clock.hours > before + 3.9, 10.0)
	assert_gt(game.state.business.at("diner").till, 0)
	game._open_books("diner")
	assert_true(game._window is BusinessWindow)
	(game._window as BusinessWindow)._collect()
	(game._window as BusinessWindow)._change(true)
	assert_eq(game.state.business.at("diner").staff, 2)
	game._window.close()
	game.interiors.leave()
	assert_gt(game.state.cents, 5000)


func test_b_rich_people_buy_silly_things() -> void:
	game.state.cents = 900000000
	game.interiors.buy("villa")
	game._open_luxury()
	var window: LuxuryWindow = game._window
	for id: String in ["statue", "fireworks", "chandelier", "bath"]:
		window._buy(id)
	window.close()
	assert_not_null(game.business._statue)
	assert_gt(game.business.rockets, 0)
	game.region.travel_to_point(70, 742)
	var left := game.business.rockets
	await wait_seconds(3.0)
	assert_lt(game.business.rockets, left, "das Feuerwerk läuft")
	game.interiors.enter("house/villa", Vector3(48, 0, 742), PI / 2.0)
	game.state.vitals.warmth = 20.0
	game._enjoy("bath")
	assert_eq(game.state.vitals.warmth, 100.0)
	game.interiors.leave()
	await wait_until(func() -> bool: return Wealth.best(game.state) == 5, 15.0)
	assert_eq(Wealth.best(game.state), 5)


func test_c_storm_and_snow_hole() -> void:
	var sky := game.life.weather
	var storm := sky.next_storm(sky.next_storm(game.state.clock.hours)["end"] + 0.1)
	game.region.travel_to_point(-20, 20)
	watch_signals(game.life)
	game.state.clock.hours = storm["start"] - 1.0
	await wait_seconds(0.3)
	assert_signal_emitted(game.life, "message", "Vorwarnung")
	game.state.clock.hours = storm["start"] + 1.0
	await wait_seconds(0.5)
	assert_signal_emitted(game.life, "storm_began")
	assert_gt(game.life.storm, 0.9)
	assert_gt(game.region.daylight.environment.fog_density, 0.02)
	game.region.player.velocity = -Snow.WIND * 3.0
	var against := game.life.headwind()
	game.region.player.velocity = Snow.WIND * 3.0
	assert_lt(against, game.life.headwind(), "Gegenwind bremst")
	game.region.player.velocity = Vector3.ZERO
	assert_false(_find("Schneeloch").get("enabled", true), "ohne Schaufel")
	game.state.backpack.add("shovel")
	game.state.vitals.warmth = 50.0
	game.state.vitals.health = 80.0
	(_find("Schneeloch")["call"] as Callable).call()
	await wait_until(func() -> bool: return not game._resting, 10.0)
	assert_gt(game.state.clock.hours, storm["end"] as float)
	assert_gt(game.state.vitals.health, 60.0, "ein Schneeloch rettet")
	await wait_seconds(0.3)
	assert_signal_emitted(game.life, "storm_ended")
	assert_eq(_find("Schneeloch"), {})
	assert_lt(game.region.daylight.environment.fog_density, 0.02)
