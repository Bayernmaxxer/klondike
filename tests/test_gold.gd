extends GutTest
## Fundstellen, Pfanne und Waschrinne.

var _random := RandomNumberGenerator.new()


func before_each() -> void:
	_random.seed = 5


func _creek() -> Array:
	return RegionData.load_from("res://world/regions/creek/data").waters


func test_gold_spots_are_plenty_and_repeatable() -> void:
	var waters := _creek()
	var field := GoldField.new(waters, 42)
	assert_between(field.spots.size(), 30, 110)
	assert_eq(GoldField.new(waters, 42).spots, field.spots)
	assert_ne(GoldField.new(waters, 43).spots, field.spots)


func test_every_game_has_good_gold_near_the_start() -> void:
	var data := RegionData.load_from("res://world/regions/creek/data")
	for value in range(1, 21):
		var field := GoldField.new(data.waters, value)
		var best := 0.0
		for spot in field.spots:
			if Vector2(spot["x"] - 27.0, spot["z"] + 40.0).length() < 160.0:
				best = maxf(best, spot["grade"])
		assert_gt(best, 1.6, "Startwert %d" % value)


func test_spots_run_out() -> void:
	var field := GoldField.new(_creek(), 42)
	var spot := field.spots[0]
	var before := field.grade_at(spot["x"], spot["z"])
	var total := 0.0
	for i in 200:
		total += field.dig(spot["x"], spot["z"], 1.0, _random)["grams"]
	assert_lt(field.grade_at(spot["x"], spot["z"]), before * 0.3)
	var copy := GoldField.new(_creek(), 42)
	copy.load_taken(JSON.parse_string(JSON.stringify(field.save_state()["taken"])))
	assert_almost_eq(copy.grade_at(spot["x"], spot["z"]), field.grade_at(spot["x"], spot["z"]), 0.001)


func _pan(speed: Callable) -> Array:
	var run := PanRun.new({"grams": 2.0, "nugget": 0.0})
	var seconds := 0.0
	while not run.is_done() and seconds < 60.0:
		run.update(speed.call(run), 0.05)
		seconds += 0.05
	return [run.result(), seconds]


func test_careful_panning_keeps_all_gold() -> void:
	var careful := _pan(func(run: PanRun) -> float: return minf(1.0, run.fastest() - 0.05))
	assert_almost_eq(careful[0], 2.0, 0.01)
	assert_between(careful[1], 6.0, 14.0)


func test_haste_loses_gold_and_slowness_takes_time() -> void:
	var hasty := _pan(func(_run: PanRun) -> float: return 2.6)
	var slow := _pan(func(_run: PanRun) -> float: return 0.35)
	assert_lt(hasty[0], 0.8)
	assert_almost_eq(slow[0], 2.0, 0.01)
	assert_gt(slow[1], hasty[1] * 2.0)


func test_standing_still_never_finishes() -> void:
	assert_gt(_pan(func(_run: PanRun) -> float: return 0.0)[1], 59.0)


func test_sluice_washes_and_saves() -> void:
	var run := SluiceRun.new()
	for i in SluiceRun.CAPACITY:
		run.add_load({"grams": 1.0, "nugget": 0.0})
	assert_false(run.can_load())
	run.update(SluiceRun.SECONDS_PER_LOAD * 4.0 + 0.1)
	assert_eq(run.loads.size(), SluiceRun.CAPACITY - 4)
	var copy := SluiceRun.from_state(JSON.parse_string(JSON.stringify(run.save_state())))
	assert_almost_eq(copy.collect(), 4.0 * SluiceRun.CATCH, 0.001)
	assert_eq(copy.loads.size(), run.loads.size())
	assert_eq(copy.collect(), 0.0)


func test_gold_is_plentiful() -> void:
	var total := 0.0
	var pans := 0.0
	for value in 20:
		var field := GoldField.new(_creek(), value)
		for spot in field.spots:
			total += spot["stock"]
			pans += 1.0
			assert_gte(float(spot["stock"]), 10.0)
	assert_gt(total / pans, 30.0, "Gramm je Fundstelle im Schnitt")
