class_name AnimalGait
extends RefCounted
## Beinbewegung für Vierbeiner. Aus Tempo und Beinlänge entstehen Schritt, Trab und Galopp.

## Reihenfolge der Beine: vorn links, vorn rechts, hinten links, hinten rechts.
const _WALK: Array[float] = [0.75, 0.25, 0.0, 0.5]
const _TROT: Array[float] = [0.5, 0.0, 0.0, 0.5]
const _GALLOP: Array[float] = [0.52, 0.64, 0.0, 0.12]
const _STANCE: Array[float] = [0.62, 0.46, 0.30]


## Tempo im Verhältnis zur Beinlänge: unter 0,6 Schritt, um 1 Trab, über 1,8 Galopp.
static func relative(speed: float, leg: float) -> float:
	return speed / sqrt(9.81 * leg)


static func stride(speed: float, leg: float) -> float:
	return leg * (0.9 + 1.4 * relative(speed, leg))


## Anteile von Schritt, Trab und Galopp, zusammen 1.
static func shares(speed: float, leg: float, hops: bool) -> Vector3:
	if hops:
		return Vector3(0, 0, 1)
	var fast := relative(speed, leg)
	var trot := smoothstep(0.50, 0.72, fast)
	var gallop := smoothstep(1.35, 1.75, fast)
	return Vector3(1.0 - trot, trot * (1.0 - gallop), gallop)


## Liefert für ein Bein Schwung (vorn negativ) und Beugung (0 bis 1).
static func leg_pose(index: int, phase: float, speed: float, leg: float, hops: bool) -> Vector2:
	var move := clampf(relative(speed, leg) / 0.18, 0.0, 1.0)
	var share := shares(speed, leg, hops)
	var result := Vector2.ZERO
	var offsets := [_WALK[index], _TROT[index], _GALLOP[index]]
	for i in 3:
		if share[i] <= 0.0:
			continue
		var stance := _STANCE[i]
		var reach := asin(clampf(stride(speed, leg) * stance * 0.5 / leg, 0.0, 0.68))
		var p := fposmod(phase + offsets[i], 1.0)
		var swing := 0.0
		var bend := 0.0
		if p < stance:
			swing = lerpf(-reach, reach, p / stance)
		else:
			var t := (p - stance) / (1.0 - stance)
			swing = lerpf(reach, -reach, smoothstep(0.0, 1.0, t))
			bend = sin(PI * pow(t, 0.8))
		result += Vector2(swing, bend) * share[i]
	return result * move
