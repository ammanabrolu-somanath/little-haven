class_name ItemDatabase
extends RefCounted
## Static item definitions shared by the inventory, resource nodes and UI.
##
## Item IDs are the stable keys used everywhere. Adding a future item means
## adding one entry here (and supplying its icon), not touching the inventory
## or player scripts.

const ITEMS := {
	&"wood": {
		"name": "Wood",
		"icon": "res://assets/art/ui/icons/icon_wood.png",
		"max_stack": 50,
	},
	&"stone": {
		"name": "Stone",
		"icon": "res://assets/art/ui/icons/icon_stone.png",
		"max_stack": 50,
	},
	&"berries": {
		"name": "Berries",
		"icon": "res://assets/art/ui/icons/icon_berries.png",
		"max_stack": 30,
	},
	&"mushrooms": {
		"name": "Mushrooms",
		"icon": "res://assets/art/ui/icons/icon_mushrooms.png",
		"max_stack": 30,
	},
}


static func has_item(item_id: StringName) -> bool:
	return ITEMS.has(item_id)


static func get_item(item_id: StringName) -> Dictionary:
	return ITEMS.get(item_id, {})


static func get_display_name(item_id: StringName) -> String:
	var entry: Dictionary = ITEMS.get(item_id, {})
	return String(entry.get("name", String(item_id)))


static func get_icon(item_id: StringName) -> Texture2D:
	var entry: Dictionary = ITEMS.get(item_id, {})
	var path: String = String(entry.get("icon", ""))
	if path.is_empty():
		return null
	return load(path) as Texture2D


static func get_max_stack(item_id: StringName, fallback: int = 50) -> int:
	var entry: Dictionary = ITEMS.get(item_id, {})
	return maxi(1, int(entry.get("max_stack", fallback)))


static func all_ids() -> Array[StringName]:
	var ids: Array[StringName] = []
	for item_id in ITEMS:
		ids.append(item_id)
	return ids
