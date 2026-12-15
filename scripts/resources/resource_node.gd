class_name ResourceNode
extends Node2D
## A gatherable world object (tree, rock, berry bush, mushroom patch).
##
## This node owns the complete resource lifecycle: quantity, disappearance,
## timed regeneration and the regrowth animation. Every resource scene shares
## this one implementation; per-type timing lives in ResourceDatabase and can
## be overridden per placed node.
##
## Depletion only touches presentation and collision: the node itself is never
## freed, moved or re-instantiated, so a resource can never be duplicated.

signal harvested(item_id: StringName, amount: int, remaining: int)
signal depleted
signal disappear_finished
signal regeneration_started(seconds: float)
signal regenerated

enum State { AVAILABLE, DISAPPEARING, DEPLETED, REGROWING }

@export var item_id: StringName = &"wood"
@export var initial_quantity: int = 3
@export_range(1.0, 128.0, 1.0, "suffix:px") var interaction_range: float = 24.0
@export var harvest_amount: int = 1

@export_group("Regeneration")
@export var regeneration_enabled: bool = true
## -1 uses ResourceDatabase for this item; a value >= 0 overrides it.
@export_range(-1.0, 3600.0, 1.0, "suffix:s") var regeneration_seconds: float = -1.0
@export_range(0.0, 2.0, 0.01, "suffix:s") var disappear_duration: float = 0.35
@export_range(0.0, 2.0, 0.01, "suffix:s") var regrow_duration: float = 0.3
@export_range(0.05, 1.0, 0.01) var disappear_scale: float = 0.2

var remaining_quantity: int = 0

var _state: State = State.AVAILABLE
var _sprite: Sprite2D
var _base_sprite_scale := Vector2.ONE
var _base_sprite_modulate := Color.WHITE
var _collision_shapes: Array[CollisionShape2D] = []
var _timer: Timer
var _disappear_tween: Tween
var _regrow_tween: Tween
var _feedback_tween: Tween


func _ready() -> void:
	remaining_quantity = maxi(initial_quantity, 0)
	_sprite = _find_sprite()
	if _sprite != null:
		_base_sprite_scale = _sprite.scale
		_base_sprite_modulate = _sprite.modulate
	_collect_collision_shapes(self)
	add_to_group("resource_nodes")
	_create_timer()
	if remaining_quantity <= 0:
		_enter_initial_depleted_state()


# --- Queries --------------------------------------------------------------
func get_state() -> State:
	return _state


func is_depleted() -> bool:
	return remaining_quantity <= 0


func can_harvest() -> bool:
	return _state == State.AVAILABLE and remaining_quantity > 0


## Amount a single interaction would collect right now.
func get_available_harvest() -> int:
	if not can_harvest():
		return 0
	return mini(maxi(harvest_amount, 1), remaining_quantity)


func get_display_name() -> String:
	return ItemDatabase.get_display_name(item_id)


func get_prompt_text() -> String:
	return "E  Gather %s (%d left)" % [get_display_name(), remaining_quantity]


func get_effective_regeneration_seconds() -> float:
	if regeneration_seconds >= 0.0:
		return maxf(regeneration_seconds, 0.0)
	return ResourceDatabase.get_regeneration_seconds(item_id)


func get_regeneration_time_left() -> float:
	if _timer == null or _timer.is_stopped():
		return 0.0
	return _timer.time_left


# --- Harvesting -----------------------------------------------------------
## Removes up to `amount` units (or one harvest_amount when omitted).
## Returns how many units were actually removed.
func harvest(amount: int = -1) -> int:
	if not can_harvest():
		return 0
	var requested := get_available_harvest() if amount < 0 else mini(amount, remaining_quantity)
	if requested <= 0:
		return 0

	remaining_quantity -= requested
	if remaining_quantity <= 0:
		remaining_quantity = 0
		_begin_disappearance()
		depleted.emit()

	harvested.emit(item_id, requested, remaining_quantity)
	_show_harvest_feedback(requested)
	return requested


# --- Lifecycle internals --------------------------------------------------
func _find_sprite() -> Sprite2D:
	for child in get_children():
		if child is Sprite2D:
			return child
	return null


func _collect_collision_shapes(node: Node) -> void:
	for child in node.get_children():
		if child is CollisionShape2D:
			var shape := child as CollisionShape2D
			if not shape.disabled:
				_collision_shapes.append(shape)
		else:
			_collect_collision_shapes(child)


func _create_timer() -> void:
	if not regeneration_enabled:
		return
	_timer = Timer.new()
	_timer.name = "RegenerationTimer"
	_timer.one_shot = true
	_timer.process_callback = Timer.TIMER_PROCESS_PHYSICS
	_timer.timeout.connect(_on_regeneration_timeout)
	add_child(_timer)


