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


func test_claim_from_post_to_gold() -> void:
	var state := game.state
	game.wildlife.clear()
	assert_eq(game.claims.sites.size(), ClaimBook.NAMES.size())
	for one in game.claims.sites:
		assert_eq(game.region.data.water_depth_at(one.global_position.x, one.global_position.z), 0.0, one.claim.name)
	var site := game.claims.sites[1]
	var post := site.post_place()
	game.region.travel_to_point(post.x + 0.8, post.z + 0.8)
	await wait_physics_frames(4)
	assert_eq(game._find_options()[0]["text"], "Claim abstecken")
	game._use(0)
	assert_eq(site.claim.status, "staked")
	state.cents = ClaimBook.FEE
	state.claims.record(state)
	var shaft := site.shaft_place()
	game.region.travel_to_point(shaft.x + 1.6, shaft.z + 0.9)
	await wait_physics_frames(4)
	state.backpack.add("firewood", Claim.FIRE_WOOD)
	state.backpack.add("shovel")
	game._options = game._find_options()
	game._use(0)
	assert_gt(site.claim.fire, 0.0)
	state.clock.hours += 3.0
	await wait_process_frames(3)
	assert_true(site.claim.can_dig())
	game._options = game._find_options()
	game._use(0)
	assert_true(game.claims.is_busy())
	await wait_until(func() -> bool: return not game.claims.is_busy(), 6.0)
	assert_eq(site.claim.depth, 1)
	assert_eq(site.claim.loads, Claim.LOADS)
	game.claims.office_requested.emit(site.claim)
	await wait_process_frames(2)
	assert_true(game._window is ClaimWindow)
	game._window.close()
	await wait_process_frames(2)


func test_z_strangers_stand_on_the_way_and_talk() -> void:
	game.encounters.enabled = false
	game.state.clock.hours = 60.0
	game.region.travel_to_point(560.0, -60.0)
	assert_true(game.encounters.appear("silas"))
	var stranger := game.encounters.stranger
	assert_eq(game.region.data.water_depth_at(stranger.global_position.x, stranger.global_position.z), 0.0)
	game.region.travel_to_point(stranger.global_position.x + 2.0, stranger.global_position.z)
	game.encounters._talk()
	assert_not_null(game._conversation)
	assert_eq(Encounters.met(game.state, "silas"), 1)
	game._conversation.close()
	await wait_process_frames(2)
	assert_null(game._conversation)
	assert_null(stranger.partner)
	game.encounters.leave()
	assert_null(game.encounters.stranger)
	assert_eq(game.encounters.interactables.size(), 0)


func test_z_sawing_wood_settles_the_fine() -> void:
	game.state.fine = 500
	var before := game.state.clock.hours
	game._saw_wood()
	await wait_until(func() -> bool: return game.state.fine == 0, 6.0)
	assert_eq(game.state.fine, 0)
	assert_gt(game.state.clock.hours, before + 4.5)


func test_z_trochek_has_people_a_warm_fire_and_remembers_felled_trees() -> void:
	var town := game.region.trochek
	assert_eq(town.residents.size(), 4)
	game.region.travel_to_point(-106.0, 850.0)
	assert_eq(game.region.data.place_at(-106.0, 850.0), game.region.data.places.size() - 1)
	assert_eq(town.fires.size(), 1)
	assert_gt(game.camp.fire_near(town.fires[0].global_position + Vector3(1, 0, 0)), 0.9)
	assert_eq(game.camp.fire_near(Vector3(600, 0, 62)), 0.0)
	game.quests.start("rack")
	var hodge: Resident = town.residents["hodge"]
	assert_eq(game.quest_world.target("rack"), hodge.global_position)
	var before: int = game.state.fame.get("trondek", 0)
	game.camp.chopped.emit()
	game.camp.chopped.emit()
	assert_eq(game.state.fame["trondek"], before - 1, "höchstens einmal am Tag")
	for resident: Resident in town.residents.values():
		assert_eq(game.region.data.water_depth_at(resident.global_position.x, resident.global_position.z), 0.0, resident.id)


func test_hands_hold_the_rifle_when_aiming() -> void:
	var model := game.region.player.model
	game.hunting.set_process(false)
	game.hunting.set_aiming(true)
	game.region.travel_to_point(600, 62)
	game.region.camera_rig.sway = Vector2.ZERO
	game.region.camera_rig.pitch = 0.0
	game.region.player.aim_yaw = game.region.camera_rig.yaw + PI - Hunting.STANCE
	await wait_physics_frames(90)
	game.hunting._place_rifle(true)
	var rifle: Node3D = game.hunting._rifle
	for side: String in ["L", "R"]:
		var gap := model.bone_transform("Hand_" + side).origin.distance_to(rifle.global_transform * Vector3(0, -0.07, 0.08 if side == "L" else -0.24))
		assert_lt(gap, 0.08, side)
	game.hunting.set_aiming(false)
	game.hunting.set_process(true)
