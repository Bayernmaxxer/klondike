class_name Outfit
extends RefCounted
## Zieht ein Figurenmodell an. Das Aussehen ist ein einfaches Wörterbuch mit Farben als Text, damit es in JSON passt:
## hair, beard (0 bis 1), head ("hat", "cap", "none"), hat, shirt, vest, trousers, dress, coat, scarf
## sowie die Schalter wear_coat, wear_scarf und mittens.

const DEFAULT := {
	"hair": "3b2a1d", "beard": 0.45, "head": "hat", "hat": "4d4035", "shirt": "ccc4b3", "vest": "7d6a58",
	"trousers": "7f8894", "dress": "7f8894", "coat": "7a6650", "scarf": "6b2f2a",
	"wear_coat": false, "wear_scarf": false, "mittens": false,
}
const TEXTURES := {
	"Shirt": "shirt", "Vest": "cloth", "Trousers": "denim", "Boots": "leather", "Coat": "cloth", "CoatTail": "cloth",
	"Dress": "denim", "Scarf": "cloth", "Cap": "cloth", "Hat": "cloth", "Buttons": "leather",
}
const COLOR_KEYS := {
	"Shirt": "shirt", "Vest": "vest", "Trousers": "trousers", "Coat": "coat", "CoatTail": "coat", "Dress": "dress",
	"Scarf": "scarf", "Hat": "hat", "Cap": "hat", "Hair": "hair", "Bun": "hair",
}

static var _shared := {}


static func dress(model: Node, look: Dictionary) -> void:
	var full := DEFAULT.duplicate()
	full.merge(look, true)
	var coat: bool = full["wear_coat"]
	for part: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		var name := String(part.name)
		match name:
			"Coat", "CoatTail", "Buttons":
				part.visible = coat
			"Vest", "Shirt":
				part.visible = not coat
			"Scarf":
				part.visible = full["wear_scarf"]
			"Hat":
				part.visible = full["head"] == "hat"
			"Cap":
				part.visible = full["head"] == "cap"
		part.set_surface_override_material(0, _material(name, full))


static func _material(part: String, look: Dictionary) -> Material:
	var color := Color(str(look[COLOR_KEYS[part]])) if COLOR_KEYS.has(part) else Color.WHITE
	var is_skin: bool = part == "Face" or part == "Hands" and not look["mittens"]
	var key := "%s %s" % [part, color.to_html(false)]
	if is_skin:
		key = "Skin %s %.2f" % [look["hair"], look["beard"]]
	elif part == "Hands":
		key = "Mittens"
	if _shared.has(key):
		return _shared[key]
	var made: Material
	if is_skin:
		made = ShaderMaterial.new()
		made.shader = preload("res://actors/player/skin.gdshader")
		made.set_shader_parameter("beard_color", Color(str(look["hair"])).darkened(0.15))
		made.set_shader_parameter("beard", float(look["beard"]))
		made.set_shader_parameter("detail", preload("res://assets/player/cloth.jpg"))
	else:
		var cloth := StandardMaterial3D.new()
		cloth.cull_mode = BaseMaterial3D.CULL_DISABLED
		cloth.roughness = 0.9
		if part == "Eyes":
			cloth.vertex_color_use_as_albedo = true
			cloth.roughness = 0.25
			cloth.cull_mode = BaseMaterial3D.CULL_BACK
		else:
			var file: String = "leather" if part == "Hands" else TEXTURES.get(part, "")
			if file:
				cloth.albedo_texture = load("res://assets/player/%s.jpg" % file)
			cloth.albedo_color = Color(0.75, 0.6, 0.45) if part == "Hands" else color
		made = cloth
	_shared[key] = made
	return made
