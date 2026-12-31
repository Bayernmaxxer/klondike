extends GutTest
## Startet die ganze Region und läuft ein Stück.


func test_player_walks_through_the_valley() -> void:
	var region: CreekRegion = load("res://world/regions/creek/creek_region.tscn").instantiate()
	add_child_autofree(region)
	if not region.is_built:
		await region.built
	var player := region.player
	await wait_physics_frames(20)
	var start := player.global_position
	assert_almost_eq(start.y, region.terrain.field.height_at(start.x, start.z), 0.3, "steht auf dem Boden")
	player.scripted_move = Vector3(0, 0, 1)
	await wait_physics_frames(120)
	var walked := player.global_position - start
	assert_gt(Vector2(walked.x, walked.z).length(), 2.0, "kommt voran")
	var here := player.global_position
	assert_almost_eq(here.y, region.terrain.field.height_at(here.x, here.z), 0.35, "bleibt auf dem Boden")
	assert_gt(player.ground_speed(), 1.0)
	var rig := region.camera_rig
	for angle: float in [0.0, 2.0, 4.0]:
		rig.yaw = angle
		rig.pitch = 0.75
		await wait_physics_frames(10)
		var eye := rig.camera.global_position
		assert_gt(eye.y, region.terrain.field.height_at(eye.x, eye.z) + region.terrain.snow_depth_at(eye.x, eye.z) + 0.1, "Kamera bleibt über dem Schnee")
	player.global_position = Vector3(region.shape.creek_x(0.0), region.shape.height(region.shape.creek_x(0.0), 0.0) + 0.1, 0)
	await wait_physics_frames(5)
	assert_gt(player.water_depth(), 0.3, "Bach bremst")
	player.scripted_move = Vector3.ZERO
	player.global_position = Vector3(400, 200, 0)
	await wait_physics_frames(2)
	assert_lte(absf(player.global_position.x), CreekShape.PLAY_RADIUS, "Grenze hält")
