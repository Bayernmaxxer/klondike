class_name DogTeam
extends RefCounted
## Kraft und Tempo eines Hundegespanns. Reine Regeln ohne Spielwelt.

const TROT := 5.2
const GALLOP := 10.5
## Unter dieser Kraft laufen die Hunde nur noch im Trab.
const TIRED := 20.0
## Was ein Futter an Kraft bringt.
const FOOD := {"dried_fish": 60.0, "char": 50.0, "whitefish": 50.0, "pike": 70.0, "grayling": 30.0, "meat": 45.0}


## Tempo bei dieser Schneetiefe, Spur (0 bis 1) und Steigung in Fahrtrichtung.
static func pace(run: bool, energy: float, depth: float, packed: float, slope: float) -> float:
	if slope > 0.6:
		return 0.0
	var speed := GALLOP if run and energy > TIRED else TROT
	speed *= lerpf(0.55, 1.0, clampf(energy / TIRED, 0.0, 1.0))
	# Auf Eis und in der Spur gleiten die Kufen, im Tiefschnee bremst jeder Meter.
	speed *= lerpf(1.0, 0.55, smoothstep(0.08, 0.34, depth) * (1.0 - 0.75 * clampf(packed, 0.0, 1.0)))
	return speed * clampf(1.0 - slope * 2.2, 0.30, 1.25)


static func spend(energy: float, speed: float, delta: float) -> float:
	if speed < 0.5:
		return minf(100.0, energy + 0.9 * delta)
	return clampf(energy - (0.10 + 0.42 * smoothstep(TROT + 0.5, GALLOP, speed)) * delta, 0.0, 100.0)


static func feed(energy: float, item: String) -> float:
	return minf(100.0, energy + FOOD.get(item, 0.0))


static func mood(energy: float) -> String:
	if energy > 65.0:
		return "Die Hunde sind frisch."
	return "Die Hunde werden müde." if energy > TIRED else "Die Hunde sind erschöpft. Lass sie ausruhen oder füttere sie."
