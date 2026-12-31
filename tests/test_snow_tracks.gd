extends GutTest

var tracks: SnowTracks


func before_each() -> void:
	tracks = SnowTracks.new(16.0, 512)
	tracks.move_focus(Vector2.ZERO)


func test_fresh_snow_is_untouched() -> void:
	assert_almost_eq(tracks.compression_at(Vector2(1, 1)), 0.0, 0.01)


func test_foot_presses_snow_and_pushes_up_a_rim() -> void:
	tracks.press(Vector2(1, 1), Vector2(0, 1), Vector2(0.08, 0.17), 1.0)
	assert_gt(tracks.compression_at(Vector2(1, 1)), 0.7)
	assert_lt(tracks.compression_at(Vector2(1.115, 1)), 0.0, "Rand ist aufgeworfen")
	assert_almost_eq(tracks.compression_at(Vector2(2, 2)), 0.0, 0.01)


func test_print_follows_walking_direction() -> void:
	tracks.press(Vector2(0, 0), Vector2(1, 0), Vector2(0.08, 0.17), 1.0)
	assert_gt(tracks.compression_at(Vector2(0.13, 0)), 0.4)
	assert_lt(tracks.compression_at(Vector2(0, 0.13)), 0.1)


func test_tracks_survive_walking_away_and_back() -> void:
	tracks.press(Vector2(1, 1), Vector2(0, 1), Vector2(0.08, 0.17), 1.0)
	tracks.move_focus(Vector2(100, 0))
	assert_almost_eq(tracks.compression_at(Vector2(100, 1)), 0.0, 0.01, "dort liegt frischer Schnee")
	tracks.move_focus(Vector2(0, 0))
	assert_gt(tracks.compression_at(Vector2(1, 1)), 0.7, "alte Spur ist noch da")


func test_works_at_negative_coordinates() -> void:
	tracks.move_focus(Vector2(-150, -90))
	tracks.press(Vector2(-150.3, -90.2), Vector2(0, 1), Vector2(0.08, 0.17), 1.0)
	assert_gt(tracks.compression_at(Vector2(-150.3, -90.2)), 0.7)


func test_deep_fresh_snow_slows_more_than_a_beaten_path() -> void:
	var fresh := SnowTracks.speed_factor(0.3, 0.0)
	var beaten := SnowTracks.speed_factor(0.3, 1.0)
	assert_lt(fresh, 0.85)
	assert_gt(beaten, fresh)
	assert_almost_eq(SnowTracks.speed_factor(0.0, 0.0), 1.0, 0.001)
