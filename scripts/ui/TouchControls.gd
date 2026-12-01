extends Control
## Contrôles tactiles adaptatifs (Joystick virtuel gauche + boutons de combat à droite).
## S'affiche automatiquement sur Android/iOS ou dès qu'un événement tactile est détecté.

var _stick_touch_idx: int = -1
var _stick_origin: Vector2 = Vector2.ZERO
var _stick_offset: Vector2 = Vector2.ZERO
const STICK_RADIUS := 54.0
const BOUND_ACTIONS: Array[String] = ["attack", "dodge", "parry", "skill", "ultimate", "cycle_fuel"]

@onready var pad_bg: Panel = $LeftPad
@onready var knob: ColorRect = $LeftPad/Knob
@onready var right_cluster: Control = $RightCluster


func _ready() -> void:
	InputManager.input_mode_changed.connect(_on_mode_changed)
	pad_bg.self_modulate = Color(1, 1, 1, 0)
	knob.color = Color(1, 1, 1, 0)
	pad_bg.draw.connect(_draw_joystick)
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
	_apply_settings()


func _refresh_visibility() -> void:
	visible = InputManager.is_touch_visible()
	if visible:
		pad_bg.queue_redraw()
	else:
		_reset_stick()


func _reset_stick() -> void:
	_stick_touch_idx = -1
	_stick_offset = Vector2.ZERO
	InputManager.virtual_move = Vector2.ZERO
	for act in BOUND_ACTIONS:
		if Input.is_action_pressed(act):
			Input.action_release(act)
	if is_instance_valid(pad_bg):
		pad_bg.queue_redraw()


func _exit_tree() -> void:
	if InputManager.input_mode_changed.is_connected(_on_mode_changed):
		InputManager.input_mode_changed.disconnect(_on_mode_changed)
	_reset_stick()


func _apply_settings() -> void:
	modulate.a = float(SaveManager.settings.get("touch_opacity", 0.72))
	var sc := float(SaveManager.settings.get("touch_scale", 1.0))
	pad_bg.pivot_offset = Vector2(0.0, pad_bg.size.y)
	right_cluster.pivot_offset = right_cluster.size
	pad_bg.scale = Vector2(sc, sc)
	right_cluster.scale = Vector2(sc, sc)


func _draw_joystick() -> void:
	var c := pad_bg.size * 0.5
	pad_bg.draw_circle(c, STICK_RADIUS + 8.0, Color(0.06, 0.09, 0.16, 0.55))
	pad_bg.draw_arc(c, STICK_RADIUS + 8.0, 0.0, TAU, 36, Color(0.75, 0.85, 0.98, 0.75), 2.0, true)
	pad_bg.draw_arc(c, STICK_RADIUS * 0.45, 0.0, TAU, 24, Color(0.55, 0.65, 0.82, 0.35), 1.0, true)
	var k_center := c + _stick_offset
	pad_bg.draw_circle(k_center, 20.0, Color(0.90, 0.76, 0.42, 0.88))
	pad_bg.draw_arc(k_center, 20.0, 0.0, TAU, 24, Color(1.0, 0.95, 0.78, 0.95), 2.0, true)


func _wire_action_button(node_path: String, action_name: String) -> void:
	var btn := get_node_or_null(node_path) as Button
	if btn == null:
		return
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.11, 0.19, 0.78)
	sb.border_color = Color(0.88, 0.76, 0.45, 0.85)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(28)
	btn.add_theme_stylebox_override("normal", sb)
	var sb_p := sb.duplicate() as StyleBoxFlat
	sb_p.bg_color = Color(0.22, 0.28, 0.42, 0.92)
	btn.add_theme_stylebox_override("pressed", sb_p)
	btn.button_down.connect(func(): Input.action_press(action_name))
	btn.button_up.connect(func(): Input.action_release(action_name))


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventScreenTouch:
		var pos: Vector2 = event.position
		if event.pressed and pos.x < get_viewport_rect().size.x * 0.45 and _stick_touch_idx == -1:
			_stick_touch_idx = event.index
			_stick_origin = pad_bg.global_position + pad_bg.size * 0.5 * pad_bg.scale
			_update_stick(pos)
		elif not event.pressed and event.index == _stick_touch_idx:
			_stick_touch_idx = -1
			InputManager.virtual_move = Vector2.ZERO
			_stick_offset = Vector2.ZERO
			pad_bg.queue_redraw()
	elif event is InputEventScreenDrag and event.index == _stick_touch_idx:
		_update_stick(event.position)


func _update_stick(pos: Vector2) -> void:
	var delta := pos - _stick_origin
	if delta.length() > STICK_RADIUS:
		delta = delta.normalized() * STICK_RADIUS
	InputManager.virtual_move = delta / STICK_RADIUS
	_stick_offset = delta
	pad_bg.queue_redraw()
