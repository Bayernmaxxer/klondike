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
	assert_almost_eq(start.y, region.data.height_at(start.x, start.z), 0.3, "steht auf dem Boden")
	player.scripted_move = Vector3(0, 0, 1)
	await wait_physics_frames(120)
	var walked := player.global_position - start
	assert_gt(Vector2(walked.x, walked.z).length(), 2.0, "kommt voran")
	var here := player.global_position
	assert_almost_eq(here.y, region.data.height_at(here.x, here.z), 0.35, "bleibt auf dem Boden")
	assert_gt(player.ground_speed(), 1.0)
	var creek: Array = region.data.waters[0]["points"][300]
	var rig := region.camera_rig
	for angle: float in [0.0, 2.0, 4.0]:
		rig.yaw = angle
		rig.pitch = 0.75
		await wait_physics_frames(10)
		var eye := rig.camera.global_position
		assert_gt(eye.y, region.data.height_at(eye.x, eye.z) + region.terrain.snow_depth_at(eye.x, eye.z) + 0.1, "Kamera bleibt über dem Schnee")
	player.global_position = Vector3(creek[0], region.data.height_at(creek[0], creek[1]) + 0.1, creek[1])
	await wait_physics_frames(5)
	assert_gt(player.water_depth(), 0.3, "Bach bremst")
	player.scripted_move = Vector3.ZERO
	player.global_position = Vector3(1400, 300, 0)
	await wait_physics_frames(2)
	assert_lte(absf(player.global_position.x), RegionData.PLAY_RADIUS, "Grenze hält")
	for i in region.data.places.size():
		region.travel_to(i)
		await wait_physics_frames(12)
		var there := player.global_position
		assert_almost_eq(there.y, region.data.height_at(there.x, there.z), 0.4, "steht fest: " + region.data.places[i]["name"])
	# Tiefes Wasser hält auf.
	player.global_position = Vector3(300, region.data.height_at(300, 820) + 0.2, 820)
	player.scripted_move = Vector3(0, 0, 8)
	for i in 40:
		player.global_position.z += 1.0 if region.data.water_depth_at(player.global_position.x, player.global_position.z + 4.0) < 0.1 else 0.0
		player.global_position.y = region.data.height_at(player.global_position.x, player.global_position.z) + 0.1
		await wait_physics_frames(1)
	await wait_physics_frames(240)
	assert_lt(player.water_depth(), 1.3, "geht nicht in den Fluss hinein")
