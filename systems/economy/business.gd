class_name Business
extends RefCounted
## Ein eigenes Geschäft in Dawson: Andrang, Personal, Ware, Preise, Ruf und Kasse. Gerechnet wird Stunde für Stunde.

const FILE := "res://data/business/business.json"
const OPEN := 8
const CLOSE := 22
const PRICES: Array[String] = ["Günstig", "Üblich", "Wucher"]
## Je Preisstufe: Anteil am üblichen Preis, Andrang, Änderung des Rufs am Tag.
const PRICE_TABLE: Array[Array] = [[0.8, 1.2, 0.05], [1.0, 1.0, 0.01], [1.5, 0.75, -0.07]]
const WORST := 0.5
const BEST := 1.3
## So viele Tage reicht ein volles Lager bei vollem Andrang.
const STOCK_DAYS := 3
## Wer selbst mit anpackt, schafft so viel wie zwei Angestellte.
const OWN_HANDS := 2.0
const MANAGER_WAGES := 3

static var _data := {}

var id := ""
var owned := false
var level := 0
var staff := 0
var manager := false
var price := 1
var fame := 1.0
var stock := 0.0
## Cent in der Kasse.
var till := 0
var stats := {"earned": 0, "guests": 0, "wages": 0}
## Einnahmen des laufenden Tages.
var today := 0
var _waiting := 0.0


static func data() -> Dictionary:
	if _data.is_empty():
		_data = JSON.parse_string(FileAccess.get_file_as_string(FILE))
	return _data


func info() -> Dictionary:
	return data()[id]


func max_staff() -> int:
	return int(info()["staff"]) + 1 + level * 3


func growth() -> float:
	return 1.0 if level == 0 else float(info()["levels"][level - 1][2])


func capacity() -> float:
	return float(info()["guests"]) * growth() * STOCK_DAYS


## Gäste am Tag, die kommen wollen.
func demand(weather := "clear") -> float:
	return float(info()["guests"]) * growth() * fame * float(PRICE_TABLE[price][1]) * (float(info()["storm"]) if weather == "storm" else 1.0)


## Gäste am Tag, die deine Leute schaffen.
func service(helping := false) -> float:
	return (staff + (OWN_HANDS if helping else 0.0)) * float(info()["guests"]) / float(info()["staff"])


func ticket() -> int:
	return roundi(float(info()["ticket"]) * float(PRICE_TABLE[price][0]))


func wages() -> int:
	return int(info()["wage"]) * (staff + (MANAGER_WAGES if manager else 0))


## Was an einem gewöhnlichen Tag nach Ware und Lohn übrig bleibt.
func profit() -> int:
	return roundi(minf(demand(), service()) * (ticket() - int(info()["goods"]))) - wages()


func worth() -> int:
	var total := int(info()["cents"])
	for i in level:
		total += int(info()["levels"][i][1])
	return total


func restock_price() -> int:
	return ceili(maxf(0.0, capacity() - stock) * float(info()["goods"]))


## Eine Stunde im Geschäft. `rush` ist die Laune des Tages.
func serve(weather: String, rush: float, helping := false) -> int:
	_waiting += minf(demand(weather) * rush, service(helping)) / (CLOSE - OPEN)
	var guests := mini(int(_waiting), int(stock))
	_waiting = minf(_waiting - guests, 1.0)
	stock -= guests
	var paid := guests * ticket()
	till += paid
	today += paid
	stats["earned"] += paid
	stats["guests"] += guests
	return paid


## Feierabend: Der Ruf folgt den Preisen und leeren Regalen.
func close_day() -> void:
	var change: float = PRICE_TABLE[price][2]
	if stock < 1.0:
		change -= 0.06
	elif staff == 0:
		change -= 0.03
	fame = clampf(fame + change, WORST, BEST)
	today = 0


func fame_word() -> String:
	return "miserabel" if fame < 0.65 else "schlecht" if fame < 0.9 else "ordentlich" if fame < 1.1 else "gut" if fame < 1.24 else "hervorragend"


func save_state() -> Dictionary:
	return {"level": level, "staff": staff, "manager": manager, "price": price, "fame": snappedf(fame, 0.001), "stock": snappedf(stock, 0.01), "till": till, "today": today,
		"waiting": snappedf(_waiting, 0.001), "stats": stats}


func load_state(state: Dictionary) -> void:
	owned = true
	level = clampi(int(state.get("level", 0)), 0, (info()["levels"] as Array).size())
	staff = clampi(int(state.get("staff", 0)), 0, max_staff())
	manager = bool(state.get("manager", false))
	price = clampi(int(state.get("price", 1)), 0, 2)
	fame = clampf(float(state.get("fame", 1.0)), WORST, BEST)
	stock = clampf(float(state.get("stock", 0.0)), 0.0, capacity())
	till = maxi(0, int(state.get("till", 0)))
	today = maxi(0, int(state.get("today", 0)))
	_waiting = float(state.get("waiting", 0.0))
	for key: String in stats:
		stats[key] = int((state.get("stats", {}) as Dictionary).get(key, 0))
