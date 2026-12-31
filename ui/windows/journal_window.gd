class_name JournalWindow
extends GameWindow
## Tagebuch: laufende Aufträge, Ansehen und ein paar Zahlen.

const GROUPS := {"miners": "Schürfer", "traders": "Händler", "police": "Polizei"}


func _init(state: GameState, quests: QuestLog, way: Callable) -> void:
	super("Tagebuch von " + state.player_name, 720.0)
	var active := quests.active()
	if active.is_empty():
		content.add_child(text_line("Keine offenen Aufträge. Frag die Leute in Dawson nach Arbeit.", 18, true))
	for id in active:
		add_row(QuestLog.data()[id]["title"], "%s\n%s" % [quests.current(id)["text"], way.call(id)], [])
	var book := state.claims
	if book.staked():
		add_row("Claim " + book.staked().name, "Abgesteckt. Lass ihn bei Constable Pike in Dawson eintragen (%s)." % Market.money(ClaimBook.FEE), [])
	for claim in book.owned():
		add_row("Claim " + claim.name, "%s\n%d Arbeiter, %s Gold in der Rinne" % [claim.describe(), claim.workers, Market.weight(claim.caught)], [])
	var words: Array[String] = []
	for group: String in GROUPS:
		words.append("%s: %s" % [GROUPS[group], fame_word(state.fame.get(group, 0))])
	add_row("Ansehen", "\n".join(words), [])
	add_row("Bisher", "%d Pfannen gewaschen, %s Gold gefunden, beste Pfanne %s\n%s verdient, %d von %d Aufträgen erledigt" % [
		state.stats["pans"], Market.weight(state.stats["gold"]), Market.weight(state.stats["best"]),
		Market.money(state.stats["earned"]), quests.done_count(), QuestLog.data().size()], [])


static func fame_word(value: int) -> String:
	if value < 0:
		return "nicht gern gesehen"
	if value == 0:
		return "unbekannt"
	return "bekannt" if value < 3 else ("geschätzt" if value < 6 else "hoch geachtet")