## Starts the single regeneration timer. Returns true only when it actually
## started, so callers cannot schedule duplicate regenerations.
func _start_regeneration_timer() -> bool:
	if _state != State.DEPLETED or _timer == null or initial_quantity <= 0:
		return false
	if not _timer.is_stopped():
		return false
	var seconds := get_effective_regeneration_seconds()
	if seconds <= 0.0:
		return false
	_timer.wait_time = seconds
	_timer.start()
	regeneration_started.emit(seconds)
	return true


func _enter_initial_depleted_state() -> void:
	_state = State.DEPLETED
	if _sprite != null:
		_sprite.visible = false
		_sprite.scale = _base_sprite_scale
		_sprite.modulate = _base_sprite_modulate
		_sprite.modulate.a = 0.0
	_set_collision_disabled(true)
	_start_regeneration_timer()


func _begin_disappearance() -> void:
	if _state != State.AVAILABLE:
		return
	_state = State.DISAPPEARING

	if _feedback_tween != null and _feedback_tween.is_valid():
		_feedback_tween.kill()
	if _disappear_tween != null and _disappear_tween.is_valid():
		_disappear_tween.kill()

	if _sprite == null:
		_finish_disappearance()
		return

	_sprite.visible = true
	if disappear_duration <= 0.0:
		_sprite.scale = _base_sprite_scale * disappear_scale
		_sprite.modulate = _base_sprite_modulate
		_sprite.modulate.a = 0.0
		_finish_disappearance()
		return

	_disappear_tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_disappear_tween.set_parallel(true)
	_disappear_tween.tween_property(
		_sprite, "scale", _base_sprite_scale * disappear_scale, disappear_duration
	).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_disappear_tween.tween_property(
		_sprite, "modulate:a", 0.0, disappear_duration
	).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_disappear_tween.chain().tween_callback(_finish_disappearance)


func _finish_disappearance() -> void:
	if _state != State.DISAPPEARING:
		return
	_state = State.DEPLETED

	if _sprite != null:
		_sprite.visible = false
		_sprite.scale = _base_sprite_scale
		_sprite.modulate = _base_sprite_modulate
		_sprite.modulate.a = 0.0

	_set_collision_disabled(true)
	disappear_finished.emit()
	_start_regeneration_timer()


func _on_regeneration_timeout() -> void:
	if _state != State.DEPLETED or not is_inside_tree():
		return
	if initial_quantity <= 0:
		return
	_begin_regrowth()


func _begin_regrowth() -> void:
	if _state != State.DEPLETED:
		return
	_state = State.REGROWING
	remaining_quantity = maxi(initial_quantity, 0)
	_set_collision_disabled(false)

	if _sprite == null:
		_finish_regrowth()
		return

	_sprite.visible = true
	_sprite.scale = _base_sprite_scale * disappear_scale
	_sprite.modulate = _base_sprite_modulate
	_sprite.modulate.a = 0.0

	if regrow_duration <= 0.0:
		_finish_regrowth()
		return

	if _regrow_tween != null and _regrow_tween.is_valid():
		_regrow_tween.kill()
	_regrow_tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_regrow_tween.set_parallel(true)
	_regrow_tween.tween_property(
		_sprite, "scale", _base_sprite_scale, regrow_duration
	).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_regrow_tween.tween_property(
		_sprite, "modulate:a", _base_sprite_modulate.a, regrow_duration
	).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_regrow_tween.chain().tween_callback(_finish_regrowth)


func _finish_regrowth() -> void:
	if _state != State.REGROWING:
		return
	if _sprite != null:
		_sprite.visible = true
		_sprite.scale = _base_sprite_scale
		_sprite.modulate = _base_sprite_modulate
	_state = State.AVAILABLE
	regenerated.emit()


func _set_collision_disabled(disabled: bool) -> void:
	for shape in _collision_shapes:
		if is_instance_valid(shape):
			shape.set_deferred("disabled", disabled)


func _show_harvest_feedback(amount: int) -> void:
	if _sprite != null:
		if _feedback_tween != null and _feedback_tween.is_valid():
			_feedback_tween.kill()
		if _state == State.AVAILABLE:
			_feedback_tween = create_tween()
			_feedback_tween.tween_property(
				_sprite, "scale", _base_sprite_scale * 1.12, 0.08
			)
			_feedback_tween.tween_property(_sprite, "scale", _base_sprite_scale, 0.12)

	var label := Label.new()
	label.text = "+%d %s" % [amount, get_display_name()]
	label.position = Vector2(-40, -46)
	label.size = Vector2(80, 18)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.z_index = 5
	label.add_theme_font_size_override("font_size", 10)
	label.add_theme_color_override("font_color", Color(1.0, 1.0, 0.92))
	label.add_theme_color_override("font_outline_color", Color(0.15, 0.12, 0.1))
	label.add_theme_constant_override("outline_size", 2)
	add_child(label)

	var rise := create_tween()
	rise.tween_property(label, "position:y", label.position.y - 14.0, 0.6)
	rise.parallel().tween_property(label, "modulate:a", 0.0, 0.6)
	rise.tween_callback(label.queue_free)
