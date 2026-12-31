class_name ControlInput
extends Control
## Fasst Maus, Tastatur und Touch zu Laufen, Rennen und Umsehen zusammen.
## Links auf dem Bildschirm entsteht der Laufstick dort, wo der Daumen aufsetzt.

const STICK_RADIUS := 90.0
const MOUSE_SENSITIVITY := 0.0024
const TOUCH_SENSITIVITY := 0.0052

var touch_active := false

var _look := Vector2.ZERO
var _stick := Vector2.ZERO
var _stick_origin := Vector2.ZERO
var _stick_finger := -1
var _look_finger := -1


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _unhandled_input(event: InputEvent) -> void:
	handle(event)


func handle(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		_handle_touch(event)
	elif event is InputEventScreenDrag:
		_handle_drag(event)
	elif event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	elif event is InputEventMouseMotion:
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			_look += event.relative * MOUSE_SENSITIVITY
	elif event is InputEventMouseButton and event.pressed and not touch_active:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


## x = rechts, y = zurück. Länge höchstens 1.
func move_vector() -> Vector2:
	if _stick_finger >= 0:
		return _stick
	return Input.get_vector("move_left", "move_right", "move_forward", "move_back")


func wants_run() -> bool:
	return _stick.length() > 0.95 or Input.is_action_pressed("run")


## Liefert die Drehung seit dem letzten Aufruf (Bogenmaß).
func take_look() -> Vector2:
	var result := _look
	_look = Vector2.ZERO
	return result


func release_all() -> void:
	_stick = Vector2.ZERO
	_stick_finger = -1
	_look_finger = -1
	_look = Vector2.ZERO
	queue_redraw()


func _handle_touch(event: InputEventScreenTouch) -> void:
	touch_active = true
	if event.pressed:
		if event.position.x < size.x * 0.45 and _stick_finger < 0:
			_stick_finger = event.index
			_stick_origin = event.position
			_stick = Vector2.ZERO
		elif _look_finger < 0:
			_look_finger = event.index
	elif event.index == _stick_finger:
		_stick_finger = -1
		_stick = Vector2.ZERO
	elif event.index == _look_finger:
		_look_finger = -1
	queue_redraw()


func _handle_drag(event: InputEventScreenDrag) -> void:
	if event.index == _stick_finger:
		_stick = ((event.position - _stick_origin) / STICK_RADIUS).limit_length(1.0)
		queue_redraw()
	elif event.index == _look_finger:
		_look += event.relative * TOUCH_SENSITIVITY


func _draw() -> void:
	if not touch_active:
		return
	var held := _stick_finger >= 0
	var center := _stick_origin if held else Vector2(150, size.y - 150)
	var alpha := 0.5 if held else 0.22
	draw_arc(center, STICK_RADIUS, 0, TAU, 48, Color(1, 1, 1, alpha), 3.0, true)
	draw_circle(center + _stick * STICK_RADIUS, 34.0, Color(1, 1, 1, alpha))
