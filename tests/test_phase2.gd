extends SceneTree
## Automated Phase 2 checks (gathering, inventory, UI, regression).
## Run with:
##   godot --headless --path . --script res://tests/test_phase2.gd
##
## The exit code is non-zero when any check fails.

const WORLD_SCENE := "res://scenes/world/greenfield_farm.tscn"
const MAIN_SCENE := "res://scenes/main.tscn"
const PLAYER_SCENE := "res://scenes/player/player.tscn"
const TREE_SCENE := "res://scenes/environment/tree_oak.tscn"
const ROCK_SCENE := "res://scenes/environment/rock_large.tscn"
const BERRY_SCENE := "res://scenes/environment/berry_bush.tscn"
const MUSHROOM_SCENE := "res://scenes/environment/mushroom_patch.tscn"
const INVENTORY_UI_SCENE := "res://scenes/ui/inventory_ui.tscn"
const INPUT_ACTIONS := [
	"move_left", "move_right", "move_up", "move_down", "interact", "inventory",
]

const EXPECTED_COUNTS := {
	"Tree_": 62,
	"RockLarge_": 9,
	"Bush_": 7,
	"Mushroom_": 8,
}

var _checks := 0
var _failures := 0


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	await _test_input_and_data()
	await _test_inventory_model()
	await _test_resource_nodes()
	await _test_interaction()
	await _test_ui()
	await _test_regression()
	print("\n%d checks, %d failure(s)" % [_checks, _failures])
	_release_all()
	quit(1 if _failures > 0 else 0)


# --- helpers --------------------------------------------------------------
func _check(condition: bool, label: String) -> void:
	_checks += 1
	if condition:
		print("PASS  ", label)
	else:
		_failures += 1
		print("FAIL  ", label)


func _release_all() -> void:
	for action in INPUT_ACTIONS:
		Input.action_release(action)


func _steps(count: int) -> void:
	for _i in count:
		await physics_frame


func _frames(count: int) -> void:
	for _i in count:
		await process_frame


## Press and release an action so both physics-based and idle-based edge
## detectors observe the full press/release cycle.
func _tap(action: String) -> void:
	Input.action_press(action)
	await _steps(2)
	await _frames(2)
	Input.action_release(action)
	await _steps(2)
	await _frames(2)


func _new_inventory(capacity: int, overrides: Dictionary = {}) -> Inventory:
	var inventory: Inventory = Inventory.new()
	inventory.capacity = capacity
	inventory.stack_overrides = overrides
	root.add_child(inventory)
	return inventory


func _make_interaction_arena(capacity: int = 8, overrides: Dictionary = {}) -> Dictionary:
	var arena := Node2D.new()
	arena.name = "InteractionArena"
	root.add_child(arena)

	var inventory: Inventory = Inventory.new()
	inventory.capacity = capacity
	inventory.stack_overrides = overrides
	arena.add_child(inventory)

	var player: CharacterBody2D = load(PLAYER_SCENE).instantiate() as CharacterBody2D
	arena.add_child(player)
	player.global_position = Vector2.ZERO

	var controller: InteractionController = InteractionController.new()
	controller.player = player
	controller.inventory = inventory
	controller.search_root = arena
	arena.add_child(controller)

	await _steps(2)
	return {"arena": arena, "inventory": inventory, "player": player, "controller": controller}


func _spawn_mushroom(parent: Node, position: Vector2) -> ResourceNode:
	var node: ResourceNode = load(MUSHROOM_SCENE).instantiate() as ResourceNode
	node.position = position
	parent.add_child(node)
	return node


