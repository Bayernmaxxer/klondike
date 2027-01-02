extends GutTest
## Regeln für eigene Geschäfte, Luxus und Reichtum.

var state: GameState
var weather: Weather


func before_each() -> void:
	state = GameState.fresh(5)
	weather = Weather.new(5)


func _open(id: String) -> Business:
	state.cents = int(Business.data()[id]["cents"])
	assert_true(state.business.buy(id, state))
	assert_eq(state.cents, 0)
	return state.business.at(id)


func test_every_business_is_complete_and_pays_off_within_reason() -> void:
	var plan: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Town.FILE))
	var ids := (plan["buildings"] as Array).map(func(item: Dictionary) -> String: return item["id"])
	for id: String in Business.data():
		var shop := state.business.at(id)
		var info := shop.info()
		assert_true(ids.has(info["building"]), id)
		assert_true(Interiors.rooms()["rooms"].has(info["room"]), id)
		for item: String in info["accepts"]:
			assert_gt(Backpack.info(item).size(), 0, item)
		shop.staff = int(info["staff"])
		var days := float(info["cents"]) / shop.profit()
		assert_between(days, 3.0, 7.0, "%s zahlt sich in %.1f Tagen aus" % [id, days])
		shop.level = 2
		shop.staff = shop.max_staff()
		assert_gt(shop.service(), shop.demand(), id + ": genug Leute für den vollen Ausbau")
		assert_eq((Interiors.rooms()["rooms"][info["room"]]["lamps"] as Array).is_empty(), false)


func test_opening_needs_the_money_and_happens_once() -> void:
	state.cents = 14999
	assert_false(state.business.buy("diner", state))
	_open("diner")
	state.cents = 99999
	assert_false(state.business.buy("diner", state), "nicht zweimal")


func test_a_day_fills_the_till_and_wages_are_paid() -> void:
	var shop := _open("diner")
	state.business.hire("diner", state)
	state.business.hours = 24
	state.business.advance(24.0 + 21.9, state, weather)
	assert_gt(shop.till, 2000)
	var before := shop.till
	watch_signals(state.business)
	state.business.advance(48.0, state, weather)
	assert_signal_emit_count(state.business, "message", 1)
	assert_eq(shop.stats["wages"], 800)
	assert_gt(shop.till, before - 800 - 1, "nach Feierabend kommt niemand mehr")
	assert_lt(shop.stock, shop.capacity())
	var paid := state.business.collect("diner", state)
	assert_eq(state.cents, paid)
	assert_eq(state.stats["earned"], paid)
	assert_eq(shop.till, 0)


func test_time_is_counted_only_once_however_it_passes() -> void:
	var one := _open("diner")
	state.business.hours = 24
	for i in 200:
		state.business.advance(24.0 + i * 0.24, state, weather)
	var other := GameState.fresh(5)
	other.cents = 15000
	other.business.buy("diner", other)
	other.business.hours = 24
	other.business.advance(24.0 + 199 * 0.24, other, weather)
	assert_eq(one.stats["guests"], other.business.at("diner").stats["guests"])
	assert_eq(one.till, other.business.at("diner").till)


func test_without_staff_or_goods_nothing_is_earned() -> void:
	var shop := _open("furs")
	shop.staff = 0
	state.business.hours = 24
	state.business.advance(72.0, state, weather)
	assert_eq(shop.stats["earned"], 0)
	shop.staff = 2
	shop.stock = 0.0
	state.business.advance(96.0, state, weather)
	assert_eq(shop.stats["earned"], 0)
	assert_lt(shop.fame, 1.0)


func test_unpaid_people_leave() -> void:
	var shop := _open("general")
	shop.stock = 0.0
	state.business.hours = 24
	state.business.advance(48.0, state, weather)
	assert_eq(shop.staff, 0)
	assert_eq(state.cents, 0, "nie unter null")


func test_prices_change_the_fame() -> void:
	var shop := _open("diner")
	state.business.set_price("diner", 2, state)
	assert_eq(shop.ticket(), 135)
	shop.close_day()
	assert_lt(shop.fame, 1.0)
	state.business.set_price("diner", 0, state)
	for i in 30:
		shop.close_day()
	assert_eq(shop.fame, Business.BEST)


func test_manager_keeps_it_running_for_weeks() -> void:
	var shop := _open("diner")
	state.business.hire("diner", state)
	state.business.set_manager("diner", true, state)
	state.cents = 2000
	state.business.hours = 24
	state.business.advance(24.0 * 15, state, weather)
	assert_gt(state.cents, 15000, "zwei Wochen Gewinn")
	assert_gt(shop.stock, 1.0)
	assert_eq(shop.till, 0)


func test_storm_empties_the_street_but_fills_the_dance_hall() -> void:
	assert_lt(state.business.at("diner").demand("storm"), state.business.at("diner").demand())
	assert_gt(state.business.at("saloon").demand("storm"), state.business.at("saloon").demand())


