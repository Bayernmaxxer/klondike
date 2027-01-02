class_name Market
extends RefCounted
## Preise eines Händlers. Geld wird in ganzen Cent gerechnet, Gold in Gramm.

const GRAMS_PER_OUNCE := 31.1035

var gold_cents_per_ounce := 1600.0
var sell_share := 0.5
var goods := {}
## Dinge, die der Händler nur ankauft, mit festem Preis.
var wanted := {}
## Angebot und Nachfrage, null = feste Preise.
var demand: Demand
var place := ""
## Rabatt oder Aufschlag nach Ansehen, gilt nur beim Kaufen.
var favor := 1.0


static func load_from(path: String) -> Market:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	var market := Market.new()
	market.gold_cents_per_ounce = data["gold_cents_per_ounce"]
	market.sell_share = data["sell_share"]
	market.goods = data["goods"]
	market.wanted = data.get("wanted", {})
	return market


func gold_value(grams: float) -> int:
	return floori(grams / GRAMS_PER_OUNCE * gold_cents_per_ounce + 0.0001)


func price(id: String) -> int:
	return maxi(1, roundi(int(goods[id]) * _factor(id) * favor))


## Was der Händler für ein gebrauchtes Ding zahlt.
func offer(id: String) -> int:
	if wanted.has(id):
		return maxi(1, floori(int(wanted[id]) * _factor(id)))
	return floori(roundi(int(goods[id]) * _factor(id)) * sell_share / bundle(id)) if goods.has(id) else 0


## So viele Stück gibt es für einen Kaufpreis.
static func bundle(id: String) -> int:
	return int(Backpack.info(id).get("bundle", 1))


func buy(state: GameState, id: String) -> String:
	if state.cents < price(id):
		return "Dafür reicht dein Geld nicht."
	if not state.backpack.add(id, bundle(id)):
		return "Das ist zu schwer für deinen Rucksack."
	state.cents -= price(id)
	if demand:
		demand.trade(place, id, 1)
	state.changed.emit()
	return ""


func sell(state: GameState, id: String) -> int:
	var paid := offer(id)
	if paid <= 0 or not state.backpack.remove(id):
		return 0
	state.cents += paid
	if demand:
		demand.trade(place, id, -1)
	state.changed.emit()
	return paid


## -1 = billiger als sonst, 0 = üblich, 1 = teurer.
func trend(id: String) -> int:
	var now := _factor(id)
	return 1 if now > 1.12 else (-1 if now < 0.88 else 0)


func _factor(id: String) -> float:
	return demand.factor(place, id) if demand else 1.0


func sell_gold(state: GameState) -> int:
	var paid := gold_value(state.gold)
	if paid <= 0:
		return 0
	state.gold = 0.0
	state.cents += paid
	state.stats["earned"] += paid
	state.changed.emit()
	return paid


static func money(cents: int) -> String:
	var whole := str(cents / 100)
	for i in range(whole.length() - 3, 0, -3):
		whole = whole.insert(i, ".")
	return "%s,%02d $" % [whole, cents % 100]


static func weight(grams: float) -> String:
	return ("%.1f g" % grams).replace(".", ",") if grams >= 0.05 or grams == 0.0 else "unter 0,1 g"
