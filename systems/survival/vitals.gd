class_name Vitals
extends RefCounted
## Wärme, Sättigung und Gesundheit (je 0 bis 100). Gefährlich wird es erst nach langer Vernachlässigung.

const LOW := 25.0
## Heilung je Spielstunde (100 Sekunden): unterwegs und direkt am Feuer.
const MEND := 12.0
const MEND_AT_FIRE := 90.0
const DIFFICULTIES: Array[String] = ["Entspannt", "Normal", "Hart"]
const _HARSHNESS: Array[float] = [0.5, 1.0, 1.5]

var warmth := 80.0
var food := 85.0
var health := 100.0
## 0 = trocken, 1 = durchnässt.
var wet := 0.0
## Gesundheit, die gerade je Spielstunde dazukommt (negativ: schwindet). Für die Anzeige.
var healing := 0.0


## Umgebung: temperature, wind, water (Tiefe in m), fire (0 bis 1), shelter (0 bis 1), clothing (Punkte), running, resting.
## Alle Raten gelten pro Spielstunde.
func update(hours: float, around: Dictionary, difficulty := 1) -> void:
	var harsh := _HARSHNESS[clampi(difficulty, 0, 2)]
	var fire: float = around.get("fire", 0.0)
	var resting: bool = around.get("resting", false)
	if around.get("water", 0.0) > 0.35:
		wet = minf(1.0, wet + hours * 40.0)
	else:
		wet = maxf(0.0, wet - hours * (0.5 + 2.5 * fire))
	var goal := warmth_goal(around)
	# Aufwärmen geht am Feuer schnell, Auskühlen dauert Stunden.
	var pace := lerpf(0.6, 4.5, fire) if goal > warmth else 0.30 * harsh
	warmth = lerpf(warmth, goal, 1.0 - exp(-pace * hours))
	food = maxf(0.0, food - hours * harsh * (1.3 if resting else 2.6) * (1.35 if around.get("running", false) else 1.0))
	var change := 0.0
	if warmth < 8.0:
		change -= 7.0 * harsh
	if food < 5.0:
		change -= 3.0 * harsh
	if fire > 0.0:
		# Am Feuer erholt man sich immer, mit leerem Magen nur halb so schnell.
		change += MEND_AT_FIRE * fire * (1.0 if food >= 5.0 else 0.5)
	elif change == 0.0 and warmth > 35.0 and food > 25.0:
		change = MEND
	healing = change if health < 100.0 else 0.0
	health = clampf(health + change * hours, 0.0, 100.0)


## Wärme, die sich auf Dauer einstellt.
func warmth_goal(around: Dictionary) -> float:
	var shelter: float = around.get("shelter", 0.0)
	var feels: float = around["temperature"] - around.get("wind", 0.0) * 3.0 * (1.0 - shelter)
	var goal: float = 86.0 + feels * 1.9 + around.get("clothing", 0.0) - 38.0 * wet
	goal += 70.0 * around.get("fire", 0.0) + 28.0 * shelter + (8.0 if around.get("running", false) else 0.0)
	return clampf(goal, 0.0, 100.0)


func eat(amount: float, warm: bool) -> void:
	food = minf(100.0, food + amount * (1.4 if warm else 1.0))
	if warm:
		warmth = minf(100.0, warmth + 12.0)


## Schwäche durch Kälte, Hunger oder Verletzung: Faktor für das Lauftempo.
func speed_factor() -> float:
	var weakness := maxf(_lack(warmth), _lack(food)) * 0.18 + _lack(health) * 0.22
	return 1.0 - weakness


## Zittern der Hände beim Schürfen, 0 bis 1.
func shaking() -> float:
	return _lack(warmth)


func is_down() -> bool:
	return health <= 0.0


func warning() -> String:
	if health < LOW:
		return "Du bist am Ende deiner Kräfte. Feuer und Essen, schnell!"
	if warmth < LOW:
		return "Du zitterst vor Kälte. Mach ein Feuer oder such Schutz."
	if food < LOW:
		return "Dein Magen knurrt. Zeit für eine Mahlzeit."
	return ""


func save_state() -> Dictionary:
	return {"warmth": snappedf(warmth, 0.1), "food": snappedf(food, 0.1), "health": snappedf(health, 0.1), "wet": snappedf(wet, 0.01)}


func load_state(state: Dictionary) -> void:
	warmth = clampf(state.get("warmth", warmth), 0.0, 100.0)
	food = clampf(state.get("food", food), 0.0, 100.0)
	health = clampf(state.get("health", health), 1.0, 100.0)
	wet = clampf(state.get("wet", 0.0), 0.0, 1.0)


static func _lack(value: float) -> float:
	return clampf(1.0 - value / LOW, 0.0, 1.0)
