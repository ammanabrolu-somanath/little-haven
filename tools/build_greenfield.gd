extends SceneTree
## Builds the Greenfield Farm tileset + world scene.
##
## The map is generated rather than hand-painted so terrain, props and collision
## stay in sync and the layout can be reviewed/edited in one place.
##
## Run after importing assets:
##   godot --headless --path . --script res://tools/build_greenfield.gd
##
## Re-running overwrites res://assets/tilesets/greenfield_tileset.tres and
## res://scenes/world/greenfield_farm.tscn.

const TILE_SIZE := 16
const MAP_WIDTH := 48
const MAP_HEIGHT := 32
const WORLD_SIZE := Vector2(MAP_WIDTH * TILE_SIZE, MAP_HEIGHT * TILE_SIZE)
const SPAWN_POINT := Vector2(400, 352)

const TILESET_PATH := "res://assets/tilesets/greenfield_tileset.tres"
const WORLD_PATH := "res://scenes/world/greenfield_farm.tscn"

const PLAYER_SCENE := "res://scenes/player/player.tscn"
const CAMERA_SCENE := "res://scenes/camera/game_camera.tscn"
const FARMHOUSE_SCENE := "res://scenes/environment/farmhouse.tscn"
const TREE_OAK_SCENE := "res://scenes/environment/tree_oak.tscn"
const TREE_PINE_SCENE := "res://scenes/environment/tree_pine.tscn"
const ROCK_LARGE_SCENE := "res://scenes/environment/rock_large.tscn"
const ROCK_SMALL_SCENE := "res://scenes/environment/rock_small.tscn"
const BERRY_BUSH_SCENE := "res://scenes/environment/berry_bush.tscn"
const MUSHROOM_PATCH_SCENE := "res://scenes/environment/mushroom_patch.tscn"
const FLOWERS_SCENE := "res://scenes/environment/flowers.tscn"

const INVENTORY_SCRIPT := "res://scripts/inventory/inventory.gd"
const INTERACTION_SCRIPT := "res://scripts/interaction/interaction_controller.gd"
const HUD_SCENE := "res://scenes/ui/hud.tscn"
const INVENTORY_UI_SCENE := "res://scenes/ui/inventory_ui.tscn"

const HOUSE_POSITION := Vector2(296, 320)
const WATER_ATLAS_COORD := Vector2i(0, 2)

enum Kind { GRASS, DIRT, WATER, SHORE }

# Inclusive tile rectangles: (x0, y0, x1, y1).
const PATH_RECTS := [
	Vector4i(4, 20, 43, 21),   # main east/west path
	Vector4i(24, 13, 25, 28),  # north/south path through the fields
	Vector4i(24, 12, 33, 13),  # trail to the pond
]

const POND_CENTER := Vector2(35.0, 9.0)
const POND_RADIUS := Vector2(5.6, 3.6)
const SHORE_THRESHOLD := 1.6

const TREE_SPOTS := [
	Vector2(224, 208), Vector2(360, 208), Vector2(424, 96), Vector2(440, 64),
	Vector2(664, 48), Vector2(688, 128), Vector2(672, 96), Vector2(656, 208),
	Vector2(432, 192), Vector2(368, 240), Vector2(112, 368), Vector2(160, 416),
	Vector2(80, 464), Vector2(240, 400), Vector2(288, 464), Vector2(176, 320),
	Vector2(608, 352), Vector2(688, 304), Vector2(592, 432), Vector2(720, 416),
	Vector2(624, 272),
]

const ROCK_SPOTS := [
	Vector2(440, 224), Vector2(624, 224), Vector2(160, 144), Vector2(688, 432),
	Vector2(304, 448), Vector2(128, 272), Vector2(560, 448), Vector2(48, 112),
	Vector2(704, 64), Vector2(352, 464),
]

const BUSH_SPOTS := [
	Vector2(240, 256), Vector2(232, 304), Vector2(344, 288), Vector2(128, 240),
	Vector2(480, 288), Vector2(560, 304), Vector2(640, 368), Vector2(96, 368),
	Vector2(400, 480), Vector2(704, 240),
]

