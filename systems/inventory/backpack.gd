class_name Backpack
extends RefCounted
## Rucksack der Spielfigur mit Gewichtsgrenze. Lagert die Dinge im Inventar von GLoot.

signal changed

const CAPACITY := 35.0
const ITEMS: JSON = preload("res://data/items/items.json")

var _inventory := Inventory.new()
var _weight := WeightConstraint.new()


func _init() -> void:
	_inventory.protoset = ITEMS
	_weight.capacity = CAPACITY
	_inventory.add_child(_weight)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and is_instance_valid(_inventory):
		_inventory.free()


static func exists(id: String) -> bool:
	return ITEMS.data.has(id)


static func info(id: String) -> Dictionary:
	return ITEMS.data[id]


func weight() -> float:
	var total := 0.0
	for id in ids():
		total += count(id) * float(info(id)["weight"])
	return total


func can_add(id: String, amount := 1) -> bool:
	return weight() + amount * float(info(id)["weight"]) <= CAPACITY + 0.001


func add(id: String, amount := 1) -> bool:
	if not can_add(id, amount):
		return false
	for i in amount:
		_inventory.add_item_automerge(_inventory.create_item(id))
	changed.emit()
	return true


func remove(id: String, amount := 1) -> bool:
	if count(id) < amount:
		return false
	for i in amount:
		var item := _inventory.get_item_with_prototype_id(id)
		if item.get_stack_size() > 1:
			item.set_stack_size(item.get_stack_size() - 1)
		else:
			_inventory.remove_item(item)
	changed.emit()
	return true


func count(id: String) -> int:
	var total := 0
	for item: InventoryItem in _inventory.get_items_with_prototype_id(id):
		total += item.get_stack_size()
	return total


func has(id: String) -> bool:
	return _inventory.has_item_with_prototype_id(id)


## Vorhandene Dinge in der Reihenfolge der Gegenstandsliste.
func ids() -> Array[String]:
	var result: Array[String] = []
	for id: String in ITEMS.data:
		if has(id):
			result.append(id)
	return result


func save_state() -> Dictionary:
	var state := {}
	for id in ids():
		state[id] = count(id)
	return state


## Unbekannte Dinge aus fremden oder neueren Spielständen fallen weg.
func load_state(state: Dictionary) -> void:
	_inventory.clear()
	for id: String in state:
		if exists(id):
			for i in clampi(int(state[id]), 0, 999):
				_inventory.add_item_automerge(_inventory.create_item(id))
	changed.emit()
