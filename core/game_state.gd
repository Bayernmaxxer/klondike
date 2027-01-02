class_name GameState
extends RefCounted
## Alles, was zu einem Spielstand gehört. Speichert nur Abweichungen vom Ausgangszustand.

signal changed

const VERSION := 5

var player_name := "Johann"
var origin := "Deutschland"
## Aussehen, siehe Outfit.
var look := {}
## Fortschritt der Aufträge, siehe QuestLog.
var quests := {}
## Ansehen je Gruppe: miners, traders, police.
var fame := {}
## Offene Buße in Cent.
var fine := 0
## Merkzettel der Dialoge.
var flags := {}
## Mit diesen Bewohnern wurde schon gesprochen.
var met: Array = []
var cents := 200
## Goldstaub im Beutel, in Gramm.
var gold := 0.0
var backpack := Backpack.new()
var gold_seed := 0
var gold_taken := {}
var sluices: Array[SluiceRun] = []
var played := 0.0
## Region, in der die Figur gerade ist, siehe RegionStore.
var region := RegionStore.HOME
## Ort, Karte und Lager je verlassener Region: {id: {"position", "explored", "camp"}}.
var away := {}
## Truhen in gekauften Häusern: {Haus: {Gegenstand: Anzahl}}. Wer hier steht, gehört der Figur.
var stashes := {}
## x, z und Blickrichtung. Leer = Startort.
var position: Array = []
var clock := GameClock.new()
var vitals := Vitals.new()
var difficulty := 1
## Ort des eigenen Pferdes {"x", "z", "turn"}, leer = noch keines.
var horse := {}
## Ort des eigenen Kanus {"x", "z", "turn", "aboard"}, leer = noch keines.
var canoe := {}
## Eigenes Hundegespann {"energy", "x", "z", "turn"}, leer = noch keines. Ohne Ort wartet es dort, wo die Figur ankommt.
var sled := {}
var explored := Explored.new()
var demand := Demand.new()
var claims := ClaimBook.new()
var business := BusinessBook.new()
## Gekaufter Luxus, siehe Luxury.
var luxuries: Array = []
## Zelte und Feuer: {"kind", "x", "z", "turn", "fuel"}.
var camp: Array[Dictionary] = []
var stats := {"pans": 0, "gold": 0.0, "earned": 0, "best": 0.0}


static func fresh(new_seed: int) -> GameState:
	var state := GameState.new()
	state.gold_seed = new_seed
	state._use_seed()
	state.backpack.add("gold_pan")
	state.backpack.add("beans", 3)
	state.backpack.add("firewood", 3)
	return state


const KEEPSAKES := {"Deutschland": ["bread", 2], "Österreich": ["bacon", 1], "Irland": ["bacon", 1], "Schweden": ["mittens", 1], "Italien": ["beans", 2]}


## Name, Herkunft und Aussehen einer neuen Figur. Jede Herkunft bringt eine Kleinigkeit mit.
func introduce(new_name: String, new_origin: String, new_look: Dictionary) -> void:
	player_name = new_name
	origin = new_origin
	look = new_look
	var gift: Array = KEEPSAKES.get(new_origin, [])
	if not gift.is_empty():
		backpack.add(gift[0], gift[1])


## Aussehen samt der Winterkleidung aus dem Rucksack.
func outfit() -> Dictionary:
	var worn := look.duplicate()
	worn["wear_coat"] = backpack.has("coat") or backpack.has("parka")
	worn["wear_scarf"] = backpack.has("coat") and not backpack.has("parka")
	worn["mittens"] = backpack.has("mittens")
	if backpack.has("fur_cap"):
		worn["head"] = "cap"
		worn["hat"] = "6a4a34"
	if backpack.has("parka"):
		worn["coat"] = "b0895e"
		worn["head"] = "cap"
		worn["hat"] = "8a7358"
	if backpack.has("suit"):
		worn.merge({"wear_coat": true, "wear_scarf": false, "coat": "1d1d22", "head": "hat", "hat": "17161a", "trousers": "26262c"}, true)
	if backpack.has("king_coat"):
		worn.merge({"wear_coat": true, "wear_scarf": false, "coat": "4a2c18", "head": "hat" if backpack.has("suit") else "cap", "hat": "17161a" if backpack.has("suit") else "5a361e"}, true)
	# Wer Uniform dabei hat, trägt sie.
	for uniform: Array in [["red_coat", "9e2a1c", "6d563c", "2c3550"], ["blue_coat", "27365c", "5a4a34", "6f8096"]]:
		if backpack.has(uniform[0]):
			worn.merge({"wear_coat": true, "wear_scarf": false, "coat": uniform[1], "head": "hat", "hat": uniform[2], "trousers": uniform[3]}, true)
			break
	return worn


