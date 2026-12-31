extends GutTest
## Prüft die fertige Landschaft: Bäche, Orte, Wald und ob man überall hinkommt.

static var data: RegionData


func before_all() -> void:
	data = RegionData.load_from("res://world/regions/creek/data")


func test_region_is_two_kilometres_wide() -> void:
	assert_eq(data.height.side, RegionData.SIDE)
	assert_almost_eq(data.height.half * 2.0, 2048.0, 0.1)
	assert_gte(RegionData.PLAY_RADIUS * 2.0, 2000.0)


func test_water_lies_in_its_bed_and_flows_downhill() -> void:
	for path: Dictionary in data.waters:
		var last := INF
		for point: Array in path["points"]:
			assert_true(point[2] <= last + 0.001, "fließt bergauf bei %s" % [point])
			last = point[2]
			if maxf(absf(point[0]), absf(point[1])) < 900.0 and point[3] > 0.9:
				if data.height_at(point[0], point[1]) > point[2] - 0.25:
					fail_test("Bachbett zu hoch bei %s" % [point])


func test_near_and_far_heights_meet_at_the_border() -> void:
	for t in range(-1000, 1001, 40):
		for spot: Vector2 in [Vector2(t, -1023.9), Vector2(t, 1023.9), Vector2(-1023.9, t), Vector2(1023.9, t)]:
			assert_almost_eq(data.height.height_at(spot.x, spot.y), data.far.height_at(spot.x, spot.y), 0.6)


func test_mountains_surround_the_region() -> void:
	for direction: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		var highest := 0.0
		for distance in range(1500, 6000, 50):
			var spot := direction * distance
			highest = maxf(highest, data.height_at(spot.x, spot.y))
		assert_gt(highest, 250.0)


func test_every_place_can_be_reached_on_foot() -> void:
	var step := 4.0
	var side := int(2.0 * RegionData.PLAY_RADIUS / step)
	var start := Vector2i(((Vector2(data.places[0]["x"], data.places[0]["z"]) + Vector2.ONE * RegionData.PLAY_RADIUS) / step).round())
	var seen := {start: true}
	var queue: Array[Vector2i] = [start]
	var next := 0
	while next < queue.size():
		var here := queue[next]
		next += 1
		var spot := Vector2(here) * step - Vector2.ONE * RegionData.PLAY_RADIUS
		var y := data.height_at(spot.x, spot.y)
		for move: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var to := here + move
			if seen.has(to) or to.x < 0 or to.y < 0 or to.x > side or to.y > side:
				continue
			var there := spot + Vector2(move) * step
			# 40 Grad Steigung sind zu schaffen, hüfttiefes Wasser auch.
			if absf(data.height_at(there.x, there.y) - y) > step * 0.84 or data.water_depth_at(there.x, there.y) > 1.0:
				continue
			seen[to] = true
			queue.append(to)
	for place: Dictionary in data.places:
		var cell := Vector2i(((Vector2(place["x"], place["z"]) + Vector2.ONE * RegionData.PLAY_RADIUS) / step).round())
		assert_true(seen.has(cell), "%s ist erreichbar" % place["name"])
	assert_gt(float(seen.size()) / (side * side), 0.85, "fast alles vor dem Fluss ist begehbar")


func test_town_site_is_flat_and_dry() -> void:
	var town: Dictionary = data.places[1]
	assert_string_contains(town["name"], "Dawson")
	var low := INF
	var high := -INF
	for z in range(-90, 91, 10):
		for x in range(-90, 91, 10):
			var y := data.height_at(town["x"] + x, town["z"] + z)
			low = minf(low, y)
			high = maxf(high, y)
			assert_almost_eq(data.water_depth_at(town["x"] + x, town["z"] + z), 0.0, 0.02)
	assert_lt(high - low, 3.0)


func test_most_of_the_region_is_snow_covered() -> void:
	var covered := 0
	var total := 0
	for z in range(-1000, 1001, 25):
		for x in range(-1000, 1001, 25):
			total += 1
			covered += int(data.snow_depth_at(x, z) > 0.03)
	assert_gt(float(covered) / total, 0.88)


func test_trees_stand_on_dry_ground() -> void:
	assert_gt(data.inner_trees, 20000)
	for i in range(0, data.inner_trees, 37):
		var x := data.trees[i * 6]
		var z := data.trees[i * 6 + 2]
		if data.water_depth_at(x, z) > 0.05:
			fail_test("Baum im Wasser bei %d, %d" % [x, z])
		if absf(data.trees[i * 6 + 1] - data.height_at(x, z)) > 0.4:
			fail_test("Baum schwebt bei %d, %d" % [x, z])
	pass_test("alle Bäume geprüft")
