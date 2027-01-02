class_name BusinessWindow
extends GameWindow
## Bücher eines eigenen Geschäfts: Kasse, Personal, Ware, Preise, Ausbau.

signal edited
signal paid

var _state: GameState
var _shop: Business


func _init(state: GameState, id: String) -> void:
	_shop = state.business.at(id)
	super(_shop.info()["name"], 800.0)
	_state = state
	_refresh()


func _refresh() -> void:
	clear()
	var book := _state.business
	var info := _shop.info()
	var day := floori(_state.clock.hours / 24.0)
	var need := ceili(_shop.demand() / (float(info["guests"]) / float(info["staff"])) - 0.01)
	var advice := "Alle Gäste werden bedient."
	if _shop.staff == 0:
		advice = "Niemand arbeitet hier. So kommt kein Geld herein."
	elif _shop.stock < 1.0:
		advice = "Das Lager ist leer. Bestell Ware nach."
	elif _shop.staff < mini(need, _shop.max_staff()):
		advice = "Es kommen mehr Gäste, als deine Leute schaffen. Stell jemanden ein."
	elif book.rush(_shop.id, day) > 1.5:
		advice = "Heute ist Hochbetrieb!"
	content.add_child(text_line("%s Üblicher Gewinn: etwa %s am Tag. Du hast %s." % [advice, _money(_shop.profit()), Market.money(_state.cents)], 18, true))
	add_row("Kasse: %s" % Market.money(_shop.till), "Der Verwalter bringt dir das Geld jeden Abend." if _shop.manager else "Hol das Geld regelmäßig ab. Volle Kassen locken Diebe an.",
		[button("Einnehmen", _collect, _shop.till > 0)])
	add_row("Personal: %d von %d" % [_shop.staff, _shop.max_staff()], "%s, je %s am Tag. Für den Andrang brauchst du etwa %d. Gezahlt wird abends um zehn." % [info["helpers"], Market.money(info["wage"]), need],
		[button("Entlassen", _change.bind(false), _shop.staff > 0), button("Einstellen", _change.bind(true), _shop.staff < _shop.max_staff())])
	var cost := _shop.restock_price()
	add_row("Lager: %d von %d %s" % [floori(_shop.stock), roundi(_shop.capacity()), info["unit"]], "Voll reicht es etwa drei Tage.",
		[button("Auffüllen: %s" % Market.money(mini(cost, _state.cents)) if cost > 0 else "Voll", _restock, cost > 0 and _state.cents > 0)])
	for item: String in info["accepts"]:
		var amount := _state.backpack.count(item)
		if amount > 0:
			add_row("%s einlagern (du hast %d)" % [Backpack.info(item)["name"], amount], ("Jedes Stück ersetzt Ware für %s." % Market.money(roundi(float(info["accepts"][item]) * float(info["goods"])))),
				[button("Alles einlagern", _deliver.bind(item), _shop.stock + float(info["accepts"][item]) <= _shop.capacity())])
	var prices: Array[Button] = []
	for i in Business.PRICES.size():
		prices.append(button(Business.PRICES[i], _price.bind(i), _shop.price != i))
	add_row("Preise: %s (%s je Gast)" % [Business.PRICES[_shop.price], Market.money(_shop.ticket())], "Ruf: %s. Günstig macht beliebt. Wucher bringt schnell viel und verdirbt den Ruf." % _shop.fame_word(), prices)
	var levels: Array = info["levels"]
	if _shop.level < levels.size():
		var next: Array = levels[_shop.level]
		add_row("Ausbau: %s" % next[0], "Zieht deutlich mehr Gäste an und schafft Platz für drei weitere Angestellte.",
			[button(Market.money(next[1]), _expand, _state.cents >= int(next[1]))])
	else:
		add_row("Ausbau", "Größer geht es nicht. Du hast alles, was Dawson zu bieten hat.", [])
	add_row("Verwalter", "%s am Tag. Füllt das Lager auf und bringt dir jeden Abend die Einnahmen, egal wo du bist." % Market.money(int(info["wage"]) * Business.MANAGER_WAGES),
		[button("Entlassen" if _shop.manager else "Einstellen", _manage)])
	add_row("Bisher", "%d Gäste, %s eingenommen, %s Lohn gezahlt." % [_shop.stats["guests"], Market.money(_shop.stats["earned"]), Market.money(_shop.stats["wages"])], [])


func _money(cents: int) -> String:
	return ("minus " if cents < 0 else "") + Market.money(absi(cents))


func _after() -> void:
	edited.emit()
	_refresh()


func _collect() -> void:
	_state.business.collect(_shop.id, _state)
	paid.emit()
	_after()


func _change(more: bool) -> void:
	if more:
		_state.business.hire(_shop.id, _state)
	else:
		_state.business.dismiss(_shop.id, _state)
	_after()


func _restock() -> void:
	_state.business.restock(_shop.id, _state)
	paid.emit()
	_after()


func _deliver(item: String) -> void:
	_state.business.deliver(_shop.id, item, _state)
	_after()


func _price(level: int) -> void:
	_state.business.set_price(_shop.id, level, _state)
	_after()


func _expand() -> void:
	_state.business.expand(_shop.id, _state)
	paid.emit()
	_after()


func _manage() -> void:
	_state.business.set_manager(_shop.id, not _shop.manager, _state)
	_after()
