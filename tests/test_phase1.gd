extends SceneTree
## Automated Phase 1 checks. Run with:
##   godot --headless --path . --script res://tests/test_phase1.gd
##
## The exit code is non-zero when any check fails.

const WORLD_SCENE := "res://scenes/world/greenfield_farm.tscn"
const MAIN_SCENE := "res://scenes/main.tscn"
const PLAYER_SCENE := "res://scenes/player/player.tscn"
const CAMERA_SCENE := "res://scenes/camera/game_camera.tscn"
const INPUT_ACTIONS := ["move_left", "move_right", "move_up", "move_down"]

var _checks := 0
var _failures := 0


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	await _test_project_and_world()
	await _test_movement()
	await _test_collisions()
	await _test_camera()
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


# --- project / world ------------------------------------------------------
func _test_project_and_world() -> void:
	print("\n[project and world]")
	_check(Engine.get_version_info().string.begins_with("4.5"), "engine version is 4.5")

	var main_scene: PackedScene = load(MAIN_SCENE)
	var main := main_scene.instantiate()
	_check(main.get_node_or_null("GreenfieldFarm") != null, "main scene instances Greenfield Farm")
	main.free()

	var world: Node2D = load(WORLD_SCENE).instantiate()
	root.add_child(world)
	await _steps(2)

	var player: CharacterBody2D = world.get_node_or_null("Entities/Player")
	var terrain: TileMapLayer = world.get_node_or_null("Terrain")
	_check(player != null, "player exists in world")
	_check(terrain != null, "terrain tilemap exists")
	_check(player is CharacterBody2D, "player is a CharacterBody2D")
	_check(player.motion_mode == CharacterBody2D.MOTION_MODE_FLOATING, "player uses floating motion mode")

	_check(world.get_node_or_null("Entities/Farmhouse") != null, "farmhouse present")
	_check(world.get_node_or_null("GroundDecor") != null, "ground decoration layer present")

	var cells := terrain.get_used_cells()
	_check(cells.size() == 48 * 32, "terrain covers the whole 48x32 map")

	var spawn_cell := Vector2i(25, 22)
	_check(
		terrain.get_cell_atlas_coords(spawn_cell) == Vector2i(
			terrain.get_cell_atlas_coords(spawn_cell).x, 1
		),
		"player spawns on a dirt path tile"
	)
	_check(player.global_position.is_equal_approx(Vector2(400, 352)), "player spawn position is (400, 352)")

	# Spawn must be free: moving should not be blocked immediately.
	var start := player.global_position
	Input.action_press("move_right")
	await _steps(10)
	Input.action_release("move_right")
	_check(player.global_position.x > start.x + 5.0, "player is not stuck at spawn")

	world.queue_free()
	await process_frame


