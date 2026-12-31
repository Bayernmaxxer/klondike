class_name Gait
extends RefCounted
## Gelenkwinkel (Bogenmaß) für Stehen, Gehen und Rennen.
## Ein Zyklus sind zwei Schritte. Die Kurven haben zehn Stützpunkte pro Zyklus.

const WALK_SPEED := 1.8
const RUN_SPEED := 5.2

const _HIP_WALK: Array[float] = [25, 20, 10, 0, -8, -12, -5, 10, 24, 28]
const _KNEE_WALK: Array[float] = [5, 17, 14, 8, 6, 12, 35, 60, 45, 12]
const _FOOT_WALK: Array[float] = [0, -5, 3, 7, 10, 8, -12, -8, 2, 2]
const _HIP_RUN: Array[float] = [36, 28, 13, -4, -15, -12, 6, 30, 46, 44]
const _KNEE_RUN: Array[float] = [22, 38, 36, 22, 16, 34, 78, 100, 78, 38]
const _FOOT_RUN: Array[float] = [4, 14, 18, 6, -18, -22, -8, 0, 5, 5]


## Strecke in Metern, die ein ganzer Zyklus zurücklegt.
static func stride(speed: float) -> float:
	return lerpf(1.0, 1.55, clampf(speed / WALK_SPEED, 0.0, 1.0)) + 1.75 * _run_share(speed)


static func pose(phase: float, speed: float) -> Dictionary:
	var move := clampf(speed / (WALK_SPEED * 0.6), 0.0, 1.0)
	var run := _run_share(speed)
	var result := {}
	for side: String in ["l", "r"]:
		var p := phase if side == "l" else phase + 0.5
		var hip := lerpf(_curve(_HIP_WALK, p), _curve(_HIP_RUN, p), run) * move
		result["hip_" + side] = hip
		result["knee_" + side] = maxf(0.0, lerpf(_curve(_KNEE_WALK, p), _curve(_KNEE_RUN, p), run)) * move
		result["foot_" + side] = lerpf(_curve(_FOOT_WALK, p), _curve(_FOOT_RUN, p), run) * move
		var swing := lerpf(_curve(_HIP_WALK, p + 0.5) - 0.15, _curve(_HIP_RUN, p + 0.5) - 0.3, run)
		result["arm_" + side] = swing * move * 0.8
		result["elbow_" + side] = lerpf(0.22, 0.35, move) + run * 1.15
	var wave := TAU * phase
	result["bob"] = (cos(2.0 * wave - 0.9) * lerpf(0.018, 0.035, run) - 0.02 - 0.03 * run) * move
	result["twist"] = sin(wave + 1.2) * lerpf(0.07, 0.14, run) * move
	result["lean"] = 0.03 * move + 0.16 * run
	return result


static func _run_share(speed: float) -> float:
	return smoothstep(WALK_SPEED * 1.15, RUN_SPEED * 0.85, speed)


## Weiche, geschlossene Kurve durch die Stützpunkte.
static func _curve(points: Array[float], phase: float) -> float:
	var n := points.size()
	var x := fposmod(phase, 1.0) * n
	var i := int(x)
	return deg_to_rad(cubic_interpolate(
		points[i % n], points[(i + 1) % n], points[(i + n - 1) % n], points[(i + 2) % n], x - i))
