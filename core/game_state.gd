class_name GameState
extends RefCounted
## Alles, was zu einem Spielstand gehört. Speichert nur Abweichungen vom Ausgangszustand.

signal changed

const VERSION := 2

var player_name := "Johann"
var cents := 200
## Goldstaub im Beutel, in Gramm.
var gold := 0.0
var backpack := Backpack.new()
var gold_seed := 0
var gold_taken := {}
var sluices: Array[SluiceRun] = []
var played := 0.0
## x, z und Blickrichtung. Leer = Startort.
var position: Array = []
var clock := GameClock.new()
var vitals := Vitals.new()
var difficulty := 1
## Zelte und Feuer: {"kind", "x", "z", "turn", "fuel"}.
var camp: Array[Dictionary] = []
var stats := {"pans": 0, "gold": 0.0, "earned": 0, "best": 0.0}


static func fresh(new_seed: int) -> GameState:
	var state := GameState.new()
	state.gold_seed = new_seed
	state.backpack.add("gold_pan")
	state.backpack.add("beans", 3)
	state.backpack.add("firewood", 3)
	return state


func add_gold(grams: float) -> void:
	gold += grams
	stats["gold"] += grams
	stats["best"] = maxf(stats["best"], grams)
	changed.emit()


## Wärmepunkte der Kleidung im Rucksack, die die Figur automatisch trägt.
func clothing() -> float:
	var total := 0.0
	for id in backpack.ids():
		total += Backpack.info(id).get("warmth", 0.0)
	return total


func to_dictionary() -> Dictionary:
	return {
		"version": VERSION, "name": player_name, "cents": cents, "gold": snappedf(gold, 0.001),
		"items": backpack.save_state(), "gold_seed": gold_seed, "gold_taken": gold_taken,
		"sluices": sluices.map(func(run: SluiceRun) -> Dictionary: return run.save_state()),
		"played": roundi(played), "position": position, "stats": stats,
		"hours": snappedf(clock.hours, 0.001), "vitals": vitals.save_state(), "difficulty": difficulty, "camp": camp,
	}


## Liefert null, wenn die Daten kein brauchbarer Spielstand sind.
static func from_dictionary(data: Variant) -> GameState:
	if not data is Dictionary or not data.has("version") or not data.has("items"):
		return null
	if int(data["version"]) > VERSION:
		return null
	var state := GameState.new()
	state.player_name = str(data.get("name", state.player_name))
	state.cents = maxi(0, int(data.get("cents", 0)))
	state.gold = maxf(0.0, float(data.get("gold", 0.0)))
	state.gold_seed = int(data.get("gold_seed", 0))
	state.gold_taken = data.get("gold_taken", {})
	state.played = float(data.get("played", 0.0))
	state.position = data.get("position", [])
	state.stats.merge(data.get("stats", {}), true)
	state.backpack.load_state(data["items"])
	state.clock.hours = maxf(0.0, float(data.get("hours", GameClock.START)))
	state.vitals.load_state(data.get("vitals", {}))
	state.difficulty = clampi(int(data.get("difficulty", 1)), 0, 2)
	state.camp.assign(data.get("camp", []))
	for run: Dictionary in data.get("sluices", []):
		state.sluices.append(SluiceRun.from_state(run))
	return state
