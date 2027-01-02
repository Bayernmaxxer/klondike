class_name RegionData
extends RefCounted
## Fertig berechnete Landschaft einer Region, erzeugt von tools/world/make_region.py.

const PLAY_RADIUS := 1000.0
const HALF := 1024.0
const CELL := 2.0
const SIDE := 1025
const FAR_CELL := 32.0
const FAR_SIDE := 513
const SNOW_MAX := 0.6
const DEPTH_MAX := 2.55
## Werte pro Baum und Fels: x, y, z, Größe, Drehung, Art.
const STRIDE := 6

var height: HeightField
var far: HeightField
var trees: PackedFloat32Array
## So viele Bäume (am Anfang der Liste) stehen im begehbaren Gebiet.
var inner_trees: int
var rocks: PackedFloat32Array
var places: Array
var waters: Array
## Schollen auf den Pressrücken, nur im hohen Norden: x, z, Größe, Drehung, Neigung.
var ice: Array
## Texturen für die Shader, siehe world/terrain/region.gdshaderinc.
var textures := {}

var _ground: PackedByteArray
var _relief: PackedByteArray


## `notes` ist der Ordner mit region.json. Nachgeladene Regionen haben sie im Spielpaket und den Rest daneben.
static func load_from(folder: String, notes := "") -> RegionData:
	if notes.is_empty():
		notes = folder
	var data := RegionData.new()
	var raw_height := _read(folder.path_join("height.z"), SIDE * SIDE * 4)
	var raw_far := _read(folder.path_join("far_height.z"), FAR_SIDE * FAR_SIDE * 4)
	data._ground = _read(folder.path_join("ground.z"), SIDE * SIDE * 4)
	data._relief = _read(folder.path_join("relief.z"), SIDE * SIDE * 4)
	for street: Dictionary in info_streets(notes):
		_tread(data._ground, street)
	var far_relief := _read(folder.path_join("far_relief.z"), FAR_SIDE * FAR_SIDE * 4)
	data.height = HeightField.new(raw_height.to_float32_array(), CELL)
	data.far = HeightField.new(raw_far.to_float32_array(), FAR_CELL)
	data.trees = _read(folder.path_join("trees.z"), 1 << 24).to_float32_array()
	data.rocks = _read(folder.path_join("rocks.z"), 1 << 20).to_float32_array()
	var info: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(notes.path_join("region.json")))
	data.inner_trees = int(info["inner_trees"])
	data.places = info["places"]
	data.waters = info["waters"]
	data.ice = info.get("ice", [])
	data.textures = {
		"height_map": _texture(raw_height, SIDE, Image.FORMAT_RF, false),
		"far_height_map": _texture(raw_far, FAR_SIDE, Image.FORMAT_RF, false),
		"ground_map": _texture(data._ground, SIDE, Image.FORMAT_RGBA8, true),
		"relief_map": _texture(data._relief, SIDE, Image.FORMAT_RGBA8, true),
		"far_relief_map": _texture(far_relief, FAR_SIDE, Image.FORMAT_RGBA8, true),
	}
	return data


static func info_streets(folder: String) -> Array:
	var info: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(folder.path_join("region.json")))
	return info.get("streets", [])


## Festgetretener, schmutziger Schnee auf den Straßen der Stadt.
static func _tread(ground: PackedByteArray, street: Dictionary) -> void:
	var area := Rect2(street["x"], street["z"], street["width"], street["depth"])
	for row in range(floori((area.position.y + HALF) / CELL), ceili((area.end.y + HALF) / CELL) + 1):
		for column in range(floori((area.position.x + HALF) / CELL), ceili((area.end.x + HALF) / CELL) + 1):
			var i := _index(column, row)
			ground[i] = 0
			ground[i + 1] = 0
			ground[i + 2] = 255
			ground[i + 3] = roundi(street["snow"] / SNOW_MAX * 255.0)


func apply_to(material: ShaderMaterial) -> void:
	for key: String in textures:
		material.set_shader_parameter(key, textures[key])


func height_at(x: float, z: float) -> float:
	return height.height_at(x, z) if maxf(absf(x), absf(z)) < HALF else far.height_at(x, z)


## Bodenart: r = Kies, g = Fels, b = Erde, Rest = Gras.
func surface_at(x: float, z: float) -> Color:
	var i := _index(roundi((x + HALF) / CELL), roundi((z + HALF) / CELL))
	return Color8(_ground[i], _ground[i + 1], _ground[i + 2])


## Waldanteil, im hohen Norden stattdessen Meereis.
func forest_at(x: float, z: float) -> float:
	return _relief[_index(roundi((x + HALF) / CELL), roundi((z + HALF) / CELL)) + 2] / 255.0


## Schneetiefe im Winter in Metern.
func snow_depth_at(x: float, z: float) -> float:
	return _smooth(_ground, x, z) * SNOW_MAX


## Wassertiefe über dem Grund in Metern, 0 an Land.
func water_depth_at(x: float, z: float) -> float:
	return _smooth(_relief, x, z) * DEPTH_MAX


func place_at(x: float, z: float) -> int:
	for i in places.size():
		if Vector2(x, z).distance_to(Vector2(places[i]["x"], places[i]["z"])) < places[i]["radius"]:
			return i
	return -1


## Vierter Kanal, zwischen den Rasterpunkten geglättet.
func _smooth(bytes: PackedByteArray, x: float, z: float) -> float:
	var fx := (x + HALF) / CELL
	var fz := (z + HALF) / CELL
	var column := floori(fx)
	var row := floori(fz)
	var a := bytes[_index(column, row) + 3]
	var b := bytes[_index(column + 1, row) + 3]
	var c := bytes[_index(column, row + 1) + 3]
	var d := bytes[_index(column + 1, row + 1) + 3]
	return lerpf(lerpf(a, b, fx - column), lerpf(c, d, fx - column), fz - row) / 255.0


static func _index(column: int, row: int) -> int:
	return (clampi(row, 0, SIDE - 1) * SIDE + clampi(column, 0, SIDE - 1)) * 4


static func _read(path: String, max_size: int) -> PackedByteArray:
	var bytes := FileAccess.get_file_as_bytes(path).decompress_dynamic(max_size, FileAccess.COMPRESSION_DEFLATE)
	if bytes.is_empty():
		push_error("Landschaftsdatei fehlt oder ist beschädigt: " + path)
	return bytes


static func _texture(bytes: PackedByteArray, side: int, format: Image.Format, mipmaps: bool) -> ImageTexture:
	var image := Image.create_from_data(side, side, false, format, bytes)
	if mipmaps:
		image.generate_mipmaps()
	return ImageTexture.create_from_image(image)
