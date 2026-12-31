extends GutTest

var shape := CreekShape.new()


func test_creek_bed_lies_under_water_and_banks_above() -> void:
	for z: float in range(-250, 251, 10):
		var x := shape.creek_x(z)
		assert_lt(shape.height(x, z), shape.water_height(z) - 0.3, "Bachbett bei z=%d" % z)
		for side: float in [-14.0, 14.0]:
			assert_gt(shape.height(x + side, z), shape.water_height(z), "Ufer bei z=%d" % z)


func test_water_flows_downhill() -> void:
	for z: float in range(-250, 250, 10):
		assert_lt(shape.water_height(z + 10), shape.water_height(z))


func test_valley_floor_is_walkable() -> void:
	for z: float in range(-230, 231, 6):
		var x := shape.creek_x(z) + 20.0
		var slope := absf(shape.height(x + 1.0, z) - shape.height(x - 1.0, z)) / 2.0
		assert_lt(slope, 0.7, "zu steil bei z=%d" % z)


func test_mountains_surround_the_valley() -> void:
	assert_gt(shape.height(shape.creek_x(0.0) + 1200.0, 0.0), 150.0)
	assert_gt(shape.height(shape.creek_x(0.0) - 1200.0, 0.0), 150.0)


func test_gravel_at_the_creek_and_grass_on_the_meadow() -> void:
	var x := shape.creek_x(0.0)
	assert_gt(shape.surface(x + 4.0, 0.0, Vector3.UP).r, 0.8)
	assert_lt(shape.surface(x + 30.0, 0.0, Vector3.UP).r, 0.1)
	assert_gt(shape.surface(x + 30.0, 0.0, Vector3(0.8, 0.6, 0.0)).g, 0.8)
