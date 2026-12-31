class_name GameClock
extends RefCounted
## Spielzeit in Stunden. Ein Tag dauert 40 echte Minuten, davon sind 27 hell.

const SECONDS_PER_HOUR := 100.0
const START := 8.0
const SUNRISE := 5.5
const SUNSET := 21.5
const WAKE_UP := 7.0

## Stunden seit Tag 1, 0 Uhr.
var hours := START


func advance(seconds: float) -> void:
	hours += seconds / SECONDS_PER_HOUR


func day() -> int:
	return int(hours / 24.0) + 1


func hour() -> float:
	return fposmod(hours, 24.0)


## Sonnenhöhe: 1 am Mittag, 0 am Horizont, negativ in der Nacht.
func sun() -> float:
	return sun_at(hour())


static func sun_at(hour_of_day: float) -> float:
	var share := (hour_of_day - SUNRISE) / (SUNSET - SUNRISE)
	if share >= 0.0 and share <= 1.0:
		return sin(share * PI)
	var night := 24.0 - (SUNSET - SUNRISE)
	return -sin(fposmod(hour_of_day - SUNSET, 24.0) / night * PI)


func is_night() -> bool:
	return sun() < -0.05


## So viele Stunden dauert Schlafen jetzt: nachts bis zum Morgen, tagsüber ein Nickerchen.
func sleep_hours() -> float:
	var now := hour()
	if now >= 18.0 or now < WAKE_UP - 1.0:
		return fposmod(WAKE_UP - now, 24.0)
	return 3.0


func text() -> String:
	return "Tag %d, %02d:%02d" % [day(), int(hour()), int(fmod(hour(), 1.0) * 6.0) * 10]
