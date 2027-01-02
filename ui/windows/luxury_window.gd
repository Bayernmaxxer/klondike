class_name LuxuryWindow
extends GameWindow
## Salon Fontaine: alles, was niemand braucht und jeder will.

signal bought(id: String)

var _state: GameState


func _init(state: GameState) -> void:
	super("Salon Fontaine", 800.0)
	_state = state
	_refresh()


func _refresh() -> void:
	clear()
	content.add_child(text_line("Du hast %s. Alles zusammen bist du %s wert: %s." % [Market.money(_state.cents), Market.money(Wealth.worth(_state)), Wealth.title(_state)], 18, true))
	for group: Dictionary in Luxury.data().values():
		content.add_child(text_line(group["title"], 21))
		for id: String in group["items"]:
			var thing: Dictionary = group["items"][id]
			var problem := Luxury.problem(_state, id)
			var mine: bool = Luxury.has(_state, id) and not thing.get("again", false)
			add_row(thing["name"], thing["text"] + ("" if mine or problem.is_empty() else "\n" + problem),
				[button("Gehört dir" if mine else Market.money(thing["cents"]), _buy.bind(id), problem.is_empty())])


func _buy(id: String) -> void:
	if Luxury.buy(_state, id):
		bought.emit(id)
	_refresh()
