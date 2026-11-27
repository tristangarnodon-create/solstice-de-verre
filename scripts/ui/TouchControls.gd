extends Control
## Contrôles tactiles adaptatifs (Joystick virtuel gauche + boutons de combat à droite).
## S'affiche automatiquement sur Android/iOS ou dès qu'un événement tactile est détecté.

var _stick_touch_idx: int = -1
var _stick_origin: Vector2 = Vector2.ZERO
const STICK_RADIUS := 54.0

@onready var pad_bg: Panel = $LeftPad
@onready var knob: ColorRect = $LeftPad/Knob
@onready var right_cluster: Control = $RightCluster


func _ready() -> void:
	InputManager.input_mode_changed.connect(_on_mode_changed)
	_refresh_visibility()
	_apply_settings()
	_wire_action_button("RightCluster/BtnAtk", "attack")
	_wire_action_button("RightCluster/BtnDodge", "dodge")
	_wire_action_button("RightCluster/BtnParry", "parry")
	_wire_action_button("RightCluster/BtnSkill", "skill")
	_wire_action_button("RightCluster/BtnUlt", "ultimate")
	_wire_action_button("RightCluster/BtnFuel", "cycle_fuel")


func _on_mode_changed(_mode: String) -> void:
	_refresh_visibility()


func _refresh_visibility() -> void:
	visible = InputManager.is_touch_visible()


func _apply_settings() -> void:
	modulate.a = float(SaveManager.settings.get("touch_opacity", 0.72))
	var sc := float(SaveManager.settings.get("touch_scale", 1.0))
	pad_bg.scale = Vector2(sc, sc)
	right_cluster.scale = Vector2(sc, sc)


func _wire_action_button(node_path: String, action_name: String) -> void:
	var btn := get_node_or_null(node_path) as Button
	if btn == null:
		return
	btn.button_down.connect(func(): Input.action_press(action_name))
	btn.button_up.connect(func(): Input.action_release(action_name))


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventScreenTouch:
		var pos: Vector2 = event.position
		if event.pressed and pos.x < get_viewport_rect().size.x * 0.45 and _stick_touch_idx == -1:
			_stick_touch_idx = event.index
			_stick_origin = pad_bg.global_position + pad_bg.size * 0.5
			_update_stick(pos)
		elif not event.pressed and event.index == _stick_touch_idx:
			_stick_touch_idx = -1
			InputManager.virtual_move = Vector2.ZERO
			knob.position = pad_bg.size * 0.5 - knob.size * 0.5
	elif event is InputEventScreenDrag and event.index == _stick_touch_idx:
		_update_stick(event.position)


func _update_stick(pos: Vector2) -> void:
	var delta := pos - _stick_origin
	if delta.length() > STICK_RADIUS:
		delta = delta.normalized() * STICK_RADIUS
	InputManager.virtual_move = delta / STICK_RADIUS
	knob.position = pad_bg.size * 0.5 - knob.size * 0.5 + delta
