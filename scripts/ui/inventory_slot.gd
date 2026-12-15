class_name InventorySlot
extends PanelContainer
## One inventory grid cell. Displays an item icon, name and quantity, or an
## empty slot. Contains no inventory logic.

@onready var _icon: TextureRect = $Margin/Content/Icon
@onready var _name: Label = $Margin/Content/Name
@onready var _quantity: Label = $Margin/Content/Quantity

var _quantity_value := 0
var _item_name := ""


func _ready() -> void:
	set_empty()


func set_item(item_id: StringName, quantity: int) -> void:
	_quantity_value = quantity
	_item_name = ItemDatabase.get_display_name(item_id)
	_icon.texture = ItemDatabase.get_icon(item_id)
	_icon.visible = true
	_name.text = _item_name
	_quantity.text = "x%d" % quantity
	_quantity.visible = true
	modulate = Color.WHITE


func set_empty() -> void:
	_quantity_value = 0
	_item_name = ""
	_icon.texture = null
	_icon.visible = false
	_name.text = ""
	_quantity.text = ""
	_quantity.visible = false
	modulate = Color(1.0, 1.0, 1.0, 0.6)


func get_quantity() -> int:
	return _quantity_value


func get_item_name() -> String:
	return _item_name
