class_name ClaimsWorld
extends Node3D
## Verteilt die Claims an den Bächen und verbindet Schacht, Halde und Pfosten mit den Regeln aus Claim.

signal message(text: String)
signal office_requested(claim: Claim)
signal shoveled
signal gold_found(grams: float)
signal progress_worth_saving

const DIG_SECONDS := 3.3
const BEAT := 1.1
## Lage: Gewässer, Anteil der Strecke.
const SPOTS: Array[Array] = [[0, 0.80], [0, 0.64], [0, 0.36], [0, 0.20], [1, 0.78], [1, 0.52], [1, 0.28]]

var state: GameState
var region: CreekRegion
var sites: Array[ClaimSite] = []
var interactables: Array[Interactable] = []

var _dumps: Array[Interactable] = []
var _seen := 0.0
var _digging := 0.0
var _site: ClaimSite
var _shovel: Node3D
var _random := RandomNumberGenerator.new()


func setup(new_region: CreekRegion, new_state: GameState) -> void:
	region = new_region
	state = new_state
	_seen = state.clock.hours
	_random.randomize()
	for i in SPOTS.size():
		var place := _find_place(SPOTS[i][0], SPOTS[i][1])
		var site := ClaimSite.new()
		add_child(site)
		site.setup(region, state.claims.claims[i], place["at"], place["turn"])
		sites.append(site)
		interactables.append(Interactable.new(site.post_place(), 2.2, _post_options.bind(site)))
		interactables.append(Interactable.new(site.shaft_place(), 2.6, _shaft_options.bind(site)))
		var dump := Interactable.new(site.dump_place(), 3.0, _dump_options.bind(site))
		interactables.append(dump)
		_dumps.append(dump)
	# Kein Lambda: Der Spielstand überlebt die Region, eine Methode trennt sich beim Abreisen von selbst.
	state.claims.changed.connect(_refresh_sites)
	state.claims.message.connect(message.emit)


func _refresh_sites() -> void:
	for i in sites.size():
		sites[i].refresh()
		_dumps[i].position = sites[i].dump_place()


func is_busy() -> bool:
	return _digging > 0.0


func _process(delta: float) -> void:
	if state == null:
		return
	var now := state.clock.hours
	if now > _seen:
		state.claims.advance(_seen, now, state)
	_seen = now
	if _digging > 0.0:
		_dig(delta)


## Flache, baumfreie Stelle neben dem Bach.
func _find_place(water: int, share: float) -> Dictionary:
	var points: Array = region.data.waters[water]["points"]
	var best := {}
	var lowest := INF
	for step in range(-14, 15):
		var i := clampi(roundi(points.size() * share) + step * 3, 2, points.size() - 3)
		var here := Vector2(points[i][0], points[i][1])
		var flow := (Vector2(points[i + 2][0], points[i + 2][1]) - Vector2(points[i - 2][0], points[i - 2][1])).normalized()
		for side: float in [-1.0, 1.0]:
			for away: float in [16.0, 20.0, 25.0]:
				var spot := here + Vector2(-flow.y, flow.x) * side * away
				var cost := absf(step) * 0.05 + away * 0.03
				var middle := region.data.height_at(spot.x, spot.y)
				for corner: Vector2 in [Vector2(4, 0), Vector2(-4, 0), Vector2(0, 4), Vector2(0, -4)]:
					cost += absf(region.data.height_at(spot.x + corner.x, spot.y + corner.y) - middle)
					if region.data.water_depth_at(spot.x + corner.x * 1.4, spot.y + corner.y * 1.4) > 0.01:
						cost += 20.0
				var at := Vector3(spot.x, middle, spot.y)
				if region.vegetation.nearest_tree(at, 6.0).is_finite():
					cost += 4.0
				if at.distance_to(region.post.global_position) < 22.0:
					cost += 50.0
				if cost < lowest:
					lowest = cost
					var to_creek := here - spot
					best = {"at": at, "turn": atan2(to_creek.x, to_creek.y)}
	return best


func _post_options(site: ClaimSite) -> Array[Dictionary]:
	var claim := site.claim
	var book := state.claims
	if claim.is_owned():
		return [{"text": "Claim verwalten", "call": office_requested.emit.bind(claim), "note": claim.describe()}]
	if claim.status == "staked":
		return [{"text": "Abgesteckt", "call": func() -> void: pass, "enabled": false, "note": "Lass den Claim bei Constable Pike in Dawson eintragen (%s)." % Market.money(ClaimBook.FEE)}]
	if not book.owned().is_empty():
		return [{"text": "Claim kaufen (%s)" % Market.money(ClaimBook.PRICE), "call": _buy.bind(claim), "enabled": state.cents >= ClaimBook.PRICE, "note": "Eine eigene Eintragung hast du schon. Diesen Claim verkauft sein Besitzer."}]
	if book.staked():
		return [{"text": "Claim abstecken", "call": func() -> void: pass, "enabled": false, "note": "Du hast schon einen Claim abgesteckt."}]
	return [{"text": "Claim abstecken", "call": _stake.bind(claim), "note": "Du darfst nur einen Claim abstecken. Danach hast du %d Tage für die Eintragung in Dawson." % ClaimBook.DAYS_TO_RECORD}]


