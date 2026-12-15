extends SceneTree
## Automated regeneration checks (disappearance, timers, regrowth, collision,
## duplicate prevention and gathering-after-regrowth).
## Run with:
##   godot --headless --path . --script res://tests/test_regeneration.gd
##
## The exit code is non-zero when any check fails.

const PLAYER_SCENE := "res://scenes/player/player.tscn"
const TREE_SCENE := "res://scenes/environment/tree_oak.tscn"
const ROCK_SCENE := "res://scenes/environment/rock_large.tscn"
const BERRY_SCENE := "res://scenes/environment/berry_bush.tscn"
const MUSHROOM_SCENE := "res://scenes/environment/mushroom_patch.tscn"
const INPUT_ACTIONS := ["interact"]

var _checks := 0
var _failures := 0


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	await _test_database()
	await _test_disappearance()
	await _test_timer_configuration()
	await _test_regrowth_and_restoration()
	await _test_repeated_cycles()
	await _test_distance_independence()
	await _test_interaction_after_regrowth()
	await _test_disabled_and_zero_regeneration()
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


## Wait for at least `seconds` of physics simulation plus a safety margin.
func _wait(seconds: float) -> void:
	await _steps(maxi(1, ceili(seconds * 60.0) + 4))


func _tap(action: String) -> void:
	Input.action_press(action)
	await _steps(2)
	await _frames(2)
	Input.action_release(action)
	await _steps(2)
	await _frames(2)


func _spawn(
	scene_path: String, parent: Node, at: Vector2, overrides: Dictionary = {}
) -> ResourceNode:
	var node: ResourceNode = load(scene_path).instantiate() as ResourceNode
	for key in overrides:
		node.set(key, overrides[key])
	node.position = at
	parent.add_child(node)
	return node


func _deplete(node: ResourceNode) -> void:
	while node.can_harvest():
		node.harvest()


func _count_signal(node: Node, key: StringName) -> void:
	node.set_meta(key, int(node.get_meta(key, 0)) + 1)


func _count_timer_children(node: Node) -> int:
	var count := 0
	for child in node.get_children():
		if child is Timer:
			count += 1
	return count


func _count_resource_children(node: Node) -> int:
	var count := 0
	for child in node.get_children():
		if child is ResourceNode:
			count += 1
	return count


# --- configuration --------------------------------------------------------
func _test_database() -> void:
	print("\n[regeneration database]")
	var expected := {
		&"wood": 180.0,
		&"stone": 240.0,
		&"berries": 120.0,
		&"mushrooms": 90.0,
	}
	for item_id in expected:
		_check(
			ResourceDatabase.has_regeneration(item_id)
				and is_equal_approx(
					ResourceDatabase.get_regeneration_seconds(item_id),
					float(expected[item_id])
				),
			"%s regenerates in %d seconds" % [String(item_id), int(expected[item_id])]
		)
	_check(
		not ResourceDatabase.has_regeneration(&"gold"),
		"unknown item has no regeneration entry"
	)

	var arena := Node2D.new()
	root.add_child(arena)
	var tree := _spawn(TREE_SCENE, arena, Vector2.ZERO)
	_check(
		is_equal_approx(tree.get_effective_regeneration_seconds(), 180.0),
		"tree node resolves the database regeneration time"
	)
	tree.regeneration_seconds = 7.0
	_check(
		is_equal_approx(tree.get_effective_regeneration_seconds(), 7.0),
		"per-node regeneration override wins over the database"
	)
	arena.queue_free()
	await process_frame