# --- movement -------------------------------------------------------------
func _test_movement() -> void:
	print("\n[movement]")
	var arena := Node2D.new()
	arena.name = "TestArena"
	root.add_child(arena)

	var player: CharacterBody2D = load(PLAYER_SCENE).instantiate()
	arena.add_child(player)
	player.global_position = Vector2.ZERO
	await _steps(2)

	var sprite: AnimatedSprite2D = player.get_node("AnimatedSprite2D")
	_check(is_equal_approx(player.move_speed, 90.0), "default move speed is 90 px/s")

	for action in ["move_up", "move_down", "move_left", "move_right"]:
		var bound := false
		for event in InputMap.action_get_events(action):
			if event is InputEventKey and event.physical_keycode in [KEY_W, KEY_S, KEY_A, KEY_D]:
				bound = true
		_check(bound, "%s has a WASD binding" % action)

	_release_all()
	await _steps(2)
	_check(player.velocity.length() < 0.001, "idle player has zero velocity")

	var cases := {
		"move_up": Vector2(0, -1),
		"move_down": Vector2(0, 1),
		"move_left": Vector2(-1, 0),
		"move_right": Vector2(1, 0),
	}
	for action in cases:
		player.global_position = Vector2.ZERO
		Input.action_press(action)
		await _steps(10)
		var expected: Vector2 = cases[action] * player.move_speed
		_check(player.velocity.is_equal_approx(expected), "%s velocity is correct" % action)
		_check(player.global_position.dot(cases[action]) > 10.0, "%s moves the player" % action)
		_release_all()
		await _steps(2)

	# Four diagonals: speed must match cardinal speed exactly.
	for combo in [["move_up", "move_left"], ["move_up", "move_right"], ["move_down", "move_left"], ["move_down", "move_right"]]:
		player.global_position = Vector2.ZERO
		for action in combo:
			Input.action_press(action)
		await _steps(2)
		_check(
			is_equal_approx(player.velocity.length(), player.move_speed),
			"%s + %s diagonal speed is normalised" % combo
		)
		var origin := player.global_position
		await _steps(30)
		var travelled := player.global_position.distance_to(origin)
		_check(
			absf(travelled - player.move_speed * 0.5) < 1.0,
			"%s + %s diagonal distance matches speed" % combo
		)
		_release_all()
		await _steps(2)

	# Partial analog-style strengths must still give a continuous direction
	# (proof that movement is not snapped to 8 compass directions).
	player.global_position = Vector2.ZERO
	Input.action_press("move_right", 0.3)
	Input.action_press("move_up", 0.9)
	await _steps(2)
	var angle := rad_to_deg(atan2(-player.velocity.y, player.velocity.x))
	_check(is_equal_approx(player.velocity.length(), player.move_speed), "partial-strength input is normalised")
	_check(absf(fposmod(angle, 45.0)) > 1.0, "movement direction is not snapped to 45 degrees (%.2f deg)" % angle)
	_release_all()
	await _steps(2)

	# Responsive stop: no inertia.
	Input.action_press("move_right")
	await _steps(5)
	_release_all()
	await _steps(1)
	_check(player.velocity.length() < 0.001, "releasing input stops movement within one physics frame")

	# Animation state machine + facing.
	player.global_position = Vector2.ZERO
	await _steps(2)
	_check(String(sprite.animation).begins_with("idle_"), "idle animation is active at rest")
	_check(sprite.is_playing(), "idle animation is playing")

	Input.action_press("move_up")
	await _steps(2)
	_check(sprite.animation == &"walk_up", "moving up plays walk_up")
	Input.action_release("move_up")
	await _steps(2)
	_check(sprite.animation == &"idle_up", "stopping keeps the up facing")

	Input.action_press("move_left")
	await _steps(2)
	_check(sprite.animation == &"walk_left", "moving left plays walk_left")
	Input.action_release("move_left")
	await _steps(2)
	_check(sprite.animation == &"idle_left", "stopping keeps the left facing")

	Input.action_press("move_right")
	await _steps(2)
	_check(sprite.animation == &"walk_right", "moving right plays walk_right")
	Input.action_release("move_right")
	await _steps(2)
	_check(sprite.animation == &"idle_right", "stopping keeps the right facing")

	Input.action_press("move_down")
	await _steps(2)
	_check(sprite.animation == &"walk_down", "moving down plays walk_down")
	_release_all()
	await _steps(2)

	# Sprite frame data: 4 directions x (2-frame idle + 4-frame walk).
	var frames: SpriteFrames = sprite.sprite_frames
	var animations_ok := true
	for direction in ["down", "up", "left", "right"]:
		if not frames.has_animation("idle_" + direction) or frames.get_frame_count("idle_" + direction) != 2:
			animations_ok = false
		if not frames.has_animation("walk_" + direction) or frames.get_frame_count("walk_" + direction) != 4:
			animations_ok = false
	_check(animations_ok, "idle (2) and walk (4) animations exist for all 4 directions")

	arena.queue_free()
	await process_frame