# --- input and data -------------------------------------------------------
func _test_input_and_data() -> void:
	print("\n[input and data]")
	var expected_keys := {"interact": KEY_E, "inventory": KEY_I}
	for action in expected_keys:
		var bound := false
		for event in InputMap.action_get_events(action):
			if event is InputEventKey and event.physical_keycode == expected_keys[action]:
				bound = true
		_check(bound, "%s action is bound to %s" % [action, OS.get_keycode_string(expected_keys[action])])

	_check(ItemDatabase.all_ids().size() == 4, "item database defines four items")
	for item_id in [&"wood", &"stone", &"berries", &"mushrooms"]:
		_check(
			ItemDatabase.has_item(item_id)
				and not ItemDatabase.get_display_name(item_id).is_empty()
				and ItemDatabase.get_icon(item_id) != null
				and ItemDatabase.get_max_stack(item_id) > 0,
			"item '%s' has a name, icon and max stack" % item_id
		)

	var main: Node = load(MAIN_SCENE).instantiate()
	_check(main.get_node_or_null("GreenfieldFarm") != null, "main scene still instances Greenfield Farm")
	main.free()

	var world: Node2D = load(WORLD_SCENE).instantiate() as Node2D
	root.add_child(world)
	await _steps(2)
	_check(world.get_node_or_null("Inventory") is Inventory, "world contains an Inventory node")
	_check(world.get_node_or_null("InteractionController") is InteractionController, "world contains an InteractionController node")
	_check(world.get_node_or_null("InventoryUI") is InventoryUI, "world contains an InventoryUI node")
	_check(world.get_node_or_null("HUD") is GameHUD, "world contains a HUD node")

	var types := {}
	var resource_count := 0
	for child in world.get_node("Entities").get_children():
		if child is ResourceNode:
			resource_count += 1
			types[(child as ResourceNode).item_id] = true
	_check(resource_count == 86, "world has 86 resource nodes (62 trees, 9 rocks, 7 bushes, 8 mushrooms)")
	for item_id in [&"wood", &"stone", &"berries", &"mushrooms"]:
		_check(types.has(item_id), "world has a resource source for '%s'" % item_id)

	var tree: ResourceNode = load(TREE_SCENE).instantiate() as ResourceNode
	_check(
		tree.item_id == &"wood" and tree.initial_quantity == 3
			and is_equal_approx(tree.interaction_range, 26.0),
		"tree scene default resource config is Wood x3, range 26"
	)
	var trunk_body := tree.get_node_or_null("TrunkBody") as StaticBody2D
	var trunk_collider := tree.get_node_or_null("TrunkBody/CollisionShape2D") as CollisionShape2D
	var trunk_shape := (trunk_collider.shape as RectangleShape2D) if trunk_collider != null else null
	_check(
		trunk_body != null and trunk_body.collision_layer == 1
			and trunk_shape != null and trunk_shape.size.is_equal_approx(Vector2(12, 8)),
		"tree keeps its original trunk collision"
	)
	var tree_sprite := tree.get_node_or_null("Sprite2D") as Sprite2D
	_check(
		tree_sprite != null and tree_sprite.position.is_equal_approx(Vector2(0, -32))
			and tree_sprite.texture != null,
		"tree keeps its original sprite and offset"
	)
	tree.free()

	var rock: ResourceNode = load(ROCK_SCENE).instantiate() as ResourceNode
	var rock_body := rock.get_node_or_null("Body") as StaticBody2D
	var rock_collider := rock.get_node_or_null("Body/CollisionShape2D") as CollisionShape2D
	var rock_shape := (rock_collider.shape as RectangleShape2D) if rock_collider != null else null
	_check(
		rock.item_id == &"stone" and rock.initial_quantity == 3
			and is_equal_approx(rock.interaction_range, 24.0),
		"rock scene default resource config is Stone x3, range 24"
	)
	_check(
		rock_body != null and rock_body.collision_layer == 1
			and rock_shape != null and rock_shape.size.is_equal_approx(Vector2(20, 10)),
		"rock keeps its original collision"
	)
	rock.free()

	var berry: ResourceNode = load(BERRY_SCENE).instantiate() as ResourceNode
	var berry_collider := berry.get_node_or_null("Body/CollisionShape2D") as CollisionShape2D
	var berry_shape := (berry_collider.shape as RectangleShape2D) if berry_collider != null else null
	_check(
		berry.item_id == &"berries" and berry.initial_quantity == 4
			and is_equal_approx(berry.interaction_range, 22.0)
			and berry_shape != null and berry_shape.size.is_equal_approx(Vector2(14, 6)),
		"berry bush uses Berries x4, range 22 and the original bush collision footprint"
	)
	berry.free()

	world.queue_free()
	await process_frame


