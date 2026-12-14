extends SceneTree
## Renders the main scene from a few player positions and saves screenshots.
## Run windowed (not --headless):
##   godot --path . --script res://tools/capture_preview.gd

const SHOTS := {
	"spawn": Vector2(400, 352),
	"pond": Vector2(560, 240),
	"field": Vector2(200, 400),
	"house": Vector2(320, 372),
}


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var main_scene: PackedScene = load("res://scenes/main.tscn")
	var main := main_scene.instantiate()
	root.add_child(main)
	await process_frame
	var world: Node2D = main.get_node("GreenfieldFarm")
	var player: Node2D = world.get_node("Entities/Player")

	for shot_name in SHOTS:
		player.global_position = SHOTS[shot_name]
		for _i in 70:
			await process_frame
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		var path := OS.get_environment("TEMP").path_join("little_haven_%s.png" % shot_name)
		var error := image.save_png(path)
		print("preview saved: %s (error %d)" % [path, error])
	quit()
