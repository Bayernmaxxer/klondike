class_name Props
extends RefCounted
## Stellt Modelle aus assets/props bereit und gibt ihnen Material. Materialnamen vergibt tools/blender/make_props.py.

const FOLDER := "res://assets/props/"

static var _materials := {}
static var _glass: StandardMaterial3D


static func spawn(name: String, parent: Node3D, place := Vector3.ZERO, turn := 0.0) -> Node3D:
	var node: Node3D = (load(FOLDER + name + ".glb") as PackedScene).instantiate()
	node.position = place
	node.rotation.y = turn
	parent.add_child(node)
	for part: MeshInstance3D in meshes(node):
		for surface in part.mesh.get_surface_count():
			var source := part.mesh.surface_get_material(surface)
			part.set_surface_override_material(surface, material(source.resource_name if source else "Wood"))
		if name in ["trading_post"] or part.get_aabb().size.length() > 6.0:
			part.visibility_range_end = 900.0
		else:
			part.visibility_range_end = 90.0
	return node


static func meshes(node: Node) -> Array[MeshInstance3D]:
	var result: Array[MeshInstance3D] = []
	for part: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		result.append(part)
	return result


## Unsichtbarer Quader zum Anstoßen.
static func block(parent: Node3D, center: Vector3, size: Vector3, turn := Vector3.ZERO) -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	body.position = center
	body.rotation = turn
	parent.add_child(body)


## Fenster leuchten abends (0 bis 1).
static func set_window_glow(amount: float) -> void:
	(material("Glass") as StandardMaterial3D).emission_energy_multiplier = amount * 1.6


static func material(name: String) -> Material:
	if _materials.has(name):
		return _materials[name]
	var made: Material
	if name == "Snow":
		made = ShaderMaterial.new()
		made.shader = preload("res://world/props/snow_cap.gdshader")
		made.set_shader_parameter("detail_n", preload("res://assets/nature/snow_n.png"))
	elif name == "Glass":
		made = StandardMaterial3D.new()
		made.albedo_color = Color(0.05, 0.06, 0.07)
		made.roughness = 0.12
		made.metallic_specular = 0.7
		made.emission_enabled = true
		made.emission = Color(1.0, 0.62, 0.28)
		made.emission_energy_multiplier = 0.0
	else:
		made = ShaderMaterial.new()
		made.shader = preload("res://world/props/prop.gdshader")
		var file := name.trim_prefix("Tex_").to_lower()
		match name:
			"Canvas":
				made.set_shader_parameter("albedo", preload("res://assets/player/shirt.jpg"))
				made.set_shader_parameter("tint", Color(0.78, 0.72, 0.60))
			"Paint":
				made.set_shader_parameter("albedo", load(FOLDER + "grey.jpg"))
				made.set_shader_parameter("tint", Color(0.42, 0.24, 0.17))
			"Rope":
				made.set_shader_parameter("albedo", load(FOLDER + "wood.jpg"))
				made.set_shader_parameter("tint", Color(0.9, 0.75, 0.5))
			_:
				made.set_shader_parameter("albedo", load(FOLDER + file + ".jpg"))
		if name == "Metal":
			made.set_shader_parameter("metallic", 0.45)
			made.set_shader_parameter("roughness", 0.55)
			made.set_shader_parameter("snow_share", 0.4)
	_materials[name] = made
	return made