# --- disappearance --------------------------------------------------------
func _test_disappearance() -> void:
	print("\n[disappearance]")
	var arena := Node2D.new()
	root.add_child(arena)
	var tree := _spawn(
		TREE_SCENE,
		arena,
		Vector2(120, 80),
		{&"disappear_duration": 0.2, &"regeneration_seconds": 5.0}
	)
	var sprite := tree.get_node("Sprite2D") as Sprite2D
	var base_scale := sprite.scale
	var base_modulate := sprite.modulate
	var start_position := tree.global_position
	tree.disappear_finished.connect(_count_signal.bind(tree, &"test_disappeared"))

	_deplete(tree)
	_check(
		tree.is_depleted() and not tree.can_harvest(),
		"depletion disables harvesting immediately"
	)
	_check(tree.harvest() == 0, "depleted node refuses further harvests immediately")
	_check(
		tree.get_state() == ResourceNode.State.DISAPPEARING,
		"depletion starts the disappearance state"
	)
	_check(sprite.visible, "sprite remains visible while fading")
	_check(
		tree.get_regeneration_time_left() == 0.0,
		"regeneration timer has not started during the disappearance"
	)

	await _steps(3)
	_check(sprite.modulate.a < base_modulate.a, "sprite alpha fades during the animation")
	_check(
		sprite.scale.x < base_scale.x and sprite.scale.y < base_scale.y,
		"sprite shrinks during the animation"
	)
	_check(
		is_equal_approx(sprite.modulate.r, base_modulate.r)
			and is_equal_approx(sprite.modulate.g, base_modulate.g)
			and is_equal_approx(sprite.modulate.b, base_modulate.b),
		"fade preserves the original sprite RGB (no dark silhouette)"
	)

	await _wait(0.2)
	_check(
		int(tree.get_meta(&"test_disappeared", 0)) == 1,
		"disappearance emits exactly one finish signal"
	)
	_check(
		tree.get_state() == ResourceNode.State.DEPLETED,
		"node becomes DEPLETED after the fade"
	)
	_check(
		not sprite.visible and is_zero_approx(sprite.modulate.a),
		"depleted sprite is completely hidden"
	)
	_check(
		is_equal_approx(sprite.modulate.r, base_modulate.r)
			and is_equal_approx(sprite.modulate.g, base_modulate.g)
			and is_equal_approx(sprite.modulate.b, base_modulate.b),
		"hidden sprite keeps its original RGB"
	)
	var timer := tree.get_node_or_null("RegenerationTimer") as Timer
	_check(
		timer != null and not timer.is_stopped(),
		"regeneration timer starts only after the fade completes"
	)
	_check(
		tree.get_regeneration_time_left() > 0.0,
		"timer exposes the remaining regeneration time"
	)
	_check(
		tree.global_position.is_equal_approx(start_position),
		"depleted node stays at its original position"
	)
	arena.queue_free()
	await process_frame


# --- timer configuration --------------------------------------------------
func _test_timer_configuration() -> void:
	print("\n[timer configuration]")
	var arena := Node2D.new()
	root.add_child(arena)
	var cases := [
		{"scene": TREE_SCENE, "seconds": 180.0},
		{"scene": ROCK_SCENE, "seconds": 240.0},
		{"scene": BERRY_SCENE, "seconds": 120.0},
		{"scene": MUSHROOM_SCENE, "seconds": 90.0},
	]
	for entry in cases:
		var scene_path := String(entry["scene"])
		var node := _spawn(scene_path, arena, Vector2.ZERO, {&"disappear_duration": 0.0})
		_deplete(node)
		var timer := node.get_node_or_null("RegenerationTimer") as Timer
		_check(
			node.get_state() == ResourceNode.State.DEPLETED
				and timer != null and timer.one_shot
				and timer.process_callback == Timer.TIMER_PROCESS_PHYSICS,
			"%s uses a one-shot physics regeneration timer" % scene_path.get_file()
		)
		_check(
			timer != null
				and is_equal_approx(timer.wait_time, float(entry["seconds"]))
				and not timer.is_stopped(),
			"%s timer wait is %d seconds"
				% [scene_path.get_file(), int(entry["seconds"])]
		)
	arena.queue_free()
	await process_frame


