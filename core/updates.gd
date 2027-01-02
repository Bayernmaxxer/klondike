extends CanvasLayer
## Autoload "Updates": sagt im Spiel Bescheid, wenn eine neue Version online ist, und lädt sie auf Tastendruck.
## Nach einem Update zeigt es einmal, was neu ist.

const NEWS := "res://data/news.json"
const CHECK_SECONDS := 300.0
const SHOW_SECONDS := 30.0
const KEY := KEY_U

## Neuere Version, die online steht. Leer = keine gefunden.
var found := ""
## Adresse der Versionsdatei. Leer = nicht suchen, zum Beispiel am PC.
var address := ""

var _panel := PanelContainer.new()
var _title := Label.new()
var _text := Label.new()
var _request := HTTPRequest.new()
var _left := 0.0
var _is_loading := false


func _ready() -> void:
	layer = 90
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	add_child(_request)
	# Der Browser entpackt die Antwort selbst. Ein zweites Entpacken schlägt fehl, und die Meldung käme nie.
	_request.accept_gzip = not OS.has_feature("web")
	_request.timeout = 20.0
	_request.request_completed.connect(_answered)
	if OS.has_feature("web"):
		address = str(JavaScriptBridge.eval("new URL('version.json', document.baseURI).href"))
		_announce_news()
	var timer := Timer.new()
	timer.wait_time = CHECK_SECONDS
	timer.timeout.connect(check)
	add_child(timer)
	timer.start()
	check()


func check() -> void:
	if not address.is_empty() and not _is_loading and _request.get_http_client_status() == HTTPClient.STATUS_DISCONNECTED:
		# Der Zusatz verhindert, dass der Browser eine alte Antwort aus dem Zwischenspeicher nimmt.
		_request.request("%s?t=%d" % [address, int(Time.get_unix_time_from_system())])


static func current() -> String:
	return ProjectSettings.get_setting("application/config/version")


static func is_newer(version: String, than: String) -> bool:
	var a := version.split(".")
	var b := than.split(".")
	for i in 3:
		var one := int(a[i]) if i < a.size() else 0
		var two := int(b[i]) if i < b.size() else 0
		if one != two:
			return one > two
	return false


func _answered(_result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if code != 200:
		return
	var news: Variant = JSON.parse_string(body.get_string_from_utf8())
	if news is Dictionary:
		offer(str(news.get("version", "")), str(news.get("text", "")))


## Zeigt jede neue Version einmal. Die Taste gilt danach weiter.
func offer(version: String, text: String) -> void:
	if version == found or not is_newer(version, current()):
		return
	found = version
	_show("Neue Version %s ist da!" % version, "%s\n\nMit U speichern und neu laden. Die Taste geht auch später noch." % text)


func _announce_news() -> void:
	if Settings.seen_version == current():
		return
	if not Settings.is_first_start:
		var news: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(NEWS))
		_show("Neu in Version %s" % current(), news["text"])
	Settings.seen_version = current()
	Settings.save()


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key and key.pressed and not key.echo and key.physical_keycode == KEY and not found.is_empty():
		get_viewport().set_input_as_handled()
		_load_new_version()


func _load_new_version() -> void:
	if _is_loading:
		return
	_is_loading = true
	var game := get_tree().current_scene as Game
	if game and game.region and game.region.is_built:
		game.save()
	_show("Neue Version wird geladen …", "Dein Spielstand ist gespeichert. Die Seite lädt gleich von selbst neu.")
	_left = INF
	# Der Spielstand braucht einen Moment, bis er im Browser liegt. Danach alle Dateien frisch holen, sonst
	# startet der Browser bis zu zehn Minuten lang noch einmal die alte Version.
	await get_tree().create_timer(2.0).timeout
	if OS.has_feature("web"):
		JavaScriptBridge.eval("""Promise.all(['./', 'index.js', 'index.wasm', 'index.pck'].map(
			(f) => fetch(f, {cache: 'reload'}).then((r) => r.arrayBuffer()))).finally(() => location.reload())""")


func _build() -> void:
	var look := StyleBoxFlat.new()
	look.bg_color = Color(0.09, 0.08, 0.07, 0.93)
	look.border_color = Color(0.86, 0.66, 0.34)
	look.border_width_left = 4
	look.set_corner_radius_all(4)
	look.set_content_margin_all(16)
	_panel.add_theme_stylebox_override("panel", look)
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	_panel.offset_right = -20
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(box)
	_title.add_theme_font_size_override("font_size", 21)
	_title.add_theme_color_override("font_color", Color(0.95, 0.78, 0.47))
	_text.add_theme_font_size_override("font_size", 16)
	_text.add_theme_color_override("font_color", Color(0.93, 0.90, 0.84))
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.custom_minimum_size.x = 330
	box.add_child(_title)
	box.add_child(_text)
	add_child(_panel)
	_panel.hide()


func _show(title: String, text: String) -> void:
	_title.text = title
	_text.text = text
	_left = SHOW_SECONDS
	_panel.reset_size()
	_panel.show()


func _process(delta: float) -> void:
	if _panel.visible:
		_left -= delta
		if _left <= 0.0:
			_panel.hide()
