extends GutTest
## Rucksack, Handel und Spielstände.

var _market := Market.load_from("res://data/prices/trading_post.json")


func before_each() -> void:
	SaveManager.folder = "user://test_saves"
	for slot in range(1, 4):
		SaveManager.delete(slot)


func after_all() -> void:
	SaveManager.folder = SaveManager.FOLDER
	SaveManager.state = null


func test_every_good_is_a_known_item() -> void:
	for id: String in _market.goods:
		assert_true(Backpack.exists(id), id)


func test_backpack_has_a_weight_limit() -> void:
	var pack := Backpack.new()
	assert_true(pack.add("sluice", 2))
	assert_false(pack.add("sluice"))
	assert_true(pack.add("beans", 3))
	assert_eq(pack.count("beans"), 3)
	assert_true(pack.remove("beans", 2))
	assert_false(pack.remove("beans", 2))
	assert_almost_eq(pack.weight(), 32.5, 0.001)


func test_selling_gold_pays_the_ounce_price() -> void:
	var state := GameState.fresh(1)
	state.cents = 0
	state.gold = Market.GRAMS_PER_OUNCE
	assert_eq(_market.sell_gold(state), 1600)
	assert_eq(state.gold, 0.0)
	assert_eq(_market.sell_gold(state), 0)
	assert_eq(state.cents, 1600)


func test_buying_needs_money_and_space() -> void:
	var state := GameState.fresh(1)
	state.cents = 460
	assert_eq(_market.buy(state, "shovel"), "")
	assert_eq(state.cents, 10)
	assert_ne(_market.buy(state, "shovel"), "")
	state.cents = 9000
	assert_eq(_market.buy(state, "sluice"), "")
	assert_ne(_market.buy(state, "sluice"), "", "zu schwer")
	assert_eq(state.cents, 9000 - 2400)
	assert_lt(_market.sell(state, "shovel"), 450)


func test_money_text() -> void:
	assert_eq(Market.money(1605), "16,05 $")
	assert_eq(Market.weight(2.34), "2,3 g")


func test_save_and_load_round_trip() -> void:
	SaveManager.start_new(2)
	var state := SaveManager.state
	state.cents = 1234
	state.add_gold(5.5)
	state.backpack.add("bacon", 4)
	state.gold_taken = {"3": 1.5}
	var run := SluiceRun.new()
	run.add_load({"grams": 1.0, "nugget": 0.0})
	state.sluices.append(run)
	state.position = [10.0, 20.0, 1.5]
	assert_true(SaveManager.save())
	SaveManager.state = null
	assert_true(SaveManager.open(2))
	assert_eq(SaveManager.state.cents, 1234)
	assert_almost_eq(SaveManager.state.gold, 5.5, 0.001)
	assert_eq(SaveManager.state.backpack.count("bacon"), 4)
	assert_eq(SaveManager.state.sluices.size(), 1)
	assert_eq(SaveManager.state.gold_taken, {"3": 1.5})
	assert_ne(SaveManager.summary(2), "")
	assert_eq(SaveManager.summary(1), "")


func test_broken_file_falls_back_to_backup() -> void:
	SaveManager.start_new(1)
	SaveManager.state.cents = 777
	SaveManager.save()
	SaveManager.state.cents = 888
	SaveManager.save()
	var file := FileAccess.open(SaveManager.folder.path_join("slot1.json"), FileAccess.WRITE)
	file.store_string("{kaputt")
	file.close()
	assert_eq(SaveManager.read(1).cents, 777)


func test_foreign_or_newer_data_is_refused() -> void:
	assert_null(SaveManager.parse("[1,2]"))
	assert_null(SaveManager.parse("{\"version\": 99, \"items\": {}}"))
	assert_null(SaveManager.parse("Hallo"))
	assert_eq(SaveManager.parse("{\"version\": 1, \"items\": {\"unbekannt\": 3}}").backpack.ids().size(), 0)
