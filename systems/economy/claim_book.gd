class_name ClaimBook
extends RefCounted
## Das Buch des Mining Recorders: alle Claims der Gegend, Eintragungen, Löhne.

signal changed
signal message(text: String)

const NAMES: Array[String] = ["Nr. 3 unterhalb", "Nr. 1 unterhalb", "Nr. 2 oberhalb", "Nr. 5 oberhalb", "Eldorado Nr. 2", "Eldorado Nr. 6", "Eldorado Nr. 9"]
## Schürferschein und Eintragung zusammen.
const FEE := 2500
## Weitere Claims darf man nur kaufen.
const PRICE := 6000
const DAYS_TO_RECORD := 3
const STEP := 0.25

var claims: Array[Claim] = []

var _random := RandomNumberGenerator.new()


func _init(seed_value := 0) -> void:
	prepare(seed_value)


func prepare(seed_value: int) -> void:
	claims.clear()
	_random.seed = seed_value + 7
	for i in NAMES.size():
		var claim := Claim.new()
		claim.prepare(seed_value, i, NAMES[i])
		claims.append(claim)


func owned() -> Array[Claim]:
	return claims.filter(func(claim: Claim) -> bool: return claim.is_owned())


func staked() -> Claim:
	for claim in claims:
		if claim.status == "staked":
			return claim
	return null


func stake(claim: Claim, hours: float) -> bool:
	if claim.status != "none" or staked() or not owned().is_empty():
		return false
	claim.status = "staked"
	claim.staked_at = hours
	changed.emit()
	return true


## Eintragung bei der Polizei in Dawson.
func record(state: GameState) -> bool:
	var claim := staked()
	if claim == null or state.cents < FEE:
		return false
	state.cents -= FEE
	claim.status = "owned"
	state.changed.emit()
	changed.emit()
	return true


func buy(claim: Claim, state: GameState) -> bool:
	if claim.status != "none" or owned().is_empty() or state.cents < PRICE:
		return false
	state.cents -= PRICE
	claim.status = "owned"
	state.changed.emit()
	changed.emit()
	return true


## Holt das Gold aus der Kasse des Claims. Ein Zehntel geht an die Krone.
func collect(claim: Claim, state: GameState) -> float:
	var grams := claim.collect() * (1.0 - Claim.ROYALTY)
	claim.stats["gold"] += grams
	state.add_gold(grams)
	changed.emit()
	return grams


func hire(claim: Claim) -> bool:
	if not claim.is_owned() or claim.workers >= Claim.MAX_WORKERS:
		return false
	claim.workers += 1
	changed.emit()
	return true


func dismiss(claim: Claim) -> void:
	claim.workers = maxi(0, claim.workers - 1)
	changed.emit()


func wages() -> int:
	var total := 0
	for claim in claims:
		total += claim.workers * Claim.WAGE
	return total


func advance(from: float, to: float, state: GameState) -> void:
	var now := from
	while now < to:
		var step := minf(STEP, to - now)
		var day := floori(now / 24.0)
		now += step
		for claim in claims:
			if claim.status == "staked" and now - claim.staked_at > DAYS_TO_RECORD * 24.0:
				claim.status = "none"
				message.emit("Die Frist ist um: Dein abgesteckter Claim gehört wieder allen.")
				changed.emit()
			if not claim.is_owned():
				continue
			for event in claim.advance(step, now, _random):
				if event == "thawed":
					message.emit("Claim %s: Der Boden im Schacht ist aufgetaut." % claim.name)
				elif event == "bedrock":
					message.emit("Claim %s: Deine Leute sind auf Fels gestoßen!" % claim.name)
		if floori(now / 24.0) > day:
			_pay(state)


func _pay(state: GameState) -> void:
	for claim in owned():
		if claim.workers == 0:
			continue
		var due := claim.workers * Claim.WAGE
		if state.cents >= due:
			state.cents -= due
			claim.stats["wages"] += due
			state.changed.emit()
			message.emit("Lohn bezahlt: %s." % Market.money(due))
		else:
			claim.workers = 0
			state.fame["miners"] = state.fame.get("miners", 0) - 1
			message.emit("Du konntest den Lohn nicht zahlen. Deine Leute haben Claim %s verlassen." % claim.name)
	changed.emit()


func save_state() -> Dictionary:
	var result := {}
	for i in claims.size():
		if claims[i].status != "none" or claims[i].depth > 0:
			result[str(i)] = claims[i].save_state()
	return result


func load_state(state: Variant) -> void:
	if not state is Dictionary:
		return
	for key: String in state:
		if key.is_valid_int() and int(key) >= 0 and int(key) < claims.size() and state[key] is Dictionary:
			claims[int(key)].load_state(state[key])
