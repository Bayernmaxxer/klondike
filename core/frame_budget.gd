class_name FrameBudget
extends RefCounted
## Teilt lange Arbeit auf mehrere Bilder auf, weil der Browser nur einen Thread hat.

const BUDGET_USEC := 14000

var _tree: SceneTree
var _start := Time.get_ticks_usec()


func _init(tree: SceneTree) -> void:
	_tree = tree


func spent() -> bool:
	return Time.get_ticks_usec() - _start > BUDGET_USEC


func next_frame() -> void:
	await _tree.process_frame
	_start = Time.get_ticks_usec()
