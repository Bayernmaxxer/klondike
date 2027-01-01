extends GutTest
## Regeln beim Angeln, ohne Spielwelt.


func _random(seed_value: int) -> RandomNumberGenerator:
	var random := RandomNumberGenerator.new()
	random.seed = seed_value
	return random


## Spielt einen Versuch: Anschlag beim Biss, dann nach `style` ziehen.
func _play(run: FishRun, style: Callable) -> float:
	var time := 0.0
	while not run.is_over() and time < 240.0:
		if run.phase == FishRun.BITE:
			run.strike()
		run.update(run.phase == FishRun.FIGHT and style.call(run), 1.0 / 60.0)
		time += 1.0 / 60.0
	return time


func test_careful_hands_land_nearly_every_fish() -> void:
	var landed := 0
	var longest := 0.0
	for i in 120:
		var run := FishRun.new(_random(i), true, 0, 0.0)
		longest = maxf(longest, _play(run, func(now: FishRun) -> bool: return now.tension < 0.62))
		landed += int(run.phase == FishRun.LANDED)
	assert_gt(landed, 110)
	assert_lt(longest, 60.0)


func test_only_pulling_or_never_pulling_loses() -> void:
	var landed := 0
	for i in 60:
		var greedy := FishRun.new(_random(i), true, 0, 0.0)
		_play(greedy, func(_now: FishRun) -> bool: return true)
		landed += int(greedy.phase == FishRun.LANDED)
		var lazy := FishRun.new(_random(i), true, 0, 0.0)
		_play(lazy, func(_now: FishRun) -> bool: return false)
		assert_eq(lazy.phase, FishRun.LOST)
		assert_ne(lazy.reason, "")
	assert_lt(landed, 25)


func test_river_and_creek_hold_different_fish() -> void:
	var seen := {"creek": {}, "river": {}}
	for i in 300:
		for river: bool in [false, true]:
			var kind := FishRun.new(_random(i), river, 0, 0.0).kind
			seen["river" if river else "creek"][kind] = true
	assert_false(seen["creek"].has("pike"))
	assert_eq(seen["river"].size(), 3)
	for id: String in FishRun.KINDS:
		assert_true(Backpack.info(id).get("cook", false), id)


func test_missing_the_bite_starts_over_and_overfishing_takes_patience() -> void:
	var run := FishRun.new(_random(4), true, 0, 0.0)
	for i in 1200:
		run.update(false, 1.0 / 60.0)
	assert_gt(run.misses, 0)
	assert_false(run.is_over())
	var early := 0.0
	var late := 0.0
	for i in 40:
		early += FishRun.new(_random(i), true, 0, 0.0)._left
		late += FishRun.new(_random(i), true, 12, 0.0)._left
	assert_gt(late, early * 3.0)


func test_no_money_machine_with_wood_and_fish() -> void:
	# Kapitän Reed zahlt 9 Cent je Scheit. Selbst Stammkunden dürfen Holz nirgends billiger kaufen.
	for file: String in ["dawson_store", "trading_post"]:
		var market := Market.load_from("res://data/prices/%s.json" % file)
		market.favor = Law.price_factor(99)
		assert_gte(market.price("firewood"), 9, file)
