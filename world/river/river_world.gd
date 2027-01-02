class_name RiverWorld
extends Node3D
## Der Yukon im Winter: Kanu, Angeln und der Dampfer „Prairie Rose“, der bis zum Frühjahr am Ufer liegt.

signal message(text: String)
signal bell_rung

const SHIP := Vector3(112.0, -16.0, 899.0)
const DECK := 0.95
const UPPER := 3.55

var canoe := Canoe.new()
var fishing := Fishing.new()
var interactables: Array[Interactable] = []
var ship := Node3D.new()

var _region: CreekRegion
var _bell_wait := 0.0


func setup(region: CreekRegion, state: GameState) -> void:
	_region = region
	add_child(fishing)
	fishing.setup(region, state)
	add_child(ship)
	ship.name = "Ship"
	ship.position = SHIP
	ship.rotation.y = PI / 2.0
	_build_ship()
	add_child(canoe)
	canoe.setup(region, state)
	interactables = [canoe.interactable,
		Interactable.new(ship.to_global(Vector3(0, UPPER, 9.6)), 1.9, func() -> Array[Dictionary]:
			return [{"text": "Die Glocke läuten", "call": _ring}] if _bell_wait <= 0.0 else [])]


## Hoher Norden: kein Fluss und kein Dampfer, nur das Angeln im Eis.
func setup_ice(region: CreekRegion, state: GameState) -> void:
	_region = region
	add_child(fishing)
	fishing.setup(region, state)


func is_busy() -> bool:
	return fishing.is_busy()


func _process(delta: float) -> void:
	_bell_wait = maxf(0.0, _bell_wait - delta)
	ship.visible = _region != null and not _region.underground


func _ring() -> void:
	_bell_wait = 4.0
	bell_rung.emit()
	message.emit("Der Ton läuft über das Wasser und kommt vom anderen Ufer zurück.")


func _build_ship() -> void:
	Props.spawn("steamer", ship)
	for side: float in [-1.0, 1.0]:
		var label := Label3D.new()
		label.text = "PRAIRIE ROSE"
		label.font = preload("res://ui/theme.tres").default_font
		label.font_size = 64
		label.pixel_size = 0.007
		label.modulate = Color(0.24, 0.12, 0.08)
		label.outline_size = 0
		label.shaded = true
		label.double_sided = false
		label.position = Vector3(side * 1.27, 6.55, 3.4)
		label.rotation.y = side * PI / 2.0
		label.visibility_range_end = 130.0
		ship.add_child(label)
	# Rumpf, Decks und Aufbauten zum Anstoßen und Begehen
	Props.block(ship, Vector3(0, DECK - 0.8, -2.5), Vector3(7.2, 1.6, 22.0))
	Props.block(ship, Vector3(0, DECK - 0.8, 10.5), Vector3(5.8, 1.6, 4.0))
	Props.block(ship, Vector3(0, DECK - 0.8, 13.6), Vector3(3.6, 1.6, 3.2))
	Props.block(ship, Vector3(0, (DECK + UPPER) / 2.0, -2.0), Vector3(5.1, UPPER - DECK - 0.1, 19.0))
	Props.block(ship, Vector3(0, UPPER - 0.1, -1.0), Vector3(7.5, 0.2, 24.0))
	Props.block(ship, Vector3(0, UPPER + 1.9, -2.5), Vector3(3.9, 3.8, 15.0))
	Props.block(ship, Vector3(0, UPPER + 1.5, 7.2), Vector3(3.0, 3.0, 0.5))
	Props.block(ship, Vector3(0, UPPER + 0.5, 10.2), Vector3(0.6, 1.0, 0.15))
	Props.block(ship, Vector3(0, 1.1, -15.3), Vector3(5.4, 4.2, 4.2))
	var run := Vector2(3.4, UPPER - DECK)
	Props.block(ship, Vector3(0, (DECK + UPPER) / 2.0 - 0.07, 12.7), Vector3(1.35, 0.14, run.length()), Vector3(atan2(run.y, run.x), 0, 0))
	for side: float in [-1.0, 1.0]:
		Props.block(ship, Vector3(side * 3.68, UPPER + 0.6, -1.0), Vector3(0.1, 1.2, 24.0))
		Props.block(ship, Vector3(side * 2.2, UPPER + 0.6, 10.9), Vector3(2.9, 1.2, 0.1))
		Props.block(ship, Vector3(side * 0.72, (DECK + UPPER) / 2.0 + 0.5, 12.9), Vector3(0.08, UPPER - DECK + 0.6, 3.0))
	Props.block(ship, Vector3(0, UPPER + 0.6, -12.95), Vector3(7.4, 1.2, 0.1))
	# Landungssteg vom Ufer aufs Hauptdeck
	var shore := ship.to_global(Vector3(14.3, 0, 5.5))
	shore.y = _region.data.height_at(shore.x, shore.z) + 0.04
	var deck := ship.to_global(Vector3(3.3, DECK + 0.04, 5.5))
	var way := shore - deck
	var plank := Node3D.new()
	add_child(plank)
	plank.look_at_from_position((shore + deck) * 0.5, deck)
	Props.spawn("gangplank", plank).scale.z = way.length() / 10.6
	Props.block(plank, Vector3(0, -0.06, 0), Vector3(1.25, 0.12, way.length()))
