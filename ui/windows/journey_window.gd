class_name JourneyWindow
extends GameWindow
## Weite Reise mit dem eigenen Gespann: Ziel wählen, Proviant zahlen, losfahren.

signal chosen(to: String, cents: int)


func _init(state: GameState) -> void:
	super("Wohin mit dem Gespann?", 620.0)
	for id: String in RegionStore.data():
		# Von draußen führt jeder Weg über den Klondike.
		if id == state.region or (state.region != RegionStore.HOME and id != RegionStore.HOME):
			continue
		var info := RegionStore.info(id)
		var trip: Dictionary = info.get("journey", {"cents": 0, "text": "Zurück an den Yukon. Die Hunde kennen den Weg und haben es eilig."})
		var cents := int(trip["cents"])
		var can := state.cents >= cents
		add_row(info["name"], "%s\n%d Tage unterwegs%s" % [trip["text"], roundi(hours(state.region, id) / 24.0), "" if can else ". Für den Proviant fehlen dir %s." % Market.money(cents - state.cents)],
			[button("Losfahren" + (" (%s)" % Market.money(cents) if cents else ""), func() -> void:
				close()
				chosen.emit(id, cents), can)])
	content.add_child(text_line("Im Preis sind Proviant und Hundefutter. Pferd, Kanu und Lager bleiben hier und warten.", 16, true))


## Reisezeit zwischen zwei Regionen in Spielstunden.
static func hours(from: String, to: String) -> float:
	return float(RegionStore.info(to if to != RegionStore.HOME else from).get("journey", {"hours": 72})["hours"])
