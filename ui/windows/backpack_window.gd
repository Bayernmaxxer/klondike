class_name BackpackWindow
extends GameWindow
## Rucksack und Überblick über das bisher Erreichte.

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
		add_row(info["name"] + (" × %d" % amount if amount > 1 else ""), info["text"], [])
	var stats := _state.stats
	content.add_child(text_line("Bisher: %d Pfannen, %s Gold gefunden, beste Ausbeute %s, %s verdient" % [
		stats["pans"], Market.weight(stats["gold"]), Market.weight(stats["best"]), Market.money(int(stats["earned"]))], 16, true))
