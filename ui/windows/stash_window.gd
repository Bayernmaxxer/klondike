class_name StashWindow
extends GameWindow
## Truhe im eigenen Haus: Dinge aus dem Rucksack ablegen und wieder mitnehmen.

signal moved

var _state: GameState
var _stash: Dictionary


func _init(state: GameState, house: String) -> void:
	super("Truhe", 680.0)
	_state = state
	_stash = state.stashes[house]
	_refresh()


func store(id: String, amount: int) -> void:
	amount = mini(amount, _state.backpack.count(id))
	if amount > 0 and _state.backpack.remove(id, amount):
		_stash[id] = int(_stash.get(id, 0)) + amount
		moved.emit()
	_refresh()


func take(id: String, amount: int) -> void:
	amount = mini(amount, int(_stash.get(id, 0)))
	while amount > 0 and not _state.backpack.can_add(id, amount):
		amount -= 1
	if amount > 0 and _state.backpack.add(id, amount):
		_stash[id] = int(_stash[id]) - amount
		if _stash[id] <= 0:
			_stash.erase(id)
		moved.emit()
	_refresh()


func _refresh() -> void:
	clear()
	content.add_child(text_line("In der Truhe", 20))
	if _stash.is_empty():
		content.add_child(text_line("Leer. Hier ist Platz für alles, was du nicht herumtragen willst.", 16, true))
	for id: String in _stash:
		var fits := _state.backpack.can_add(id)
		add_row("%s × %d" % [Backpack.info(id)["name"], _stash[id]], "" if fits else "Passt nicht mehr in den Rucksack",
			[button("1 nehmen", take.bind(id, 1), fits), button("Alles", take.bind(id, 999), fits)])
	content.add_child(text_line(("Im Rucksack (%.1f von %.0f kg)" % [_state.backpack.weight(), Backpack.CAPACITY]).replace(".", ","), 20))
	for id in _state.backpack.ids():
		add_row("%s × %d" % [Backpack.info(id)["name"], _state.backpack.count(id)], "", [button("1 ablegen", store.bind(id, 1)), button("Alles", store.bind(id, 999))])
