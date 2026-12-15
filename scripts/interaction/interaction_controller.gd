class_name InteractionController
extends Node
## Finds the closest gatherable node, shows its prompt and performs atomic
## gathering. Deliberately separate from the player movement script.

signal target_changed(target: ResourceNode)
signal prompt_changed(text: String)
signal feedback(text: String, is_error: bool)

@export var player: Node2D
@export var inventory: Inventory
@export var inventory_ui: InventoryUI
@export var search_root: Node

var current_target: ResourceNode

var _interact_held := false
var _last_prompt := ""


func _ready() -> void:
	if player == null:
		player = get_parent() as Node2D


func _physics_process(_delta: float) -> void:
	var ui_open := _is_inventory_open()
	_update_target(not ui_open)

	var pressed := Input.is_action_pressed("interact")
	if pressed and not _interact_held and not ui_open:
		try_interact()
	_interact_held = pressed


func _is_inventory_open() -> bool:
	return inventory_ui != null and inventory_ui.is_open()


func _update_target(active: bool) -> void:
	var target: ResourceNode = null
	if active and player != null:
		target = _find_closest()

	if target != current_target:
		current_target = target
		target_changed.emit(target)

	var text := target.get_prompt_text() if target != null else ""
	if text != _last_prompt:
		_last_prompt = text
		prompt_changed.emit(text)


func _find_closest() -> ResourceNode:
	var best: ResourceNode = null
	var best_distance := INF
	for node in _resource_nodes():
		if not node.can_harvest():
			continue
		var distance := node.global_position.distance_to(player.global_position)
		if distance > node.interaction_range:
			continue
		if distance < best_distance:
			best_distance = distance
			best = node
	return best


func _resource_nodes() -> Array[ResourceNode]:
	var result: Array[ResourceNode] = []
	var root: Node = search_root
	if root == null:
		root = get_parent()
	if root == null:
		return result
	_collect(root, result)
	return result


func _collect(node: Node, result: Array[ResourceNode]) -> void:
	for child in node.get_children():
		if child is ResourceNode:
			result.append(child)
		_collect(child, result)


## Attempts one gather. Returns true only when inventory and node both changed.
func try_interact() -> bool:
	if _is_inventory_open():
		return false

	if current_target == null or not is_instance_valid(current_target):
		feedback.emit("Nothing to gather nearby.", true)
		return false

	var target := current_target
	if not target.can_harvest():
		_update_target(true)
		return false

	var amount := target.get_available_harvest()
	if amount <= 0:
		return false
	if inventory == null:
		feedback.emit("No inventory available.", true)
		return false

	# Exact-fit check keeps gathering atomic: nothing is harvested unless the
	# complete amount can be stored.
	if not inventory.can_add_item(target.item_id, amount):
		feedback.emit(
			"Inventory full — need room for %d %s." % [amount, target.get_display_name()],
			true
		)
		return false

	if not inventory.add_item(target.item_id, amount):
		feedback.emit("Inventory full.", true)
		return false

	var collected := target.harvest(amount)
	if collected < amount:
		# Defensive rollback; should not happen because the target was valid.
		inventory.remove_item(target.item_id, amount - collected)
		if collected <= 0:
			return false

	feedback.emit("+%d %s" % [collected, target.get_display_name()], false)
	_update_target(true)
	return true
