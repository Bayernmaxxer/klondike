extends GutTest
## Bewegungen der Figur: nahtlose Schleifen, Füße rutschen nicht und liegen am Hang auf.


func _model() -> PlayerModel:
	var model := PlayerModel.new()
	add_child_autofree(model)
	return model


func _sole(model: PlayerModel, side: String) -> Vector3:
	return model.bone_transform("Foot_" + side).origin


func test_every_clip_is_seamless() -> void:
	for name: String in ["walk", "run", "stroll", "idle", "wait", "talk", "answer"]:
		var it := Gait.clip(name)
		var end := (it.count - 1) * Gait.BONES
		for bone in Gait.BONES:
			assert_lt(it.turns[bone].angle_to(it.turns[end + bone]), 0.5, "%s %s" % [name, Gait.names[bone]])
			assert_true(it.turns[bone].is_finite())


func test_standing_uses_the_still_pose() -> void:
	var still := Gait.Pose.new()
	var pose := Gait.pose(0.3, 0.0, still)
	for turn in pose.turns:
		assert_almost_eq(turn.get_angle(), 0.0, 0.001)


func test_running_has_longer_strides() -> void:
	assert_gt(Gait.stride(1.0), Gait.stride(0.4))
	assert_gt(Gait.stride(1.8), Gait.stride(1.0))
	assert_gt(Gait.stride(5.2), Gait.stride(1.8) * 1.5)


## Der Fuß am Boden soll stehen bleiben, während der Körper darüber hinweggeht.
func test_the_standing_foot_does_not_slide() -> void:
	for speed: float in [0.8, 1.3, 1.8]:
		var model := _model()
		for i in 60:
			model.advance(speed, 1.0 / 60.0)
		var slip := 0.0
		var steps := 0
		var heights: Array[float] = []
		var track: Array[Vector3] = []
		for i in 120:
			model.position.z += speed / 60.0
			model.advance(speed, 1.0 / 60.0)
			track.append(_sole(model, "L"))
			heights.append(track[-1].y)
		# Nur solange die ganze Sohle aufliegt. Beim Abrollen wandert der Knöchel auch bei echten Menschen.
		var low: float = heights.min() + 0.012
		for i in range(1, 120):
			if heights[i] < low and heights[i - 1] < low:
				slip += absf(track[i].z - track[i - 1].z)
				steps += 1
		slip /= steps * speed / 60.0
		gut.p("%.1f m/s: %.0f %% gerutscht in %d Bildern" % [speed, slip * 100.0, steps])
		assert_gt(steps, 10)
		assert_lt(slip, 0.3)


func test_both_feet_rest_on_a_slope() -> void:
	var model := _model()
	model.rotation.y = PI / 2.0
	model.ground = func(_x: float, z: float) -> float: return z * 0.5
	for i in 120:
		model.advance(0.0, 1.0 / 60.0)
	var flat := _model()
	flat.rotation.y = PI / 2.0
	for i in 120:
		flat.advance(0.0, 1.0 / 60.0)
	for side: String in ["L", "R"]:
		var foot := _sole(model, side)
		assert_almost_eq(foot.y - foot.z * 0.5, _sole(flat, side).y, 0.03, side)


func test_curves_make_the_body_lean_inwards() -> void:
	var model := _model()
	for i in 60:
		model.rotation.y += 2.0 / 60.0
		model.advance(4.0, 1.0 / 60.0)
	assert_gt(absf(model._tilt.x), 0.08)
	# Linkskurve (positive Drehung): Der Kopf liegt links von der Hüfte.
	var head := model.to_local(model.bone_transform("Head").origin)
	assert_gt(head.x, 0.0)


func test_people_stand_upright() -> void:
	var model := PlayerModel.new()
	add_child_autofree(model)
	for pose: String in ["stand", "talk", "aim", "counter"]:
		model.set_pose(pose)
		for i in 60:
			model.advance(0.0, 1.0 / 30.0)
		var farthest := 0.0
		for i in 900:
			model.advance(0.0, 1.0 / 30.0)
			var lean := model.bone_transform("Head").origin - model.bone_transform("Hips").origin
			farthest = maxf(farthest, Vector2(lean.x, lean.z).length())
		assert_lt(farthest, 0.26, pose)
