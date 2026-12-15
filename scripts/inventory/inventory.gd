class_name Inventory
extends Node
## Slot-based inventory model. Contains no UI or player code.
##
## Every mutation is atomic: add_item() and remove_item() either perform the
## complete requested operation or leave the inventory untouched.

signal changed
signal item_added(item_id: StringName, amount: int)
signal item_removed(item_id: StringName, amount: int)

@export var capacity: int = 20:
	set(value):
		capacity = maxi(1, value)
		if is_inside_tree():
			_ensure_capacity()

@export var default_max_stack: int = 50

## Optional per-item overrides, e.g. { &"wood": 10 }.
@export var stack_overrides: Dictionary = {}

var _slots: Array[Dictionary] = []


func _ready() -> void:
	_ensure_capacity()


# --- Queries --------------------------------------------------------------
func get_used_slot_count() -> int:
	var used := 0
	for slot in _slots:
		if not slot.is_empty():
			used += 1
	return used


func is_full() -> bool:
	return get_used_slot_count() >= capacity


func get_quantity(item_id: StringName) -> int:
	var total := 0
	for slot in _slots:
		if not slot.is_empty() and slot["id"] == item_id:
			total += int(slot["quantity"])
	return total


func get_slot(index: int) -> Dictionary:
	if index < 0 or index >= _slots.size():
		return {}
	return _slots[index].duplicate()


func get_free_space_for(item_id: StringName) -> int:
	if not ItemDatabase.has_item(item_id):
		return 0
	var max_stack := _max_stack(item_id)
	var space := 0
	for slot in _slots:
		if slot.is_empty():
			space += max_stack
		elif slot["id"] == item_id:
			space += max_stack - int(slot["quantity"])
	return space


func can_add_item(item_id: StringName, amount: int) -> bool:
	if amount <= 0 or not ItemDatabase.has_item(item_id):
		return false
	return get_free_space_for(item_id) >= amount


# --- Mutations ------------------------------------------------------------
## Atomic add: returns true only when every requested item was stored.
func add_item(item_id: StringName, amount: int) -> bool:
	if not can_add_item(item_id, amount):
		return false
	var plan := _plan_add(item_id, amount)
	if plan.is_empty():
		return false
	for entry in plan:
		var index := int(entry["index"])
		var slot := _slots[index]
		if slot.is_empty():
			slot["id"] = item_id
			slot["quantity"] = 0
		slot["quantity"] = int(slot["quantity"]) + int(entry["quantity"])
	changed.emit()
	item_added.emit(item_id, amount)
	return true


## Atomic remove: returns true only when every requested item was removed.
func remove_item(item_id: StringName, amount: int) -> bool:
	if amount <= 0 or not ItemDatabase.has_item(item_id):
		return false
	if get_quantity(item_id) < amount:
		return false

	var remaining := amount
	for index in range(_slots.size() - 1, -1, -1):
		var slot := _slots[index]
		if slot.is_empty() or slot["id"] != item_id:
			continue
		var take := mini(int(slot["quantity"]), remaining)
		slot["quantity"] = int(slot["quantity"]) - take
		remaining -= take
		if int(slot["quantity"]) <= 0:
			_slots[index] = {}
		if remaining <= 0:
			break

	if remaining != 0:
		return false
	changed.emit()
	item_removed.emit(item_id, amount)
	return true


func clear() -> void:
	for index in _slots.size():
		_slots[index] = {}
	changed.emit()


# --- Internals ------------------------------------------------------------
func _ensure_capacity() -> void:
	while _slots.size() < capacity:
		_slots.append({})


func _max_stack(item_id: StringName) -> int:
	if stack_overrides.has(item_id):
		return maxi(1, int(stack_overrides[item_id]))
	return ItemDatabase.get_max_stack(item_id, default_max_stack)


## Builds a list of {index, quantity} changes. Returns an empty array when the
## complete amount cannot fit, so the caller never applies a partial add.
func _plan_add(item_id: StringName, amount: int) -> Array[Dictionary]:
	var plan: Array[Dictionary] = []
	var remaining := amount
	var max_stack := _max_stack(item_id)
	for index in _slots.size():
		if remaining <= 0:
			break
		var slot := _slots[index]
		var current := 0
		if not slot.is_empty():
			if slot["id"] != item_id:
				continue
			current = int(slot["quantity"])
		var space := max_stack - current
		if space <= 0:
			continue
		var moved := mini(space, remaining)
		plan.append({"index": index, "quantity": moved})
		remaining -= moved
	if remaining > 0:
		return []
	return plan
