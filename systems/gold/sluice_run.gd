class_name SluiceRun
extends RefCounted
## Waschrinne: Man schaufelt Kies hinein, das Wasser wäscht ihn langsam durch, das Gold bleibt an den Leisten.

const CAPACITY := 20
## Eine Schaufel entspricht diesem Anteil einer Pfanne.
const SHOVEL := 0.4
const SECONDS_PER_LOAD := 5.0
## So viel vom Gold bleibt an den Leisten hängen.
const CATCH := 0.8

var x := 0.0
var y := 0.0
var z := 0.0
var turn := 0.0
## Gold in jeder wartenden Schaufel Kies, die älteste zuerst.
var loads: Array[float] = []
var caught := 0.0

var _progress := 0.0


func can_load() -> bool:
	return loads.size() < CAPACITY


func add_load(dug: Dictionary) -> void:
	loads.append(dug["grams"] + dug["nugget"])


func update(delta: float) -> void:
	if loads.is_empty():
		_progress = 0.0
		return
	_progress += delta
	while _progress >= SECONDS_PER_LOAD and not loads.is_empty():
		_progress -= SECONDS_PER_LOAD
		caught += loads.pop_front() * CATCH


func collect() -> float:
	var result := caught
	caught = 0.0
	return result


func save_state() -> Dictionary:
	return {"x": x, "y": y, "z": z, "turn": turn, "loads": loads, "caught": caught}


static func from_state(state: Dictionary) -> SluiceRun:
	var run := SluiceRun.new()
	run.x = state["x"]
	run.y = state["y"]
	run.z = state["z"]
	run.turn = state["turn"]
	run.caught = state["caught"]
	for grams: float in state["loads"]:
		run.loads.append(grams)
	return run