# --- inventory model ------------------------------------------------------
func _test_inventory_model() -> void:
	print("\n[inventory model]")
	var inv := _new_inventory(4)
	_check(inv.get_used_slot_count() == 0 and not inv.is_full(), "new inventory starts empty")
	_check(inv.can_add_item(&"wood", 1), "can_add_item is true for an empty inventory")
	_check(inv.add_item(&"wood", 3), "adding an item succeeds")
	_check(inv.get_quantity(&"wood") == 3 and inv.get_used_slot_count() == 1, "added quantity and slot count are correct")
	_check(inv.add_item(&"wood", 2), "adding the same item again succeeds")
	_check(inv.get_quantity(&"wood") == 5 and inv.get_used_slot_count() == 1, "repeated adds stack in one slot")
	_check(
		inv.get_slot(0).get("id") == &"wood" and int(inv.get_slot(0).get("quantity", 0)) == 5,
		"slot stores the item id and stack quantity"
	)
	inv.queue_free()

	var stacked := _new_inventory(3, {&"wood": 4})
	_check(stacked.add_item(&"wood", 6), "adding past max stack spills into a new slot")
	_check(
		stacked.get_used_slot_count() == 2
			and int(stacked.get_slot(0)["quantity"]) == 4
			and int(stacked.get_slot(1)["quantity"]) == 2,
		"configurable max stack size is enforced (4 + 2)"
	)
	_check(stacked.get_quantity(&"wood") == 6, "split stacks keep the correct total")
	stacked.queue_free()

	var fit := _new_inventory(2, {&"wood": 3})
	var changes := [0]
	fit.changed.connect(func() -> void: changes[0] += 1)
	_check(fit.can_add_item(&"wood", 6), "can_add_item accepts an exact full fit")
	_check(fit.add_item(&"wood", 6), "add_item accepts an exact full fit")
	_check(changes[0] == 1, "successful add emits changed once")
	_check(
		int(fit.get_slot(0)["quantity"]) == 3 and int(fit.get_slot(1)["quantity"]) == 3,
		"exact fit fills both slots"
	)
	_check(not fit.can_add_item(&"wood", 1), "can_add_item rejects one item over capacity")
	_check(not fit.add_item(&"wood", 1), "add_item rejects one item over capacity")
	_check(fit.get_quantity(&"wood") == 6 and changes[0] == 1, "failed add is atomic and emits no change")
	fit.queue_free()

	var partial := _new_inventory(2, {&"wood": 2})
	_check(partial.add_item(&"wood", 2), "setup: one partial stack of 2 added")
	_check(partial.can_add_item(&"wood", 2), "remaining space fits one more full stack")
	_check(not partial.can_add_item(&"wood", 3), "can_add_item rejects a quantity that only partially fits")
	_check(not partial.add_item(&"wood", 3), "add_item rejects a partially-fitting quantity")
	_check(
		partial.get_quantity(&"wood") == 2 and partial.get_used_slot_count() == 1,
		"partial request leaves inventory unchanged"
	)
	partial.queue_free()

	var bad := _new_inventory(2)
	_check(not bad.add_item(&"wood", 0), "zero quantity is rejected")
	_check(not bad.add_item(&"wood", -3), "negative quantity is rejected")
	_check(not bad.can_add_item(&"wood", 0), "can_add_item rejects zero")
	_check(not bad.can_add_item(&"wood", -1), "can_add_item rejects negative quantities")
	_check(not bad.add_item(&"gold", 1), "unknown item is rejected")
	_check(bad.get_used_slot_count() == 0 and bad.get_quantity(&"wood") == 0, "invalid adds leave inventory empty")

	_check(bad.add_item(&"wood", 5), "items added for removal tests")
	_check(bad.remove_item(&"wood", 2) and bad.get_quantity(&"wood") == 3, "remove_item removes the requested quantity")
	_check(
		not bad.remove_item(&"wood", 0) and not bad.remove_item(&"wood", -1),
		"removal rejects zero and negative quantities"
	)
	_check(
		not bad.remove_item(&"wood", 4) and bad.get_quantity(&"wood") == 3,
		"removal fails atomically when stock is insufficient"
	)
	_check(
		bad.remove_item(&"wood", 3) and bad.get_quantity(&"wood") == 0
			and bad.get_used_slot_count() == 0,
		"removing all items empties the slot"
	)
	bad.queue_free()

	var full := _new_inventory(2)
	_check(full.add_item(&"wood", 1) and full.add_item(&"stone", 1), "each item type takes a slot")
	_check(full.is_full() and full.get_used_slot_count() == 2, "inventory reports full when every slot is used")
	_check(not full.can_add_item(&"berries", 1), "can_add_item is false when no slot is free")
	_check(not full.add_item(&"berries", 1), "adding a new item to a full inventory fails safely")
	_check(
		full.get_quantity(&"berries") == 0 and full.get_quantity(&"wood") == 1
			and full.get_quantity(&"stone") == 1,
		"full-inventory failure leaves existing items intact"
	)
	full.queue_free()

	await process_frame


