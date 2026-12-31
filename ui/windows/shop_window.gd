class_name ShopWindow
extends GameWindow
## Kaufen und Verkaufen bei einem Händler.

signal traded

var _state: GameState
var _market: Market
var _answer := "Gold wird gewogen, dann wird bezahlt. So einfach ist das."


func _init(state: GameState, market: Market, title := "Handelsposten") -> void:
	super(title, 780.0)
	_state = state
	_market = market
	_refresh()


func _refresh() -> void:
	clear()
	content.add_child(text_line("„%s“" % _answer, 18, true))
	content.add_child(text_line(("Du hast %s und %s Goldstaub. Rucksack: %.1f von %.0f kg." % [
		Market.money(_state.cents), Market.weight(_state.gold), _state.backpack.weight(), Backpack.CAPACITY]), 18))
	var value := _market.gold_value(_state.gold)
	add_row("Goldstaub verkaufen", "Er zahlt %s für die Unze (31,1 g)." % Market.money(int(_market.gold_cents_per_ounce)),
		[button("Alles verkaufen: %s" % Market.money(value), _sell_gold, value > 0)])
	for id: String in _market.wanted:
		var amount := _state.backpack.count(id)
		if amount > 0:
			add_row("%s (du hast %d)" % [Backpack.info(id)["name"], amount], Backpack.info(id)["text"] + _trend(id),
				[button("Verkaufen: %s" % Market.money(_market.offer(id)), _sell.bind(id)), button("Alle", _sell_all.bind(id), amount > 1)])
	for id: String in _market.goods:
		var info := Backpack.info(id)
		var owned := _state.backpack.count(id)
		var buttons := [button("Kaufen: %s" % Market.money(_market.price(id)), _buy.bind(id), _state.cents >= _market.price(id))]
		if owned > 0:
			buttons.push_front(button("Verkaufen: %s" % Market.money(_market.offer(id)), _sell.bind(id)))
		add_row(info["name"] + (" (du hast %d)" % owned if owned else ""), info["text"] + _trend(id), buttons)


func _trend(id: String) -> String:
	return ["", "\nGerade teuer.", "\nGerade billig."][_market.trend(id)]


func _sell_gold() -> void:
	var paid := _market.sell_gold(_state)
	_answer = "Feiner Staub. %s, wie abgemacht." % Market.money(paid)
	traded.emit()
	_refresh()


func _buy(id: String) -> void:
	var problem := _market.buy(_state, id)
	_answer = problem if problem else "Eine gute Wahl. Pass gut darauf auf."
	traded.emit()
	_refresh()


func _sell_all(id: String) -> void:
	var paid := 0
	while _state.backpack.has(id):
		paid += _market.sell(_state, id)
	_answer = "Alles zusammen: %s." % Market.money(paid)
	traded.emit()
	_refresh()


func _sell(id: String) -> void:
	var paid := _market.sell(_state, id)
	_answer = "Gute Ware. %s dafür." % Market.money(paid) if _market.wanted.has(id) else "Gebraucht ist gebraucht. Mehr als %s ist nicht drin." % Market.money(paid)
	traded.emit()
	_refresh()
