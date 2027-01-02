extends GutTest
## Aufträge, Tagesabläufe und Dialoge ohne die Spielwelt.

const FOLDER := "res://data/dialogs/"

var state: GameState
var quests: QuestLog
var talk: Talk


func before_each() -> void:
	state = GameState.fresh(5)
	quests = QuestLog.new(state)
	talk = Talk.new(state, quests, Weather.new(5))


func test_routine_handles_day_and_late_night() -> void:
	var usual := [[8, "work"], [19.5, "evening"], [22, "home"]]
	assert_eq(Routine.spot_at(usual, 9.0), "work")
	assert_eq(Routine.spot_at(usual, 20.0), "evening")
	assert_eq(Routine.spot_at(usual, 3.0), "home")
	var late := [[10, "work"], [25, "home"]]
	assert_eq(Routine.spot_at(late, 0.5), "work")
	assert_eq(Routine.spot_at(late, 2.0), "home")
	assert_eq(Routine.spot_at(late, 15.0), "work")


func test_all_residents_have_valid_places_and_dialogues() -> void:
	var people: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Town.PEOPLE))
	var plan: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Town.FILE))
	assert_eq(people.size(), 12)
	_check_people(people, plan)
	people = JSON.parse_string(FileAccess.get_file_as_string("res://data/npcs/trochek.json"))
	assert_eq(people.size(), 4)
	_check_people(people, JSON.parse_string(FileAccess.get_file_as_string("res://data/town/trochek.json")))
	people = JSON.parse_string(FileAccess.get_file_as_string("res://data/npcs/pauline.json"))
	assert_eq(people.size(), 6)
	_check_people(people, JSON.parse_string(FileAccess.get_file_as_string("res://data/town/pauline.json")))
	var sizes := {"fort": 4, "garrett": 3, "steinbach": 3, "wilds": 6}
	for file: String in sizes:
		people = JSON.parse_string(FileAccess.get_file_as_string("res://data/npcs/%s.json" % file))
		assert_eq(people.size(), sizes[file])
		_check_people(people, JSON.parse_string(FileAccess.get_file_as_string("res://data/town/%s.json" % file)))


func _check_people(people: Dictionary, plan: Dictionary) -> void:
	var ids := (plan["buildings"] as Array).map(func(item: Dictionary) -> String: return item["id"])
	for id: String in people:
		var info: Dictionary = people[id]
		assert_true(ResourceLoader.exists(FOLDER + id + ".dialogue"), id)
		assert_true(ResourceLoader.exists("res://assets/player/%s.glb" % info["kind"]), id)
		for entry: Array in info["schedule"]:
			assert_true(info["spots"].has(entry[1]), "%s: %s" % [id, entry[1]])
		for spot: Dictionary in info["spots"].values():
			assert_true(spot.has("x") or ids.has(spot["at"]), "%s: %s" % [id, spot["at"]])
			assert_true(spot["pose"] in ["in", "hammer"] or PlayerModel.POSES.has(spot["pose"]), spot["pose"])


## Spielt jedes Gespräch oft mit zufälligen Antworten und wechselnden Zuständen durch.
func test_every_dialogue_can_be_played_to_the_end() -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 11
	var files := Array(DirAccess.get_files_at(FOLDER)).filter(func(name: String) -> bool: return name.ends_with(".dialogue"))
	assert_eq(files.size(), 52)
	for file: String in files:
		var resource: DialogueResource = load(FOLDER + file)
		var ended := 0
		for round_number in 12:
			before_each()
			state.cents = random.randi_range(0, 12000)
			if random.randf() < 0.5:
				state.sled = {"energy": 100.0}
			if random.randf() < 0.3:
				state.backpack.add("meat", 6)
				state.backpack.add("medicine")
			state.fine = [0, 500].pick_random()
			state.flags["post"] = ["", "police", "cavalry"].pick_random()
			state.fame = {"police": random.randi_range(-1, 4), "cavalry": random.randi_range(-1, 4), "steinbach": random.randi_range(-1, 4)}
			if random.randf() < 0.3:
				state.flags["truce_until"] = "9999"
			state.flags["ned"] = ["", "found", "free", "thanked"].pick_random()
			state.flags["find_piano"] = ["seen", "done"].pick_random()
			state.flags["silas"] = ["", "robbed", "reported"].pick_random()
			state.flags["lund"] = ["", "helped", "left", "thanked"].pick_random()
			state.gold = random.randf_range(0.0, 12.0)
			state.vitals.health = random.randf_range(20.0, 100.0)
			for item: String in ["doctor_bag", "nails", "bread"]:
				if random.randf() < 0.5:
					state.backpack.add(item, 2 if item == "bread" else 1)
			state.backpack.add("firewood", random.randi_range(0, 12))
			for id: String in QuestLog.data():
				if random.randf() < 0.6:
					state.quests[id] = random.randi_range(0, QuestLog.data()[id]["steps"].size() - 1)
			talk.begin(file.get_basename(), random.randf() < 0.7)
			if await _play(resource, random):
				ended += 1
			assert_gte(state.cents, 0, file)
			assert_gte(state.gold, 0.0, file)
		assert_eq(ended, 12, file)


