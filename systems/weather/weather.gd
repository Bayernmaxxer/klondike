class_name Weather
extends RefCounted
## Wetter in Abschnitten von drei Stunden. Es hängt nur vom Startwert und der Zeit ab
## und muss deshalb nicht gespeichert werden.

const BLOCK := 3.0
const KINDS: Array[String] = ["clear", "cloudy", "snow", "storm"]
const NAMES := {"clear": "klar", "cloudy": "bewölkt", "snow": "Schneefall", "storm": "Schneesturm"}
## Häufigkeit, danach die Werte für Darstellung und Kälte.
const TABLE := {
	"clear": {"chance": 0.42, "clouds": 0.10, "snow": 0.0, "fog": 0.7, "light": 1.0, "wind": 0.6, "warmth": -4.0},
	"cloudy": {"chance": 0.28, "clouds": 0.65, "snow": 0.05, "fog": 1.3, "light": 0.62, "wind": 1.0, "warmth": 2.0},
	"snow": {"chance": 0.24, "clouds": 0.92, "snow": 0.6, "fog": 5.0, "light": 0.42, "wind": 1.4, "warmth": 3.0},
	"storm": {"chance": 0.06, "clouds": 1.0, "snow": 1.0, "fog": 26.0, "light": 0.26, "wind": 4.5, "warmth": -5.0},
}

var seed_value := 0


func _init(new_seed: int) -> void:
	seed_value = new_seed


func kind_at(hours: float) -> String:
	var block := floori(hours / BLOCK)
	# Der erste Tag bleibt freundlich.
	if block < 6:
		return "clear" if block < 4 else "cloudy"
	var kind := _roll(block)
	# Stürme ziehen nie ohne Vorboten auf und dauern höchstens sechs Stunden.
	if kind == "storm" and _roll(block - 1) == "storm" and _roll(block - 2) == "storm":
		return "snow"
	if kind == "clear" and _roll(block + 1) == "storm":
		return "cloudy"
	return kind


## Werte zum Zeitpunkt, in der letzten halben Stunde eines Abschnitts weich zum nächsten überblendet.
func at(hours: float) -> Dictionary:
	var now: Dictionary = TABLE[kind_at(hours)]
	var next: Dictionary = TABLE[kind_at(hours + BLOCK)]
	var share := smoothstep(BLOCK - 0.6, BLOCK, fposmod(hours, BLOCK))
	var result := {}
	for key: String in now:
		result[key] = lerpf(now[key], next[key], share)
	return result


## Außentemperatur in Grad Celsius.
func temperature(hours: float, winter: bool) -> float:
	var sun := GameClock.sun_at(fposmod(hours, 24.0))
	var base := (-15.0 + 8.0 * sun) if winter else (13.0 + 7.0 * sun)
	return base + at(hours)["warmth"] + (_noise(floori(hours / 24.0)) - 0.5) * 8.0


func _roll(block: int) -> String:
	var value := _noise(block * 31 + 7)
	for kind in KINDS:
		value -= TABLE[kind]["chance"]
		if value <= 0.0:
			return kind
	return "clear"


func _noise(key: int) -> float:
	return float(hash([seed_value, key]) % 10007) / 10007.0
