class_name Wealth
extends RefCounted
## Wie reich die Figur ist: Geld, Gold, Häuser, Geschäfte und Luxus zusammen.

## Ab so vielen Cent gilt der Rang.
const RANKS: Array[Array] = [
	[0, "Habenichts", ""],
	[20000, "Goldsucher", "Zweihundert Dollar! Zu Hause wäre das ein halbes Jahr Arbeit."],
	[150000, "Geschäftsmann", "Die Leute merken sich jetzt deinen Namen."],
	[1000000, "Wohlhabender Bürger", "Zehntausend Dollar. Der Bürgermeister grüßt zuerst."],
	[5000000, "Goldbaron", "Wer in Dawson etwas will, fragt dich."],
	[15000000, "König vom Klondike", "Reicher ist hier keiner mehr. Und du kamst mit zwei Dollar an."]]


static func worth(state: GameState) -> int:
	var total := state.cents + floori(state.gold / Market.GRAMS_PER_OUNCE * 1600.0)
	for house: String in state.stashes:
		total += int((Interiors.houses().get(house, {}) as Dictionary).get("cents", 0))
	for claim in state.claims.owned():
		total += ClaimBook.PRICE
	for shop in state.business.owned():
		total += shop.worth() + shop.till
	for id: String in state.luxuries:
		if not Luxury.info(id).get("again", false):
			total += int(Luxury.info(id)["cents"])
	return total


static func rank(state: GameState) -> int:
	var total := worth(state)
	var result := 0
	for i in RANKS.size():
		if total >= int(RANKS[i][0]):
			result = i
	return result


static func title(state: GameState) -> String:
	return RANKS[best(state)][1]


## Der höchste Rang, den die Figur je hatte. Den nimmt einem niemand mehr.
static func best(state: GameState) -> int:
	return clampi(int(state.flags.get("wealth", "0")), 0, RANKS.size() - 1)


## Merkt sich einen neuen Rang. Liefert ihn oder -1.
static func rise(state: GameState) -> int:
	var now := rank(state)
	if now <= best(state):
		return -1
	state.flags["wealth"] = str(now)
	return now
