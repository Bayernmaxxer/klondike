class_name BusinessBook
extends RefCounted
## Alle Geschäfte der Figur. Sie laufen weiter, auch wenn die Figur schläft oder in einer anderen Gegend ist.

signal message(text: String)
signal changed

const THEFT_CHANCE := 0.10
const THEFT_SHARE := 0.35
## Längere Abwesenheit wird nicht nachgerechnet.
const LONGEST := 24 * 40

var list := {}
## Bis zu dieser vollen Stunde ist gerechnet. -1 = noch nie.
var hours := -1
## Die Figur arbeitet in diesem Geschäft gerade mit.
var helping := ""
var seed_value := 0


func _init() -> void:
	for id: String in Business.data():
		var shop := Business.new()
		shop.id = id
		list[id] = shop


func at(id: String) -> Business:
	return list[id]


func owned() -> Array[Business]:
	var result: Array[Business] = []
	for shop: Business in list.values():
		if shop.owned:
			result.append(shop)
	return result


func buy(id: String, state: GameState) -> bool:
	var shop := at(id)
	var cents := int(shop.info()["cents"])
	if shop.owned or state.cents < cents:
		return false
	state.cents -= cents
	shop.owned = true
	# Zum Anfang gehören ein Angestellter und ein volles Lager.
	shop.staff = 1
	shop.stock = shop.capacity()
	hours = floori(state.clock.hours) if owned().size() == 1 else hours
	state.fame["traders"] = state.fame.get("traders", 0) + 1
	_done(state)
	return true


func hire(id: String, state: GameState) -> bool:
	var shop := at(id)
	if not shop.owned or shop.staff >= shop.max_staff():
		return false
	shop.staff += 1
	_done(state)
	return true


func dismiss(id: String, state: GameState) -> void:
	at(id).staff = maxi(0, at(id).staff - 1)
	_done(state)


func set_manager(id: String, on: bool, state: GameState) -> void:
	at(id).manager = on
	_done(state)


func set_price(id: String, price: int, state: GameState) -> void:
	at(id).price = clampi(price, 0, 2)
	_done(state)


func expand(id: String, state: GameState) -> bool:
	var shop := at(id)
	var levels: Array = shop.info()["levels"]
	if not shop.owned or shop.level >= levels.size() or state.cents < int(levels[shop.level][1]):
		return false
	state.cents -= int(levels[shop.level][1])
	shop.level += 1
	_done(state)
	return true


## Füllt das Lager, soweit das Geld reicht.
func restock(id: String, state: GameState) -> int:
	var shop := at(id)
	var paid := mini(shop.restock_price(), state.cents)
	if paid <= 0:
		return 0
	state.cents -= paid
	shop.stock = minf(shop.capacity(), shop.stock + paid / float(shop.info()["goods"]))
	_done(state)
	return paid


## Eigene Beute ins Lager legen. Liefert, wie viele Stücke angenommen wurden.
func deliver(id: String, item: String, state: GameState) -> int:
	var shop := at(id)
	var value := float((shop.info()["accepts"] as Dictionary).get(item, 0.0))
	var count := 0
	while value > 0.0 and shop.stock + value <= shop.capacity() + 0.001 and state.backpack.remove(item):
		shop.stock += value
		count += 1
	if count > 0:
		_done(state)
	return count


func collect(id: String, state: GameState) -> int:
	var paid := at(id).till
	if paid > 0:
		at(id).till = 0
		_bank(paid, state)
		_done(state)
	return paid


## Gewöhnlicher Gewinn aller Geschäfte am Tag.
func profit() -> int:
	return owned().reduce(func(sum: int, shop: Business) -> int: return sum + shop.profit(), 0)


## Rechnet alle vollen Stunden bis jetzt nach.
func advance(to: float, state: GameState, weather: Weather) -> void:
	var goal := floori(to)
	if hours < 0 or owned().is_empty():
		hours = goal
		return
	hours = maxi(hours, goal - LONGEST)
	while hours < goal:
		var hour := posmod(hours, 24)
		if hour >= Business.OPEN and hour < Business.CLOSE:
			var kind := weather.kind_at(hours + 0.5)
			for shop in owned():
				shop.serve(kind, rush(shop.id, hours / 24), helping == shop.id)
		hours += 1
		if posmod(hours, 24) == Business.CLOSE:
			_close(state)


## Laune des Tages: meistens gewöhnlich, manchmal Hochbetrieb oder tote Hose.
func rush(id: String, day: int) -> float:
	var luck := _chance(id, day, 1)
	return 1.8 if luck < 0.10 else 0.6 if luck < 0.18 else 1.0


func _close(state: GameState) -> void:
	var day := hours / 24
	var total := 0
	var lines: Array[String] = []
	for shop in owned():
		total += shop.today
		if rush(shop.id, day) > 1.5 and shop.today > 0:
			lines.append("%s: Hochbetrieb!" % shop.info()["name"])
		_pay(shop, state, lines)
		if shop.stock < 1.0 and not shop.manager:
			lines.append("%s: Das Lager ist leer." % shop.info()["name"])
		shop.close_day()
		if shop.manager:
			_manage(shop, state)
		elif shop.till > float(shop.info()["guests"]) * float(shop.info()["ticket"]) * shop.growth() * 1.5 and _chance(shop.id, day, 2) < THEFT_CHANCE:
			var lost := roundi(shop.till * THEFT_SHARE)
			shop.till -= lost
			lines.append("%s: Einbruch! Aus der vollen Kasse fehlen %s." % [shop.info()["name"], Market.money(lost)])
	lines.push_front("Feierabend. Deine Geschäfte haben heute %s eingenommen." % Market.money(total))
	message.emit("\n".join(lines))
	_done(state)


## Lohn kommt aus der Kasse, dann aus deiner Tasche.
func _pay(shop: Business, state: GameState, lines: Array[String]) -> void:
	var due := shop.wages()
	if shop.till + state.cents < due:
		shop.staff = 0
		shop.manager = false
		shop.fame = maxf(Business.WORST, shop.fame - 0.15)
		lines.append("%s: Kein Geld für den Lohn. Alle sind gegangen." % shop.info()["name"])
		return
	var from_till := mini(due, shop.till)
	shop.till -= from_till
	state.cents -= due - from_till
	shop.stats["wages"] += due


## Der Verwalter füllt das Lager aus der Kasse und bringt dir den Rest.
func _manage(shop: Business, state: GameState) -> void:
	var goods := mini(shop.restock_price(), shop.till)
	shop.till -= goods
	shop.stock = minf(shop.capacity(), shop.stock + goods / float(shop.info()["goods"]))
	_bank(shop.till, state)
	shop.till = 0


func _bank(cents: int, state: GameState) -> void:
	state.cents += cents
	state.stats["earned"] += cents


func _chance(id: String, day: int, kind: int) -> float:
	return float(hash([seed_value, id, day, kind]) % 10007) / 10007.0


func _done(state: GameState) -> void:
	state.changed.emit()
	changed.emit()


func save_state() -> Dictionary:
	var shops := {}
	for shop in owned():
		shops[shop.id] = shop.save_state()
	return {"hours": hours, "shops": shops}


func load_state(state: Variant) -> void:
	if not state is Dictionary:
		return
	hours = int(state.get("hours", -1))
	var shops: Variant = state.get("shops", {})
	if shops is Dictionary:
		for id: String in shops:
			if list.has(id) and shops[id] is Dictionary:
				at(id).load_state(shops[id])
