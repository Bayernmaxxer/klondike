class_name Law
extends RefCounted
## Buße, Holzsägen für die Polizei und was das Ansehen im Laden ausmacht.

const SHOT_FINE := 500
const TOWN := Vector2(150.0, 742.0)
const TOWN_REACH := 95.0
## Ein Dollar Buße entspricht einer Stunde an der Säge.
const CENTS_PER_HOUR := 100


static func in_town(place: Vector3) -> bool:
	return Vector2(place.x, place.z).distance_to(TOWN) < TOWN_REACH


## Wer in der Stadt schießt, zahlt. Liefert, ob es Folgen hatte.
static func shot_fired(state: GameState, place: Vector3) -> bool:
	if not in_town(place):
		return false
	state.fine += SHOT_FINE
	state.fame["police"] = state.fame.get("police", 0) - 1
	return true


static func pay(state: GameState) -> bool:
	if state.fine <= 0 or state.cents < state.fine:
		return false
	state.cents -= state.fine
	state.fine = 0
	state.changed.emit()
	return true


static func work_hours(state: GameState) -> float:
	return clampf(float(state.fine) / CENTS_PER_HOUR, 0.0, 10.0)


## Preisfaktor im Laden nach Ansehen bei den Händlern.
static func price_factor(fame: int) -> float:
	if fame < 0:
		return 1.1
	return 0.9 if fame >= 6 else (0.95 if fame >= 3 else 1.0)
