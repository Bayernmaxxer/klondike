class_name GoldField
extends RefCounted
## Verteilt Seifengold entlang der Bäche. Gold lagert sich bevorzugt an Innenkurven ab.
## Jeder Spielstand hat eigene Fundstellen (Startwert `seed_value`), jede Stelle ist begrenzt.

## Goldgehalt der ganzen Gegend: Bäche, Claims und Quarzadern.
const ABUNDANCE := 2.0
## So viel Gold (Gramm) bringt eine Pfanne abseits aller Fundstellen.
const BACKGROUND := 0.25
## Gramm pro Pfanne in der Mitte der reichsten Stelle.
const RICHEST := 3.2 * ABUNDANCE
const NUGGET_CHANCE := 0.05
## Abstand zweier möglicher Fundstellen entlang des Bachs in Metern.
const SPACING := 26.0

var seed_value: int
## Je Stelle: x, z, Radius, Gramm pro Pfanne, Vorrat in Gramm.
var spots: Array[Dictionary] = []
## Entnommenes Gold je Stelle in Gramm.
var taken := {}


func _init(waters: Array, new_seed: int) -> void:
	seed_value = new_seed
	var random := RandomNumberGenerator.new()
	random.seed = new_seed
	for water: Dictionary in waters:
		if water["half_width"] < 20.0:
			_fill(water["points"], random)


## Gramm Gold in einer Pfanne Kies von dieser Stelle.
func grade_at(x: float, z: float) -> float:
	var best := BACKGROUND
	for i in spots.size():
		var spot := spots[i]
		var distance := Vector2(x - spot["x"], z - spot["z"]).length()
		if distance < spot["radius"]:
			var share := 1.0 - smoothstep(0.35, 1.0, distance / spot["radius"])
			best = maxf(best, BACKGROUND + spot["grade"] * share * _left(i))
	return best


## Nimmt Kies aus dem Boden und liefert das enthaltene Gold. `amount` 1 = eine Pfanne.
func dig(x: float, z: float, amount: float, random: RandomNumberGenerator) -> Dictionary:
	var grams := grade_at(x, z) * amount * random.randf_range(0.6, 1.4)
	var nugget := 0.0
	if random.randf() < NUGGET_CHANCE * amount * clampf(grams / amount, 0.1, 2.0):
		nugget = random.randf_range(3.0, 14.0)
	var nearest := _spot_at(x, z)
	if nearest >= 0:
		taken[nearest] = taken.get(nearest, 0.0) + grams + nugget
	return {"grams": grams, "nugget": nugget}


## Was ein geübter Blick am Boden erkennt.
static func describe(grade: float) -> String:
	if grade < 0.5:
		return "Heller Sand, kaum Kies. Hier liegt wenig."
	if grade < 1.6:
		return "Grober Kies. Ein paar Farben sind zu erwarten."
	if grade < 3.2:
		return "Schwarzer Sand zwischen den Steinen. Das sieht gut aus!"
	return "Schwerer schwarzer Sand auf Fels. Hier muss Gold liegen!"


func save_state() -> Dictionary:
	var used := {}
	for i: int in taken:
		used[str(i)] = snappedf(taken[i], 0.001)
	return {"seed": seed_value, "taken": used}


func load_taken(used: Dictionary) -> void:
	taken.clear()
	for key: String in used:
		if key.is_valid_int() and int(key) < spots.size() and int(key) >= 0:
			taken[int(key)] = maxf(0.0, float(used[key]))


func _fill(points: Array, random: RandomNumberGenerator) -> void:
	var since := random.randf_range(0.0, SPACING)
	var step := 4
	for i in range(step * 3, points.size() - step * 3, step):
		var here := Vector2(points[i][0], points[i][1])
		var before := Vector2(points[i - step * 3][0], points[i - step * 3][1])
		var after := Vector2(points[i + step * 3][0], points[i + step * 3][1])
		since += here.distance_to(Vector2(points[i - step][0], points[i - step][1]))
		if since < SPACING:
			continue
		var bend := (here - before).normalized().angle_to((after - here).normalized())
		# In Kurven ist eine Fundstelle viel wahrscheinlicher als auf gerader Strecke.
		if random.randf() > 0.22 + absf(bend) * 2.4:
			continue
		since = 0.0
		var flow := (after - before).normalized()
		var inside := Vector2(-flow.y, flow.x) * signf(bend)
		var center := here + inside * random.randf_range(1.0, 3.5)
		var grade := RICHEST * clampf(pow(random.randf(), 1.7) + absf(bend) * 0.5, 0.12, 1.0)
		spots.append({
			"x": center.x, "z": center.y, "radius": random.randf_range(7.0, 13.0),
			"grade": grade, "stock": grade * random.randf_range(14.0, 27.0),
		})


func _left(i: int) -> float:
	return clampf(1.0 - taken.get(i, 0.0) / spots[i]["stock"], 0.0, 1.0)


func _spot_at(x: float, z: float) -> int:
	var best := -1
	var nearest := INF
	for i in spots.size():
		var distance := Vector2(x - spots[i]["x"], z - spots[i]["z"]).length()
		if distance < spots[i]["radius"] and distance < nearest:
			nearest = distance
			best = i
	return best
