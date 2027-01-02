extends GutTest
## Tr'ochëk: Gespräche mit Folgen, Aufträge, Ansehen und der Ort in der Welt.

var state: GameState
var quests: QuestLog
var talk: Talk


func before_each() -> void:
	state = GameState.fresh(5)
	quests = QuestLog.new(state)
	talk = Talk.new(state, quests, Weather.new(5))


## Spielt ein Gespräch. Antworten werden der Reihe nach über Textanfänge gewählt, danach wird es beendet.
func _say(who: String, answers: Array[String]) -> String:
	var resource: DialogueResource = load("res://data/dialogs/%s.dialogue" % who)
	talk.begin(who, true)
	var key := "start"
	var heard := ""
	for step in 80:
		var line: DialogueLine = await DialogueManager.get_next_dialogue_line(resource, key, [{"talk": talk}])
		if line == null:
			break
		heard += line.text + "\n"
		var choices := line.responses.filter(func(response: DialogueResponse) -> bool: return response.is_allowed)
		if choices.is_empty():
			key = line.next_id
			continue
		if answers.is_empty():
			return heard
		var wanted: String = answers.pop_front()
		var found := choices.filter(func(response: DialogueResponse) -> bool: return response.text.begins_with(wanted))
		assert_eq(found.size(), 1, "%s: %s" % [who, wanted])
		if found.is_empty():
			return heard
		key = found[0].next_id
	return heard


func test_the_debt_can_be_collected() -> void:
	var before := state.cents
	await _say("elias", ["Wie läuft", "Ich frage ihn"])
	assert_eq(quests.step("moose"), 0)
	await _say("caldwell", ["Elias bekommt", "Die halbe Stadt"])
	assert_eq(quests.step("moose"), 1)
	await _say("elias", ["Achtzehn Dollar"])
	assert_true(quests.is_done("moose"))
	assert_eq(state.cents, before + 300)
	assert_eq(talk.fame("trondek"), 2)


func test_taking_a_bribe_costs_trust_and_trade() -> void:
	var before := state.cents
	await _say("elias", ["Wie läuft", "Ich frage ihn"])
	await _say("caldwell", ["Elias bekommt", "Und was ist"])
	await _say("elias", ["Er zahlt nicht"])
	assert_true(quests.is_done("moose"))
	assert_eq(state.cents, before + 500)
	assert_lt(talk.fame("trondek"), 0)
	var heard: String = await _say("elias", [])
	assert_string_contains(heard, "keine Zeit")


func test_the_rack_is_rebuilt_or_paid() -> void:
	for answer: String in ["Sie hat auch", "Dann bezahl"]:
		before_each()
		await _say("ruth", ["Was ist mit", "Ich rede mit"])
		await _say("hodge", ["Du hast", answer])
		assert_eq(quests.step("rack"), 1)
		await _say("ruth", ["Er "])
		assert_true(quests.is_done("rack"))
		assert_eq(talk.fame("trondek"), 2)


func test_daniels_text_reaches_the_paper() -> void:
	await _say("daniel", ["Du schreibst", "Gib her"])
	await _say("ingrid", ["Ich habe einen Text"])
	await _say("daniel", ["Auf der ersten"])
	assert_true(quests.is_done("notice"))


func test_moccasins_are_bought_once_and_keep_warm() -> void:
	state.cents = 1000
	await _say("ruth", ["Ich brauche wärmere"])
	assert_eq(state.cents, 550)
	assert_true(state.backpack.has("moccasins"))
	assert_gt(int(Backpack.info("moccasins")["warmth"]), 0)


func test_louis_sells_a_whole_bundle() -> void:
	state.cents = 100
	var before := state.backpack.count("cartridges")
	await _say("louis", ["Patronen"])
	assert_eq(state.backpack.count("cartridges"), before + Market.bundle("cartridges"))
	assert_eq(state.cents, 60)


func test_every_quest_giver_and_target_lives_somewhere() -> void:
	var known := ["ole"]
	for file: String in ["residents", "trochek", "landing", "sheep_camp", "scales", "summit", "crater", "pauline", "fort", "garrett", "steinbach", "wilds"]:
		known.append_array((JSON.parse_string(FileAccess.get_file_as_string("res://data/npcs/%s.json" % file)) as Dictionary).keys())
	for id: String in QuestLog.data():
		assert_has(known, QuestLog.data()[id]["giver"], id)
		for step: Dictionary in QuestLog.data()[id]["steps"]:
			if step.has("npc"):
				assert_has(known, step["npc"], id)
