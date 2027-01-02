extends GutTest
## Dienst im Fort, wiederkehrende Aufträge, Waffenruhe und der Weg der Kolonnen.

var state: GameState
var quests: QuestLog


func before_each() -> void:
	state = GameState.new()
	quests = QuestLog.new(state)
	state.clock.hours = 24.0 + 9.0


func test_columns_stay_on_their_loop_without_jumps() -> void:
	var half := Vector2(19, 7.5)
	var total := Troops.loop_length(half, 5.0)
	var before := Troops.loop_at(Vector2.ZERO, half, 5.0, -0.1)
	for i in int(total * 10.0) + 2:
		var now := Troops.loop_at(Vector2.ZERO, half, 5.0, i * 0.1)
		assert_lt(now[0].distance_to(before[0]), 0.15)
		assert_gt(now[1].dot(before[1]), 0.99)
		assert_almost_eq(now[1].length(), 1.0, 0.001)
		assert_true(absf(now[0].x) < half.x + 0.01 and absf(now[0].y) < half.y + 0.01)
		before = now


func test_shifts_pay_and_lead_to_promotion() -> void:
	assert_false(Duty.is_open(state, "fort_stable"), "erst anwerben")
	Duty.enlist(state, "police")
	assert_true(Duty.is_open(state, "fort_stable"))
	assert_false(Duty.is_open(state, "fort_watch"), "Nachtwache nur nachts")
	assert_false(Duty.is_open(state, "camp_horses"), "andere Truppe")
	var first := Duty.pay(state, "fort_stable")
	assert_eq(Duty.finish(state, "fort_stable", state.clock.day()), first)
	assert_eq(state.cents, 200 + first)
	Duty.finish(state, "fort_stable", state.clock.day())
	assert_false(Duty.is_open(state, "fort_stable"), "höchstens zwei Schichten am Tag")
	state.clock.hours += 24.0
	assert_true(Duty.is_open(state, "fort_stable"))
	Duty.finish(state, "fort_stable", state.clock.day())
	assert_eq(Duty.rank(state, "police"), "Constable")
	assert_gt(Duty.pay(state, "fort_stable"), first)
	assert_eq(state.fame["police"], 1)
	state.clock.hours = 48.0 + 24.0 + 20.0
	assert_true(Duty.is_open(state, "fort_watch"))


func test_uniform_comes_and_goes_with_the_post() -> void:
	var talk := Talk.new(state, quests, Weather.new(1))
	talk.enlist("police")
	assert_true(state.backpack.has("red_coat"))
	assert_eq(state.outfit()["coat"], "9e2a1c")
	talk.enlist("cavalry")
	assert_false(state.backpack.has("red_coat"))
	assert_true(state.backpack.has("blue_coat"))
	talk.quit_service()
	assert_false(state.backpack.has("blue_coat"))
	assert_eq(Duty.post(state), "")


func test_repeating_quests_open_again_after_a_pause() -> void:
	quests.start("fort_patrol")
	assert_false(quests.is_open("fort_patrol"))
	while not quests.ready("fort_patrol"):
		quests.advance("fort_patrol")
	quests.finish("fort_patrol")
	assert_false(quests.is_open("fort_patrol"))
	state.clock.hours += 31.0
	assert_true(quests.is_open("fort_patrol"))
	quests.start("fort_patrol")
	assert_eq(quests.step("fort_patrol"), 0)
	quests.start("bread")
	quests.finish("bread")
	state.clock.hours += 9999.0
	assert_false(quests.is_open("bread"), "einmalige Aufträge bleiben erledigt")


func test_truce_stops_fights_with_the_camp() -> void:
	var fights := Battles.candidates(state)
	assert_has(fights, "fort_steinbach")
	assert_has(fights, "garrett_steinbach")
	assert_does_not_have(fights, "cape")
	Talk.new(state, quests, Weather.new(1)).make_truce()
	assert_eq(Battles.candidates(state).filter(func(id: String) -> bool: return id != "smugglers"), [])
	state.clock.hours += Battles.TRUCE_HOURS + 1.0
	assert_has(Battles.candidates(state), "fort_steinbach")
	state.region = "north"
	assert_eq(Battles.candidates(state), ["cape"] as Array[String])