# --- resource nodes -------------------------------------------------------
func _test_resource_nodes() -> void:
	print("\n[resource nodes]")
	var arena := Node2D.new()
	root.add_child(arena)

	var node_a: ResourceNode = load(MUSHROOM_SCENE).instantiate() as ResourceNode
	node_a.initial_quantity = 5
	node_a.interaction_range = 40.0
	node_a.harvest_amount = 2
	node_a.position = Vector2(100, 0)
	arena.add_child(node_a)

	var node_b: ResourceNode = load(MUSHROOM_SCENE).instantiate() as ResourceNode
	node_b.initial_quantity = 1
	node_b.interaction_range = 10.0
	node_b.harvest_amount = 1
	node_b.position = Vector2(200, 0)
	arena.add_child(node_b)
	await _steps(1)

	_check(
		node_a.remaining_quantity == 5 and is_equal_approx(node_a.interaction_range, 40.0)
			and node_a.harvest_amount == 2,
		"per-node exports configure quantity, range and harvest amount"
	)
	_check(
		node_b.remaining_quantity == 1 and is_equal_approx(node_b.interaction_range, 10.0)
			and node_b.harvest_amount == 1,
		"a second node keeps independent configuration"
	)
	_check(node_a.item_id == &"mushrooms" and node_a.get_available_harvest() == 2, "node exposes item type and available harvest")
	_check(
		node_a.get_prompt_text().contains("Mushrooms") and node_a.get_prompt_text().contains("5"),
		"prompt text shows the resource name and remaining quantity"
	)
	_check(not node_a.is_depleted() and node_a.can_harvest(), "fresh node is harvestable")

	var got := node_a.harvest()
	_check(got == 2 and node_a.remaining_quantity == 3, "harvest removes the configured amount")
	got = node_a.harvest()
	_check(got == 2 and node_a.remaining_quantity == 1, "second harvest removes another full amount")
	_check(node_a.get_available_harvest() == 1, "available harvest never exceeds remaining quantity")
	got = node_a.harvest()
	_check(got == 1 and node_a.remaining_quantity == 0 and node_a.is_depleted(), "last unit depletes the node")
	_check(node_a.harvest() == 0 and node_a.remaining_quantity == 0, "depleted node cannot be harvested again")
	var a_sprite := node_a.get_node("Sprite2D") as Sprite2D
	_check(
		node_a.get_state() == ResourceNode.State.DISAPPEARING and a_sprite.visible,
		"depleted mushroom patch starts its disappearance animation"
	)
	_check(not node_b.is_depleted() and node_b.remaining_quantity == 1, "depleting one node does not affect another")

	var tree: ResourceNode = load(TREE_SCENE).instantiate() as ResourceNode
	arena.add_child(tree)
	await _steps(1)
	var tree_sprite := tree.get_node("Sprite2D") as Sprite2D
	while tree.can_harvest():
		tree.harvest()
	_check(tree.is_depleted(), "tree depletes after harvesting its full quantity")
	_check(
		tree.get_state() == ResourceNode.State.DISAPPEARING and tree_sprite.visible,
		"depleted tree starts its disappearance animation"
	)
	var trunk_body := tree.get_node_or_null("TrunkBody") as StaticBody2D
	var trunk_collider := tree.get_node_or_null("TrunkBody/CollisionShape2D") as CollisionShape2D
	var trunk_shape := (trunk_collider.shape as RectangleShape2D) if trunk_collider != null else null
	_check(
		trunk_body != null and trunk_body.collision_layer == 1
			and trunk_shape != null and trunk_shape.size.is_equal_approx(Vector2(12, 8)),
		"depleted tree keeps its original collision body"
	)
	_check(tree.scale.is_equal_approx(Vector2.ONE), "depletion does not move or scale the tree node")

	arena.queue_free()
	await process_frame


