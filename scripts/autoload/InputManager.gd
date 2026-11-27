extends Node
## Détection automatique Clavier+Souris / Manette / Tactile + état du joystick virtuel mobile.

signal input_mode_changed(mode: String)

var current_mode: String = "keyboard" # "keyboard", "gamepad", "touch"
var virtual_move: Vector2 = Vector2.ZERO
var force_touch_overlay: bool = false


func _ready() -> void:
	if OS.has_feature("mobile") or OS.has_feature("android") or OS.has_feature("ios"):
		set_mode("touch")
	else:
		set_mode("keyboard")


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		set_mode("touch")
	elif event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf(event.axis_value) > 0.25):
		set_mode("gamepad")
	elif event is InputEventKey or event is InputEventMouseButton:
		if not OS.has_feature("mobile"):
			set_mode("keyboard")


func set_mode(new_mode: String) -> void:
	if current_mode == new_mode:
		return
	current_mode = new_mode
	input_mode_changed.emit(new_mode)


func is_touch_visible() -> bool:
	return current_mode == "touch" or force_touch_overlay


func get_move_vector() -> Vector2:
	var vec := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if virtual_move.length() > 0.08:
		vec = virtual_move
	if vec.length() > 1.0:
		vec = vec.normalized()
	return vec
