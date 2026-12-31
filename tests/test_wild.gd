extends GutTest
## Regeln für Pferd, Karte, Tiere und Handel ohne die Spielwelt.


func test_exploring_reveals_and_survives_saving() -> void:
	var explored := Explored.new()
	assert_eq(explored.share(), 0.0)
	assert_true(explored.reveal(0, 0, 110))
	assert_false(explored.reveal(0, 0, 110))
	assert_true(explored.knows(60, 60))
	assert_false(explored.knows(400, 0))
	assert_true(explored.reveal(-995, 995, 200), "auch am Rand")
	explored.visit(2)
	explored.visit(2)
	var state := GameState.fresh(3)
	state.explored = explored
	state.horse = {"x": 4.0, "z": 5.0, "turn": 1.0}
	var copy := SaveManager.parse(JSON.stringify(state.to_dictionary()))
	assert_eq(copy.explored.cells, explored.cells)
	assert_eq(copy.explored.places, [2])
	assert_eq(copy.horse["x"], 4.0)


func test_older_saves_start_with_empty_map_and_no_horse() -> void:
	var data := GameState.fresh(3).to_dictionary()
	data["version"] = 3
	data.erase("horse")
	data.erase("explored")
	var old := SaveManager.parse(JSON.stringify(data))
	assert_not_null(old)
	assert_true(old.horse.is_empty())
	assert_eq(old.explored.share(), 0.0)
	data["explored"] = {"cells": "kaputt", "places": []}
	assert_eq(SaveManager.parse(JSON.stringify(data)).explored.share(), 0.0)


func test_higher_ground_shows_more() -> void:
	assert_eq(Explored.sight(-5.0), Explored.NEAR)
	assert_gt(Explored.sight(100.0), 200.0)
	assert_eq(Explored.sight(1000.0), Explored.FAR)


func test_gaits_change_with_speed() -> void:
	assert_eq(AnimalGait.shares(1.0, 1.1, false), Vector3(1, 0, 0))
	assert_almost_eq(AnimalGait.shares(Horse.TROT, 1.1, false).y, 1.0, 0.05)
	assert_almost_eq(AnimalGait.shares(Horse.GALLOP, 1.1, false).z, 1.0, 0.01)
	for speed: float in [0.0, 1.0, 4.0, 9.0]:
		for leg in 4:
			for step in 20:
				var pose := AnimalGait.leg_pose(leg, step / 20.0, speed, 1.1, false)
				assert_lt(absf(pose.x), 0.9)
				assert_between(pose.y, 0.0, 1.0)


func test_all_animal_models_have_every_joint() -> void:
	for kind: String in ["horse", "caribou", "wolf", "hare"]:
		var model := AnimalModel.new()
		model.kind = kind
		add_child_autofree(model)
		for step in 30:
			model.advance(step * 0.3, 0.05)
		assert_gt(model.leg_length(), 0.1, kind)


func test_shop_sells_bundles_and_buys_game() -> void:
	var market := Market.load_from("res://data/prices/dawson_store.json")
	var state := GameState.fresh(1)
	state.cents = 2000
	assert_eq(market.buy(state, "rifle"), "")
	assert_eq(market.buy(state, "cartridges"), "")
	assert_eq(state.backpack.count("cartridges"), 10)
	assert_eq(state.cents, 2000 - 1400 - 45)
	assert_lte(market.offer("cartridges") * 10, 45, "kein Gewinn durch Hin- und Herverkaufen")
	state.backpack.add("hide")
	assert_eq(market.sell(state, "hide"), 380)
	assert_eq(market.sell(state, "hide"), 0)


func test_every_sold_or_dropped_item_exists() -> void:
	for file: String in ["dawson_store", "trading_post"]:
		var market := Market.load_from("res://data/prices/%s.json" % file)
		for id: String in market.goods.keys() + market.wanted.keys():
			assert_true(Backpack.exists(id), id)
	for kind: Dictionary in Animal.KINDS.values():
		for id: String in kind["gives"]:
			assert_true(Backpack.exists(id), id)


func test_buying_a_horse_needs_money() -> void:
	var state := GameState.fresh(1)
	var talk := Talk.new(state, QuestLog.new(state), Weather.new(1))
	talk.horse_bought = func() -> void: state.horse = {"x": 0.0, "z": 0.0, "turn": 0.0}
	state.cents = Horse.PRICE - 1
	talk.buy_horse()
	assert_false(talk.has_horse())
	state.cents = Horse.PRICE + 5
	talk.buy_horse()
	talk.buy_horse()
	assert_true(talk.has_horse())
	assert_eq(state.cents, 5)
