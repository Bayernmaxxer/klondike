extends GutTest


func test_legs_move_half_a_cycle_apart() -> void:
	var a := Gait.pose(0.2, 1.8)
	var b := Gait.pose(0.7, 1.8)
	assert_almost_eq(a["hip_l"], b["hip_r"], 0.001)
	assert_almost_eq(a["knee_r"], b["knee_l"], 0.001)


func test_cycle_is_seamless() -> void:
	var a := Gait.pose(0.0, 3.0)
	var b := Gait.pose(0.9999, 3.0)
	for key: String in a:
		assert_almost_eq(a[key], b[key], 0.02, key)


func test_standing_still_keeps_legs_straight() -> void:
	var pose := Gait.pose(0.3, 0.0)
	assert_almost_eq(pose["hip_l"], 0.0, 0.001)
	assert_almost_eq(pose["knee_l"], 0.0, 0.001)


func test_knees_never_bend_backwards() -> void:
	for step in 50:
		for speed: float in [0.5, 1.8, 3.5, 5.2]:
			assert_gte(Gait.pose(step / 50.0, speed)["knee_l"], 0.0)


func test_running_has_longer_strides() -> void:
	assert_gt(Gait.stride(5.2), Gait.stride(1.8))