const FLOWER_SPOTS := [
	Vector2(72, 72), Vector2(136, 48), Vector2(200, 80), Vector2(328, 64),
	Vector2(392, 48), Vector2(472, 80), Vector2(536, 48), Vector2(600, 80),
	Vector2(680, 72), Vector2(96, 208), Vector2(152, 176), Vector2(216, 232),
	Vector2(272, 224), Vector2(336, 176), Vector2(408, 176), Vector2(472, 208),
	Vector2(536, 176), Vector2(600, 208), Vector2(664, 176), Vector2(72, 304),
	Vector2(136, 336), Vector2(200, 368), Vector2(264, 336), Vector2(328, 368),
	Vector2(392, 336), Vector2(456, 368), Vector2(520, 336), Vector2(584, 368),
	Vector2(648, 336), Vector2(712, 368), Vector2(96, 448), Vector2(168, 480),
	Vector2(240, 432), Vector2(312, 480), Vector2(440, 432), Vector2(512, 480),
	Vector2(584, 432), Vector2(656, 480), Vector2(728, 448),
]

const PEBBLE_SPOTS := [
	Vector2(88, 128), Vector2(216, 128), Vector2(488, 128), Vector2(616, 144),
	Vector2(744, 208), Vector2(144, 288), Vector2(304, 304), Vector2(664, 304),
	Vector2(432, 400), Vector2(560, 400), Vector2(48, 432), Vector2(736, 464),
]

# Phase 2 additions. Fixed spots (no RNG) so the Phase 1 prop sequence is
# untouched and the world stays deterministic.
const MUSHROOM_SPOTS := [
	Vector2(184, 112), Vector2(312, 144), Vector2(504, 48), Vector2(600, 240),
	Vector2(88, 320), Vector2(632, 432), Vector2(216, 464), Vector2(472, 448),
]

var _kinds := PackedInt32Array()
var _rng := RandomNumberGenerator.new()
var _counters := {}
var _placed := {}


func _init() -> void:
	_rng.seed = 20251214
	_build()
	quit()


func _build() -> void:
	_configure_grid()

	var world_dir := ProjectSettings.globalize_path("res://scenes/world")
	DirAccess.make_dir_recursive_absolute(world_dir)

	var tileset := _create_tileset()
	var tileset_error := ResourceSaver.save(tileset, TILESET_PATH)
	if tileset_error != OK:
		push_error("Could not save tileset: %d" % tileset_error)
		return

	var world := _create_world(tileset)
	var scene := PackedScene.new()
	var pack_error := scene.pack(world)
	if pack_error != OK:
		push_error("Could not pack world scene: %d" % pack_error)
		return

	var scene_error := ResourceSaver.save(scene, WORLD_PATH)
	if scene_error != OK:
		push_error("Could not save world scene: %d" % scene_error)
		return

	print("Greenfield Farm built: %dx%d tiles, spawn %s" % [MAP_WIDTH, MAP_HEIGHT, SPAWN_POINT])
	for key in _placed:
		print("  %s: %d" % [key, _placed[key]])
	world.free()


# --- Terrain grid ---------------------------------------------------------
func _configure_grid() -> void:
	_kinds.resize(MAP_WIDTH * MAP_HEIGHT)
	_kinds.fill(Kind.GRASS)

	for rect in PATH_RECTS:
		for y in range(rect.y, rect.w + 1):
			for x in range(rect.x, rect.z + 1):
				_set_kind(x, y, Kind.DIRT)

	for y in MAP_HEIGHT:
		for x in MAP_WIDTH:
			var dx := (x + 0.5 - POND_CENTER.x) / POND_RADIUS.x
			var dy := (y + 0.5 - POND_CENTER.y) / POND_RADIUS.y
			var distance := dx * dx + dy * dy
			if distance < 1.0:
				_set_kind(x, y, Kind.WATER)
			elif distance < SHORE_THRESHOLD and _kind_at(x, y) == Kind.GRASS:
				_set_kind(x, y, Kind.SHORE)


func _set_kind(x: int, y: int, kind: Kind) -> void:
	if x < 0 or y < 0 or x >= MAP_WIDTH or y >= MAP_HEIGHT:
		return
	_kinds[y * MAP_WIDTH + x] = kind


func _kind_at(x: int, y: int) -> int:
	if x < 0 or y < 0 or x >= MAP_WIDTH or y >= MAP_HEIGHT:
		return -1
	return _kinds[y * MAP_WIDTH + x]


func _is_grass(x: int, y: int) -> bool:
	return _kind_at(x, y) == Kind.GRASS


