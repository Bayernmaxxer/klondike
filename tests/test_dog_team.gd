extends GutTest
## Regeln des Hundegespanns und des Angelns im Eis.


func test_ice_and_trail_are_faster_than_deep_snow() -> void:
	var ice := DogTeam.pace(true, 100.0, 0.02, 0.0, 0.0)
	var deep := DogTeam.pace(true, 100.0, 0.40, 0.0, 0.0)
	var trail := DogTeam.pace(true, 100.0, 0.40, 1.0, 0.0)
	assert_almost_eq(ice, DogTeam.GALLOP, 0.01)
	assert_gt(trail, deep + 2.0)
	assert_lt(DogTeam.pace(true, 100.0, 0.02, 0.0, 0.2), ice, "bergauf langsamer")
	assert_eq(DogTeam.pace(true, 100.0, 0.02, 0.0, 0.8), 0.0, "Steilwand")


func test_tired_dogs_only_trot_and_recover() -> void:
	var energy := 100.0
	for i in 240:
		energy = DogTeam.spend(energy, DogTeam.GALLOP, 1.0)
	assert_eq(energy, 0.0)
	assert_lt(DogTeam.pace(true, energy, 0.0, 0.0, 0.0), DogTeam.TROT)
	assert_gt(DogTeam.pace(true, energy, 0.0, 0.0, 0.0), 2.0, "niemand bleibt liegen")
	energy = DogTeam.feed(energy, "dried_fish")
	assert_gt(energy, DogTeam.TIRED)
	assert_gt(DogTeam.spend(energy, 0.0, 10.0), energy)
	assert_eq(DogTeam.feed(90.0, "pike"), 100.0)


func test_food_items_exist() -> void:
	for id: String in DogTeam.FOOD:
		assert_ne(Backpack.info(id)["name"], "")


func test_only_sea_fish_under_the_ice() -> void:
	var seen := {}
	for i in 60:
		var random := RandomNumberGenerator.new()
		random.seed = i
		seen[FishRun.new(random, false, 0, 0.0, true).kind] = true
	assert_true(seen.has("char"))
	assert_false(seen.has("pike") or seen.has("grayling"))


func test_parka_replaces_the_coat() -> void:
	var state := GameState.fresh(3)
	state.backpack.add("coat")
	var coat := state.clothing()
	state.backpack.add("parka")
	assert_eq(state.clothing(), coat - 22.0 + 34.0)
	assert_true(state.outfit()["wear_coat"])


func test_buying_the_team_and_journey_hours() -> void:
	var state := GameState.fresh(3)
	var talk := Talk.new(state, QuestLog.new(state), Weather.new(3))
	state.cents = DogSled.PRICE - 1
	talk.buy_sled()
	assert_false(talk.has_sled())
	state.cents += 1
	talk.buy_sled()
	assert_true(talk.has_sled())
	assert_eq(state.cents, 0)
	assert_eq(JourneyWindow.hours("klondike", "north"), 120.0)
	assert_eq(JourneyWindow.hours("north", "klondike"), 120.0)
	assert_eq(JourneyWindow.hours("klondike", "chilkoot"), 72.0)
	var copy := GameState.from_dictionary(JSON.parse_string(JSON.stringify(state.to_dictionary())))
	assert_true(Talk.new(copy, QuestLog.new(copy), Weather.new(3)).has_sled())
	assert_eq(Market.load_from("res://data/prices/pauline.json").gold_cents_per_ounce, 1500)