# --- interaction ----------------------------------------------------------
func _test_interaction() -> void:
	print("\n[interaction]")

	# Range, closest selection, depletion, correct item, prompts.
	var ctx: Dictionary = await _make_interaction_arena()
	var arena: Node2D = ctx["arena"]
	var inv: Inventory = ctx["inventory"]
	var player: CharacterBody2D = ctx["player"]
	var controller: InteractionController = ctx["controller"]
	var prompts: Array = []
	var feedbacks: Array = []
	controller.prompt_changed.connect(func(text: String) -> void: prompts.append(text))
	controller.feedback.connect(
		func(text: String, is_error: bool) -> void:
			feedbacks.append({"text": text, "error": is_error})
	)

	var near := _spawn_mushroom(arena, Vector2(10, 0))
	var far := _spawn_mushroom(arena, Vector2(100, 0))
	await _steps(2)
	_check(controller.current_target == near, "closest node within range is selected")
	_check(controller.current_target != far, "node outside its interaction range is ignored")
	_check(
		not prompts.is_empty() and String(prompts[-1]).contains("Mushrooms") and String(prompts[-1]).contains("E"),
		"interaction prompt names the resource and the E key"
	)

	await _tap("interact")
	_check(
		inv.get_quantity(&"mushrooms") == 1 and near.remaining_quantity == 1,
		"pressing E within range collects one harvest and updates the node"
	)
	_check(
		not feedbacks.is_empty() and String(feedbacks[-1]["text"]).contains("+1")
			and not bool(feedbacks[-1]["error"]),
		"collection emits positive feedback"
	)

	await _tap("interact")
	_check(inv.get_quantity(&"mushrooms") == 2 and near.is_depleted(), "node depletes when its quantity reaches zero")
	_check(controller.current_target == null, "depleted node is no longer a valid target")
	_check(not prompts.is_empty() and String(prompts[-1]) == "", "prompt clears when no resource is in range")

	await _tap("interact")
	_check(
		inv.get_quantity(&"mushrooms") == 2 and far.remaining_quantity == 2,
		"pressing E with no target changes nothing"
	)
	_check(not feedbacks.is_empty() and bool(feedbacks[-1]["error"]), "no-target interaction reports feedback")

	player.global_position = far.global_position + Vector2(30, 0)
	await _steps(2)
	_check(controller.current_target == null, "resource just outside its interaction range is not targeted")
	await _tap("interact")
	_check(
		inv.get_quantity(&"mushrooms") == 2 and far.remaining_quantity == 2,
		"out-of-range interaction collects nothing"
	)

	player.global_position = far.global_position + Vector2(0, 8)
	await _steps(2)
	_check(controller.current_target == far, "moving within range selects the resource")
	await _tap("interact")
	_check(
		inv.get_quantity(&"mushrooms") == 3 and far.remaining_quantity == 1,
		"collecting from a second node adds the correct item"
	)
	arena.queue_free()
	await process_frame

	# Per-node ranges and closest valid target.
	ctx = await _make_interaction_arena()
	arena = ctx["arena"]
	controller = ctx["controller"]
	var first := _spawn_mushroom(arena, Vector2(12, 0))
	first.interaction_range = 5.0
	var second := _spawn_mushroom(arena, Vector2(20, 0))
	second.interaction_range = 30.0
	await _steps(2)
	_check(controller.current_target == second, "per-node range is respected when choosing a target")
	first.interaction_range = 40.0
	await _steps(2)
	_check(controller.current_target == first, "closest valid node wins when several are in range")
	first.queue_free()
	await process_frame
	await _steps(2)
	_check(controller.current_target == second, "next closest node becomes the target after the closest is removed")
	arena.queue_free()
	await process_frame

	# Different resource types add their own item.
	ctx = await _make_interaction_arena()
	arena = ctx["arena"]
	inv = ctx["inventory"]
	player = ctx["player"]
	controller = ctx["controller"]
	var rock: ResourceNode = load(ROCK_SCENE).instantiate() as ResourceNode
	rock.position = Vector2(20, 0)
	arena.add_child(rock)
	var bush: ResourceNode = load(BERRY_SCENE).instantiate() as ResourceNode
	bush.position = Vector2(60, 0)
	arena.add_child(bush)
	await _steps(2)
	_check(controller.current_target == rock, "large rock is targeted as a resource")
	await _tap("interact")
	_check(
		inv.get_quantity(&"stone") == 1 and inv.get_quantity(&"wood") == 0
			and rock.remaining_quantity == 2,
		"gathering a rock adds Stone, not another item"
	)
	player.global_position = bush.global_position + Vector2(0, 8)
	await _steps(2)
	_check(controller.current_target == bush, "berry bush is targeted as a resource")
	await _tap("interact")
	_check(
		inv.get_quantity(&"berries") == 1 and bush.remaining_quantity == 3,
		"gathering a berry bush adds Berries"
	)
	arena.queue_free()
	await process_frame

	# Inventory full: atomic refusal with a message.
	ctx = await _make_interaction_arena(1)
	arena = ctx["arena"]
	inv = ctx["inventory"]
	controller = ctx["controller"]
	_check(inv.add_item(&"wood", 1) and inv.get_used_slot_count() == 1, "setup: one-slot inventory is full")
	var blocked := _spawn_mushroom(arena, Vector2(10, 0))
	var full_feedback: Array = []
	controller.feedback.connect(
		func(text: String, is_error: bool) -> void:
			full_feedback.append({"text": text, "error": is_error})
	)
	await _steps(2)
	_check(controller.current_target == blocked, "resource is targeted even when the inventory is full")
	await _tap("interact")
	_check(
		inv.get_quantity(&"mushrooms") == 0 and blocked.remaining_quantity == 2,
		"inventory-full interaction is atomic (nothing collected, node unchanged)"
	)
	_check(
		not full_feedback.is_empty() and bool(full_feedback[-1]["error"])
			and String(full_feedback[-1]["text"]).to_lower().contains("full"),
		"inventory-full interaction shows an appropriate message"
	)
	arena.queue_free()
	await process_frame

	# Partial fit: a multi-unit harvest is refused unless all of it fits.
	ctx = await _make_interaction_arena(1, {&"mushrooms": 1})
	arena = ctx["arena"]
	inv = ctx["inventory"]
	controller = ctx["controller"]
	var heavy := _spawn_mushroom(arena, Vector2(10, 0))
	heavy.initial_quantity = 5
	heavy.remaining_quantity = 5
	heavy.harvest_amount = 2
	await _steps(2)
	_check(not inv.can_add_item(&"mushrooms", 2), "setup: one-slot inventory cannot fit a 2-unit harvest")
	_check(controller.current_target == heavy, "node is targeted before the atomic fit check")
	await _tap("interact")
	_check(
		inv.get_quantity(&"mushrooms") == 0 and heavy.remaining_quantity == 5,
		"gathering is atomic when only part of the harvest fits"
	)
	heavy.harvest_amount = 1
	await _steps(2)
	await _tap("interact")
	_check(
		inv.get_quantity(&"mushrooms") == 1 and heavy.remaining_quantity == 4,
		"same node collects once the full harvest fits"
	)
	arena.queue_free()
	await process_frame

	# Inventory open: E is blocked, WASD still works, closing restores E.
	ctx = await _make_interaction_arena()
	arena = ctx["arena"]
	inv = ctx["inventory"]
	player = ctx["player"]
	controller = ctx["controller"]
	var ui: InventoryUI = load(INVENTORY_UI_SCENE).instantiate() as InventoryUI
	ui.inventory = inv
	arena.add_child(ui)
	controller.inventory_ui = ui
	await _steps(2)
	var open_block: ResourceNode = _spawn_mushroom(arena, Vector2(10, 0))
	await _steps(2)
	_check(controller.current_target == open_block, "target found while inventory is closed")
	ui.open()
	await _steps(2)
	_check(ui.is_open() and controller.current_target == null, "opening inventory clears the interaction target")
	await _tap("interact")
	_check(
		inv.get_quantity(&"mushrooms") == 0 and open_block.remaining_quantity == 2,
		"E cannot collect while the inventory is open"
	)
	var before_x := player.global_position.x
	Input.action_press("move_right")
	await _steps(6)
	Input.action_release("move_right")
	await _steps(2)
	_check(player.global_position.x > before_x + 4.0, "WASD movement remains functional while inventory is open")
	ui.close()
	await _steps(2)
	_check(controller.current_target == open_block, "closing inventory restores targeting")
	await _tap("interact")
	_check(
		inv.get_quantity(&"mushrooms") == 1 and open_block.remaining_quantity == 1,
		"E collects again after closing the inventory"
	)
	arena.queue_free()
	await process_frame


