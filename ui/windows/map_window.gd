class_name MapWindow
extends GameWindow
## Karte der Region auf Papier. Nur was die Figur gesehen hat, ist eingezeichnet.

const SIZE := 505.0
const INK := Color(0.20, 0.13, 0.08)

var _sheet := Control.new()
var _marks: Array[Dictionary] = []
var _names: Array[Dictionary] = []


## marks: [{"x", "z", "kind": player|horse|camp|goal|post, "turn"}], names: [{"x", "z", "name"}]
func _init(explored: Explored, marks: Array[Dictionary], names: Array[Dictionary], paper := "res://assets/map/klondike.jpg") -> void:
	super("Karte", SIZE)
	_marks = marks
	_names = names
	_sheet.custom_minimum_size = Vector2(SIZE, SIZE)
	_sheet.clip_contents = true
	content.add_child(_sheet)
	var picture := TextureRect.new()
	picture.texture = load(paper)
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.size = Vector2(SIZE, SIZE)
	_sheet.add_child(picture)
	var fog := TextureRect.new()
	var known := Image.create_from_data(Explored.SIDE, Explored.SIDE, false, Image.FORMAT_L8, explored.cells)
	fog.texture = ImageTexture.create_from_image(known)
	fog.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	fog.size = Vector2(SIZE, SIZE)
	var material := ShaderMaterial.new()
	material.shader = preload("res://ui/windows/map_fog.gdshader")
	material.set_shader_parameter("known", fog.texture)
	material.set_shader_parameter("paper", _grain())
	fog.material = material
	_sheet.add_child(fog)
	var ink := Control.new()
	ink.size = Vector2(SIZE, SIZE)
	ink.draw.connect(_draw_marks.bind(ink))
	_sheet.add_child(ink)
	content.add_child(text_line("%d %% der Gegend erkundet. Von Gipfeln siehst du weiter." % floori(explored.share() * 100.0), 16, true))


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed("map"):
		get_viewport().set_input_as_handled()
		close()
	else:
		super(event)


static func to_sheet(x: float, z: float) -> Vector2:
	return (Vector2(x, z) / (RegionData.PLAY_RADIUS * 2.0) + Vector2.ONE * 0.5) * SIZE


static func _grain() -> ImageTexture:
	var noise := FastNoiseLite.new()
	noise.frequency = 0.03
	return ImageTexture.create_from_image(noise.get_seamless_image(128, 128))


func _draw_marks(ink: Control) -> void:
	var font := get_theme_default_font()
	# Nordpfeil
	var rose := Vector2(SIZE - 32.0, 46.0)
	ink.draw_colored_polygon(PackedVector2Array([rose + Vector2(0, -16), rose + Vector2(6, 10), rose + Vector2(0, 5), rose + Vector2(-6, 10)]), INK)
	ink.draw_string_outline(font, rose + Vector2(-10, -19), "N", HORIZONTAL_ALIGNMENT_CENTER, 20, 18, 5, Color(0.88, 0.81, 0.66, 0.85))
	ink.draw_string(font, rose + Vector2(-10, -19), "N", HORIZONTAL_ALIGNMENT_CENTER, 20, 18, INK)
	for item in _names:
		var at := to_sheet(item["x"], item["z"])
		var width := font.get_string_size(item["name"], HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
		var start := Vector2(clampf(at.x - width / 2.0, 6.0, SIZE - width - 6.0), clampf(at.y + (20.0 if item.get("below", false) else -8.0), 18.0, SIZE - 8.0))
		ink.draw_string_outline(font, start, item["name"], HORIZONTAL_ALIGNMENT_LEFT, -1, 15, 5, Color(0.88, 0.81, 0.66, 0.85))
		ink.draw_string(font, start, item["name"], HORIZONTAL_ALIGNMENT_LEFT, -1, 15, INK)
		ink.draw_circle(at, 2.5, INK)
	for item in _marks:
		var at := to_sheet(item["x"], item["z"])
		match item["kind"]:
			"goal":
				for way: Vector2 in [Vector2(7, 7), Vector2(7, -7)]:
					ink.draw_line(at - way, at + way, Color(0.70, 0.12, 0.08), 3.5, true)
			"camp":
				ink.draw_colored_polygon(PackedVector2Array([at + Vector2(-7, 5), at + Vector2(0, -7), at + Vector2(7, 5)]), Color(0.30, 0.38, 0.22))
			"claim":
				ink.draw_rect(Rect2(at - Vector2(5, 5), Vector2(10, 10)), Color(0.72, 0.52, 0.12))
				ink.draw_rect(Rect2(at - Vector2(5, 5), Vector2(10, 10)), INK, false, 1.2)
			"find":
				ink.draw_colored_polygon(PackedVector2Array([at + Vector2(0, -6), at + Vector2(5, 0), at + Vector2(0, 6), at + Vector2(-5, 0)]), Color(0.16, 0.30, 0.36))
			"house", "sale":
				# Kleines Haus: eigenes gefüllt, zu verkaufendes nur als Umriss
				var shape := PackedVector2Array([at + Vector2(-7, 6), at + Vector2(-7, -1), at + Vector2(0, -8), at + Vector2(7, -1), at + Vector2(7, 6)])
				if item["kind"] == "house":
					ink.draw_colored_polygon(shape, Color(0.55, 0.16, 0.10))
				ink.draw_polyline(shape + PackedVector2Array([shape[0]]), INK, 1.6, true)
			"horse":
				ink.draw_arc(at, 5.5, -0.6 + PI, TAU + 0.6, 16, Color(0.42, 0.22, 0.10), 3.5, true)
			"canoe", "sled":
				ink.draw_arc(at - Vector2(0, 5), 9.0, 0.5, PI - 0.5, 12, Color(0.42, 0.22, 0.10), 3.5, true)
			"player":
				var turn: float = item["turn"]
				var ahead := Vector2(sin(turn), cos(turn))
				var side := Vector2(ahead.y, -ahead.x)
				var arrow := PackedVector2Array([at + ahead * 11.0, at - ahead * 7.0 + side * 7.0, at - ahead * 3.0, at - ahead * 7.0 - side * 7.0])
				ink.draw_colored_polygon(arrow, Color(0.70, 0.12, 0.08))
				ink.draw_polyline(arrow + PackedVector2Array([arrow[0]]), INK, 1.2, true)