# --- regrowth and restoration --------------------------------------------
func _test_regrowth_and_restoration() -> void:
	print("\n[regrowth and restoration]")
	var arena := Node2D.new()
	root.add_child(arena)
	var bush := _spawn(
		BERRY_SCENE,
		arena,
		Vector2(300, 200),
		{
			&"disappear_duration": 0.05,
			&"regrow_duration": 0.3,
			&"regeneration_seconds": 0.1,
		}
	)
	var sprite := bush.get_node("Sprite2D") as Sprite2D
	var shape := bush.get_node("Body/CollisionShape2D") as CollisionShape2D
	var base_scale := sprite.scale
	var base_modulate := sprite.modulate
	var start_position := bush.global_position
	var initial := bush.initial_quantity
	bush.regenerated.connect(_count_signal.bind(bush, &"test_regenerated"))

	_deplete(bush)
	await _steps(5)
	_check(
		bush.get_state() == ResourceNode.State.DEPLETED,
		"bush is depleted after its disappearance completes"
	)
	_check(shape.disabled, "depleted bush collision is disabled")

	await _steps(8)
	_check(
		bush.get_state() == ResourceNode.State.REGROWING,
		"timer timeout starts the regrowth animation"
	)
	_check(
		sprite.visible and sprite.modulate.a < base_modulate.a,
		"regrowth starts transparent and small"
	)
	_check(not shape.disabled, "collision is restored when regrowth starts")

	await _steps(30)
	_check(
		int(bush.get_meta(&"test_regenerated", 0)) == 1,
		"regrowth emits exactly one regenerated signal"
	)
	_check(
		bush.get_state() == ResourceNode.State.AVAILABLE,
		"bush returns to the AVAILABLE state"
	)
	_check(
		bush.remaining_quantity == initial,
		"original gathering quantity is restored"
	)
	_check(
		bush.can_harvest() and bush.get_available_harvest() == 1,
		"returned bush is harvestable again"
	)
	_check(
		sprite.visible and sprite.scale.is_equal_approx(base_scale)
			and sprite.modulate.is_equal_approx(base_modulate),
		"original sprite scale and modulation are restored"
	)
	_check(
		not shape.disabled and shape.shape is RectangleShape2D
			and (shape.shape as RectangleShape2D).size.is_equal_approx(Vector2(14, 6)),
		"original collision shape is restored"
	)
	_check(
		bush.global_position.is_equal_approx(start_position),
		"bush returns at its original position"
	)
	arena.queue_free()
	await process_frame


# --- repeated cycles ------------------------------------------------------
func _test_repeated_cycles() -> void:
	print("\n[repeated cycles]")
	var arena := Node2D.new()
	root.add_child(arena)
	var cases := [
		{"name": "tree", "scene": TREE_SCENE, "quantity": 3},
		{"name": "large rock", "scene": ROCK_SCENE, "quantity": 3},
		{"name": "berry bush", "scene": BERRY_SCENE, "quantity": 4},
		{"name": "mushroom patch", "scene": MUSHROOM_SCENE, "quantity": 2},
	]
	for entry in cases:
		var node := _spawn(
			String(entry["scene"]),
			arena,
			Vector2(100, 100),
			{
				&"disappear_duration": 0.0,
				&"regrow_duration": 0.0,
				&"regeneration_seconds": 0.08,
			}
		)
		var instance_id := node.get_instance_id()
		var start_position := node.global_position
		var initial := int(entry["quantity"])
		node.regenerated.connect(_count_signal.bind(node, &"test_regenerated"))
		var timer := node.get_node_or_null("RegenerationTimer") as Timer
		var cycles_ok := true
		for _cycle in 3:
			_deplete(node)
			if node.can_harvest() or node.get_state() != ResourceNode.State.DEPLETED:
				cycles_ok = false
			await _steps(10)
			if node.get_state() != ResourceNode.State.AVAILABLE:
				cycles_ok = false
			if node.remaining_quantity != initial or not node.can_harvest():
				cycles_ok = false
		_check(
			cycles_ok,
			"%s survives three depletion/regeneration cycles" % String(entry["name"])
		)
		_check(
			int(node.get_meta(&"test_regenerated", 0)) == 3,
			"%s emits one regenerated signal per cycle" % String(entry["name"])
		)
		_check(
			node.get_instance_id() == instance_id
				and node.global_position.is_equal_approx(start_position)
				and node.get_parent() == arena,
			"%s keeps the same instance, parent and position" % String(entry["name"])
		)
		_check(
			node.get_node_or_null("RegenerationTimer") == timer
				and _count_timer_children(node) == 1,
			"%s keeps exactly one regeneration timer" % String(entry["name"])
		)
	_check(
		_count_resource_children(arena) == 4,
		"no duplicate resource instances were created"
	)
	arena.queue_free()
	await process_frame


