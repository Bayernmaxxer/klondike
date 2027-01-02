class_name FishRun
extends RefCounted
## Ein Angelversuch: warten, anschlagen, drillen. Reine Regeln ohne Spielwelt.

enum { WAIT, BITE, FIGHT, LANDED, LOST }

## share: Anteil je Gewässer, pull: wie stark der Fisch zieht, tire: wie schnell er müde wird.
const KINDS := {
	"grayling": {"pull": 0.55, "tire": 0.30, "creek": 1.0, "river": 0.30, "sea": 0.0},
	"whitefish": {"pull": 0.75, "tire": 0.20, "creek": 0.12, "river": 0.50, "sea": 0.35},
	"pike": {"pull": 1.05, "tire": 0.13, "creek": 0.0, "river": 0.20, "sea": 0.0},
	"char": {"pull": 0.85, "tire": 0.18, "creek": 0.0, "river": 0.0, "sea": 1.0},
}
const BITE_SECONDS := 1.1
## Ab so vielen Fischen am Tag wird das Warten spürbar länger.
const DAILY := 6

var phase := WAIT
var kind := ""
var tension := 0.5
## 1 = weit draußen, 0 = an Land.
var distance := 1.0
var reason := ""
var misses := 0

var _random: RandomNumberGenerator
var _left := 0.0
var _slack := 0.0
var _surge := 0.0
var _surge_left := 0.0
var _patience := 1.0


## caught: Fische, die heute schon gefangen wurden. twilight: 0 bis 1, in der Dämmerung beißen sie besser.
func _init(random: RandomNumberGenerator, river: bool, caught: int, twilight: float, sea := false) -> void:
	_random = random
	var roll := random.randf()
	var place := "sea" if sea else "river" if river else "creek"
	var total := 0.0
	for id: String in KINDS:
		total += KINDS[id][place]
	for id: String in KINDS:
		roll -= KINDS[id][place] / total
		if roll <= 0.0 and kind.is_empty():
			kind = id
	if kind.is_empty():
		kind = "char" if sea else "grayling"
	_patience = (1.0 + maxf(0.0, caught - DAILY + 1) * 0.8) * lerpf(1.0, 0.6, twilight)
	_wait()


func _wait() -> void:
	phase = WAIT
	_left = _random.randf_range(3.5, 10.0) * _patience


## Taste gedrückt: beim Biss sitzt der Haken, vorher verscheucht es den Fisch.
func strike() -> bool:
	if phase == BITE:
		phase = FIGHT
		tension = 0.45
		_surge_left = 0.0
		return true
	if phase == WAIT:
		_left += 2.5
	return false


func update(pulling: bool, delta: float) -> void:
	match phase:
		WAIT:
			_left -= delta
			if _left <= 0.0:
				phase = BITE
				_left = BITE_SECONDS
		BITE:
			_left -= delta
			if _left <= 0.0:
				misses += 1
				_wait()
		FIGHT:
			_fight(pulling, delta)


func _fight(pulling: bool, delta: float) -> void:
	var info: Dictionary = KINDS[kind]
	_surge_left -= delta
	if _surge_left <= 0.0:
		_surge_left = _random.randf_range(0.5, 1.5)
		_surge = _random.randf_range(0.0, 1.0) * info["pull"] * lerpf(0.5, 1.0, distance)
	tension = clampf(tension + ((0.50 if pulling else -0.75) + _surge * 0.55) * delta, 0.0, 1.0)
	if pulling:
		distance = maxf(0.0, distance - info["tire"] * delta)
	else:
		distance = minf(1.0, distance + _surge * 0.05 * delta)
	_slack = _slack + delta if tension < 0.06 else 0.0
	if tension >= 1.0:
		_lose("Die Schnur ist gerissen.")
	elif _slack > 1.4:
		_lose("Die Schnur war zu locker. Der Haken hat sich gelöst.")
	elif distance <= 0.0:
		phase = LANDED


func _lose(why: String) -> void:
	phase = LOST
	reason = why


func is_over() -> bool:
	return phase == LANDED or phase == LOST