func _shaft_options(site: ClaimSite) -> Array[Dictionary]:
	var claim := site.claim
	if not claim.is_owned():
		return []
	if claim.fire > 0.0:
		return [{"text": "Das Feuer taut den Boden auf", "call": func() -> void: pass, "enabled": false, "note": "Noch etwa %d Stunden." % ceili(claim.fire)}]
	if claim.can_dig():
		var ready := state.backpack.has("shovel")
		return [{"text": "Aufgetauten Boden ausheben", "call": _start_dig.bind(site), "enabled": ready, "note": claim.describe() if ready else "Dafür brauchst du eine Schaufel."}]
	var wood := state.backpack.count("firewood")
	return [{"text": "Feuer im Schacht machen (%d Holz, du hast %d)" % [Claim.FIRE_WOOD, wood], "call": _light.bind(site), "enabled": wood >= Claim.FIRE_WOOD and claim.stock > 0.0, "note": claim.describe()}]


func _dump_options(site: ClaimSite) -> Array[Dictionary]:
	var claim := site.claim
	if not claim.is_owned():
		return []
	if claim.caught >= 0.05:
		return [{"text": "Gold aus der Rinne holen (%s)" % Market.weight(claim.caught * (1.0 - Claim.ROYALTY)), "call": _collect.bind(claim), "note": "Ein Zehntel geht als Abgabe an die Krone."}]
	if not claim.has_sluice:
		var ready := state.backpack.has("sluice")
		return [{"text": "Waschrinne an der Halde aufbauen", "call": _build_sluice.bind(claim), "enabled": ready, "note": "Halde: %d Ladungen.%s" % [claim.loads, "" if ready else " Dir fehlt der Bausatz für eine Waschrinne."]}]
	return [{"text": "Die Rinne läuft" if claim.loads > 0 else "Die Rinne steht still", "call": func() -> void: pass, "enabled": false, "note": "Auf der Halde liegen %d Ladungen." % claim.loads}]


func _stake(claim: Claim) -> void:
	if state.claims.stake(claim, state.clock.hours):
		message.emit("Abgesteckt! Geh in den nächsten %d Tagen zu Constable Pike in Dawson." % ClaimBook.DAYS_TO_RECORD)
		progress_worth_saving.emit()


func _buy(claim: Claim) -> void:
	if state.claims.buy(claim, state):
		message.emit("Claim %s gehört jetzt dir." % claim.name)
		progress_worth_saving.emit()


func _light(site: ClaimSite) -> void:
	if state.backpack.remove("firewood", Claim.FIRE_WOOD):
		site.claim.light_fire()
		state.claims.changed.emit()
		message.emit("Das Feuer brennt am Grund. In etwa drei Stunden ist der Boden weich.")
		progress_worth_saving.emit()


func _build_sluice(claim: Claim) -> void:
	if state.backpack.remove("sluice"):
		claim.has_sluice = true
		state.claims.changed.emit()
		message.emit("Die Rinne steht. Sie wäscht die Halde von allein.")
		progress_worth_saving.emit()


func _collect(claim: Claim) -> void:
	var grams := state.claims.collect(claim, state)
	gold_found.emit(grams)
	message.emit("%s Gold aus Claim %s." % [Market.weight(grams), claim.name])
	progress_worth_saving.emit()


func _start_dig(site: ClaimSite) -> void:
	_site = site
	_digging = DIG_SECONDS
	var way := site.shaft_place() - region.player.global_position
	region.player.work_facing = atan2(way.x, way.z)
	region.player.model.set_pose("dig")
	_shovel = Node3D.new()
	add_child(_shovel)
	Props.spawn("shovel", _shovel, Vector3(0, -0.75, 0))
	shoveled.emit()


func _dig(delta: float) -> void:
	var before := _digging
	_digging -= delta
	var model := region.player.model
	var swing := sin(fposmod(-_digging / BEAT, 1.0) * TAU)
	model.hand_sway = Vector2(0, -swing * 0.45)
	_shovel.global_position = model.hands()
	_shovel.global_basis = model.global_basis.orthonormalized() * Basis(Vector3.RIGHT, -0.95 - swing * 0.7)
	if _digging > 0.0:
		if floori(before / BEAT) != floori(_digging / BEAT):
			shoveled.emit()
		return
	model.hand_sway = Vector2.ZERO
	model.set_pose("stand")
	region.player.work_facing = NAN
	_shovel.queue_free()
	var claim := _site.claim
	var on_rock := claim.at_bedrock()
	claim.dig(_random)
	state.claims.changed.emit()
	if claim.at_bedrock() and not on_rock:
		message.emit("Fels! Hier unten liegt das Gold. %s" % claim.describe())
	else:
		message.emit("Sechs Ladungen liegen auf der Halde. %s" % ("" if claim.at_bedrock() else "%d m tief." % claim.depth))
	progress_worth_saving.emit()
