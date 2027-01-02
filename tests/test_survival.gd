extends GutTest
## Uhr, Wetter und Überleben. Die Zahlen sichern das Ziel: spürbar, aber nicht nervig.


func _around(weather: Weather, hours: float, extra := {}) -> Dictionary:
	var now := weather.at(hours)
	var result := {"temperature": weather.temperature(hours, true), "wind": now["wind"]}
	result.merge(extra)
	return result


func _live(vitals: Vitals, weather: Weather, from: float, to: float, extra := {}, difficulty := 1) -> float:
	var lowest := 100.0
	var hours := from
	while hours < to:
		vitals.update(0.05, _around(weather, hours, extra), difficulty)
		lowest = minf(lowest, vitals.warmth)
		hours += 0.05
	return lowest


func test_clock() -> void:
	var clock := GameClock.new()
	assert_eq(clock.text(), "Tag 1, 08:00")
	clock.advance(GameClock.SECONDS_PER_HOUR * 16.5)
	assert_eq(clock.text(), "Tag 2, 00:30")
	assert_true(clock.is_night())
	assert_almost_eq(clock.sleep_hours(), 6.5, 0.01)
	assert_almost_eq(GameClock.sun_at(13.5), 1.0, 0.001)
	assert_almost_eq(GameClock.sun_at(GameClock.SUNRISE), 0.0, 0.001)
	assert_almost_eq(GameClock.sun_at(1.5), -1.0, 0.001)


func test_weather_is_repeatable_and_varied() -> void:
	var weather := Weather.new(77)
	var seen := {}
	var storm_hours := 0
	for i in 2000:
		var kind := weather.kind_at(i * 1.0)
		assert_eq(kind, Weather.new(77).kind_at(i * 1.0)) if i % 200 == 0 else null
		seen[kind] = seen.get(kind, 0) + 1
		storm_hours = storm_hours + 1 if kind == "storm" else 0
		if storm_hours > 6:
			fail_test("Sturm dauert länger als sechs Stunden")
			return
	assert_eq(seen.size(), 4)
	assert_lt(seen["storm"], 200)
	for start in range(1, 30):
		assert_ne(Weather.new(start).kind_at(10.0), "storm", "Der erste Tag ist freundlich")


func test_first_day_without_gear_is_safe() -> void:
	for start in range(1, 15):
		var vitals := Vitals.new()
		var lowest := _live(vitals, Weather.new(start), 8.0, 21.0)
		assert_gt(lowest, 30.0, "Startwert %d" % start)
		assert_gt(vitals.food, 40.0)
		assert_eq(vitals.health, 100.0)


func test_coat_and_food_make_everyday_life_easy() -> void:
	var weather := Weather.new(3)
	var vitals := Vitals.new()
	for day in 5:
		_live(vitals, weather, day * 24.0 + 7.0, day * 24.0 + 22.0, {"clothing": 29.0})
		vitals.eat(28.0, true)
		vitals.eat(34.0, true)
		_live(vitals, weather, day * 24.0 + 22.0, day * 24.0 + 31.0, {"clothing": 29.0, "shelter": 1.0, "resting": true})
		assert_gt(vitals.food, 20.0, "Tag %d" % day)
	assert_gt(vitals.health, 90.0)


func test_night_outside_without_gear_is_harsh_but_not_instantly_deadly() -> void:
	var vitals := Vitals.new()
	var weather := Weather.new(3)
	var lowest := _live(vitals, weather, 21.0, 31.0)
	assert_lt(lowest, 45.0, "Die Nacht ist spürbar")
	assert_gt(vitals.health, 40.0)


func test_long_neglect_brings_the_player_down() -> void:
	var vitals := Vitals.new()
	_live(vitals, Weather.new(3), 8.0, 24.0 * 7.0)
	assert_true(vitals.is_down())


func test_fire_warms_and_dries() -> void:
	var vitals := Vitals.new()
	vitals.warmth = 15.0
	vitals.wet = 1.0
	vitals.update(1.0, {"temperature": -25.0, "wind": 1.0, "fire": 1.0})
	assert_gt(vitals.warmth, 55.0)
	assert_lt(vitals.wet, 0.05)


func test_fire_heals_by_itself() -> void:
	var cold := {"temperature": -20.0, "wind": 1.0}
	var vitals := Vitals.new()
	vitals.health = 10.0
	vitals.warmth = 20.0
	vitals.food = 15.0
	for second in 90:
		vitals.update(1.0 / GameClock.SECONDS_PER_HOUR, cold.merged({"fire": 1.0}))
	assert_gt(vitals.health, 85.0, "nach 90 Sekunden fast gesund, auch kalt und hungrig")
	assert_gt(vitals.healing, Vitals.MEND)
	vitals.health = 50.0
	vitals.warmth = 80.0
	vitals.food = 80.0
	vitals.update(0.5, {"temperature": 0.0})
	assert_almost_eq(vitals.health, 50.0 + Vitals.MEND * 0.5, 0.1, "unterwegs langsamer")
	vitals.health = 50.0
	vitals.food = 0.0
	vitals.update(0.5, {"temperature": 0.0})
	assert_lt(vitals.health, 50.0, "ohne Essen und Feuer nicht")


func test_wading_makes_wet_and_cold() -> void:
	var dry := Vitals.new()
	var soaked := Vitals.new()
	dry.update(1.0, {"temperature": -12.0})
	soaked.update(1.0, {"temperature": -12.0, "water": 0.6})
	assert_eq(soaked.wet, 1.0)
	assert_lt(soaked.warmth, dry.warmth - 5.0)


func test_new_snow_fills_tracks() -> void:
	var tracks := SnowTracks.new(16.0, 512)
	tracks.move_focus(Vector2.ZERO)
	tracks.press(Vector2(0.5, 0.5), Vector2.UP, Vector2(0.1, 0.2), 1.0)
	var fresh := tracks.compression_at(Vector2(0.5, 0.5))
	for i in 300:
		tracks.snow_on(0.004)
	assert_lt(tracks.compression_at(Vector2(0.5, 0.5)), fresh * 0.5)
	for i in 600:
		tracks.snow_on(0.01)
	assert_almost_eq(tracks.compression_at(Vector2(0.5, 0.5)), 0.0, 0.02)


func test_old_save_without_survival_data_still_loads() -> void:
	var state := SaveManager.parse("{\"version\": 1, \"items\": {\"gold_pan\": 1}, \"cents\": 5}")
	assert_eq(state.clock.hours, GameClock.START)
	assert_eq(state.vitals.health, 100.0)
