class_name Market
extends RefCounted
## Preise eines Händlers. Geld wird in ganzen Cent gerechnet, Gold in Gramm.

const GRAMS_PER_OUNCE := 31.1035

var gold_cents_per_ounce := 1600.0
var sell_share := 0.5
var goods := {}
## Dinge, die der Händler nur ankauft, mit festem Preis.
var wanted := {}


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
	return int(goods[id])


## Was der Händler für ein gebrauchtes Ding zahlt.
func offer(id: String) -> int:
	if wanted.has(id):
		return int(wanted[id])
	return floori(price(id) * sell_share / bundle(id)) if goods.has(id) else 0


## So viele Stück gibt es für einen Kaufpreis.
static func bundle(id: String) -> int:
	return int(Backpack.info(id).get("bundle", 1))


func buy(state: GameState, id: String) -> String:
	if state.cents < price(id):
		return "Dafür reicht dein Geld nicht."
	if not state.backpack.add(id, bundle(id)):
		return "Das ist zu schwer für deinen Rucksack."
	state.cents -= price(id)
	state.changed.emit()
	return ""


func sell(state: GameState, id: String) -> int:
	var paid := offer(id)
	if paid <= 0 or not state.backpack.remove(id):
		return 0
	state.cents += paid
	state.changed.emit()
	return paid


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
	return "%d,%02d $" % [cents / 100, cents % 100]


static func weight(grams: float) -> String:
	return ("%.1f g" % grams).replace(".", ",") if grams >= 0.05 or grams == 0.0 else "unter 0,1 g"
