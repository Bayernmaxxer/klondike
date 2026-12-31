class_name PanRun
extends RefCounted
## Eine Pfanne Kies auswaschen. `speed` ist das Kreisen in Umdrehungen pro Sekunde.
## Zu langsam kostet Zeit. Zu schnell spült Gold über den Rand, vor allem wenn wenig Sand übrig ist.

const SLOWEST := 0.55
const SECONDS := 9.0

var grams := 0.0
var nugget := 0.0
## Rest an Sand, 1 = volle Pfanne.
var sand := 1.0
## Anteil des Goldes, der noch in der Pfanne liegt.
var kept := 1.0
var speed := 0.0
## Zittern durch Kälte macht das obere Tempo enger (0 bis 1).
var shaking := 0.0


func _init(dug: Dictionary) -> void:
	grams = dug["grams"]
	nugget = dug["nugget"]


## Höchstes Tempo ohne Verlust. Wird mit weniger Sand kleiner.
func fastest() -> float:
	return lerpf(1.05, 1.9, sand) - 0.25 * shaking


func update(new_speed: float, delta: float) -> void:
	speed = lerpf(speed, new_speed, 1.0 - exp(-6.0 * delta))
	if is_done():
		return
	var work := clampf(speed / SLOWEST, 0.0, 1.0)
	work = work * work * lerpf(0.75, 1.25, clampf(inverse_lerp(SLOWEST, 1.9, speed), 0.0, 1.0))
	sand = maxf(0.0, sand - work * delta / SECONDS)
	var over := speed - fastest()
	if over > 0.0:
		kept = maxf(0.0, kept - over * delta * lerpf(0.55, 0.16, sand))


func is_done() -> bool:
	return sand <= 0.0


## Nuggets sind schwer und bleiben fast immer liegen.
func result() -> float:
	return grams * kept + (nugget if kept > 0.15 else 0.0)