# --- collisions -----------------------------------------------------------
func _test_collisions() -> void:
	print("\n[collisions]")
	var arena := Node2D.new()
	arena.name = "CollisionArena"
	root.add_child(arena)

	var player: CharacterBody2D = load(PLAYER_SCENE).instantiate()
	arena.add_child(player)
	player.global_position = Vector2.ZERO

	var wall := StaticBody2D.new()
	wall.collision_layer = 1
	wall.collision_mask = 0
	wall.position = Vector2(0, -60)
	var wall_shape := RectangleShape2D.new()
	wall_shape.size = Vector2(64, 16)
	var wall_collider := CollisionShape2D.new()
	wall_collider.shape = wall_shape
	wall.add_child(wall_collider)
	arena.add_child(wall)

	await _steps(2)
	Input.action_press("move_up")
	await _steps(90)
	_release_all()
	await _steps(2)
	var expected_y := -60.0 + 8.0 + 9.0
	_check(
		absf(player.global_position.y - expected_y) < 1.5,
		"static body blocks the player (y=%.2f, expected %.2f)" % [player.global_position.y, expected_y]
	)

	arena.queue_free()
	await process_frame

	# Real world: water tiles and tree trunks must block.
	var world: Node2D = load(WORLD_SCENE).instantiate()
	root.add_child(world)
	await _steps(2)
	var player_in_world: CharacterBody2D = world.get_node("Entities/Player")
	var terrain: TileMapLayer = world.get_node("Terrain")

	var water_cell := Vector2i(-1, -1)
	for cell in terrain.get_used_cells():
		if terrain.get_cell_atlas_coords(cell) != Vector2i(0, 2):
			continue
		var above := Vector2i(cell.x, cell.y - 1)
		if cell.y > 2 and terrain.get_cell_atlas_coords(above) != Vector2i(0, 2):
			water_cell = cell
			break
	_check(water_cell.x >= 0, "world contains water tiles")

	if water_cell.x >= 0:
		var tile_top := float(water_cell.y * 16)
		player_in_world.global_position = Vector2(water_cell.x * 16 + 8, tile_top - 12.0)
		await _steps(2)
		Input.action_press("move_down")
		await _steps(60)
		_release_all()
		await _steps(2)
		_check(
			player_in_world.global_position.y < tile_top + 1.0,
			"water blocks the player (y=%.2f, water top=%.2f)" % [player_in_world.global_position.y, tile_top]
		)

	var tree: Node2D = null
	for child in world.get_node("Entities").get_children():
		if String(child.name).begins_with("Tree"):
			tree = child
			break
	_check(tree != null, "world contains trees")

	if tree != null:
		player_in_world.global_position = tree.global_position + Vector2(0, 24)
		await _steps(2)
		Input.action_press("move_up")
		await _steps(50)
		_release_all()
		await _steps(2)
		var offset := player_in_world.global_position.y - tree.global_position.y
		_check(offset > 4.0 and offset < 16.0, "tree trunk blocks the player (offset=%.2f)" % offset)

	world.queue_free()
	await process_frame


# --- camera ---------------------------------------------------------------
func _test_camera() -> void:
	print("\n[camera]")
	var world: Node2D = load(WORLD_SCENE).instantiate()
	root.add_child(world)
	await _steps(2)

	var camera: Camera2D = world.get_node("GameCamera")
	var player: CharacterBody2D = world.get_node("Entities/Player")

	_check(camera != null, "camera exists")
	_check(camera.position_smoothing_enabled, "camera smoothing is enabled")
	_check(camera.zoom.is_equal_approx(Vector2(2, 2)), "camera zoom is 2x")
	_check(
		camera.limit_left == 0 and camera.limit_top == 0
			and camera.limit_right == 768 and camera.limit_bottom == 512,
		"camera limits match the world bounds"
	)

	player.global_position = Vector2(400, 300)
	await _steps(90)
	_check(
		camera.get_screen_center_position().distance_to(player.global_position) < 1.5,
		"camera follows the player"
	)

	player.global_position = Vector2(440, 320)
	await _steps(2)
	var lag := camera.get_screen_center_position().distance_to(player.global_position)
	_check(lag > 1.0, "camera smooths instead of snapping (lag=%.2f)" % lag)
	await _steps(90)
	_check(
		camera.get_screen_center_position().distance_to(player.global_position) < 1.5,
		"camera catches up after a move"
	)

	# Camera must stop at the world edges instead of showing outside the map.
	player.global_position = Vector2(760, 500)
	await _steps(90)
	var center := camera.get_screen_center_position()
	_check(center.x <= 448.5, "camera is clamped at the right world edge (x=%.1f)" % center.x)
	_check(center.y <= 332.5, "camera is clamped at the bottom world edge (y=%.1f)" % center.y)

	# Bounds walls must keep the player inside the world.
	Input.action_press("move_right")
	Input.action_press("move_down")
	await _steps(120)
	_release_all()
	await _steps(2)
	_check(
		player.global_position.x <= 768.0 and player.global_position.y <= 512.0,
		"world bounds keep the player inside the map"
	)

	world.queue_free()
	await process_frame
