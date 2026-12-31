class_name Quality
extends RefCounted
## Grafikstufen und die Regel, wann automatisch heruntergeschaltet wird.

enum Level { LOW, MEDIUM, HIGH }

const NAMES: Array[String] = ["Niedrig", "Mittel", "Hoch"]

const _PROFILES: Array[Dictionary] = [
	{
		"target_fps": 30.0, "max_pixels": 900000.0, "msaa": Viewport.MSAA_DISABLED,
		"shadow_distance": 28.0, "shadow_size": 1024, "shadow_splits": false, "normal_maps": false,
		"tree_distance": 38.0, "grass": 1100, "grass_distance": 20.0, "rocks": 0.5,
		"ground_cells": 64, "tree_view": 1300.0,
		"snow_span": 16.0, "snow_pixels": 512, "snow_inner": 3.0, "snow_step": 1.0, "flakes": 700,
	},
	{
		"target_fps": 60.0, "max_pixels": 1700000.0, "msaa": Viewport.MSAA_DISABLED,
		"shadow_distance": 60.0, "shadow_size": 2048, "shadow_splits": true, "normal_maps": true,
		"tree_distance": 60.0, "grass": 3000, "grass_distance": 30.0, "rocks": 1.0,
		"ground_cells": 96, "tree_view": 2200.0,
		"snow_span": 32.0, "snow_pixels": 1024, "snow_inner": 5.0, "snow_step": 1.0, "flakes": 1600,
	},
	{
		"target_fps": 60.0, "max_pixels": 3700000.0, "msaa": Viewport.MSAA_4X,
		"shadow_distance": 110.0, "shadow_size": 4096, "shadow_splits": true, "normal_maps": true,
		"tree_distance": 95.0, "grass": 6000, "grass_distance": 42.0, "rocks": 1.0,
		"ground_cells": 128, "tree_view": 4000.0,
		"snow_span": 32.0, "snow_pixels": 1024, "snow_inner": 9.0, "snow_step": 1.0, "flakes": 2600,
	},
]


static func profile(level: Level) -> Dictionary:
	return _PROFILES[level]


## Empfiehlt eine Stufe tiefer, wenn das Ziel deutlich verfehlt wird.
static func advise(level: Level, average_fps: float) -> Level:
	var target: float = profile(level)["target_fps"]
	if level > Level.LOW and average_fps < target * 0.75:
		return (level - 1) as Level
	return level


## Verkleinert die 3D-Auflösung so weit, dass das Pixelbudget eingehalten wird.
static func render_scale(level: Level, window_size: Vector2) -> float:
	var pixels := maxf(1.0, window_size.x * window_size.y)
	return clampf(sqrt(profile(level)["max_pixels"] / pixels), 0.3, 1.0)
