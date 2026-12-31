class_name MealWindow
extends GameWindow
## Essen am Feuer: Warmes sättigt mehr und wärmt.

signal eaten

var _state: GameState


func _init(state: GameState) -> void:
	super("Am Feuer", 640.0)
	_state = state
	_refresh()


func _refresh() -> void:
	clear()
	content.add_child(text_line("Sättigung %d von 100, Wärme %d von 100" % [roundi(_state.vitals.food), roundi(_state.vitals.warmth)]))
	var any := false
	for id in _state.backpack.ids():
		var info := Backpack.info(id)
		if info.has("food"):
			any = true
			add_row("%s × %d" % [info["name"], _state.backpack.count(id)], "Warm: +%d Sättigung und etwas Wärme" % roundi(info["food"] * 1.4),
				[button("Zubereiten und essen", _eat.bind(id), _state.vitals.food < 99.0)])
	if not any:
		content.add_child(text_line("Du hast nichts Essbares dabei. Der Händler verkauft Bohnen, Speck und Mehl.", 18, true))


func _eat(id: String) -> void:
	if _state.backpack.remove(id):
		_state.vitals.eat(Backpack.info(id)["food"], true)
		eaten.emit()
		_refresh()
