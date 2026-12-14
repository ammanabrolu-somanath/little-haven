class_name GameCamera
extends Camera2D
## Reusable top-down follow camera.
##
## Smoothing is handled by Camera2D itself; this script only keeps the camera
## on its target and applies the world bounds so the view never leaves the map.

@export var target: Node2D
@export var world_bounds: Rect2 = Rect2(0.0, 0.0, 768.0, 512.0)
@export_range(1.0, 20.0, 0.5) var smoothing_speed: float = 8.0


func _ready() -> void:
	position_smoothing_enabled = true
	position_smoothing_speed = smoothing_speed
	_apply_bounds()
	if is_instance_valid(target):
		global_position = target.global_position
		reset_smoothing()


func _physics_process(_delta: float) -> void:
	if is_instance_valid(target):
		global_position = target.global_position


func _apply_bounds() -> void:
	limit_left = int(world_bounds.position.x)
	limit_top = int(world_bounds.position.y)
	limit_right = int(world_bounds.end.x)
	limit_bottom = int(world_bounds.end.y)
