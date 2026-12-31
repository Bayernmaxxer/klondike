class_name Routine
extends RefCounted
## Tagesablauf: Liste aus [Uhrzeit, Ort]. Zeiten über 24 reichen in die Nacht hinein.


static func spot_at(schedule: Array, hour: float) -> String:
	var found: String = schedule[-1][1]
	for entry: Array in schedule:
		if hour >= entry[0]:
			found = entry[1]
	# Zeiten nach Mitternacht: bis dahin gilt noch der letzte Ort des Vortags.
	if schedule[-1][0] >= 24.0:
		found = schedule[-1][1] if hour >= schedule[-1][0] - 24.0 and hour < schedule[0][0] else _late(schedule, hour)
	return found


static func _late(schedule: Array, hour: float) -> String:
	var found: String = schedule[-2][1]
	for entry: Array in schedule:
		if entry[0] < 24.0 and hour >= entry[0]:
			found = entry[1]
	return found