# --- Tileset --------------------------------------------------------------
func _create_tileset() -> TileSet:
	var tileset := TileSet.new()
	tileset.tile_size = Vector2i(TILE_SIZE, TILE_SIZE)
	tileset.add_physics_layer()
	tileset.set_physics_layer_collision_layer(0, 1)
	tileset.set_physics_layer_collision_mask(0, 0)

	var source := TileSetAtlasSource.new()
	source.texture = load("res://assets/tilesets/greenfield_tileset.png")
	source.texture_region_size = Vector2i(TILE_SIZE, TILE_SIZE)
	tileset.add_source(source, 0)

	for row in 4:
		if row == 2:
			continue  # water row is created below as an animated tile
		for column in 4:
			source.create_tile(Vector2i(column, row))

	# The four water tiles double as animation frames of the first one, so the
	# frame tiles must not exist before enabling the animation.
	source.create_tile(WATER_ATLAS_COORD)
	source.set_tile_animation_frames_count(WATER_ATLAS_COORD, 4)
	for frame in 4:
		source.set_tile_animation_frame_duration(WATER_ATLAS_COORD, frame, 0.45)

	var water_data := source.get_tile_data(WATER_ATLAS_COORD, 0)
	water_data.add_collision_polygon(0)
	water_data.set_collision_polygon_points(0, 0, PackedVector2Array([
		Vector2(-8, -8), Vector2(8, -8), Vector2(8, 8), Vector2(-8, 8),
	]))
	return tileset


# --- World ----------------------------------------------------------------
func _create_world(tileset: TileSet) -> Node2D:
	var world := Node2D.new()
	world.name = "GreenfieldFarm"

	var terrain := TileMapLayer.new()
	terrain.name = "Terrain"
	terrain.tile_set = tileset
	for y in MAP_HEIGHT:
		for x in MAP_WIDTH:
			terrain.set_cell(Vector2i(x, y), 0, _atlas_for(x, y))
	world.add_child(terrain)

	var ground_decor := Node2D.new()
	ground_decor.name = "GroundDecor"
	ground_decor.z_index = 1
	world.add_child(ground_decor)

	var entities := Node2D.new()
	entities.name = "Entities"
	entities.y_sort_enabled = true
	entities.z_index = 2
	world.add_child(entities)

	var bounds := _create_bounds()
	world.add_child(bounds)

	var house := _instance(FARMHOUSE_SCENE, "Farmhouse", HOUSE_POSITION, entities)
	house.z_index = 0

	var player := _instance(PLAYER_SCENE, "Player", SPAWN_POINT, entities)

	var camera := _instance(CAMERA_SCENE, "GameCamera", SPAWN_POINT, world)
	camera.set("target", player)
	camera.set("world_bounds", Rect2(Vector2.ZERO, WORLD_SIZE))

	var inventory: Node = load(INVENTORY_SCRIPT).new()
	inventory.name = "Inventory"
	world.add_child(inventory)

	var controller: Node = load(INTERACTION_SCRIPT).new()
	controller.name = "InteractionController"
	controller.set("player", player)
	controller.set("inventory", inventory)
	controller.set("search_root", entities)
	world.add_child(controller)

	var inventory_ui: Node = load(INVENTORY_UI_SCENE).instantiate()
	inventory_ui.name = "InventoryUI"
	inventory_ui.set("inventory", inventory)
	world.add_child(inventory_ui)
	controller.set("inventory_ui", inventory_ui)

	var hud: Node = load(HUD_SCENE).instantiate()
	hud.name = "HUD"
	hud.set("interaction_controller", controller)
	world.add_child(hud)

	_place_edges(entities)
	_place_props(entities, ground_decor)

	terrain.owner = world
	ground_decor.owner = world
	entities.owner = world
	bounds.owner = world
	camera.owner = world
	inventory.owner = world
	controller.owner = world
	inventory_ui.owner = world
	hud.owner = world
	for node in bounds.get_children():
		node.owner = world
	for node in ground_decor.get_children():
		node.owner = world
	for node in entities.get_children():
		node.owner = world

	return world


func _atlas_for(x: int, y: int) -> Vector2i:
	match _kind_at(x, y):
		Kind.DIRT:
			return Vector2i(_rng.randi_range(0, 3), 1)
		Kind.WATER:
			return WATER_ATLAS_COORD
		Kind.SHORE:
			return Vector2i(_rng.randi_range(0, 3), 3)
		_:
			return Vector2i(_rng.randi_range(0, 3), 0)


