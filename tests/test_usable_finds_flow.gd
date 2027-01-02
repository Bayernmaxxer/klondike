extends GutTest
## Funde zum Mitnehmen und Benutzen: Rodelschlitten, Gespann, Kanu, Schneeschuhe, Fernrohr.

var game: Game


func before_all() -> void:
	SaveManager.folder = "user://test_usable"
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
	game.state.clock.hours = 24.0 + 11.0


func after_all() -> void:
	game.free()
	SaveManager.delete(1)
	SaveManager.folder = SaveManager.FOLDER
	SaveManager.state = null


func _option(text: String) -> Dictionary:
	for option in game._find_options():
		if (option["text"] as String).contains(text):
			return option
	return {}


func _go(id: String) -> void:
	var spot: Vector3 = game.finds.spots[id]
	game.region.travel_to_point(spot.x + 1.6, spot.z)
	await wait_physics_frames(20)


func test_every_gift_exists_and_fits_the_bag() -> void:
	for id: String in FindsWorld.data():
		var info: Dictionary = FindsWorld.data()[id]
		for item: String in info.get("more", {}):
			assert_true(Backpack.exists(item), item)
		if info.has("grant"):
			assert_has(["sled", "canoe"], info["grant"])
			assert_gt(int(info["cents_instead"]), 0)


func test_toboggan_rides_down_a_hill() -> void:
	await _go("toboggan")
	assert_eq(_option("abfahren"), {}, "noch kein Schlitten")
	assert_true(game.finds.get_node("toboggan").has_node("Loot"))
	(_option("Rodelschlitten mitnehmen")["call"] as Callable).call()
	assert_true(game.state.backpack.has("toboggan"))
	await wait_physics_frames(2)
	assert_false(game.finds.get_node("toboggan").has_node("Loot"), "liegt nicht mehr da")
	# Ein Hang in der Nähe des Fundorts.
	var player := game.region.player
	var spot: Vector3 = game.finds.spots["toboggan"]
	var longest := 0.0
	for i in 12:
		if longest > 40.0:
			break
		var at := spot + Vector3.RIGHT.rotated(Vector3.UP, i * TAU / 12.0) * 22.0
		game.region.travel_to_point(at.x, at.z)
		await wait_physics_frames(20)
		var option := _option("abfahren")
		if option.is_empty():
			continue
		var from := player.global_position
		(option["call"] as Callable).call()
		assert_true(player.is_sliding)
		assert_not_null(player.toboggan)
		assert_eq(_option("Anhalten").is_empty(), false)
		await wait_until(func() -> bool: return not player.is_sliding, 25.0)
		player.stop_slide()
		assert_null(player.toboggan)
		assert_lt(player.global_position.y, from.y + 0.5, "es geht bergab")
		longest = maxf(longest, Vector2(player.global_position.x - from.x, player.global_position.z - from.z).length())
	assert_gt(longest, 40.0, "eine richtige Abfahrt")
	assert_gt(float(game.state.stats.get("sled_record", 0.0)), 15.0)


func test_lost_team_wants_food_and_then_pulls() -> void:
	await _go("lost_team")
	assert_false(_option("zu fressen").get("enabled", true), "ohne Futter")
	game.state.backpack.add("dried_fish")
	(_option("zu fressen")["call"] as Callable).call()
	assert_true(game.sled.is_owned())
	assert_false(game.state.backpack.has("dried_fish"))
	var spot: Vector3 = game.finds.spots["lost_team"]
	assert_lt(Vector2(game.sled.global_position.x - spot.x, game.sled.global_position.z - spot.z).length(), 3.0)
	game.sled.board()
	assert_true(game.sled.is_ridden)
	var from := game.region.player.global_position
	game.region.player.scripted_move = Vector3(sin(game.sled.rotation.y), 0, cos(game.sled.rotation.y))
	await wait_seconds(3.0)
	game.region.player.scripted_move = Vector3.ZERO
	assert_gt(game.region.player.global_position.distance_to(from), 5.0, "der Weg nach vorn ist frei")
	game.sled.leave()


func test_found_canoe_floats() -> void:
	await _go("free_canoe")
	(_option("Kanu ins Wasser")["call"] as Callable).call()
	assert_true(game.river.canoe.is_owned())
	var at := game.river.canoe.global_position
	assert_gt(game.region.data.water_depth_at(at.x, at.z), 0.4)
	assert_lt(at.distance_to(game.finds.spots["free_canoe"]), 90.0)


func test_second_team_is_paid_out() -> void:
	game.state.sled = {"energy": 50.0}
	game.state.flags.erase("find_lost_team")
	game.state.backpack.add("dried_fish")
	var cents := game.state.cents
	game.finds.search("lost_team")
	assert_eq(game.state.cents, cents + 4500)
	assert_eq(game.state.sled["energy"], 50.0)


func test_snowshoes_and_spyglass_help() -> void:
	var player := game.region.player
	game.region.travel_to_point(-420, -60)
	await wait_physics_frames(10)
	player.has_snowshoes = false
	var slow := player._snow_factor()
	player.has_snowshoes = true
	assert_lt(slow, 0.95, "hier liegt tiefer Schnee")
	assert_gt(player._snow_factor(), lerpf(slow, 1.0, 0.6))
	game.finds.search("snowshoes")
	game._look_around = 0.0
	game._explore(0.1)
	assert_true(player.has_snowshoes)
	game.finds.search("spyglass")
	assert_true(game.state.backpack.has("spyglass"))


func test_bundle_needs_room() -> void:
	game.state.backpack.add("firewood", 30)
	game.finds.search("bundle")
	if not game.state.backpack.has("lantern"):
		assert_false(FindsWorld.is_done(game.state, "bundle"), "nichts geht verloren")
		game.state.backpack.remove("firewood", 30)
		game.finds.search("bundle")
	assert_true(game.state.backpack.has("lantern") and game.state.backpack.has("pickaxe"))
