class_name Talk
extends RefCounted
## Alles, was Dialogdateien über "talk." abfragen und auslösen können.

## Läuft nach dem Ende des Gesprächs, etwa um den Laden zu öffnen.
var afterwards := Callable()
var shop_requested := Callable()
var ride_requested := Callable()
var horse_bought := Callable()
var canoe_taken := Callable()
var sled_bought := Callable()
var journey_requested := Callable()
## Liefert einen Hinweis auf den nächsten unentdeckten Ort oder "".
var hint_source := Callable()
var wood_requested := Callable()
var duty_requested := Callable()
## Kurze Rückmeldung für den Spieler ("+2,50 $").
var notice := Callable()
var luxury_requested := Callable()

var id := ""
var name: String:
	get:
		return state.player_name
var origin: String:
	get:
		return state.origin

var state: GameState
var quests: QuestLog
var weather: Weather
var working := true

const ORIGINS := {
	"Deutschland": "Deutschland", "Irland": "Irland", "Schweden": "Schweden", "Italien": "Italien",
	"Österreich": "Österreich"}
const RUMORS: Array[String] = [
	"Wo Raben kreisen, liegt etwas. Meistens nichts Gutes, manchmal etwas Wertvolles.",
	"Ein Mann ist im Herbst mit einer Kiste den Goldbach hinauf und ohne Kiste zurück. Dann kam er gar nicht mehr.",
	"Am Zusammenfluss von Goldbach und Eldorado soll das Gold gröber sein als sonst wo.",
	"In der Westschlucht hat einer sein Pferd verloren. Und danach den Verstand.",
	"Im Frühjahr kommen die ersten Schiffe. Dann wird das Mehl billiger und der Schlamm tiefer.",
	"Bei klarem Himmel lohnt es sich, nachts wach zu bleiben. Das Nordlicht kostet nichts.",
	"Einer hat in einer Nacht am Spieltisch seinen ganzen Claim verloren. Am Morgen hat er dort als Knecht angefangen.",
	"Wer am Oberlauf gräbt, braucht Geduld. Wer am Unterlauf gräbt, braucht Nachbarn, die er mag.",
	"Bei Schneesturm bleibt sogar Samuel mit seinem Schlitten in der Stadt. Das sagt alles.",
	"Drüben am Bonanza sollen Männer mit einer einzigen Rinne hundert Dollar am Tag machen. Sagen sie.",
]


func _init(new_state: GameState, log: QuestLog, new_weather: Weather) -> void:
	state = new_state
	quests = log
	weather = new_weather


func begin(resident: String, at_work_now: bool) -> void:
	id = resident
	working = at_work_now
	afterwards = Callable()


## Wahr beim allerersten Gespräch. Danach kennt man sich.
func first() -> bool:
	if state.met.has(id):
		return false
	state.met.append(id)
	return true


func greeting() -> String:
	if weather.kind_at(state.clock.hours) == "storm":
		return "Bei diesem Sturm unterwegs?"
	var hour := state.clock.hour()
	if hour < 5.0 or hour >= 22.0:
		return "So spät noch wach?"
	if hour < 10.5:
		return "Guten Morgen."
	if wealth() >= 4 and id.hash() % 2 == 0:
		return "%s! Die ganze Stadt redet von dir." % state.player_name
	return "Guten Tag." if hour < 17.5 else "Guten Abend."


func origin_place() -> String:
	return ORIGINS.get(state.origin, state.origin)


func rumor() -> String:
	return RUMORS[(state.clock.day() * 5 + id.hash()) % RUMORS.size()]


func forecast() -> String:
	var words := {
		"clear": "klar und kalt", "cloudy": "bewölkt, aber ruhig", "snow": "Schnee", "storm": "ein Sturm. Bleib dann in der Stadt"}
	var soon := weather.kind_at(state.clock.hours + 5.0)
	var later := weather.kind_at(state.clock.hours + 18.0)
	return "In den nächsten Stunden: %s. Danach: %s." % [words[soon], words[later]]


func at_work() -> bool:
	return working


func has(item: String, count := 1) -> bool:
	return state.backpack.count(item) >= count


func take(item: String, count := 1) -> void:
	state.backpack.remove(item, count)
	state.changed.emit()


func gold() -> float:
	return state.gold


func gold_text() -> String:
	return Market.weight(state.gold)


func gold_offer(cents_per_ounce: int) -> String:
	return Market.money(_counter(cents_per_ounce).gold_value(state.gold))


func sell_gold(cents_per_ounce: int) -> void:
	_tell("+ " + Market.money(_counter(cents_per_ounce).sell_gold(state)))


