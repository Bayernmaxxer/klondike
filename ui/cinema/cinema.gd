class_name Cinema
extends CanvasLayer
## Kinomomente: Breitbild, Kamerafahrten, große Titel und die Kinokamera beim Laufen und Reiten.

signal started
signal ended

const TITLE_FONT := preload("res://assets/fonts/IMFeENsc28P.ttf")
const TEXT_FONT := preload("res://assets/fonts/IMFeENit28P.ttf")
## Höhe eines Balkens als Anteil des Bildes.
const BAR := 0.115
const TITLE_HEIGHT := 0.16
const CLEARANCE := 1.2
const CUT_SECONDS := Vector2(6.0, 10.0)

var region: CreekRegion
var camera := Camera3D.new()
## Läuft eine Kamerafahrt?
var is_playing := false
## Läuft die Kinokamera, während man selbst steuert?
var is_following := false

var _shots: Array[Dictionary] = []
var _index := 0
var _time := 0.0
var _done := Callable()
var _bars: Array[ColorRect] = []
var _bar := 0.0
var _hold := 0.0
var _title := Label.new()
var _subtitle := Label.new()
var _rule := ColorRect.new()
var _narration := Label.new()
var _skip := Label.new()
var _curtain := ColorRect.new()
var _film := ColorRect.new()
var _text_fade: Tween
var _title_fade: Tween
var _view := {}
var _view_left := 0.0
var _last_view := -1


func _init() -> void:
	layer = 3
	_film.set_anchors_preset(Control.PRESET_FULL_RECT)
	_film.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var film := ShaderMaterial.new()
	film.shader = preload("res://ui/cinema/film.gdshader")
	_film.material = film
	# Unter den Anzeigen, damit Schrift klar bleibt.
	var under := CanvasLayer.new()
	under.layer = 0
	under.add_child(_film)
	add_child(under)
	_curtain.color = Color(0, 0, 0, 0)
	_curtain.set_anchors_preset(Control.PRESET_FULL_RECT)
	_curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_curtain)
	for i in 2:
		var bar := ColorRect.new()
		bar.color = Color.BLACK
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar.anchor_right = 1.0
		_bars.append(bar)
		add_child(bar)
	_letter(_title, TITLE_FONT, 78, Color(0.97, 0.92, 0.80), TITLE_HEIGHT)
	_letter(_subtitle, TEXT_FONT, 30, Color(0.95, 0.90, 0.80), TITLE_HEIGHT)
	_subtitle.offset_top = 112.0
	_letter(_narration, TEXT_FONT, 34, Color(0.97, 0.94, 0.88), 0.72)
	_narration.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_narration.offset_left = 150.0
	_narration.offset_right = -150.0
	_letter(_skip, TEXT_FONT, 20, Color(0.8, 0.78, 0.72), 0.945)
	_skip.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_skip.offset_right = -36.0
	_skip.text = "Leertaste: überspringen"
	_rule.color = Color(0.88, 0.66, 0.23)
	_rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rule.anchor_left = 0.5
	_rule.anchor_right = 0.5
	_rule.anchor_top = TITLE_HEIGHT
	_rule.anchor_bottom = TITLE_HEIGHT
	_rule.offset_top = 102.0
	_rule.offset_bottom = 104.0
	_rule.modulate.a = 0.0
	add_child(_rule)


func setup(new_region: CreekRegion) -> void:
	region = new_region
	camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	camera.near = 0.15
	camera.far = 7000.0
	region.add_child(camera)
	_apply_look()
	Settings.changed.connect(_apply_look)


## Spielt Einstellungen nacheinander ab. Jede hat from, to, look_from, look_to, seconds, fov und optional text, title, subtitle, hour, start.
func play(shots: Array[Dictionary], done := Callable()) -> void:
	if is_following:
		stop_following()
	_shots = shots
	_done = done
	_index = 0
	_time = 0.0
	is_playing = true
	started.emit()
	_begin_shot()
	_show_camera()
	_skip.modulate.a = 0.75


## Bricht ab und springt ans Ende.
func skip() -> void:
	if not is_playing:
		return
	_finish()
	clear_text()


func shot() -> Dictionary:
	return _shots[_index] if is_playing else {}


