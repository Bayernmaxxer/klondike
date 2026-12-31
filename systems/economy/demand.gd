class_name Demand
extends RefCounted
## Angebot und Nachfrage: Wer viel verkauft, drückt den Preis, wer viel kauft, treibt ihn. Dazu kommen Nachrichten aus aller Welt.

## Ein Verkauf senkt den Preis um diesen Anteil.
const SELL_PUSH := 0.05
const BUY_PUSH := 0.03
## Nach so vielen Stunden ist etwa ein Drittel des Drucks noch da.
const RECOVERY_HOURS := 30.0
const LOWEST := 0.45
const HIGHEST := 1.8
const EVENT_DAYS := 3
const GROUPS := {
	"food": ["bread", "beans", "bacon", "flour"], "fur": ["hide", "wolf_pelt", "hare_fur"], "meat": ["meat"],
	"tools": ["shovel", "axe", "pickaxe", "sluice", "gold_pan", "rifle", "cartridges"], "warm": ["coat", "mittens", "fur_cap", "tent", "firewood"]}
const EVENTS: Array[Dictionary] = [
	{"text": "Nichts Besonderes. Die Preise sind, wie sie sind, nämlich unverschämt.", "food": 1.0},
	{"text": "Eine Ladung Proviant steckt am Lake Bennett im Eis fest. Mehl, Bohnen und Speck werden teuer.", "food": 1.45, "meat": 1.5},
	{"text": "Ein Pelzhändler aus Skagway ist in der Stadt und kauft jedes Fell.", "fur": 1.45},
	{"text": "Zwei Schürfer haben aufgegeben und ihr ganzes Werkzeug verkauft. Jetzt ist es billig zu haben.", "tools": 0.75},
	{"text": "Alle reden von einem harten Kälteeinbruch. Mäntel und Holz sind gefragt.", "warm": 1.35},
	{"text": "Das Hotel gibt ein Festessen und sucht frisches Fleisch.", "meat": 1.7},
	{"text": "Mehrere Schlitten mit Lebensmitteln sind durchgekommen. Es gibt sogar Butter!", "food": 0.75},
]

## Druck je Laden und Ware: {"dawson_store": {"hide": -2.0}}, negativ = überversorgt.
var pressure := {}
var seed_value := 0
var hours := 0.0


func event() -> Dictionary:
	var number := int(hours / 24.0) / EVENT_DAYS
	# Direkt hintereinander kommt nie dieselbe Nachricht.
	var pick := posmod(hash([seed_value, number]), EVENTS.size())
	if number > 0 and pick == posmod(hash([seed_value, number - 1]), EVENTS.size()):
		pick = (pick + 1) % EVENTS.size()
	return EVENTS[pick]


func factor(store: String, id: String) -> float:
	var result := exp(float((pressure.get(store, {}) as Dictionary).get(id, 0.0)))
	for group: String in GROUPS:
		if (GROUPS[group] as Array).has(id):
			result *= float(event().get(group, 1.0))
	var day := hours / 24.0
	result *= 1.0 + 0.07 * sin(day * 0.9 + hash(store + id) % 7)
	return clampf(result, LOWEST, HIGHEST)


## `amount` > 0: der Spieler kauft, < 0: er verkauft.
func trade(store: String, id: String, amount: int) -> void:
	var goods: Dictionary = pressure.get_or_add(store, {})
	goods[id] = clampf(float(goods.get(id, 0.0)) + amount * (BUY_PUSH if amount > 0 else SELL_PUSH), -0.9, 0.6)


func advance(new_hours: float) -> void:
	var passed := new_hours - hours
	hours = new_hours
	if passed <= 0.0:
		return
	var fade := exp(-passed / RECOVERY_HOURS)
	for goods: Dictionary in pressure.values():
		for id: String in goods.keys():
			goods[id] *= fade
			if absf(goods[id]) < 0.004:
				goods.erase(id)


func save_state() -> Dictionary:
	return pressure


func load_state(state: Variant) -> void:
	pressure = {}
	if state is Dictionary:
		for store: String in state:
			if state[store] is Dictionary:
				pressure[store] = state[store]