func take_gold(grams: float) -> void:
	state.gold = maxf(0.0, state.gold - grams)
	state.changed.emit()


func can_pay(cents: int) -> bool:
	return state.cents >= cents


func pay(cents: int) -> bool:
	if state.cents < cents:
		return false
	state.cents -= cents
	state.changed.emit()
	return true


func earn(cents: int) -> void:
	state.cents += cents
	state.stats["earned"] += cents
	state.changed.emit()
	_tell("+ " + Market.money(cents))


func earned() -> int:
	return state.stats["earned"]


func earned_text() -> String:
	return Market.money(state.stats["earned"])


func buy(item: String, cents: int) -> bool:
	if state.cents < cents or not state.backpack.add(item):
		return false
	return pay(cents)


## Mehrere Stück auf einmal, etwa ein Päckchen Patronen.
func buy_bundle(item: String, cents: int) -> bool:
	if state.cents < cents or not state.backpack.add(item, Market.bundle(item)):
		return false
	return pay(cents)


## Jemand zeichnet etwas in die Karte ein.
func reveal(x: float, z: float, radius: float) -> void:
	state.explored.reveal(x, z, radius)
	_tell("Deine Karte wurde ergänzt")


func fame(group: String) -> int:
	return state.fame.get(group, 0)


func change_fame(group: String, amount: int) -> void:
	state.fame[group] = fame(group) + amount


func fine() -> int:
	return state.fine


func fine_text() -> String:
	return Market.money(state.fine)


func pay_fine() -> void:
	if Law.pay(state):
		_tell("Buße bezahlt")


func work_text() -> String:
	return "%d Stunden" % ceili(Law.work_hours(state))


## Nach dem Gespräch geht es an die Säge.
func saw_wood() -> void:
	afterwards = wood_requested


func serves(post: String) -> bool:
	return Duty.post(state) == post


func serves_elsewhere(post: String) -> bool:
	return Duty.post(state) not in ["", post]


## Anwerben. Die Uniform gibt es dazu, wenn sie in den Rucksack passt.
func enlist(post: String) -> void:
	Duty.enlist(state, post)
	for other: String in Duty.UNIFORM:
		var item: String = Duty.UNIFORM[other]
		if other != post:
			state.backpack.remove(item, state.backpack.count(item))
		elif not state.backpack.has(item) and state.backpack.add(item):
			_tell("Erhalten: %s" % Backpack.info(item)["name"])
	state.changed.emit()


func quit_service() -> void:
	var item: String = Duty.UNIFORM.get(Duty.post(state), "")
	if item:
		state.backpack.remove(item, state.backpack.count(item))
	Duty.leave(state)


func rank(post: String) -> String:
	return Duty.rank(state, post)


func duty_open(duty: String) -> bool:
	return Duty.is_open(state, duty)


func duty_text(duty: String) -> String:
	var info: Dictionary = Duty.data()[duty]
	return "%s (%d Stunden, %s)" % [info["title"], info["hours"], Market.money(Duty.pay(state, duty))]


func is_worn_out() -> bool:
	return Duty.done_today(state) >= Duty.PER_DAY


## Nach dem Gespräch beginnt die Schicht.
func serve(duty: String) -> void:
	afterwards = duty_requested.bind(duty)


func has_truce() -> bool:
	return Battles.has_truce(state)


func make_truce() -> void:
	state.flags["truce_until"] = "%.1f" % (state.clock.hours + Battles.TRUCE_HOURS)
	_tell("Eine Woche Waffenruhe am Steinbach")


func rob(share: float) -> void:
	state.cents -= int(state.cents * share)
	state.gold -= state.gold * share
	state.changed.emit()
	_tell("Die Beute ist weg")


func hurt(amount: float) -> void:
	state.vitals.health = maxf(5.0, state.vitals.health - amount)
	state.vitals.warmth = maxf(5.0, state.vitals.warmth - amount)


func gift_gold(grams: float) -> void:
	state.add_gold(grams)
	state.changed.emit()
	_tell("+ " + Market.weight(grams) + " Gold")


## Nur einmal, egal bei welchem Polizisten.
func can_report() -> bool:
	return flag("silas") in ["robbed", "fled", "chased"]


func report() -> void:
	set_flag("silas", "reported")
	change_fame("police", 1)
	earn(400)


func has_hint() -> bool:
	return hint_source.is_valid() and hint_source.call() != ""


func hint() -> String:
	return hint_source.call() if hint_source.is_valid() else ""


func flag(key: String) -> String:
	return state.flags.get(key, "")


func set_flag(key: String, value: String) -> void:
	state.flags[key] = value


## Zählt durch, damit Tipps sich abwechseln.
func tip() -> int:
	return state.clock.day() % 3


