extends "res://tests/pass_case.gd"
## Chilkoot-Pass: Ankunft, Aufträge, Bewohner, Reise, Kompass und Nachladen.


func test_1_arrives_at_the_lake_with_everything_in_place() -> void:
	var region := game.region
	assert_false(region.is_home())
	assert_null(region.post)
	assert_lt(Vector2(region.player.global_position.x, region.player.global_position.z + 630.0).length(), 6.0)
	assert_eq(region.towns().size(), 4)
	for place: Dictionary in region.data.places:
		assert_true(Scenes.WORDS.has(place["name"]), place["name"])
		assert_eq(region.data.water_depth_at(place["x"], place["z"]), 0.0)
	assert_eq(game.finds.spots.size(), 3)
	for id: String in game.finds.spots:
		var spot: Vector3 = game.finds.spots[id]
		assert_false(region.vegetation.nearest_tree(spot, 2.0).is_finite(), id)
	assert_string_contains(game.life.describe(), "Tag")
	game._open_map()
	game._window.close()
	await wait_process_frames(3)


func test_4_third_load_completes_emils_ton() -> void:
	game.quests.start("tonne")
	for i in 3:
		game.pass_world.pick_up("heavy")
		game.pass_world.deliver()
	assert_eq(game.quests.current("tonne").get("npc", ""), "hollis")
	assert_true(game.quest_world.target("tonne").is_finite())
	game.state.backpack.add("tumpline")
	game.pass_world.pick_up("heavy")
	assert_almost_eq(game.region.player.load_factor, 0.68, 0.001)
	game.pass_world.drop_load()


func test_5_old_way_and_quests_of_the_other_region() -> void:
	game.quests.start("marks")
	for i in 3:
		var goal := game.quest_world.target("marks")
		assert_true(goal.is_finite())
		assert_lt(absf(game.region.data.height_at(goal.x + 2.0, goal.z) - game.region.data.height_at(goal.x - 2.0, goal.z)), 2.6, "Stange %d steht begehbar" % i)
		assert_ne(game.quests.arrive(goal, "chilkoot"), "")
	assert_eq(game.quests.current("marks")["npc"], "joseph")
	game.quests.start("sounding")
	assert_false(game.quest_world.target("sounding").is_finite())
	assert_eq(game.quests.arrive(Vector3(-430, 0, 905), "chilkoot"), "")
	assert_eq(game._way_to("sounding"), "am Klondike")


func test_6_residents_stand_on_the_ground_and_nothing_blocks_them() -> void:
	for town: Town in game.region.towns():
		for resident: Resident in town.residents.values():
			for hours: float in [34.0, 46.5]:
				resident.snap(hours)
				var at := resident.global_position
				assert_almost_eq(at.y, game.region.data.height_at(at.x, at.z), 1.1, resident.id)
				assert_false(game.region.vegetation.nearest_tree(at, 1.0).is_finite(), resident.id)


func test_7_journey_home_and_back_keeps_both_places() -> void:
	var state := game.state
	state.cents = 2000
	state.camp.assign([{"kind": "tent", "x": 5.0, "z": -600.0, "turn": 0.0, "fuel": 0.0}])
	state.explored.visit(3)
	game.region.travel_to_point(-36.0, 500.0)
	var hours := state.clock.hours
	game.depart("klondike", 300)
	assert_eq(state.region, "klondike")
	assert_eq(state.cents, 1700)
	assert_almost_eq(state.clock.hours, hours + JourneyWindow.hours("chilkoot", "klondike"), 0.01)
	assert_eq(state.camp.size(), 0)
	assert_eq(state.position.size(), 0)
	var copy := SaveManager.parse(JSON.stringify(state.to_dictionary()))
	copy.move_to("chilkoot")
	assert_eq(copy.camp.size(), 1)
	assert_true(copy.explored.places.has(3))
	assert_almost_eq(float(copy.position[1]), 500.0, 1.0)
	state.move_to("chilkoot")


func test_8_compass_shows_where_you_look() -> void:
	var compass: Compass = game.hud._compass
	for entry: Array in [[0.0, "N"], [-PI / 2.0, "O"], [PI, "S"], [PI / 2.0, "W"], [PI / 4.0, "NW"]]:
		game.region.camera_rig.yaw = entry[0]
		game._show_compass()
		assert_eq(compass.facing(), entry[1])


func test_9_missing_landscape_is_fetched_once() -> void:
	var server := TCPServer.new()
	assert_eq(server.listen(18917, "127.0.0.1"), OK)
	RegionStore.test_address = "http://127.0.0.1:18917/regions"
	assert_false(RegionStore.is_ready("chilkoot"))
	var shares: Array[float] = []
	var answer := [null]
	var run := func() -> void:
		answer[0] = await RegionStore.fetch("chilkoot", self, func(share: float) -> void: shares.append(share))
	run.call()
	var open: Array[StreamPeerTCP] = []
	for i in 3000:
		if answer[0] != null:
			break
		if server.is_connection_available():
			open.append(server.take_connection())
		for peer in open.duplicate():
			peer.poll()
			if peer.get_status() != StreamPeerTCP.STATUS_CONNECTED:
				open.erase(peer)
			elif peer.get_available_bytes() > 0:
				var request: String = peer.get_utf8_string(peer.get_available_bytes())
				var name := request.get_slice(" ", 1).get_file().get_slice("?", 0)
				var body := FileAccess.get_file_as_bytes("res://world/regions/chilkoot/data".path_join(name))
				peer.put_data(("HTTP/1.1 200 OK\r\nContent-Length: %d\r\nConnection: close\r\n\r\n" % body.size()).to_utf8_buffer())
				peer.put_data(body)
		await wait_process_frames(1)
	assert_eq(answer[0], true)
	assert_true(RegionStore.is_ready("chilkoot"))
	assert_almost_eq(shares[-1], 1.0, 0.001)
	var folder := RegionStore.folder("chilkoot")
	assert_true(folder.begins_with("user://"))
	assert_eq(RegionData.load_from(folder, RegionStore.info("chilkoot")["data"]).places.size(), 5)
	for file in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder.path_join(file))
	# Ohne Server: ehrliche Absage statt Absturz.
	server.stop()
	open.clear()
	assert_false(await RegionStore.fetch("chilkoot", self, func(_share: float) -> void: pass))
	DirAccess.remove_absolute(folder)
	RegionStore.test_address = ""
