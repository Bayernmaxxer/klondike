class_name TradingPost
extends Node3D
## Handelsposten am Goldbach mit einem Händler auf der Veranda.

const SPOT := Vector2(8.0, -72.0)
const TURN := 0.35

var interactable: Interactable
var trader: PlayerModel


func build(region: CreekRegion) -> void:
	var top := -INF
	for corner: Vector2 in [Vector2(-3, -2.4), Vector2(3, -2.4), Vector2(-3, 4), Vector2(3, 4), Vector2.ZERO]:
		var spot := SPOT + corner.rotated(-TURN)
		top = maxf(top, region.data.height_at(spot.x, spot.y))
	position = Vector3(SPOT.x, top + 0.28, SPOT.y)
	rotation.y = TURN
	Props.spawn("trading_post", self)
	Props.block(self, Vector3(0, 1.4, 0), Vector3(6.5, 4.0, 5.1))
	Props.block(self, Vector3(0, -0.4, 3.35), Vector3(6.2, 1.0, 1.8))
	Props.block(self, Vector3(-1.85, 0.5, 3.2), Vector3(1.95, 1.0, 0.7))
	Props.block(self, Vector3(0, -0.36, 4.75), Vector3(1.9, 0.5, 1.4), Vector3(0.42, 0, 0))
	for x: float in [-2.95, 2.95]:
		Props.block(self, Vector3(x, 1.2, 4.1), Vector3(0.15, 2.4, 0.15))
	Props.spawn("barrel", self, Vector3(2.45, 0.11, 2.95))
	Props.block(self, Vector3(2.45, 0.55, 2.95), Vector3(0.7, 0.9, 0.7))
	Props.spawn("sack", self, Vector3(1.75, 0.11, 2.85), 0.4)
	Props.spawn("sack", self, Vector3(1.42, 0.11, 2.95), 1.9)
	Props.spawn("crate_a", self, Vector3(4.0, -0.3, 1.2), 1.4)
	Props.spawn("crate_a", self, Vector3(4.05, 0.05, 1.25), 1.7)
	Props.spawn("barrel", self, Vector3(4.05, -0.3, -0.1))
	Props.spawn("woodpile", self, Vector3(-3.9, -0.3, -0.4), PI / 2.0)
	Props.spawn("lantern", self, Vector3(-1.05, 0.97, 3.1))
	Props.spawn("shovel", self, Vector3(1.15, 0.13, 2.68)).rotation.x = -0.12
	Props.spawn("pan", self, Vector3(-2.35, 0.99, 3.2))
	var sign_text := Label3D.new()
	sign_text.text = "HANDELSPOSTEN"
	sign_text.font_size = 72
	sign_text.pixel_size = 0.0052
	sign_text.modulate = Color(0.93, 0.86, 0.68)
	sign_text.outline_size = 0
	sign_text.position = Vector3(0, 3.05, 4.355)
	sign_text.shaded = true
	sign_text.visibility_range_end = 120.0
	add_child(sign_text)
	trader = PlayerModel.new()
	trader.kind = "man_heavy"
	trader.look = {
		"vest": "6b7a8c", "shirt": "f2ede0", "trousers": "8c6b52", "hair": "8a8378", "beard": 0.95, "head": "cap", "hat": "5a4636",
		"scarf": "7a3a2a", "wear_scarf": true}
	trader.position = Vector3(-1.95, 0.11, 2.72)
	add_child(trader)
	trader.set_pose("counter")
	interactable = Interactable.new(to_global(Vector3(-1.4, 0.2, 4.2)), 2.8, func() -> Array[Dictionary]: return [])


func _process(delta: float) -> void:
	if trader and get_viewport().get_camera_3d():
		if trader.global_position.distance_to(get_viewport().get_camera_3d().global_position) < 60.0:
			trader.advance(0.0, delta)
