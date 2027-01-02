class_name Claim
extends RefCounted
## Ein Claim am Bach: Schacht im Permafrost, Abraumhalde, Waschrinne und Arbeiter. Zeit läuft über advance().

const FIRE_WOOD := 4
const THAW_HOURS := 2.5
const LOADS := 6
const WASH_PER_HOUR := 8.0
const CATCH := 0.85
## So viele Arbeitsstunden braucht ein Mann für Auftauen und Ausheben.
const WORK_HOURS := 6.0
const WORK_START := 7.0
const WORK_END := 19.0
const MAX_WORKERS := 3
## Lohn pro Tag in Cent. An die Preise im Spiel angepasst.
const WAGE := 500
## Abgabe an die Krone.
const ROYALTY := 0.10

## none, staked (abgesteckt), owned (eingetragen)
var status := "none"
var staked_at := 0.0
var name := ""
## Gramm je Ladung am Grund und Vorrat in Gramm.
var grade := 2.0
var stock := 200.0
var bedrock := 5
var depth := 0
var fire := 0.0
var thawed := false
var has_sluice := false
var workers := 0
var work := 0.0
var loads := 0
var dirt := 0.0
var caught := 0.0
var _washed := 0.0
var stats := {"gold": 0.0, "wages": 0}


## Fundwerte hängen nur vom Startwert des Spielstands ab.
func prepare(seed_value: int, number: int, new_name: String) -> void:
	var random := RandomNumberGenerator.new()
	random.seed = hash([seed_value, number, "claim"])
	name = new_name
	grade = lerpf(1.1, 7.0, pow(random.randf(), 1.6)) * GoldField.ABUNDANCE
	stock = grade * random.randf_range(110.0, 190.0)
	bedrock = random.randi_range(4, 6)


func is_owned() -> bool:
	return status == "owned"


func at_bedrock() -> bool:
	return depth >= bedrock


func light_fire() -> void:
	fire = THAW_HOURS


func can_dig() -> bool:
	return thawed


## Hebt aufgetauten Boden aus. Liefert die Gramm, die darin stecken.
func dig(random: RandomNumberGenerator) -> float:
	thawed = false
	return _raise(random)


func collect() -> float:
	var result := caught
	caught = 0.0
	return result


## Was ein Blick auf die Halde verrät.
func describe() -> String:
	if depth == 0:
		return "Noch unberührter, gefrorener Boden."
	if not at_bedrock():
		return "%d m tief. Schlamm und Eis, das Gold liegt unten auf dem Fels." % depth
	if stock <= 0.0:
		return "Der Fels ist leer geräumt. Hier ist nichts mehr zu holen."
	if grade < 2.2 * GoldField.ABUNDANCE:
		return "Auf dem Fels liegt nur feiner Staub. Ein magerer Claim."
	if grade < 4.2 * GoldField.ABUNDANCE:
		return "Schwarzer Sand und gelbe Körner. Ein ordentlicher Claim."
	return "Es glitzert schon im Aushub. Ein reicher Claim!"


## Lässt Stunden vergehen. Liefert Ereignisse: "thawed", "bedrock".
func advance(hours: float, clock_hours: float, random: RandomNumberGenerator) -> Array[String]:
	var events: Array[String] = []
	if fire > 0.0:
		fire = maxf(0.0, fire - hours)
		if fire <= 0.0:
			thawed = true
			events.append("thawed")
	var hour := fposmod(clock_hours, 24.0)
	if workers > 0 and hour >= WORK_START and hour < WORK_END and stock > 0.0:
		work += hours * workers / WORK_HOURS
		while work >= 1.0:
			work -= 1.0
			var before := at_bedrock()
			_raise(random)
			if at_bedrock() and not before:
				events.append("bedrock")
	if has_sluice and loads > 0:
		_washed += hours * WASH_PER_HOUR
		while _washed >= 1.0 and loads > 0:
			_washed -= 1.0
			var share := dirt / loads
			loads -= 1
			dirt = maxf(0.0, dirt - share)
			caught += share * CATCH
	else:
		_washed = 0.0
	return events


func _raise(random: RandomNumberGenerator) -> float:
	var per_load := grade * 0.04
	if at_bedrock():
		per_load = minf(grade * random.randf_range(0.7, 1.3), stock / LOADS)
	else:
		depth += 1
		if depth == bedrock:
			per_load = minf(grade * 0.45, stock / LOADS)
	var grams := per_load * LOADS
	stock = maxf(0.0, stock - grams)
	loads += LOADS
	dirt += grams
	return grams


func save_state() -> Dictionary:
	return {"status": status, "staked_at": snappedf(staked_at, 0.01), "stock": snappedf(stock, 0.01), "depth": depth, "fire": snappedf(fire, 0.001), "thawed": thawed,
		"sluice": has_sluice, "workers": workers, "work": snappedf(work, 0.001), "loads": loads, "dirt": snappedf(dirt, 0.001), "caught": snappedf(caught, 0.001), "stats": stats, "abundance": GoldField.ABUNDANCE}


func load_state(state: Dictionary) -> void:
	status = str(state.get("status", "none"))
	staked_at = float(state.get("staked_at", 0.0))
	# Ältere Spielstände stammen aus ärmeren Zeiten: Der Rest im Boden wächst mit.
	stock = float(state.get("stock", stock)) * (GoldField.ABUNDANCE / float(state.get("abundance", 1.0)) if state.has("stock") else 1.0)
	depth = clampi(int(state.get("depth", 0)), 0, bedrock)
	fire = float(state.get("fire", 0.0))
	thawed = bool(state.get("thawed", false))
	has_sluice = bool(state.get("sluice", false))
	workers = clampi(int(state.get("workers", 0)), 0, MAX_WORKERS)
	work = float(state.get("work", 0.0))
	loads = maxi(0, int(state.get("loads", 0)))
	dirt = maxf(0.0, float(state.get("dirt", 0.0)))
	caught = maxf(0.0, float(state.get("caught", 0.0)))
	stats.merge(state.get("stats", {}), true)