func test_own_goods_fill_the_store() -> void:
	var shop := _open("diner")
	shop.stock = 0.0
	state.backpack.add("meat", 3)
	assert_eq(state.business.deliver("diner", "meat", state), 3)
	assert_eq(shop.stock, 12.0)
	assert_eq(state.business.deliver("diner", "hide", state), 0)


func test_growing_costs_money_and_brings_more_guests() -> void:
	var shop := _open("saloon")
	var before := shop.demand()
	assert_false(state.business.expand("saloon", state))
	state.cents = 99999999
	assert_true(state.business.expand("saloon", state))
	assert_true(state.business.expand("saloon", state))
	assert_false(state.business.expand("saloon", state), "mehr geht nicht")
	assert_gt(shop.demand(), before * 2.0)


func test_save_and_load() -> void:
	var shop := _open("hotel")
	shop.price = 2
	shop.till = 1234
	shop.manager = true
	state.cents = 999999999
	assert_true(Luxury.buy(state, "barometer"))
	state.business.hours = 77
	var copy := GameState.from_dictionary(JSON.parse_string(JSON.stringify(state.to_dictionary())))
	var again := copy.business.at("hotel")
	assert_true(again.owned and again.manager)
	assert_eq(again.till, 1234)
	assert_eq(again.price, 2)
	assert_eq(copy.business.hours, 77)
	assert_true(Luxury.has(copy, "barometer"))
	assert_false(copy.business.at("bank").owned)
	# Alte Spielstände kennen das alles nicht.
	var old := state.to_dictionary()
	old.erase("business")
	old.erase("luxuries")
	assert_eq(GameState.from_dictionary(old).business.owned().size(), 0)


func test_luxury_has_conditions() -> void:
	state.cents = 99999999
	assert_false(Luxury.buy(state, "grand_piano"), "ohne Villa")
	state.stashes["villa"] = {}
	assert_true(Luxury.buy(state, "grand_piano"))
	assert_false(Luxury.buy(state, "grand_piano"), "nur einmal")
	assert_false(Luxury.buy(state, "comet"), "ohne Pferd")
	state.horse = {"x": 0.0, "z": 0.0, "turn": 0.0}
	assert_true(Luxury.buy(state, "comet"))
	assert_true(Luxury.buy(state, "fireworks"))
	assert_true(Luxury.buy(state, "fireworks"), "so oft man will")
	assert_eq(state.luxuries.count("fireworks"), 1)
	assert_true(Luxury.buy(state, "king_coat"))
	assert_true(state.backpack.has("king_coat"))
	assert_gt(state.clothing(), 40.0)
	assert_true(Luxury.buy(state, "suit"))
	assert_eq(state.outfit()["hat"], "17161a")
	var things: Dictionary = Interiors.rooms()["rooms"]["villa"]["luxury"]
	for id: String in Luxury.data()["home"]["items"]:
		assert_true(things.has(id), id)


func test_wealth_counts_everything_and_ranks_only_rise() -> void:
	assert_eq(Wealth.rise(state), -1)
	assert_eq(Wealth.title(state), "Habenichts")
	state.cents = 15000
	assert_eq(Wealth.rise(state), -1)
	state.cents = 20000
	assert_eq(Wealth.rise(state), 1)
	assert_eq(Wealth.rise(state), -1)
	state.cents = 0
	assert_eq(Wealth.title(state), "Goldsucher")
	_open("bank")
	assert_gte(Wealth.worth(state), 2500000)
	assert_eq(Wealth.rise(state), 3)


func test_storms_are_regular_announced_and_short() -> void:
	for start in 20:
		var sky := Weather.new(start)
		var count := 0
		var at := 0.0
		while at < 24.0 * 30:
			var storm := sky.next_storm(at)
			assert_gte(storm["start"], 27.0, "erster Tag verschont")
			assert_eq(sky.kind_at(storm["start"] + 0.1), "storm")
			assert_eq(sky.kind_at(storm["end"] - 0.1), "storm")
			assert_eq(sky.kind_at(storm["start"] - 1.0), "snow")
			assert_ne(sky.kind_at(storm["end"] + 0.1), "storm")
			at = storm["end"]
			count += 1
		assert_between(count, 8, 16, "Stürme im Monat")
	assert_eq(Weather.force(1.0), 0.0)
	assert_gt(Weather.force(Weather.TABLE["storm"]["wind"]), 0.95)


func test_nobody_drives_in_a_storm() -> void:
	var talk := Talk.new(state, QuestLog.new(state), weather)
	talk.begin("samuel", true)
	state.cents = 10000
	state.clock.hours = weather.next_storm(0.0)["start"] + 0.5
	talk.ride(100)
	assert_eq(state.cents, 10000)
	assert_false(talk.afterwards.is_valid())
	talk.journey("north", 100)
	assert_false(talk.afterwards.is_valid())