## Großer Ortsname mit Unterzeile. Die Balken fahren solange herein.
func announce(title: String, subtitle := "", seconds := 5.0) -> void:
	_title.text = title
	_subtitle.text = subtitle
	_hold = seconds
	if _title_fade:
		_title_fade.kill()
	_rule.offset_left = 0.0
	_rule.offset_right = 0.0
	_title_fade = create_tween()
	_title_fade.set_parallel()
	_title_fade.tween_property(_title, "modulate:a", 1.0, 1.4)
	_title_fade.tween_property(_rule, "modulate:a", 1.0, 0.8).set_delay(0.5)
	_title_fade.tween_property(_rule, "offset_left", -190.0, 1.6).set_delay(0.5).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_title_fade.tween_property(_rule, "offset_right", 190.0, 1.6).set_delay(0.5).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_title_fade.tween_property(_subtitle, "modulate:a", 1.0, 1.2).set_delay(1.1)
	_title_fade.chain()
	for part: CanvasItem in [_title, _rule, _subtitle]:
		_title_fade.tween_property(part, "modulate:a", 0.0, 1.3).set_delay(maxf(0.0, seconds - 2.6))


func is_announcing() -> bool:
	return _hold > 0.0 or _title.modulate.a > 0.05


func clear_text() -> void:
	for fade: Tween in [_title_fade, _text_fade]:
		if fade:
			fade.kill()
	for part: CanvasItem in [_title, _rule, _subtitle, _narration]:
		part.modulate.a = 0.0
	_hold = 0.0


## Kinokamera: wechselt alle paar Sekunden die Einstellung, während man weiter läuft oder reitet.
func start_following() -> void:
	is_following = true
	_view_left = 0.0
	_last_view = -1
	started.emit()


func stop_following() -> void:
	if not is_following:
		return
	is_following = false
	_hide_camera()
	ended.emit()


func _process(delta: float) -> void:
	_hold = maxf(0.0, _hold - delta)
	_bar = move_toward(_bar, 1.0 if is_playing or is_following or _hold > 0.0 else 0.0, delta * 1.3)
	var height := smoothstep(0.0, 1.0, _bar) * BAR
	_bars[0].anchor_bottom = height
	_bars[1].anchor_top = 1.0 - height
	_bars[1].anchor_bottom = 1.0
	_skip.modulate.a = move_toward(_skip.modulate.a, 0.75 if is_playing else 0.0, delta * 2.0)
	if is_playing:
		_time += delta
		_place_shot()
		if _time >= _shots[_index]["seconds"]:
			if _index + 1 >= _shots.size():
				_finish()
			else:
				_index += 1
				_time = 0.0
				_begin_shot()
	elif is_following:
		_follow(delta)


func _finish() -> void:
	is_playing = false
	_curtain.color.a = 0.0
	_hide_camera()
	var done := _done
	_done = Callable()
	ended.emit()
	if done.is_valid():
		done.call()


func _begin_shot() -> void:
	var now := _shots[_index]
	if now.get("start") is Callable:
		(now["start"] as Callable).call()
	if now.has("text"):
		_narrate(now["text"], now["seconds"])
	if now.has("title"):
		announce(now["title"], now.get("subtitle", ""), now["seconds"])
	_place_shot()


func _place_shot() -> void:
	var now := _shots[_index]
	var share := clampf(_time / now["seconds"], 0.0, 1.0)
	if now.get("ease", false):
		share = smoothstep(0.0, 1.0, share)
	var at := (now["from"] as Vector3).lerp(now["to"], share)
	var look := (now["look_from"] as Vector3).lerp(now.get("look_to", now["look_from"]), share)
	at.y = maxf(at.y, _ground(at) + CLEARANCE)
	camera.fov = now.get("fov", 50.0)
	camera.look_at_from_position(at, look)
	region.focus = at
	# Weiche Schnitte über Schwarz.
	var fade: float = now.get("fade", 0.7)
	var dark := 0.0
	if fade > 0.0:
		dark = maxf(1.0 - _time / fade, 1.0 - (now["seconds"] - _time) / fade)
	_curtain.color.a = clampf(dark, 0.0, 1.0)


