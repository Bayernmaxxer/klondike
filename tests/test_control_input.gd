extends GutTest

var controls: ControlInput


func before_each() -> void:
	controls = ControlInput.new()
	var frame := Control.new()
	frame.size = Vector2(1000, 700)
	add_child_autofree(frame)
	frame.add_child(controls)


func _touch(index: int, position: Vector2, pressed: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = position
	event.pressed = pressed
	controls.handle(event)


func _drag(index: int, position: Vector2, relative: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.index = index
	event.position = position
	event.relative = relative
	controls.handle(event)


func test_left_thumb_moves_and_releases() -> void:
	_touch(0, Vector2(200, 500), true)
	_drag(0, Vector2(200, 460), Vector2(0, -40))
	assert_lt(controls.move_vector().y, -0.3)
	assert_false(controls.wants_run())
	_drag(0, Vector2(200, 300), Vector2(0, -160))
	assert_almost_eq(controls.move_vector().length(), 1.0, 0.001)
	assert_true(controls.wants_run())
	_touch(0, Vector2(200, 300), false)
	assert_eq(controls.move_vector(), Vector2.ZERO)


func test_right_thumb_turns_camera_while_left_moves() -> void:
	_touch(0, Vector2(200, 500), true)
	_touch(1, Vector2(800, 400), true)
	_drag(1, Vector2(850, 400), Vector2(50, 0))
	_drag(0, Vector2(280, 500), Vector2(80, 0))
	assert_gt(controls.take_look().x, 0.0)
	assert_eq(controls.take_look(), Vector2.ZERO)
	assert_gt(controls.move_vector().x, 0.5)


func test_mouse_only_turns_camera_when_captured() -> void:
	var event := InputEventMouseMotion.new()
	event.relative = Vector2(30, 0)
	controls.handle(event)
	assert_eq(controls.take_look(), Vector2.ZERO)
