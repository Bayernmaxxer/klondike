class_name RegionStore
extends RefCounted
## Kennt alle Regionen. Im Browser liegen große Landschaftsdaten nicht im Startpaket, sondern werden bei der ersten
## Reise geholt und im Spielspeicher abgelegt. Am PC und in Tests liegen sie im Projekt.

const HOME := "klondike"
const FILE := "res://data/regions/regions.json"
const CACHE := "user://regions"

static var _data := {}
## Nur für Tests: lädt von dieser Adresse, statt die Dateien im Projekt zu nehmen.
static var test_address := ""


static func data() -> Dictionary:
	if _data.is_empty():
		_data = JSON.parse_string(FileAccess.get_file_as_string(FILE))
	return _data


static func info(id: String) -> Dictionary:
	return data()[id]


## Ordner mit den Landschaftsdaten.
static func folder(id: String) -> String:
	var inside: String = info(id)["data"]
	if test_address.is_empty() and FileAccess.file_exists(inside.path_join("height.z")):
		return inside
	return CACHE.path_join("%s-%s" % [id, _notes(id).get("stamp", "")])


static func is_ready(id: String) -> bool:
	var place := folder(id)
	if place.begins_with("res://"):
		return true
	var files: Dictionary = _notes(id)["files"]
	return files.keys().all(func(name: String) -> bool: return _size(place.path_join(name)) == int(files[name]))


## Holt fehlende Dateien. `progress` bekommt Werte von 0 bis 1. Falsch, wenn etwas nicht ankam.
static func fetch(id: String, parent: Node, progress: Callable) -> bool:
	var notes := _notes(id)
	var files: Dictionary = notes["files"]
	var place := folder(id)
	_clear_old(id, place)
	DirAccess.make_dir_recursive_absolute(place)
	var total := 0.0
	var loaded := {}
	var failed := [false]
	# Alle Dateien gleichzeitig. Was vom letzten Versuch schon da ist, bleibt.
	for name: String in files:
		total += files[name]
		var path := place.path_join(name)
		if _size(path) == int(files[name]):
			loaded[name] = float(files[name])
			continue
		var request := HTTPRequest.new()
		request.accept_gzip = false
		request.timeout = 120.0
		# Je Bild wird ein Stück gelesen. Große Stücke, damit es auch bei wenigen Bildern pro Sekunde schnell geht.
		request.download_chunk_size = 1 << 20
		parent.add_child(request)
		loaded[name] = request
		request.request_completed.connect(func(outcome: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
			var is_good := outcome == HTTPRequest.RESULT_SUCCESS and code == 200 and body.size() == int(files[name])
			var out := FileAccess.open(path, FileAccess.WRITE) if is_good else null
			if out:
				out.store_buffer(body)
				out.close()
				loaded[name] = float(files[name])
			else:
				loaded[name] = 0.0
				failed[0] = true
			request.queue_free())
		if request.request("%s/%s/%s?v=%s" % [_address(), id, name, notes["stamp"]]) != OK:
			loaded[name] = 0.0
			failed[0] = true
			request.queue_free()
	while true:
		var done := 0.0
		var is_busy := false
		for name: String in loaded:
			if loaded[name] is HTTPRequest:
				is_busy = true
				done += (loaded[name] as HTTPRequest).get_downloaded_bytes()
			else:
				done += loaded[name]
		progress.call(minf(done / total, 1.0))
		if not is_busy:
			break
		await parent.get_tree().process_frame
	return not failed[0] and is_ready(id)


static func _address() -> String:
	if not test_address.is_empty():
		return test_address
	return str(JavaScriptBridge.eval("new URL('regions', document.baseURI).href"))


static func _notes(id: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string((info(id)["data"] as String).path_join("region.json")))


static func _size(path: String) -> int:
	var file := FileAccess.open(path, FileAccess.READ)
	return file.get_length() if file else -1


## Räumt Landschaftsdaten früherer Spielversionen weg.
static func _clear_old(id: String, keep: String) -> void:
	for name in DirAccess.get_directories_at(CACHE) if DirAccess.dir_exists_absolute(CACHE) else PackedStringArray():
		var place := CACHE.path_join(name)
		if name.begins_with(id + "-") and place != keep:
			for file in DirAccess.get_files_at(place):
				DirAccess.remove_absolute(place.path_join(file))
			DirAccess.remove_absolute(place)
