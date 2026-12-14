class_name Player
extends CharacterBody2D
## Top-down player controller.
##
## Movement is fully analog-free for Phase 1 (keyboard only) and continuously
## 360 degrees: the input vector is normalised so diagonals never move faster
## than cardinal directions. There is no grid snapping or 8-direction lock.

@export_range(10.0, 400.0, 1.0, "suffix:px/s") var move_speed: float = 90.0

@onready var _sprite: AnimatedSprite2D = $AnimatedSprite2D

var _facing: String = "down"


func _physics_process(_delta: float) -> void:
	var direction := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if direction.length_squared() > 0.0:
		direction = direction.normalized()
	velocity = direction * move_speed
	move_and_slide()
	_update_animation(direction)


func _update_animation(direction: Vector2) -> void:
	if is_zero_approx(direction.length_squared()):
		_play("idle_" + _facing)
		return

	if absf(direction.x) > absf(direction.y):
		_facing = "right" if direction.x > 0.0 else "left"
	else:
		_facing = "down" if direction.y > 0.0 else "up"
	_play("walk_" + _facing)


func _play(animation: String) -> void:
	if _sprite.animation != animation:
		_sprite.play(animation)
