class_name GameHUD
extends CanvasLayer
## Interaction prompt and short feedback toasts.

@export var interaction_controller: InteractionController

@onready var _prompt: PanelContainer = $Root/Prompt
@onready var _prompt_label: Label = $Root/Prompt/Margin/Label
@onready var _toast: Label = $Root/Toast

var _toast_tween: Tween


func _ready() -> void:
	if interaction_controller != null:
		interaction_controller.prompt_changed.connect(set_prompt)
		interaction_controller.feedback.connect(show_feedback)
	set_prompt("")
	_toast.visible = false


func set_prompt(text: String) -> void:
	_prompt_label.text = text
	_prompt.visible = not text.is_empty()


func show_feedback(text: String, is_error: bool) -> void:
	_toast.text = text
	_toast.add_theme_color_override(
		"font_color",
		Color(1.0, 0.72, 0.6) if is_error else Color(0.96, 0.98, 0.86)
	)
	_toast.visible = true
	_toast.modulate.a = 1.0
	if _toast_tween != null and _toast_tween.is_valid():
		_toast_tween.kill()
	_toast_tween = create_tween()
	_toast_tween.tween_interval(1.2)
	_toast_tween.tween_property(_toast, "modulate:a", 0.0, 0.4)
	_toast_tween.tween_callback(func() -> void: _toast.visible = false)


func is_prompt_visible() -> bool:
	return _prompt.visible


func get_prompt_text() -> String:
	return _prompt_label.text


func get_toast_text() -> String:
	return _toast.text