# --- UI -------------------------------------------------------------------
func _test_ui() -> void:
	print("\n[ui]")
	var world: Node2D = load(WORLD_SCENE).instantiate() as Node2D
	root.add_child(world)
	await _steps(3)

	var inventory: Inventory = world.get_node("Inventory") as Inventory
	var ui: InventoryUI = world.get_node("InventoryUI") as InventoryUI
	var hud: GameHUD = world.get_node("HUD") as GameHUD
	var controller: InteractionController = world.get_node("InteractionController") as InteractionController
	var player: CharacterBody2D = world.get_node("Entities/Player") as CharacterBody2D

	_check(not ui.is_open(), "inventory starts closed")
	_check(ui.get_slot_count() == 20 and inventory.capacity == 20, "inventory grid has 20 slots matching capacity")
	_check(ui.get_capacity_text() == "0 / 20 slots", "capacity label starts at 0 / 20 slots")

	await _tap("inventory")
	_check(ui.is_open(), "pressing I opens the inventory")
	await _tap("inventory")
	_check(not ui.is_open(), "pressing I closes the inventory")

	var mushroom: ResourceNode = null
	for child in world.get_node("Entities").get_children():
		if child is ResourceNode and (child as ResourceNode).item_id == &"mushrooms":
			mushroom = child as ResourceNode
			break
	_check(mushroom != null, "world contains a mushroom patch for UI collection test")
	if mushroom == null:
		world.queue_free()
		await process_frame
		return

	player.global_position = mushroom.global_position + Vector2(0, 6)
	await _steps(3)
	_check(controller.current_target == mushroom, "player near a mushroom targets it")
	_check(
		hud.is_prompt_visible() and hud.get_prompt_text().contains("Mushrooms")
			and hud.get_prompt_text().contains("2 left"),
		"HUD prompt names the resource and remaining amount"
	)
	await _tap("interact")
	_check(
		inventory.get_quantity(&"mushrooms") == 1 and mushroom.remaining_quantity == 1,
		"collecting updates inventory and resource node"
	)
	_check(hud.get_toast_text().contains("+1 Mushrooms"), "HUD shows collection feedback")
	_check(hud.get_prompt_text().contains("1 left"), "prompt updates remaining quantity immediately")

	await _tap("inventory")
	_check(ui.is_open(), "inventory opens after collecting")
	_check(
		ui.get_slot_name(0) == "Mushrooms" and ui.get_slot_quantity(0) == 1,
		"inventory slot displays the item name and quantity"
	)
	_check(ui.get_capacity_text() == "1 / 20 slots", "capacity label updates after collection")
	_check(
		not hud.is_prompt_visible() and controller.current_target == null,
		"interaction prompt is hidden while the inventory is open"
	)
	await _tap("interact")
	_check(
		inventory.get_quantity(&"mushrooms") == 1 and mushroom.remaining_quantity == 1,
		"E does not collect while the inventory UI is open"
	)

	_check(inventory.add_item(&"wood", 2), "setup: direct add to test live UI refresh")
	await _steps(1)
	var wood_slot := -1
	for index in ui.get_slot_count():
		if ui.get_slot_name(index) == "Wood" and ui.get_slot_quantity(index) == 2:
			wood_slot = index
	_check(wood_slot >= 0, "open inventory refreshes immediately when inventory changes")
	_check(ui.get_capacity_text() == "2 / 20 slots", "capacity label updates live")

	var before_x := player.global_position.x
	Input.action_press("move_right")
	await _steps(6)
	Input.action_release("move_right")
	await _steps(2)
	_check(player.global_position.x > before_x + 4.0, "player still moves with WASD while inventory is open")

	await _tap("inventory")
	_check(not ui.is_open(), "pressing I closes the inventory again")
	await _steps(2)
	_check(
		hud.is_prompt_visible() and controller.current_target == mushroom,
		"prompt returns after closing the inventory"
	)

	world.queue_free()
	await process_frame


