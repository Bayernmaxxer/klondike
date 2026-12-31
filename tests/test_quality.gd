extends GutTest


func test_steps_down_when_too_slow() -> void:
	assert_eq(Quality.advise(Quality.Level.HIGH, 30.0), Quality.Level.MEDIUM)
	assert_eq(Quality.advise(Quality.Level.MEDIUM, 25.0), Quality.Level.LOW)


func test_keeps_level_when_fast_enough_or_already_lowest() -> void:
	assert_eq(Quality.advise(Quality.Level.MEDIUM, 58.0), Quality.Level.MEDIUM)
	assert_eq(Quality.advise(Quality.Level.LOW, 10.0), Quality.Level.LOW)


func test_render_scale_respects_pixel_budget() -> void:
	var ipad := Vector2(2360, 1640)
	var pixels := ipad.x * ipad.y * pow(Quality.render_scale(Quality.Level.LOW, ipad), 2.0)
	assert_almost_eq(pixels, Quality.profile(Quality.Level.LOW)["max_pixels"], 5000.0)
	assert_eq(Quality.render_scale(Quality.Level.HIGH, Vector2(800, 600)), 1.0)
