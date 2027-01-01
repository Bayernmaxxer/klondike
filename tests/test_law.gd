extends GutTest
## Gesetz, Ansehen und Begegnungen ohne die Spielwelt.

var state: GameState


func before_each() -> void:
	state = GameState.fresh(3)


func test_shooting_costs_only_in_town() -> void:
	assert_false(Law.shot_fired(state, Vector3(0, 0, 0)))
	assert_eq(state.fine, 0)
	assert_true(Law.shot_fired(state, Vector3(150, 0, 740)))
	assert_eq(state.fine, Law.SHOT_FINE)
	assert_eq(state.fame["police"], -1)


func test_fine_is_paid_once_and_saved() -> void:
	state.fine = 500
	state.cents = 499
	assert_false(Law.pay(state))
	var copy := SaveManager.parse(JSON.stringify(state.to_dictionary()))
	assert_eq(copy.fine, 500)
	assert_eq(Law.work_hours(copy), 5.0)
	copy.cents = 700
	assert_true(Law.pay(copy))
	assert_eq(copy.cents, 200)
	assert_false(Law.pay(copy))


func test_good_name_makes_goods_cheaper_but_never_a_money_machine() -> void:
	var market := Market.load_from("res://data/prices/dawson_store.json")
	var usual := market.price("rifle")
	var offered := market.offer("rifle")
	market.favor = Law.price_factor(6)
	assert_lt(market.price("rifle"), usual)
	assert_eq(market.offer("rifle"), offered)
	for id: String in market.goods:
		assert_lt(market.offer(id) * Market.bundle(id), market.price(id), id)
	assert_gt(Law.price_factor(-1), 1.0)


func test_strangers_come_back_only_after_a_while() -> void:
	state.clock.hours = 60.0
	assert_true(Encounters.candidates(state).has("silas"))
	state.flags["meet_silas"] = "1:60.0"
	state.flags["meet_greta"] = "1:60.0"
	assert_false(Encounters.candidates(state).has("greta"))
	state.clock.hours = 400.0
	assert_true(Encounters.candidates(state).has("greta"))
	assert_false(Encounters.candidates(state).has("silas"), "der Räuber kommt nur einmal")
	for id: String in Encounters.data():
		assert_true(ResourceLoader.exists("res://data/dialogs/%s.dialogue" % id), id)
		assert_true(ResourceLoader.exists("res://assets/player/%s.glb" % Encounters.data()[id]["kind"]), id)