func _create_bounds() -> StaticBody2D:
	var body := StaticBody2D.new()
	body.name = "WorldBounds"
	body.collision_layer = 1
	body.collision_mask = 0
	var thickness := 32.0
	_add_box(body, "Top", Vector2(WORLD_SIZE.x * 0.5, -thickness * 0.5), Vector2(WORLD_SIZE.x + thickness * 2.0, thickness))
	_add_box(body, "Bottom", Vector2(WORLD_SIZE.x * 0.5, WORLD_SIZE.y + thickness * 0.5), Vector2(WORLD_SIZE.x + thickness * 2.0, thickness))
	_add_box(body, "Left", Vector2(-thickness * 0.5, WORLD_SIZE.y * 0.5), Vector2(thickness, WORLD_SIZE.y + thickness * 2.0))
	_add_box(body, "Right", Vector2(WORLD_SIZE.x + thickness * 0.5, WORLD_SIZE.y * 0.5), Vector2(thickness, WORLD_SIZE.y + thickness * 2.0))
	return body


func _add_box(body: StaticBody2D, box_name: String, position: Vector2, size: Vector2) -> void:
	var shape := RectangleShape2D.new()
	shape.size = size
	var collider := CollisionShape2D.new()
	collider.name = box_name
	collider.position = position
	collider.shape = shape
	body.add_child(collider)


# --- Prop placement -------------------------------------------------------
func _place_edges(parent: Node2D) -> void:
	for x in range(32, int(WORLD_SIZE.x) - 32, 56):
		_try_place(parent, _tree_scene(), Vector2(x + _rng.randi_range(-6, 6), 40), "Tree")
	for y in range(72, int(WORLD_SIZE.y) - 32, 56):
		_try_place(parent, _tree_scene(), Vector2(28, y + _rng.randi_range(-6, 6)), "Tree")
		_try_place(parent, _tree_scene(), Vector2(int(WORLD_SIZE.x) - 28, y + _rng.randi_range(-6, 6)), "Tree")
	for x in range(40, int(WORLD_SIZE.x) - 40, 56):
		_try_place(parent, _tree_scene(), Vector2(x + _rng.randi_range(-6, 6), int(WORLD_SIZE.y) - 16), "Tree")


func _place_props(entities: Node2D, ground_decor: Node2D) -> void:
	for spot in TREE_SPOTS:
		_try_place(entities, _tree_scene(), spot, "Tree")
	for spot in ROCK_SPOTS:
		_try_place(entities, ROCK_LARGE_SCENE, spot, "RockLarge")
	for spot in BUSH_SPOTS:
		_try_place(entities, BERRY_BUSH_SCENE, spot, "Bush")
	for spot in FLOWER_SPOTS:
		_try_place(ground_decor, FLOWERS_SCENE, spot, "Flowers")
	for spot in PEBBLE_SPOTS:
		_try_place(ground_decor, ROCK_SMALL_SCENE, spot, "Pebble")
	for spot in MUSHROOM_SPOTS:
		_try_place(entities, MUSHROOM_PATCH_SCENE, spot, "Mushroom")


func _tree_scene() -> String:
	return TREE_OAK_SCENE if _rng.randf() < 0.55 else TREE_PINE_SCENE


func _try_place(parent: Node2D, scene_path: String, base: Vector2, prefix: String) -> bool:
	var tile := Vector2i(int(base.x / TILE_SIZE), int((base.y - 1.0) / TILE_SIZE))
	if not _is_grass(tile.x, tile.y):
		return false
	if _near_spawn(tile.x, tile.y) or _in_house_area(tile.x, tile.y):
		return false
	var node := _instance(scene_path, "", base, parent)
	_counters[prefix] = int(_counters.get(prefix, 0)) + 1
	node.name = "%s_%02d" % [prefix, _counters[prefix]]
	_placed[prefix] = int(_placed.get(prefix, 0)) + 1
	return true


func _near_spawn(x: int, y: int) -> bool:
	return absi(x - 25) <= 2 and absi(y - 22) <= 2


func _in_house_area(x: int, y: int) -> bool:
	return x >= 13 and x <= 22 and y >= 14 and y <= 20


func _instance(scene_path: String, node_name: String, position: Vector2, parent: Node) -> Node2D:
	var packed: PackedScene = load(scene_path)
	var node: Node2D = packed.instantiate()
	if not node_name.is_empty():
		node.name = node_name
	node.position = position
	parent.add_child(node)
	return node
