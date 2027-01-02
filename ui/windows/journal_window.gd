class_name JournalWindow
extends GameWindow
## Tagebuch: laufende Aufträge, Ansehen und ein paar Zahlen.

const GROUPS := {"miners": "Schürfer", "traders": "Händler", "police": "Polizei", "cavalry": "US-Kavallerie", "steinbach": "Leute vom Steinbach", "cape": "Jäger vom Ostkap", "trondek": "Tr'ondëk Hwëch'in", "tlingit": "Tlingit"}


func _init(state: GameState, quests: QuestLog, way: Callable) -> void:
	super("Tagebuch von " + state.player_name, 720.0)
	var active := quests.active()
	if active.is_empty():
		content.add_child(text_line("Keine offenen Aufträge. Frag die Leute in Dawson nach Arbeit.", 18, true))
	for id in active:
		add_row(QuestLog.data()[id]["title"], "%s\n%s" % [quests.current(id)["text"], way.call(id)], [])
	var seen := FindsWorld.seen_count(state)
	var pages: Array[String] = []
	for id: String in FindsWorld.data():
		if FindsWorld.has_seen(state, id):
			pages.append("%s\n%s" % [FindsWorld.data()[id]["title"], FindsWorld.data()[id]["text"]])
	if pages.is_empty():
		pages.append("Noch nichts. Es heißt, Raben kreisen über allem, was der Schnee nicht ganz verdeckt hat.")
	add_row("Entdeckungen: %d von %d" % [seen, FindsWorld.data().size()], "\n\n".join(pages), [])
	var moments: Array[String] = []
	for id: String in Moments.data():
		if Moments.has_seen(state, id):
			moments.append("%s\n%s" % [Moments.data()[id]["title"], Moments.data()[id]["text"]])
	if moments.size() > 0:
		add_row("Augenblicke: %d von %d" % [moments.size(), Moments.data().size()], "\n\n".join(moments), [])
	var pieces := FindsWorld.map_pieces(state)
	if pieces > 0 and not FindsWorld.is_done(state, "treasure"):
		add_row("Die zerrissene Karte", "%d von %d Stücken. %s" % [pieces, FindsWorld.MAP_PIECES, "Der Ort ist auf deiner Karte angekreuzt. Nimm eine Schaufel mit." if pieces >= FindsWorld.MAP_PIECES else "Irgendwo da draußen liegt der Rest."], [])
	var book := state.claims
	if book.staked():
		add_row("Claim " + book.staked().name, "Abgesteckt. Lass ihn bei Constable Pike in Dawson eintragen (%s)." % Market.money(ClaimBook.FEE), [])
	for claim in book.owned():
		add_row("Claim " + claim.name, "%s\n%d Arbeiter, %s Gold in der Rinne" % [claim.describe(), claim.workers, Market.weight(claim.caught)], [])
	for shop in state.business.owned():
		add_row(shop.info()["name"], "%d Angestellte, Lager %d %%, in der Kasse %s\nÜblicher Gewinn: %s am Tag" % [shop.staff, roundi(shop.stock / shop.capacity() * 100.0), Market.money(shop.till),
			("minus " if shop.profit() < 0 else "") + Market.money(absi(shop.profit()))], [])
	add_row("Vermögen: %s" % Market.money(Wealth.worth(state)), "Rang: %s%s" % [Wealth.title(state), "" if Wealth.best(state) >= Wealth.RANKS.size() - 1 else ". Der nächste Rang beginnt bei %s." % Market.money(Wealth.RANKS[Wealth.best(state) + 1][0])], [])
	var words: Array[String] = []
	for group: String in GROUPS:
		words.append("%s: %s" % [GROUPS[group], fame_word(state.fame.get(group, 0))])
	if state.fine > 0:
		words.append("Offene Buße: %s. Zahl sie bei Constable Pike oder säg dafür Holz." % Market.money(state.fine))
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