## Fundorte und Marktnachrichten gehören zum Spielstand.
func _use_seed() -> void:
	demand.seed_value = gold_seed
	demand.hours = clock.hours
	claims.prepare(gold_seed)
	business.seed_value = gold_seed


## Wechselt die Region. Ort, Karte und Lager bleiben zurück und warten.
func move_to(id: String) -> void:
	away[region] = {"position": position, "explored": explored.save_state(), "camp": camp.duplicate(true)}
	var kept: Dictionary = away.get(id, {})
	away.erase(id)
	region = id
	# Die Hunde laufen mit, egal wer den Schlitten lenkt.
	for key: String in ["x", "z", "turn"]:
		sled.erase(key)
	position = kept.get("position", [])
	camp.assign(kept.get("camp", []))
	explored = Explored.new()
	explored.load_state(kept.get("explored", {}))


func add_gold(grams: float) -> void:
	gold += grams
	stats["gold"] += grams
	stats["best"] = maxf(stats["best"], grams)
	changed.emit()


## Wärmepunkte der Kleidung im Rucksack, die die Figur automatisch trägt.
func clothing() -> float:
	var total := 0.0
	for id in backpack.ids():
		# Unter der Parka hat kein Mantel mehr Platz.
		if (id == "coat" and backpack.has("parka")) or (id in ["coat", "parka"] and backpack.has("king_coat")):
			continue
		total += Backpack.info(id).get("warmth", 0.0)
	return total


func to_dictionary() -> Dictionary:
	return {
		"version": VERSION, "name": player_name, "origin": origin, "look": look, "quests": quests, "fame": fame, "fine": fine, "flags": flags, "met": met, "cents": cents, "gold": snappedf(gold, 0.001),
		"items": backpack.save_state(), "gold_seed": gold_seed, "gold_taken": gold_taken,
		"sluices": sluices.map(func(run: SluiceRun) -> Dictionary: return run.save_state()),
		"played": roundi(played), "region": region, "away": away, "stashes": stashes, "position": position, "stats": stats,
		"hours": snappedf(clock.hours, 0.001), "vitals": vitals.save_state(), "difficulty": difficulty, "camp": camp,
		"horse": horse, "canoe": canoe, "sled": sled, "explored": explored.save_state(), "demand": demand.save_state(), "claims": claims.save_state(),
		"business": business.save_state(), "luxuries": luxuries,
	}


## Liefert null, wenn die Daten kein brauchbarer Spielstand sind.
static func from_dictionary(data: Variant) -> GameState:
	if not data is Dictionary or not data.has("version") or not data.has("items"):
		return null
	if int(data["version"]) > VERSION:
		return null
	var state := GameState.new()
	state.player_name = str(data.get("name", state.player_name))
	state.origin = str(data.get("origin", state.origin))
	state.look = data.get("look", {})
	state.quests = data.get("quests", {})
	state.fame = data.get("fame", {})
	state.fine = maxi(0, int(data.get("fine", 0)))
	state.flags = data.get("flags", {})
	state.met = data.get("met", [])
	state.cents = maxi(0, int(data.get("cents", 0)))
	state.gold = maxf(0.0, float(data.get("gold", 0.0)))
	state.gold_seed = int(data.get("gold_seed", 0))
	state.gold_taken = data.get("gold_taken", {})
	state.played = float(data.get("played", 0.0))
	state.region = str(data.get("region", RegionStore.HOME))
	if not RegionStore.data().has(state.region):
		return null
	state.away = data.get("away", {})
	state.stashes = data.get("stashes", {})
	state.position = data.get("position", [])
	state.stats.merge(data.get("stats", {}), true)
	state.backpack.load_state(data["items"])
	state.clock.hours = maxf(0.0, float(data.get("hours", GameClock.START)))
	state.vitals.load_state(data.get("vitals", {}))
	state.difficulty = clampi(int(data.get("difficulty", 1)), 0, 2)
	state.camp.assign(data.get("camp", []))
	state.horse = data.get("horse", {})
	state.canoe = data.get("canoe", {})
	state.sled = data.get("sled", {})
	state.explored.load_state(data.get("explored", {}))
	state._use_seed()
	state.demand.load_state(data.get("demand", {}))
	state.claims.load_state(data.get("claims", {}))
	state.business.load_state(data.get("business", {}))
	for id: Variant in data.get("luxuries", []):
		if Luxury.exists(str(id)):
			state.luxuries.append(str(id))
	for run: Dictionary in data.get("sluices", []):
		state.sluices.append(SluiceRun.from_state(run))
	return state