func _follow(delta: float) -> void:
	var player := region.player
	var here := player.get_global_transform_interpolated().origin
	var tall := 1.9 if player.horse else 1.2
	_view_left -= delta
	var at := _view_place(here)
	if _view_left <= 0.0 or not sees(at, here + Vector3.UP * tall) or at.distance_to(here) > 34.0:
		_cut(here)
		at = _view_place(here)
	_view["age"] += delta
	at.y = maxf(at.y, _ground(at) + 0.55)
	camera.fov = _view["fov"]
	var look := here + Vector3.UP * tall
	var smooth: Vector3 = _view.get("look", look)
	_view["look"] = smooth.lerp(look, 1.0 - exp(-7.0 * delta))
	camera.look_at_from_position(at, _view["look"])
	_show_camera()


func _cut(here: Vector3) -> void:
	var player := region.player
	var forward := player.model.global_basis.z
	forward = Vector3(forward.x, 0, forward.z).normalized()
	var side := forward.cross(Vector3.UP) * (1.0 if randf() < 0.5 else -1.0)
	var moving := player.ground_speed() > 0.8
	var tall := 1.9 if player.horse else 1.2
	var views: Array[Dictionary] = [
		{"offset": side * 6.5 + forward * 1.5 + Vector3.UP * 1.1, "fov": 40.0},
		{"spot": here + forward * (16.0 if moving else 6.0) + side * 3.2 + Vector3.UP * 0.6, "fov": 38.0},
		{"offset": -forward * 15.0 + side * 4.0 + Vector3.UP * 7.0, "fov": 46.0, "orbit": 0.05},
		{"offset": forward * 5.5 + side * 2.6 + Vector3.UP * 1.7, "fov": 36.0},
		{"offset": -forward * 6.0 - side * 1.2 + Vector3.UP * 0.9, "fov": 58.0},
		{"offset": side * 20.0 - forward * 7.0 + Vector3.UP * 4.0, "fov": 24.0},
	]
	var order := range(views.size())
	order.shuffle()
	for i: int in order:
		if i == _last_view:
			continue
		_view = views[i]
		_view["age"] = 0.0
		if sees(_view_place(here), here + Vector3.UP * tall):
			_last_view = i
			break
	_view_left = randf_range(CUT_SECONDS.x, CUT_SECONDS.y)


func _view_place(here: Vector3) -> Vector3:
	if _view.is_empty():
		return here + Vector3.INF
	if _view.has("spot"):
		return _view["spot"]
	return here + (_view["offset"] as Vector3).rotated(Vector3.UP, _view.get("orbit", 0.0) * _view["age"])


func sees(from: Vector3, to: Vector3) -> bool:
	if not from.is_finite():
		return false
	from.y = maxf(from.y, _ground(from) + 0.55)
	# Hügel zwischen Kamera und Figur?
	for i in range(1, 6):
		var point := from.lerp(to, i / 6.0)
		if point.y < _ground(point) + 0.15:
			return false
	var ray := PhysicsRayQueryParameters3D.create(from, to)
	ray.exclude = [region.player.get_rid()]
	return region.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func _ground(at: Vector3) -> float:
	return -INF if region.underground else region.terrain.top_at(at.x, at.z)


func _show_camera() -> void:
	if not camera.current:
		camera.make_current()


func _hide_camera() -> void:
	region.focus = Vector3.INF
	region.camera_rig.camera.make_current()


func _narrate(text: String, seconds: float) -> void:
	_narration.text = text
	if _text_fade:
		_text_fade.kill()
	_text_fade = create_tween()
	_text_fade.tween_property(_narration, "modulate:a", 1.0, 0.9).set_delay(0.6)
	_text_fade.tween_interval(maxf(0.1, seconds - 2.6))
	_text_fade.tween_property(_narration, "modulate:a", 0.0, 0.7)


func _letter(label: Label, font: Font, font_size: int, color: Color, height: float) -> void:
	label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.42))
	label.add_theme_constant_override("shadow_offset_x", 0)
	label.add_theme_constant_override("shadow_offset_y", 2)
	label.add_theme_constant_override("shadow_outline_size", 5)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.anchor_right = 1.0
	label.anchor_top = height
	label.anchor_bottom = height
	label.modulate.a = 0.0
	add_child(label)


func _apply_look() -> void:
	_film.visible = Settings.film
