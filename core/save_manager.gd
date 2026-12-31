extends Node
## Autoload "SaveManager": drei Speicherplätze mit Sicherungskopie, dazu Export und Import als Text.

signal saved

const SLOTS := 3
const FOLDER := "user://saves"

var folder := FOLDER
var slot := 1
var state: GameState


func start_new(new_slot: int) -> void:
	slot = new_slot
	state = GameState.fresh(randi() & 0x7fffffff)


func open(from_slot: int) -> bool:
	var loaded := read(from_slot)
	if loaded == null:
		return false
	slot = from_slot
	state = loaded
	return true


## Liest einen Platz. Ist die Datei beschädigt, hilft die Sicherungskopie.
func read(from_slot: int) -> GameState:
	for path: String in [_path(from_slot), _path(from_slot) + ".bak"]:
		if FileAccess.file_exists(path):
			var loaded := parse(FileAccess.get_file_as_string(path))
			if loaded:
				return loaded
	return null


func save() -> bool:
	if state == null:
		return false
	return write(slot, JSON.stringify(state.to_dictionary()))


func write(to_slot: int, text: String) -> bool:
	DirAccess.make_dir_recursive_absolute(folder)
	var path := _path(to_slot)
	var file := FileAccess.open(path + ".new", FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(text)
	file.close()
	if FileAccess.get_file_as_string(path + ".new") != text:
		return false
	if FileAccess.file_exists(path) and parse(FileAccess.get_file_as_string(path)):
		DirAccess.copy_absolute(path, path + ".bak")
	var done := DirAccess.rename_absolute(path + ".new", path) == OK
	if done:
		saved.emit()
	return done


func delete(which: int) -> void:
	for path: String in [_path(which), _path(which) + ".bak"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)


static func parse(text: String) -> GameState:
	var json := JSON.new()
	return GameState.from_dictionary(json.data) if json.parse(text) == OK else null


## Kurze Beschreibung für das Startbild, leer bei freiem Platz.
func summary(which: int) -> String:
	var found := read(which)
	if found == null:
		return ""
	return "%s · %s · %s Gold · %d Min." % [
		found.player_name, Market.money(found.cents), Market.weight(found.gold), int(found.played / 60.0)]


func _path(which: int) -> String:
	return folder.path_join("slot%d.json" % which)
