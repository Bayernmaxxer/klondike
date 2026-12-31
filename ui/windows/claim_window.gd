class_name ClaimWindow
extends GameWindow
## Verwaltung eines Claims: Stand der Arbeit, Arbeiter und Abrechnung.

signal edited

var _state: GameState
var _claim: Claim


func _init(state: GameState, claim: Claim) -> void:
	super("Claim " + claim.name, 720.0)
	_state = state
	_claim = claim
	_refresh()


func _refresh() -> void:
	clear()
	var book := _state.claims
	content.add_child(text_line(_claim.describe(), 18, true))
	add_row("Schacht", "%d m tief%s" % [_claim.depth, ", auf Fels" if _claim.at_bedrock() else ""], [])
	add_row("Halde und Rinne", "%d Ladungen warten. %s" % [_claim.loads, "In der Rinne liegen %s Gold." % Market.weight(_claim.caught) if _claim.has_sluice else "Ohne Waschrinne bleibt das Gold im Kies."], [])
	add_row("Arbeiter: %d von %d" % [_claim.workers, Claim.MAX_WORKERS],
		"Jeder kostet %s am Tag, zahlbar um Mitternacht. Sie tauen auf und graben von 7 bis 19 Uhr. Bleibt der Lohn aus, gehen sie." % Market.money(Claim.WAGE),
		[button("Entlassen", _change.bind(false), _claim.workers > 0), button("Anheuern", _change.bind(true), _claim.workers < Claim.MAX_WORKERS and _state.cents >= Claim.WAGE * (_claim.workers + 1))])
	add_row("Abrechnung", "Bisher %s Gold geholt, %s Lohn gezahlt.\nAlle deine Claims zusammen: %d, Löhne pro Tag: %s" % [
		Market.weight(_claim.stats["gold"]), Market.money(int(_claim.stats["wages"])), book.owned().size(), Market.money(book.wages())], [])


func _change(more: bool) -> void:
	if more:
		_state.claims.hire(_claim)
	else:
		_state.claims.dismiss(_claim)
	edited.emit()
	_refresh()
