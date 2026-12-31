class_name BackpackWindow
extends GameWindow
## Rucksack und Überblick über das bisher Erreichte.

signal place_requested(kind: String)
signal eaten

var _state: GameState


func _init(state: GameState) -> void:
	super("Rucksack")
	_state = state
	_refresh()


func _refresh() -> void:
	clear()
	content.add_child(text_line("%s   ·   %s Goldstaub" % [Market.money(_state.cents), Market.weight(_state.gold)], 20))
	content.add_child(text_line(("Gewicht: %.1f von %.0f kg" % [_state.backpack.weight(), Backpack.CAPACITY]).replace(".", ","), 16, true))
	for id in _state.backpack.ids():
		var info := Backpack.info(id)
		var amount := _state.backpack.count(id)
		var buttons := []
		if info.has("food") and not info.has("cook"):
			buttons.append(button("Essen", _eat.bind(id), _state.vitals.food < 99.0))
		if id == "tent":
			buttons.append(button("Aufstellen", _place.bind("tent")))
		if id == "firewood":
			buttons.append(button("Feuer machen", _place.bind("fire"), amount >= Camp.FIRE_WOOD))
		add_row(info["name"] + (" × %d" % amount if amount > 1 else ""), info["text"], buttons)
	var stats := _state.stats
	content.add_child(text_line("Bisher: %d Pfannen, %s Gold gefunden, beste Ausbeute %s, %s verdient" % [
		stats["pans"], Market.weight(stats["gold"]), Market.weight(stats["best"]), Market.money(int(stats["earned"]))], 16, true))


func _eat(id: String) -> void:
	if _state.backpack.remove(id):
		_state.vitals.eat(Backpack.info(id)["food"], false)
		eaten.emit()
		_refresh()


func _place(kind: String) -> void:
	close()
	place_requested.emit(kind)
