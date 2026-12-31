class_name SavesWindow
extends GameWindow
## Speicherplätze: laden, neu beginnen, als Datei sichern und zurückholen.

signal chosen(slot: int, fresh: bool)

var _confirm := {}
var _upload: JavaScriptObject
var _notice := ""


func _init() -> void:
	super("Spielstände", 820.0)
	_refresh()


func _refresh() -> void:
	clear()
	for slot in range(1, SaveManager.SLOTS + 1):
		var summary := SaveManager.summary(slot)
		var buttons := []
		if summary:
			buttons.append(button("Laden", func() -> void: chosen.emit(slot, false)))
			buttons.append(button("Wirklich neu?" if _confirm.get(slot) == "new" else "Neu", _ask.bind(slot, "new")))
			buttons.append(button("Wirklich löschen?" if _confirm.get(slot) == "delete" else "Löschen", _ask.bind(slot, "delete")))
			if OS.has_feature("web"):
				buttons.append(button("Datei sichern", _download.bind(slot)))
		else:
			buttons.append(button("Neues Spiel", func() -> void: chosen.emit(slot, true)))
			if OS.has_feature("web"):
				buttons.append(button("Datei laden", _pick_file.bind(slot)))
		add_row("Platz %d" % slot, summary if summary else "leer", buttons)
	content.add_child(text_line(_notice if _notice else (
		"Der Browser kann gespeicherte Spiele löschen, etwa beim Aufräumen. Mit „Datei sichern“ gehst du auf Nummer sicher."), 16, true))


## Löschen und Überschreiben erst nach dem zweiten Klick.
func _ask(slot: int, what: String) -> void:
	if _confirm.get(slot) != what:
		_confirm = {slot: what}
	elif what == "delete":
		SaveManager.delete(slot)
		_confirm = {}
	else:
		chosen.emit(slot, true)
		return
	_refresh()


func _download(slot: int) -> void:
	var state := SaveManager.read(slot)
	if state:
		JavaScriptBridge.download_buffer(
			JSON.stringify(state.to_dictionary()).to_utf8_buffer(), "klondike-platz-%d.json" % slot, "application/json")


func _pick_file(slot: int) -> void:
	_upload = JavaScriptBridge.create_callback(func(arguments: Array) -> void:
		var text := str(arguments[0])
		if SaveManager.parse(text) and SaveManager.write(slot, text):
			_notice = "Spielstand geladen."
		else:
			_notice = "Diese Datei ist kein brauchbarer Spielstand."
		_refresh())
	JavaScriptBridge.get_interface("window").set("klondikeUpload", _upload)
	JavaScriptBridge.eval("""
		var input = document.createElement('input');
		input.type = 'file';
		input.accept = '.json,application/json';
		input.onchange = function () {
			if (input.files.length && input.files[0].size < 2000000) {
				input.files[0].text().then(function (text) { window.klondikeUpload(text); });
			}
		};
		input.click();""", true)
