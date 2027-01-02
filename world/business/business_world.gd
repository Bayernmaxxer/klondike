class_name BusinessWorld
extends Node3D
## Die Weststraße von Dawson: Schilder und Rauch der eigenen Geschäfte, das Denkmal und das Feuerwerk.

signal message(text: String)
signal bought
signal books_requested(id: String)
signal progress_worth_saving
signal burst(distance: float)

const STATUE := Vector2(52.5, 742.0)
const ROCKETS := 26
const SKY := Vector3(-15.0, 34.0, 742.0)

## Rest des Feuerwerks, in Raketen.
var rockets := 0

var _region: CreekRegion
var _state: GameState
var _interiors: Interiors
var _signs := {}
var _statue: Node3D
var _next := 0.0
var _flash := OmniLight3D.new()


func setup(region: CreekRegion, state: GameState, interiors: Interiors) -> void:
	_region = region
	_state = state
	_interiors = interiors
	var town := region.town
	for id: String in Business.data():
		var info: Dictionary = Business.data()[id]
		var building: String = info["building"]
		_signs[id] = {"name": town.add_sign(building, info["sign"]), "sale": _sale_post(town, building, info)}
		town.add_room(building, _options.bind(id))
	_flash.omni_range = 160.0
	_flash.light_energy = 0.0
	_flash.position = SKY
	add_child(_flash)
	refresh()


## Passt Schilder, Rauch und Denkmal dem Besitz an.
func refresh() -> void:
	for id: String in _signs:
		var mine := _state.business.at(id).owned
		(_signs[id]["name"] as Node3D).visible = mine
		(_signs[id]["sale"] as Node3D).visible = not mine
		if mine and not _signs[id].has("smoke"):
			_signs[id]["smoke"] = _region.town.add_smoke(Business.data()[id]["building"])
	if Luxury.has(_state, "statue") and _statue == null:
		_build_statue()


func buy(id: String) -> void:
	if not _state.business.buy(id, _state):
		return
	refresh()
	bought.emit()
	message.emit("%s gehört jetzt dir! Ein Angestellter und ein volles Lager sind dabei. Stell mehr Leute ein, damit niemand umsonst wartet." % Business.data()[id]["name"])
	progress_worth_saving.emit()


func light_fireworks() -> void:
	rockets += ROCKETS


func _options(id: String) -> Array[Dictionary]:
	var info: Dictionary = Business.data()[id]
	var town := _region.town
	var building: String = info["building"]
	var go := _interiors.pass_through.bind("biz/" + id, town.exit_of(building), town.building(building).global_rotation.y)
	if _state.business.at(id).owned:
		return [{"text": "Hineingehen", "call": go}, {"text": "Geschäft führen", "call": func() -> void: books_requested.emit(id)}]
	var cents := int(info["cents"])
	var can := _state.cents >= cents
	return [{"text": "%s eröffnen (%s)" % [info["name"], Market.money(cents)], "call": buy.bind(id), "enabled": can,
		"note": info["text"] if can else "%s Dir fehlen noch %s." % [info["text"], Market.money(cents - _state.cents)]},
		{"text": "Erst einmal ansehen", "call": go}]


func _sale_post(town: Town, building: String, info: Dictionary) -> Node3D:
	var node := Node3D.new()
	add_child(node)
	var place := town.exit_of(building) + town.building(building).global_basis.x * 2.1
	node.global_position = Vector3(place.x, town.floor_at(place), place.z)
	node.global_rotation.y = town.building(building).global_rotation.y
	Props.spawn("claim_post", node)
	var label := Label3D.new()
	label.text = "LEER STEHEND\n%s, %s" % [info["name"], Market.money(info["cents"])]
	label.font_size = 52
	label.pixel_size = 0.0036
	label.modulate = Color(0.95, 0.88, 0.70)
	label.outline_size = 12
	label.position = Vector3(0, 1.95, 0)
	label.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	label.visibility_range_end = 45.0
	node.add_child(label)
	return node


## Die Figur selbst, in Gold und etwas größer als in Wirklichkeit.
func _build_statue() -> void:
	_statue = Node3D.new()
	add_child(_statue)
	_statue.position = Vector3(STATUE.x, _region.data.height_at(STATUE.x, STATUE.y), STATUE.y)
	_statue.rotation.y = PI / 2.0
	Furniture.box(_statue, Vector3(0, 0.15, 0), Vector3(2.6, 0.5, 2.6), "Stone")
	Furniture.box(_statue, Vector3(0, 1.0, 0), Vector3(1.5, 1.5, 1.5), "Stone")
	Furniture.box(_statue, Vector3(0, 1.8, 0), Vector3(1.8, 0.16, 1.8), "White")
	Furniture.box(_statue, Vector3(0, 1.05, 0.76), Vector3(1.2, 0.5, 0.04), "Nugget")
	Props.block(_statue, Vector3(0, 1.0, 0), Vector3(2.5, 2.4, 2.5))
	var label := Label3D.new()
	label.text = "%s\nkam mit zwei Dollar" % _state.player_name.to_upper()
	label.font_size = 40
	label.pixel_size = 0.0028
	label.modulate = Color(0.16, 0.10, 0.03)
	label.outline_size = 0
	label.position = Vector3(0, 1.05, 0.785)
	label.visibility_range_end = 40.0
	_statue.add_child(label)
	var model := PlayerModel.new()
	model.look = _state.look.merged({"wear_coat": true, "head": "hat"}, true)
	_statue.add_child(model)
	model.position.y = 1.88
	model.scale = Vector3.ONE * 1.5
	model.set_pose("stand")
	for i in 40:
		model.advance(0.0, 0.05)
	for part: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		part.set_surface_override_material(0, Props.material("Nugget"))
	model.process_mode = Node.PROCESS_MODE_DISABLED


func _process(delta: float) -> void:
	if _state == null:
		return
	_flash.light_energy = move_toward(_flash.light_energy, 0.0, delta * 5.0)
	# Gezündet wird erst, wenn die Figur es auch sehen kann.
	if rockets <= 0 or _region.underground:
		return
	_next -= delta
	if _next > 0.0:
		return
	_next = randf_range(0.35, 1.3)
	rockets -= 1
	_launch(SKY + Vector3(randf_range(-38, 38), randf_range(-9, 14), randf_range(-26, 26)))


func _launch(at: Vector3) -> void:
	var color: Color = [Color(1.0, 0.75, 0.25), Color(1.0, 0.32, 0.22), Color(0.45, 0.75, 1.0), Color(0.5, 1.0, 0.55), Color(1.0, 0.95, 0.85)].pick_random()
	var sparks := CPUParticles3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * 1.5
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.vertex_color_use_as_albedo = true
	material.disable_fog = true
	material.albedo_texture = Snow.soft_dot()
	quad.material = material
	sparks.mesh = quad
	sparks.amount = 90
	sparks.lifetime = 2.2
	sparks.one_shot = true
	sparks.explosiveness = 0.97
	sparks.spread = 180.0
	sparks.initial_velocity_min = 13.0
	sparks.initial_velocity_max = 21.0
	sparks.damping_min = 4.0
	sparks.damping_max = 6.0
	sparks.gravity = Vector3(0, -3.0, 0)
	var fade := Gradient.new()
	fade.set_color(0, color)
	fade.set_color(1, Color(color * 0.6, 0.0))
	sparks.color_ramp = fade
	sparks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sparks)
	sparks.position = at
	sparks.emitting = true
	sparks.finished.connect(sparks.queue_free)
	_flash.position = at
	_flash.light_color = color
	_flash.light_energy = 2.6
	burst.emit(at.distance_to(_region.player.global_position))
