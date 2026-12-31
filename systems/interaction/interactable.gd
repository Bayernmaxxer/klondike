class_name Interactable
extends RefCounted
## Etwas in der Welt, das man benutzen kann.

var position: Vector3
var radius := 2.4
## Liefert die möglichen Handlungen: [{"text": …, "call": Callable, "enabled": bool}], die erste liegt auf E, die zweite auf F.
var options: Callable


func _init(at: Vector3, new_radius: float, new_options: Callable) -> void:
	position = at
	radius = new_radius
	options = new_options
