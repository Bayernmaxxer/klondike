class_name SnowTracks
extends RefCounted
## Merkt sich, wo der Schnee eingedrückt ist, und hält davon ein Bild rund um die Figur bereit.
##
## Bildwert 128 = unberührt, darunter = eingedrückt, darüber = aufgeworfener Rand.
## Das Bild wiederholt sich alle `span` Meter und wird kachelweise nachgeladen, wenn die Figur weiterläuft.

const TILES := 16
const NEUTRAL := 128
const MAX_STAMPS_PER_TILE := 90
const RIM := 2.6

var span: float
var pixels: int
var image: Image
var dirty := true
## Seit Spielbeginn gefallener Neuschnee. Je mehr nach einem Abdruck fällt, desto flacher wird er.
var fallen := 0.0

var _tile_size: float
var _tile_pixels: int
var _meters_per_pixel: float
var _slots: Array[Vector2i] = []
var _stamps := {}
var _refresh_slot := 0


func _init(span_meters: float, image_pixels: int) -> void:
	span = span_meters
	pixels = image_pixels
	_tile_size = span / TILES
	_tile_pixels = pixels / TILES
	_meters_per_pixel = span / pixels
	image = Image.create_empty(pixels, pixels, false, Image.FORMAT_R8)
	image.fill(Color8(NEUTRAL, 0, 0))
	_slots.resize(TILES * TILES)
	_slots.fill(Vector2i(0x7fffffff, 0))


## Abstand vom Mittelpunkt, bis zu dem das Bild sicher gültig ist.
func valid_radius() -> float:
	return span * 0.5 - _tile_size


func move_focus(center: Vector2) -> void:
	var first := Vector2i(((center - Vector2.ONE * span * 0.5) / _tile_size).round())
	for dz in TILES:
		for dx in TILES:
			var tile := first + Vector2i(dx, dz)
			var slot := _slot(tile)
			if _slots[slot] == tile:
				continue
			_slots[slot] = tile
			var corner := Vector2i(posmod(tile.x, TILES), posmod(tile.y, TILES)) * _tile_pixels
			image.fill_rect(Rect2i(corner, Vector2i.ONE * _tile_pixels), Color8(NEUTRAL, 0, 0))
			for stamp: Array in _stamps.get(tile, []):
				_draw(tile, stamp)
			dirty = true


## Drückt einen Abdruck in den Schnee. `half_size` ist halbe Breite und halbe Länge in Metern.
func press(position: Vector2, direction: Vector2, half_size: Vector2, strength: float) -> void:
	var stamp := [position, direction.normalized(), half_size, strength, fallen]
	var reach := Vector2.ONE * half_size.length() * 1.4
	var from := Vector2i(((position - reach) / _tile_size).floor())
	var to := Vector2i(((position + reach) / _tile_size).floor())
	for z in range(from.y, to.y + 1):
		for x in range(from.x, to.x + 1):
			var tile := Vector2i(x, z)
			var list: Array = _stamps.get_or_add(tile, [])
			list.append(stamp)
			if list.size() > MAX_STAMPS_PER_TILE:
				list.pop_front()
			if _slots[_slot(tile)] == tile:
				_draw(tile, stamp)
				dirty = true


## Neuschnee füllt die Spuren. Pro Aufruf wird eine Kachel neu gezeichnet, damit es nicht ruckelt.
func snow_on(amount: float) -> void:
	fallen += amount
	for attempt in TILES * TILES:
		_refresh_slot = (_refresh_slot + 1) % _slots.size()
		var tile := _slots[_refresh_slot]
		if not _stamps.has(tile):
			continue
		var list: Array = _stamps[tile]
		while not list.is_empty() and _faded(list[0]) < 0.06:
			list.pop_front()
		if list.is_empty():
			_stamps.erase(tile)
		var corner := Vector2i(posmod(tile.x, TILES), posmod(tile.y, TILES)) * _tile_pixels
		image.fill_rect(Rect2i(corner, Vector2i.ONE * _tile_pixels), Color8(NEUTRAL, 0, 0))
		for stamp: Array in list:
			_draw(tile, stamp)
		dirty = true
		return


## 1 = ganz eingedrückt, 0 = unberührt, negativ = aufgeworfen.
func compression_at(position: Vector2) -> float:
	var pixel := Vector2i((position / _meters_per_pixel).floor())
	var value := image.get_pixel(posmod(pixel.x, pixels), posmod(pixel.y, pixels)).r8
	return (NEUTRAL - value) / 127.0


static func speed_factor(depth: float, compression: float) -> float:
	return lerpf(1.0, 0.68, clampf(depth / 0.32, 0.0, 1.0) * (1.0 - 0.7 * clampf(compression, 0.0, 1.0)))


func _faded(stamp: Array) -> float:
	return exp(-(fallen - stamp[4]))


func _slot(tile: Vector2i) -> int:
	return posmod(tile.y, TILES) * TILES + posmod(tile.x, TILES)


func _draw(tile: Vector2i, stamp: Array) -> void:
	var position: Vector2 = stamp[0]
	var along: Vector2 = stamp[1]
	var half_size: Vector2 = stamp[2]
	var strength: float = stamp[3] * _faded(stamp)
	var across := Vector2(along.y, -along.x)
	var reach := half_size.length() * 1.4
	var origin := tile * _tile_pixels
	var from := Vector2i(((position - Vector2.ONE * reach) / _meters_per_pixel).floor()).max(origin)
	var to := Vector2i(((position + Vector2.ONE * reach) / _meters_per_pixel).ceil()).min(origin + Vector2i.ONE * (_tile_pixels - 1))
	for z in range(from.y, to.y + 1):
		for x in range(from.x, to.x + 1):
			var offset := (Vector2(x, z) + Vector2(0.5, 0.5)) * _meters_per_pixel - position
			var u := absf(offset.dot(across)) / half_size.x
			var v := absf(offset.dot(along)) / half_size.y
			var d := u * u * u + v * v * v
			if d >= RIM:
				continue
			var px := posmod(x, pixels)
			var pz := posmod(z, pixels)
			var old := image.get_pixel(px, pz).r8
			var value := old
			if d < 1.0:
				value = mini(old, int(NEUTRAL - 127.0 * strength * (1.0 - 0.3 * d)))
			elif old >= NEUTRAL:
				var rise := sin((d - 1.0) / (RIM - 1.0) * PI)
				value = maxi(old, int(NEUTRAL + 95.0 * strength * rise))
			if value != old:
				image.set_pixel(px, pz, Color8(value, 0, 0))


## Übernimmt alle Abdrücke in ein Feld mit anderer Kachelgröße.
func copy_to(other: SnowTracks) -> void:
	var done := {}
	for list: Array in _stamps.values():
		for stamp: Array in list:
			if not done.has(stamp):
				done[stamp] = true
				other.press(stamp[0], stamp[1], stamp[2], stamp[3] * _faded(stamp))