# --- distance independence ------------------------------------------------
func _test_distance_independence() -> void:
	print("\n[distance independence]")
	var arena := Node2D.new()
	root.add_child(arena)
	var player: CharacterBody2D = load(PLAYER_SCENE).instantiate() as CharacterBody2D
	arena.add_child(player)
	var mushroom := _spawn(
		MUSHROOM_SCENE,
		arena,
		Vector2(600, 400),
		{
			&"disappear_duration": 0.0,
			&"regrow_duration": 0.0,
			&"regeneration_seconds": 0.1,
		}
	)
	player.global_position = Vector2(-2000, -2000)
	_deplete(mushroom)
	_check(
		mushroom.get_state() == ResourceNode.State.DEPLETED,
		"mushroom is regenerating while the player is away"
	)
	await _steps(12)
	_check(
		player.global_position.distance_to(mushroom.global_position) > 1000.0,
		"player remains far from the resource"
	)
	_check(
		mushroom.get_state() == ResourceNode.State.AVAILABLE,
		"regeneration completes while the player is far away"
	)
	_check(
		mushroom.remaining_quantity == mushroom.initial_quantity,
		"quantity is restored while the player is away"
	)
	arena.queue_free()
	await process_frame


# --- interaction / inventory ---------------------------------------------
func _test_interaction_after_regrowth() -> void:
	print("\n[interaction after regrowth]")
	var arena := Node2D.new()
	root.add_child(arena)

	var inventory: Inventory = Inventory.new()
	inventory.capacity = 20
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

	var mushroom := _spawn(
		MUSHROOM_SCENE,
		arena,
		Vector2(10, 0),
		{
			&"disappear_duration": 0.0,
			&"regrow_duration": 0.0,
			&"regeneration_seconds": 0.4,
		}
	)
	await _steps(2)
	_check(controller.current_target == mushroom, "resource is targeted before depletion")

	await _tap("interact")
	await _tap("interact")
	_check(
		mushroom.is_depleted() and inventory.get_quantity(&"mushrooms") == 2,
		"two gathers deplete the mushroom into the inventory"
	)
	await _steps(2)
	_check(
		controller.current_target == null,
		"depleted resource leaves the target list immediately"
	)
	var before := inventory.get_quantity(&"mushrooms")
	await _tap("interact")
	_check(
		inventory.get_quantity(&"mushrooms") == before,
		"E cannot gather while the resource is gone"
	)

	await _wait(0.5)
	_check(
		mushroom.get_state() == ResourceNode.State.AVAILABLE,
		"resource regenerates after its timer"
	)
	await _steps(2)
	_check(controller.current_target == mushroom, "regenerated resource becomes the target again")
	await _tap("interact")
	_check(
		inventory.get_quantity(&"mushrooms") == before + 1,
		"regenerated resource can be gathered again"
	)
	_check(
		mushroom.remaining_quantity == mushroom.initial_quantity - 1,
		"regathered node keeps the correct remainder"
	)
	arena.queue_free()
	await process_frame


# --- disabled and zero regeneration --------------------------------------
func _test_disabled_and_zero_regeneration() -> void:
	print("\n[disabled regeneration]")
	var arena := Node2D.new()
	root.add_child(arena)

	var finite := _spawn(
		MUSHROOM_SCENE,
		arena,
		Vector2.ZERO,
		{&"regeneration_enabled": false, &"disappear_duration": 0.0}
	)
	_deplete(finite)
	await _wait(0.2)
	_check(
		finite.get_state() == ResourceNode.State.DEPLETED,
		"disabled regeneration leaves the resource depleted"
	)
	_check(
		finite.get_node_or_null("RegenerationTimer") == null,
		"disabled regeneration creates no timer"
	)
	_check(not finite.can_harvest(), "disabled resource cannot be harvested")

	var zero := _spawn(
		MUSHROOM_SCENE,
		arena,
		Vector2(40, 0),
		{&"disappear_duration": 0.0, &"regeneration_seconds": 0.0}
	)
	_deplete(zero)
	await _wait(0.2)
	_check(
		zero.get_state() == ResourceNode.State.DEPLETED,
		"zero-second regeneration stays depleted"
	)
	_check(
		zero.get_regeneration_time_left() == 0.0,
		"zero-second regeneration leaves the timer stopped"
	)
	_check(zero.harvest() == 0, "zero-second regenerated node never becomes harvestable")

	arena.queue_free()
	await process_frame
