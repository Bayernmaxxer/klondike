extends GutTest
## Fort und Gefechte im echten Spiel.

var game: Game


func before_all() -> void:
	SaveManager.folder = "user://test_battle"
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
	game.state.clock.hours = 48.0 + 10.0


func after_all() -> void:
	game.free()
	SaveManager.delete(1)
	SaveManager.folder = SaveManager.FOLDER
	SaveManager.state = null


func before_each() -> void:
	game.battles.clear()
	game.state.vitals.health = 100.0
	game.state.fame.clear()


## Lässt das Gefecht schneller laufen.
func _fight(seconds: float) -> void:
	for i in int(seconds / 0.1):
		if game.battles.is_over or not game.battles.is_active():
			return
		game.battles._run(0.1)


func test_posts_have_a_whole_regiment_and_open_gates() -> void:
	assert_eq(game.troops.companies.size(), 2)
	for company in game.troops.companies:
		var men := 0
		for crowd: String in ["drill", "guards", "idle"]:
			men += (company[crowd] as MultiMesh).instance_count
		assert_gt(men, 35)
		assert_gt((company["riders"] as Array).size(), 2)
	# Durch das Osttor bis auf den Platz.
	var player := game.region.player
	game.region.travel_to_point(-334.0, 614.0)
	await wait_physics_frames(10)
	for i in 400:
		player.global_position.x -= 0.12
		if player.test_move(player.global_transform, Vector3(-0.12, 0.05, 0)):
			break
	assert_lt(player.global_position.x, -380.0, "Der Weg durch das Tor ist frei")


func test_every_ordered_battle_finds_its_ground() -> void:
	for id: String in QuestLog.data():
		for step: Dictionary in QuestLog.data()[id]["steps"]:
			if not step.has("battle"):
				continue
			game.region.travel_to_point(step["x"], step["z"])
			game.quests.start(id)
			game.quests.advance(id)
			assert_true(game.battles._start_ordered(), id)
			assert_lt(game.battles.center.distance_to(game.region.player.global_position), 60.0, id)
			_fight(300.0)
			assert_true(game.battles.is_over, id + " geht zu Ende")
			assert_true(game.quests.ready(id), id)
			game.quests.finish(id)
			game.battles.clear()


func test_bandaging_helps_and_shooting_has_a_price() -> void:
	game.region.travel_to_point(-470.0, -300.0)
	assert_true(game.battles.begin("fort_steinbach", Vector3(-470, 0, -300)))
	game.talk.enlist("police")
	var own: Fighter = game.battles.fighters.filter(func(f: Fighter) -> bool: return f.side == 0)[0]
	var from := own.chest() + Vector3(0, 0.2, 1.6)
	assert_eq(game.battles.aim_at(from, (own.chest() - from).normalized(), 100.0), own)
	game.battles.take_hit(own)
	assert_eq(Duty.post(game.state), "", "Eigene Leute verzeihen das nicht")
	game.battles.take_hit(own)
	assert_false(own.is_standing())
	assert_lt(game.state.fame["police"], 0)
	_fight(300.0)
	assert_gt(game.battles.interactables.size(), 0)
	var before: int = game.state.fame["police"]
	game.battles.bandage(own)
	assert_eq(game.state.fame["police"], before + 1)


func test_player_is_hit_only_after_taking_sides() -> void:
	game.region.travel_to_point(-470.0, -300.0)
	game.battles.begin("fort_steinbach", Vector3(-470, 0, -270))
	for fighter in game.battles.fighters:
		assert_false(game.battles._pick_target(fighter) is Player)
	game.battles.hostile[1] = 1
	var aimed := 0
	for i in 60:
		aimed += int(game.battles._pick_target(game.battles.fighters[-1]) is Player)
	assert_between(aimed, 8, 42)


func test_a_shift_passes_time_and_pays() -> void:
	game.talk.enlist("police")
	game.state.flags.erase("duty_day")
	var hours := game.state.clock.hours
	var cents := game.state.cents
	game._serve("fort_stable")
	await wait_until(func() -> bool: return not game._resting, 10.0)
	assert_almost_eq(game.state.clock.hours - hours, 4.0, 0.3)
	assert_gt(game.state.cents, cents)


func test_the_fallen_can_be_robbed_once() -> void:
	game.region.travel_to_point(-470.0, -300.0)
	assert_true(game.battles.begin("smugglers", Vector3(-470, 0, -300)))
	_fight(300.0)
	assert_true(game.battles.is_over)
	var dead: Fighter = game.battles.fighters.filter(func(f: Fighter) -> bool: return f.side == 1)[0]
	# Der Zufall soll hier nicht mitspielen: Einer der Schmuggler ist gefallen, die anderen sind fort.
	for fighter in game.battles.fighters:
		if fighter.side == 1:
			fighter.mood = "flee"
	dead.mood = "down"
	dead.is_dead = true
	for i in 20:
		dead.advance(0.1)
	assert_almost_eq(dead.model.rotation.x, -PI / 2.0, 0.01, "liegt auf dem Rücken")
	assert_string_contains(game.battles._wounded_options(dead)[0]["text"], "ausrauben")
	var cents := game.state.cents
	var gold := game.state.gold
	game.battles.loot(dead)
	assert_gte(game.state.cents, cents + 300)
	assert_gt(game.state.gold, gold + 1.9)
	assert_eq(game.battles._wounded_options(dead), [])
	cents = game.state.cents
	game.battles.loot(dead)
	assert_eq(game.state.cents, cents, "nur einmal")
	# Vor den Augen der eigenen Leute kostet es Ansehen.
	var police: Array[Fighter] = game.battles.fighters.filter(func(f: Fighter) -> bool: return f.side == 0)
	police[0].mood = "down"
	police[0].is_dead = true
	police[1].mood = "rest"
	police[1].global_position = police[0].global_position + Vector3(4, 0, 0)
	var fame: int = game.state.fame.get("police", 0)
	game.battles.loot(police[0])
	assert_eq(game.state.fame["police"], fame - 1)


func test_every_group_has_valid_loot() -> void:
	for id: String in Battles.data()["groups"]:
		var pockets: Dictionary = Battles.data()["groups"][id]["loot"]
		assert_gt(int(pockets["cents"][1]), int(pockets["cents"][0]), id)
		for item: String in pockets["items"]:
			assert_gt(Backpack.info(item).size(), 0, item)