# --- regression -----------------------------------------------------------
func _test_regression() -> void:
	print("\n[regression]")

	# Movement: normalization, continuous direction and responsive stop.
	var arena := Node2D.new()
	root.add_child(arena)
	var test_player: CharacterBody2D = load(PLAYER_SCENE).instantiate() as CharacterBody2D
	arena.add_child(test_player)
	test_player.global_position = Vector2.ZERO
	await _steps(2)
	_release_all()
	_check(is_equal_approx(test_player.move_speed, 90.0), "default move speed is still 90 px/s")

	Input.action_press("move_up")
	Input.action_press("move_left")
	await _steps(2)
	_check(is_equal_approx(test_player.velocity.length(), test_player.move_speed), "diagonal speed is still normalised")
	var origin := test_player.global_position
	await _steps(30)
	var travelled := test_player.global_position.distance_to(origin)
	_check(absf(travelled - test_player.move_speed * 0.5) < 1.0, "diagonal distance still matches speed")
	_release_all()
	await _steps(2)

	Input.action_press("move_right", 0.3)
	Input.action_press("move_up", 0.9)
	await _steps(2)
	var angle := rad_to_deg(atan2(-test_player.velocity.y, test_player.velocity.x))
	_check(
		is_equal_approx(test_player.velocity.length(), test_player.move_speed)
			and absf(fposmod(angle, 45.0)) > 1.0,
		"360-degree movement is still not snapped to 45 degrees (%.2f deg)" % angle
	)
	_release_all()
	await _steps(2)

	Input.action_press("move_right")
	await _steps(6)
	_release_all()
	await _steps(1)
	_check(test_player.velocity.length() < 0.001, "releasing input still stops immediately")

	arena.queue_free()
	await process_frame

	# World: spawn, terrain, prop counts, collisions, camera.
	var world: Node2D = load(WORLD_SCENE).instantiate() as Node2D
	root.add_child(world)
	await _steps(2)
	_release_all()
	var player: CharacterBody2D = world.get_node("Entities/Player") as CharacterBody2D
	var entities: Node = world.get_node("Entities")
	var decor: Node = world.get_node("GroundDecor")
	var terrain: TileMapLayer = world.get_node("Terrain") as TileMapLayer
	var camera: Camera2D = world.get_node("GameCamera") as Camera2D

	_check(player.global_position.is_equal_approx(Vector2(400, 352)), "player spawn is still (400, 352)")
	_check(terrain.get_used_cells().size() == 48 * 32, "terrain still covers the whole 48x32 map")
	var farmhouse := entities.get_node_or_null("Farmhouse") as Node2D
	_check(farmhouse != null and farmhouse.position.is_equal_approx(Vector2(296, 320)), "farmhouse position is unchanged")

	var counts := {}
	for child in entities.get_children():
		for prefix in EXPECTED_COUNTS:
			if String(child.name).begins_with(prefix):
				counts[prefix] = int(counts.get(prefix, 0)) + 1
	for prefix in EXPECTED_COUNTS:
		_check(int(counts.get(prefix, 0)) == EXPECTED_COUNTS[prefix], "prop count preserved: %s = %d" % [prefix, EXPECTED_COUNTS[prefix]])

	var flower_count := 0
	var pebble_count := 0
	for child in decor.get_children():
		if String(child.name).begins_with("Flowers_"):
			flower_count += 1
		elif String(child.name).begins_with("Pebble_"):
			pebble_count += 1
	_check(flower_count == 29, "flower count preserved (29)")
	_check(pebble_count == 8, "pebble count preserved (8)")

	_check(camera.position_smoothing_enabled, "camera smoothing is still enabled")
	_check(camera.zoom.is_equal_approx(Vector2(2, 2)), "camera zoom is still 2x")
	_check(
		camera.limit_left == 0 and camera.limit_top == 0
			and camera.limit_right == 768 and camera.limit_bottom == 512,
		"camera limits still match the world bounds"
	)

	player.global_position = Vector2(400, 300)
	await _steps(90)
	_check(
		camera.get_screen_center_position().distance_to(player.global_position) < 1.5,
		"camera still follows the player"
	)
	player.global_position = Vector2(760, 500)
	await _steps(90)
	var center := camera.get_screen_center_position()
	_check(
		center.x <= 448.5 and center.y <= 332.5,
		"camera is still clamped at the world edges (%.1f, %.1f)" % [center.x, center.y]
	)

	# Tree collision.
	var tree: Node2D = null
	for child in entities.get_children():
		if String(child.name).begins_with("Tree_"):
			tree = child as Node2D
			break
	_check(tree != null, "world still contains trees")
	if tree != null:
		player.global_position = tree.global_position + Vector2(0, 24)
		await _steps(2)
		Input.action_press("move_up")
		await _steps(50)
		_release_all()
		await _steps(2)
		var tree_offset := player.global_position.y - tree.global_position.y
		_check(
			tree_offset > 4.0 and tree_offset < 16.0,
			"tree trunk still blocks the player (offset=%.2f)" % tree_offset
		)

	# Rock collision.
	var rock: Node2D = null
	for child in entities.get_children():
		if String(child.name).begins_with("RockLarge_"):
			rock = child as Node2D
			break
	_check(rock != null, "world still contains large rocks")
	if rock != null:
		player.global_position = rock.global_position + Vector2(0, 24)
		await _steps(2)
		Input.action_press("move_up")
		await _steps(50)
		_release_all()
		await _steps(2)
		var rock_offset := player.global_position.y - rock.global_position.y
		_check(
			rock_offset > 4.0 and rock_offset < 16.0,
			"large rock still blocks the player (offset=%.2f)" % rock_offset
		)

	# Water collision.
	var water_cell := Vector2i(-1, -1)
	for cell in terrain.get_used_cells():
		if terrain.get_cell_atlas_coords(cell) != Vector2i(0, 2):
			continue
		var above := Vector2i(cell.x, cell.y - 1)
		if cell.y > 2 and terrain.get_cell_atlas_coords(above) != Vector2i(0, 2):
			water_cell = cell
			break
	_check(water_cell.x >= 0, "world still contains water tiles")
	if water_cell.x >= 0:
		var tile_top := float(water_cell.y * 16)
		player.global_position = Vector2(water_cell.x * 16 + 8, tile_top - 12.0)
		await _steps(2)
		Input.action_press("move_down")
		await _steps(60)
		_release_all()
		await _steps(2)
		_check(
			player.global_position.y < tile_top + 1.0,
			"water still blocks the player (y=%.2f, water top=%.2f)" % [player.global_position.y, tile_top]
		)

	world.queue_free()
	await process_frame
