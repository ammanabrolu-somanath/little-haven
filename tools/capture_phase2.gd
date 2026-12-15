extends SceneTree
## Phase 2 visual QC: interaction prompt, feedback toast, inventory panel and a
## depleted resource. Run windowed (not --headless):
##   godot --path . --script res://tools/capture_phase2.gd

func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	for _i in 20:
		await process_frame

	var world: Node2D = main.get_node("GreenfieldFarm")
	var player: CharacterBody2D = world.get_node("Entities/Player")
	var inventory: Inventory = world.get_node("Inventory") as Inventory
	var ui: InventoryUI = world.get_node("InventoryUI") as InventoryUI
	var controller: InteractionController = world.get_node("InteractionController") as InteractionController

	var mushroom: ResourceNode = null
	var tree: ResourceNode = null
	for child in world.get_node("Entities").get_children():
		if child is ResourceNode:
			var node := child as ResourceNode
			if node.item_id == &"mushrooms" and mushroom == null:
				mushroom = node
			elif node.item_id == &"wood" and tree == null:
				tree = node

	if mushroom != null:
		player.global_position = mushroom.global_position + Vector2(0, 8)
		for _i in 30:
			await process_frame
		await _save("little_haven_p2_prompt.png")

		controller.try_interact()
		for _i in 4:
			await process_frame
		await _save("little_haven_p2_toast.png")

	inventory.add_item(&"wood", 12)
	inventory.add_item(&"stone", 5)
	inventory.add_item(&"berries", 3)
	inventory.add_item(&"mushrooms", 2)
	ui.open()
	for _i in 6:
		await process_frame
	await _save("little_haven_p2_inventory.png")
	ui.close()

	if tree != null:
		while tree.can_harvest():
			tree.harvest()
		player.global_position = tree.global_position + Vector2(0, 22)
		for _i in 30:
			await process_frame
		await _save("little_haven_p2_depleted.png")

	quit()


func _save(file_name: String) -> void:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var path := OS.get_environment("TEMP").path_join(file_name)
	var error := image.save_png(path)
	print("preview saved: %s (error %d)" % [path, error])