func _play(resource: DialogueResource, random: RandomNumberGenerator) -> bool:
	var key := "start"
	for step in 200:
		var line: DialogueLine = await DialogueManager.get_next_dialogue_line(resource, key, [{"talk": talk}])
		if line == null:
			return true
		if line.text and line.text.contains("{{"):
			fail_test("Platzhalter nicht ersetzt: " + line.text)
		var choices := line.responses.filter(func(response: DialogueResponse) -> bool: return response.is_allowed)
		if line.responses.size() > 0 and choices.is_empty():
			fail_test("Keine Antwort möglich: " + resource.resource_path)
			return false
		key = choices[random.randi() % choices.size()].next_id if choices.size() > 0 else line.next_id
	return false


func test_bread_quest_from_start_to_reward() -> void:
	assert_true(quests.is_open("bread"))
	assert_true(quests.start("bread"))
	assert_eq(state.backpack.count("bread"), 2)
	assert_eq(quests.current("bread")["npc"], "ole")
	quests.advance("bread")
	assert_true(quests.ready("bread"))
	var before := state.cents
	assert_eq(quests.finish("bread"), 250)
	assert_eq(state.cents, before + 250)
	assert_true(quests.is_done("bread"))
	assert_eq(state.fame["traders"], 1)
	assert_true(quests.active().is_empty())


func test_quest_items_need_room_and_are_given_back() -> void:
	while state.backpack.add("firewood"):
		pass
	assert_false(quests.start("nails"))
	assert_true(quests.is_open("nails"))


func test_bring_and_visit_quests() -> void:
	quests.start("laundry")
	assert_false(quests.ready("laundry"))
	state.backpack.add("firewood", 8)
	assert_true(quests.ready("laundry"))
	quests.start("view")
	assert_eq(quests.arrive(Vector3.ZERO), "")
	assert_ne(quests.arrive(Vector3(-790, 300, -790)), "")
	assert_eq(quests.step("view"), 1)


func test_town_progress_survives_saving() -> void:
	state.introduce("Lena", "Schweden", {"hair": "2a1c13", "beard": 0.0})
	quests.start("patrol")
	talk.begin("pike", true)
	assert_true(talk.first())
	talk.set_flag("debt", "paid")
	var copy := SaveManager.parse(JSON.stringify(state.to_dictionary()))
	assert_eq(copy.player_name, "Lena")
	assert_eq(copy.origin, "Schweden")
	assert_eq(copy.look["hair"], "2a1c13")
	assert_eq(QuestLog.new(copy).step("patrol"), 0)
	assert_eq(copy.flags["debt"], "paid")
	assert_true(copy.met.has("pike"))
	assert_eq(copy.backpack.count("mittens"), 1)


func test_directions() -> void:
	assert_eq(QuestWorld.direction_text(Vector3.ZERO, Vector3(0, 0, -300)), "300 m nach Norden")
	assert_eq(QuestWorld.direction_text(Vector3.ZERO, Vector3(-100, 0, 100)), "140 m nach Südwesten")
	assert_eq(QuestWorld.direction_text(Vector3.ZERO, Vector3(5, 0, 0)), "ganz in der Nähe")


func test_new_character_window_reports_choices() -> void:
	var window := LookWindow.new()
	add_child_autofree(window)
	watch_signals(window)
	window._set_look("hair", "8f3f1c")
	window._finish()
	assert_signal_emitted(window, "ready_to_play")
	var given: Array = get_signal_parameters(window, "ready_to_play")
	assert_eq(given[0], "Johann")
	assert_eq(given[2]["hair"], "8f3f1c")