func is_open(quest: String) -> bool:
	return quests.is_open(quest)


func at(quest: String, step: int) -> bool:
	return quests.step(quest) == step


func ready(quest: String) -> bool:
	return quests.ready(quest)


func is_done(quest: String) -> bool:
	return quests.is_done(quest)


func start(quest: String) -> bool:
	var started := quests.start(quest)
	if started:
		_tell("Neuer Auftrag: %s" % QuestLog.data()[quest]["title"])
	return started


func advance(quest: String) -> void:
	quests.advance(quest)


func finish(quest: String, cents := -1) -> void:
	var paid := quests.finish(quest, cents)
	_tell("Auftrag erledigt" + (": + " + Market.money(paid) if paid > 0 else ""))


func is_cold() -> bool:
	return state.vitals.warmth < 35.0


func is_hungry() -> bool:
	return state.vitals.food < 35.0


func is_hurt() -> bool:
	return state.vitals.health < 80.0


func warm_up() -> void:
	state.vitals.warmth = maxf(state.vitals.warmth, 70.0)


func meal(cents: int) -> void:
	if pay(cents):
		state.vitals.eat(60.0, true)
		warm_up()


func heal(cents: int) -> void:
	if pay(cents):
		state.vitals.health = 100.0
		warm_up()


func open_shop(prices: String) -> void:
	afterwards = shop_requested.bind(prices)


## Rang des Reichtums, 0 bis 5.
func wealth() -> int:
	return Wealth.best(state)


func open_luxury() -> void:
	afterwards = luxury_requested


func ride(cents: int) -> void:
	if weather.kind_at(state.clock.hours) == "storm":
		_tell("Bei diesem Sturm fährt niemand. Warte, bis er vorbei ist.")
		return
	if pay(cents):
		afterwards = ride_requested


## Reise in eine andere Region. Bezahlt wird erst bei der Abfahrt.
func journey(to: String, cents: int) -> void:
	if weather.kind_at(state.clock.hours) == "storm":
		_tell("Bei diesem Sturm fährt niemand. Warte, bis er vorbei ist.")
		return
	afterwards = journey_requested.bind(to, cents)


func carried() -> int:
	return state.stats.get("loads", 0)


func give(item: String) -> bool:
	if not state.backpack.add(item):
		return false
	_tell("Erhalten: %s" % Backpack.info(item)["name"])
	return true


func give_many(item: String, count: int) -> bool:
	if not state.backpack.add(item, count):
		return false
	_tell("Erhalten: %d × %s" % [count, Backpack.info(item)["name"]])
	return true


func news() -> String:
	return state.demand.event()["text"]


func has_staked() -> bool:
	return state.claims.staked() != null


func has_claim() -> bool:
	return not state.claims.owned().is_empty()


func record_claim() -> void:
	if state.claims.record(state):
		_tell("Der Claim gehört dir.")


func has_horse() -> bool:
	return not state.horse.is_empty()


func horse_price() -> String:
	return Market.money(Horse.PRICE)


func buy_horse() -> void:
	if not has_horse() and pay(Horse.PRICE):
		if horse_bought.is_valid():
			horse_bought.call()
		_tell("Du hast jetzt ein Pferd. Mit H rufst du es.")


func has_sled() -> bool:
	return not state.sled.is_empty()


func sled_price() -> String:
	return Market.money(DogSled.PRICE)


func buy_sled() -> void:
	if not has_sled() and pay(DogSled.PRICE):
		state.sled = {"energy": 100.0}
		if sled_bought.is_valid():
			sled_bought.call()
		_tell("Das Gespann gehört dir. Mit H rufst du es.")


## Sekunden des letzten Rennens bei Taktuk.
func race_seconds() -> int:
	return int(state.flags.get("race_time", "999"))


func race_text() -> String:
	return "%d:%02d" % [race_seconds() / 60, race_seconds() % 60]


func race_won() -> bool:
	return race_seconds() <= int(NorthWorld.PAR_SECONDS)


func has_canoe() -> bool:
	return not state.canoe.is_empty()


func canoe_price() -> String:
	return Market.money(Canoe.PRICE)


## Gekauft oder, unter Freunden, geliehen (cents 0).
func take_canoe(cents: int) -> void:
	if not has_canoe() and pay(cents):
		if canoe_taken.is_valid():
			canoe_taken.call()
		_tell("Das Kanu liegt am Ufer vor Tr'ochëk.")


func _counter(cents_per_ounce: int) -> Market:
	var market := Market.new()
	market.gold_cents_per_ounce = cents_per_ounce
	return market


func _tell(text: String) -> void:
	if notice.is_valid():
		notice.call(text)
