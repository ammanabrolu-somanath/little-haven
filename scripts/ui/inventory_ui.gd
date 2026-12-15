class_name InventoryUI
extends CanvasLayer
## Cozy inventory overlay. Reads the Inventory model and never mutates it.

@export var inventory: Inventory
@export var columns: int = 5

const SLOT_SCENE := preload("res://scenes/ui/inventory_slot.tscn")

@onready var _root: Control = $Root
@onready var _grid: GridContainer = $Root/Panel/Margin/Content/Grid
@onready var _capacity_label: Label = $Root/Panel/Margin/Content/Header/Capacity

var _slots: Array[Node] = []
var _open := false
var _inventory_held := false


func _ready() -> void:
	_grid.columns = columns
	_ensure_slots()
	_bind_inventory()
	set_open(false)


func _process(_delta: float) -> void:
	var pressed := Input.is_action_pressed("inventory")
	if pressed and not _inventory_held:
		toggle()
	_inventory_held = pressed


func _bind_inventory() -> void:
	if inventory != null and not inventory.changed.is_connected(_refresh):
		inventory.changed.connect(_refresh)
	_refresh()


func _ensure_slots() -> void:
	var desired := inventory.capacity if inventory != null else 20
	if _slots.size() == desired:
		return
	for slot in _slots:
		_grid.remove_child(slot)
		slot.queue_free()
	_slots.clear()
	for _i in desired:
		var slot: Node = SLOT_SCENE.instantiate()
		_grid.add_child(slot)
		_slots.append(slot)


func _refresh() -> void:
	_ensure_slots()
	if inventory == null:
		return
	for index in _slots.size():
		var slot: Node = _slots[index]
		var data := inventory.get_slot(index)
		if data.is_empty():
			slot.set_empty()
		else:
			slot.set_item(data["id"], int(data["quantity"]))
	_capacity_label.text = "%d / %d slots" % [inventory.get_used_slot_count(), inventory.capacity]


func toggle() -> void:
	set_open(not _open)


func open() -> void:
	set_open(true)


func close() -> void:
	set_open(false)


func set_open(value: bool) -> void:
	_open = value
	if _root != null:
		_root.visible = _open
	if _open:
		_refresh()


func is_open() -> bool:
	return _open


func get_slot_count() -> int:
	return _slots.size()


func get_slot_quantity(index: int) -> int:
	if index < 0 or index >= _slots.size():
		return 0
	return _slots[index].get_quantity()


func get_slot_name(index: int) -> String:
	if index < 0 or index >= _slots.size():
		return ""
	return _slots[index].get_item_name()


func get_capacity_text() -> String:
	return _capacity_label.text
