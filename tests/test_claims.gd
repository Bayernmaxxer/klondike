extends GutTest
## Regeln für Claims, Löhne und schwankende Preise.


func _state(cents := 100000) -> GameState:
	var state := GameState.fresh(5)
	state.cents = cents
	return state


func test_only_one_claim_can_be_staked_and_must_be_recorded() -> void:
	var state := _state(ClaimBook.FEE - 1)
	var book := state.claims
	assert_true(book.stake(book.claims[0], 10.0))
	assert_false(book.stake(book.claims[1], 10.0))
	assert_false(book.record(state), "zu wenig Geld")
	state.cents = ClaimBook.FEE
	assert_true(book.record(state))
	assert_eq(state.cents, 0)
	assert_false(book.stake(book.claims[1], 10.0), "Den zweiten muss man kaufen")
	assert_false(book.buy(book.claims[1], state))
	state.cents = ClaimBook.PRICE
	assert_true(book.buy(book.claims[1], state))
	assert_eq(book.owned().size(), 2)


func test_stake_expires() -> void:
	var state := _state()
	state.claims.stake(state.claims.claims[0], 8.0)
	state.claims.advance(8.0, 8.0 + 71.0, state)
	assert_not_null(state.claims.staked())
	state.claims.advance(79.0, 82.0, state)
	assert_null(state.claims.staked())


func test_shaft_by_hand_reaches_gold() -> void:
	var state := _state()
	var claim := state.claims.claims[2]
	var random := RandomNumberGenerator.new()
	claim.status = "owned"
	claim.has_sluice = true
	var stock := claim.stock
	for i in claim.bedrock + 2:
		assert_false(claim.can_dig())
		claim.light_fire()
		state.claims.advance(i * 3.0, i * 3.0 + 3.0, state)
		assert_true(claim.can_dig())
		claim.dig(random)
	assert_true(claim.at_bedrock())
	assert_lt(claim.stock, stock)
	state.claims.advance(100.0, 130.0, state)
	assert_eq(claim.loads, 0)
	assert_gt(claim.caught, 1.0)
	var caught := claim.caught
	assert_almost_eq(state.claims.collect(claim, state), caught * 0.9, 0.001)
	assert_almost_eq(state.gold, caught * 0.9, 0.01)


func test_workers_dig_by_day_and_want_wages() -> void:
	var state := _state(Claim.WAGE * 3)
	var claim := state.claims.claims[0]
	claim.status = "owned"
	assert_true(state.claims.hire(claim))
	assert_true(state.claims.hire(claim))
	state.claims.advance(20.0, 24.0, state)
	assert_eq(claim.loads, 0, "nachts ruht die Arbeit")
	assert_eq(state.cents, Claim.WAGE)
	state.claims.advance(24.0, 48.0, state)
	assert_gt(claim.loads, 12)
	assert_eq(claim.workers, 0, "ohne Lohn gehen sie")
	assert_eq(state.cents, Claim.WAGE)


func test_good_claims_pay_and_none_is_endless() -> void:
	for seed_value in 20:
		var book := ClaimBook.new(seed_value)
		for claim in book.claims:
			var random := RandomNumberGenerator.new()
			var stock := claim.stock
			for i in 1000:
				claim.dig(random)
			assert_almost_eq(claim.stock, 0.0, 0.01)
			assert_almost_eq(claim.dirt, stock, 0.1)


func test_claims_and_prices_survive_saving() -> void:
	var state := _state()
	var claim := state.claims.claims[4]
	state.claims.stake(claim, 5.0)
	state.claims.record(state)
	claim.workers = 2
	claim.light_fire()
	state.demand.trade("dawson_store", "hide", -1)
	var copy := SaveManager.parse(JSON.stringify(state.to_dictionary()))
	var same := copy.claims.claims[4]
	assert_true(same.is_owned())
	assert_eq(same.workers, 2)
	assert_eq(same.fire, Claim.THAW_HOURS)
	assert_almost_eq(same.grade, claim.grade, 0.001)
	assert_almost_eq(copy.demand.factor("dawson_store", "hide"), state.demand.factor("dawson_store", "hide"), 0.001)


func test_selling_lowers_the_price_until_it_recovers() -> void:
	var state := _state()
	var market := Market.load_from("res://data/prices/dawson_store.json")
	market.demand = state.demand
	market.place = "dawson_store"
	var before := market.offer("hide")
	state.backpack.add("hide", 6)
	for i in 6:
		assert_gt(market.sell(state, "hide"), 0)
	assert_lt(market.offer("hide"), before * 0.85)
	var pushed := state.demand.pressure["dawson_store"]["hide"] as float
	state.demand.advance(state.demand.hours + 24.0 * 8)
	assert_gt(float(state.demand.pressure["dawson_store"].get("hide", 0.0)), pushed * 0.05)


func test_no_profit_by_buying_and_selling_in_one_store() -> void:
	for file: String in ["dawson_store", "trading_post"]:
		var market := Market.load_from("res://data/prices/%s.json" % file)
		market.place = file
		for seed_value in 12:
			market.demand = Demand.new()
			market.demand.seed_value = seed_value
			for day in 12:
				market.demand.advance(day * 24.0)
				for id: String in market.goods:
					assert_lte(market.offer(id) * Market.bundle(id), market.price(id), "%s %s" % [file, id])


func test_news_change_without_repeating() -> void:
	var demand := Demand.new()
	demand.seed_value = 9
	var seen := {}
	for day in range(0, 90, 3):
		demand.hours = day * 24.0
		seen[demand.event()["text"]] = true
	assert_gt(seen.size(), 4)


func test_old_saves_get_the_richer_ground() -> void:
	var claim := Claim.new()
	claim.prepare(5, 1, "Probe")
	claim.status = "owned"
	claim.stock = 100.0
	var saved: Dictionary = JSON.parse_string(JSON.stringify(claim.save_state()))
	var copy := Claim.new()
	copy.prepare(5, 1, "Probe")
	copy.load_state(saved)
	assert_almost_eq(copy.stock, 100.0, 0.01, "neuer Spielstand bleibt gleich")
	saved.erase("abundance")
	copy.load_state(saved)
	assert_almost_eq(copy.stock, 200.0, 0.01, "alter Spielstand wächst einmal mit")
