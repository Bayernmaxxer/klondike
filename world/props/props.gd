class_name Props
extends RefCounted
## Stellt Modelle aus assets/props bereit und gibt ihnen Material. Materialnamen vergibt tools/blender/make_props.py.

const FOLDER := "res://assets/props/"

static var _materials := {}
static var _glass: StandardMaterial3D


static func spawn(name: String, parent: Node3D, place := Vector3.ZERO, turn := 0.0, paint := "") -> Node3D:
	var node: Node3D = (load(FOLDER + name + ".glb") as PackedScene).instantiate()
	node.position = place
	node.rotation.y = turn
	parent.add_child(node)
	for part: MeshInstance3D in meshes(node):
		for surface in part.mesh.get_surface_count():
			var source := part.mesh.surface_get_material(surface)
			var kind: String = source.resource_name if source else "Wood"
			part.set_surface_override_material(surface, material("Paint#" + paint if kind == "Paint" and paint else kind))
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


## Fasst alle Teile unter `root` je Material und Abschnitt (Breite in x) zusammen: viel weniger Zeichenaufrufe.
static func merge(root: Node3D, section: float) -> void:
	var tools := {}
	var parts := meshes(root)
	for part in parts:
		var place := root.global_transform.affine_inverse() * part.global_transform
		var zone := floori(place.origin.x / section)
		for surface in part.mesh.get_surface_count():
			var paint := part.get_surface_override_material(surface)
			var key := [paint, zone]
			if not tools.has(key):
				tools[key] = SurfaceTool.new()
				tools[key].begin(Mesh.PRIMITIVE_TRIANGLES)
			(tools[key] as SurfaceTool).append_from(part.mesh, surface, place)
	for key: Array in tools:
		var whole := MeshInstance3D.new()
		whole.mesh = (tools[key] as SurfaceTool).commit()
		whole.material_override = key[0]
		whole.visibility_range_end = 900.0
		if key[0] == material("Glass") or key[0] == material("Sign"):
			whole.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(whole)
	for part in parts:
		part.queue_free()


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
	elif name == "Embers":
		made = StandardMaterial3D.new()
		made.albedo_color = Color(0.08, 0.05, 0.04)
		made.emission_enabled = true
		made.emission = Color(1.0, 0.32, 0.06)
		made.emission_energy_multiplier = 1.4
	else:
		made = ShaderMaterial.new()
		made.shader = preload("res://world/props/prop.gdshader")
		var file := name.trim_prefix("Tex_").to_lower()
		match name.get_slice("#", 0):
			"Canvas":
				made.set_shader_parameter("albedo", preload("res://assets/player/shirt.jpg"))
				made.set_shader_parameter("tint", Color(0.78, 0.72, 0.60))
			"Paint":
				made.set_shader_parameter("albedo", load(FOLDER + "grey.jpg"))
				made.set_shader_parameter("tint", Color(name.get_slice("#", 1)) if name.contains("#") else Color(0.42, 0.24, 0.17))
			"Trim":
				made.set_shader_parameter("albedo", load(FOLDER + "grey.jpg"))
				made.set_shader_parameter("tint", Color(1.0, 0.95, 0.85))
			"Sign":
				made.set_shader_parameter("albedo", load(FOLDER + "grey.jpg"))
				made.set_shader_parameter("tint", Color(0.16, 0.13, 0.11))
			"Dark":
				made.set_shader_parameter("albedo", load(FOLDER + "grey.jpg"))
				made.set_shader_parameter("tint", Color(0.02, 0.02, 0.02))
				made.set_shader_parameter("snow_share", 0.0)
			"Quartz":
				made.set_shader_parameter("albedo", preload("res://assets/player/shirt.jpg"))
				made.set_shader_parameter("tint", Color(1.0, 0.98, 0.95))
				made.set_shader_parameter("roughness", 0.25)
				made.set_shader_parameter("snow_share", 0.0)
			"Nugget":
				made.set_shader_parameter("albedo", preload("res://assets/player/shirt.jpg"))
				made.set_shader_parameter("tint", Color(1.0, 0.72, 0.22))
				made.set_shader_parameter("roughness", 0.3)
				made.set_shader_parameter("metallic", 0.55)
				made.set_shader_parameter("snow_share", 0.0)
			"White":
				made.set_shader_parameter("albedo", load(FOLDER + "grey.jpg"))
				made.set_shader_parameter("tint", Color(2.3, 2.2, 2.05))
			"Cloth":
				made.set_shader_parameter("tint", Color(name.get_slice("#", 1)) * 1.25)
				made.set_shader_parameter("albedo", preload("res://assets/player/shirt.jpg"))
				made.set_shader_parameter("snow_share", 0.0)
			"Birch":
				made.set_shader_parameter("albedo", preload("res://assets/player/shirt.jpg"))
				made.set_shader_parameter("tint", Color(0.66, 0.47, 0.30))
				made.set_shader_parameter("snow_share", 0.0)
			"Bone":
				made.set_shader_parameter("albedo", preload("res://assets/player/shirt.jpg"))
				made.set_shader_parameter("tint", Color(0.86, 0.76, 0.58))
				made.set_shader_parameter("roughness", 0.55)
				made.set_shader_parameter("snow_share", 0.5)
			"Char":
				made.set_shader_parameter("albedo", load(FOLDER + "bark.jpg"))
				made.set_shader_parameter("tint", Color(0.50, 0.47, 0.46))
				made.set_shader_parameter("snow_share", 0.6)
			"Leather":
				made.set_shader_parameter("albedo", preload("res://assets/player/leather.jpg"))
			"Stone":
				made.set_shader_parameter("albedo", load(FOLDER + "stone.jpg"))
				made.set_shader_parameter("tint", Color(0.62, 0.76, 0.92))
			"Dirt":
				made.set_shader_parameter("albedo", load(FOLDER + "bark.jpg"))
				made.set_shader_parameter("tint", Color(0.52, 0.51, 0.46))
			"Driftwood":
				made.set_shader_parameter("albedo", load(FOLDER + "wood.jpg"))
				made.set_shader_parameter("tint", Color(0.95, 0.97, 1.0))
			"Hide":
				made.set_shader_parameter("albedo", preload("res://assets/player/shirt.jpg"))
				made.set_shader_parameter("tint", Color(0.50, 0.41, 0.29))
			"Hull":
				made.set_shader_parameter("albedo", load(FOLDER + "grey.jpg"))
				made.set_shader_parameter("tint", Color(0.34, 0.34, 0.36))
				made.set_shader_parameter("snow_share", 0.5)
			"Tar":
				made.set_shader_parameter("albedo", load(FOLDER + "wood.jpg"))
				made.set_shader_parameter("tint", Color(0.16, 0.14, 0.12))
				made.set_shader_parameter("snow_share", 0.35)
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
