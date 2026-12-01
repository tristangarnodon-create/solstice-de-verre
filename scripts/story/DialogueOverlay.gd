extends Control
## Lecteur de dialogues cinématique V3.0 — strictement non-passable et hautement interactif :
## - Vrai décor pixel art du quartier en arrière-plan + pluie cristalline + pastille de lieu
## - Centrage élégant en mono-locuteur ou 2 portraits HD Gauche/Droite
## - 4 vrais mini-jeux mnésiques dessinés sur-mesure (_draw()) sans ProgressBar générique
## - ZÉRO bouton Skip !

signal sequence_finished

@onready var scene_backdrop: TextureRect = $SceneBackdrop
@onready var rain_fx: CPUParticles2D = $RainFX
@onready var location_lbl: Label = $LocationPill/Label
@onready var left_panel: PanelContainer = $Stage/LeftPortraitPanel
@onready var left_portrait: TextureRect = $Stage/LeftPortraitPanel/Portrait
@onready var left_expr: Label = $Stage/LeftPortraitPanel/ExprLabel
@onready var right_panel: PanelContainer = $Stage/RightPortraitPanel
@onready var right_portrait: TextureRect = $Stage/RightPortraitPanel/Portrait
@onready var right_expr: Label = $Stage/RightPortraitPanel/ExprLabel

@onready var speaker_lbl: Label = $DialogueBox/VBox/Header/SpeakerName
@onready var title_lbl: Label = $DialogueBox/VBox/Header/SpeakerTitle
@onready var btn_log: Button = $DialogueBox/VBox/Header/BtnLog
@onready var text_lbl: RichTextLabel = $DialogueBox/VBox/BodyText
@onready var choices_box: VBoxContainer = $DialogueBox/VBox/ChoicesBox
@onready var next_hint: Label = $DialogueBox/VBox/NextHint

@onready var minigame_panel: PanelContainer = $MinigamePanel
@onready var mg_title: Label = $MinigamePanel/VBox/Title
@onready var mg_desc: Label = $MinigamePanel/VBox/Desc
@onready var mg_stage: Control = $MinigamePanel/VBox/Stage

@onready var log_panel: PanelContainer = $LogPanel
@onready var log_text: RichTextLabel = $LogPanel/VBox/Scroll/LogText
@onready var btn_close_log: Button = $LogPanel/VBox/BtnCloseLog

var lines: Array = []
var line_idx: int = 0
var full_text: String = ""
var visible_chars_f: float = 0.0
var is_typing: bool = false
var _blip_accum: float = 0.0
var _current_speaker_id: String = "seraphine"
var _waiting_interaction: bool = false
var _reply_override: String = ""
var _history_entries: Array[String] = []

# État des mini-jeux dessinés
var _active_mg_type: String = ""
var _mg_progress: int = 0
var _mg_target: int = 3
var _mg_phase: float = 0.0
var _mg_done_cb: Callable = Callable()
var _suture_coords: Array[Vector2] = [Vector2(70, 56), Vector2(215, 130), Vector2(365, 52), Vector2(505, 124)]
var _hint_pulse_t: float = 0.0
@onready var dialogue_box: PanelContainer = $DialogueBox
@onready var stage_node: Control = $Stage
var _box_base_left: float = 44.0


func _ready() -> void:
	minigame_panel.visible = false
	log_panel.visible = false
	_box_base_left = dialogue_box.offset_left
	mg_stage.draw.connect(_draw_mg_stage)
	btn_log.pressed.connect(func():
		log_text.text = "\n\n".join(_history_entries)
		log_panel.visible = not log_panel.visible
	)
	btn_close_log.pressed.connect(func(): log_panel.visible = false)


func start_dialogue(dialogue_lines: Array, context: Dictionary = {}) -> void:
	lines = dialogue_lines.duplicate(true)
	line_idx = 0
	_history_entries.clear()
	minigame_panel.visible = false
	log_panel.visible = false
	stage_node.visible = true
	visible = true

	var dist_id: String = str(context.get("district", "grande_verriere"))
	var white_hour: bool = bool(context.get("white_hour", true))
	var suffix := "white" if white_hour else "day"
	var map_path := "res://assets/pixel/maps/%s_%s.png" % [dist_id, suffix]
	if ResourceLoader.exists(map_path):
		scene_backdrop.texture = load(map_path)
	var dist_name := "Refuge de Val-d'Orphée"
	for d in GameData.districts:
		if d["id"] == dist_id:
			dist_name = str(d["name"])
			break
	location_lbl.text = "◆ %s — %s" % [dist_name, ("03h59 Heure Blanche" if white_hour else "Monde Diurne")]
	rain_fx.emitting = white_hour

	AudioManager.play_music("story_lullaby")
	_show_current_line()


func _layout_portraits(two_speakers: bool) -> void:
	if two_speakers:
		left_panel.anchor_left = 0.0
		left_panel.anchor_right = 0.0
		left_panel.offset_left = 86.0
		left_panel.offset_right = 376.0
	else:
		# Centré élégamment lorsque le locuteur est seul à l'écran
		left_panel.anchor_left = 0.5
		left_panel.anchor_right = 0.5
		left_panel.offset_left = -150.0
		left_panel.offset_right = 150.0


func _apply_portrait(panel: PanelContainer, tex_rect: TextureRect, expr_lbl: Label, char_id: String, expr_idx: int, is_active: bool) -> void:
	if char_id == "":
		panel.visible = false
		return
	panel.visible = true
	var ch := GameData.get_character(char_id)
	var e_idx := clampi(expr_idx, 0, 2)
	var p_path: String = str(ch.get("assets", {}).get("portrait_%d" % e_idx, ""))
	if ResourceLoader.exists(p_path):
		tex_rect.texture = load(p_path)
	var expr_list: Array = ch.get("expressions", [])
	expr_lbl.text = str(expr_list[e_idx].get("label", "")) if e_idx < expr_list.size() else ""
	panel.pivot_offset = panel.size * 0.5
	panel.modulate = Color.WHITE if is_active else Color(0.52, 0.56, 0.66, 0.86)
	if is_active:
		panel.scale = Vector2(0.98, 0.98)
		var tw := create_tween()
		tw.tween_property(panel, "scale", Vector2(1.03, 1.03), 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	else:
		panel.scale = Vector2(0.95, 0.95)


func _show_current_line() -> void:
	for c in choices_box.get_children():
		c.queue_free()
	minigame_panel.visible = false
	_waiting_interaction = false
	_active_mg_type = ""

	if line_idx >= lines.size():
		visible = false
		sequence_finished.emit()
		return

	var entry: Dictionary = lines[line_idx]
	_current_speaker_id = str(entry.get("speaker", "seraphine"))
	var expr_idx: int = clampi(int(entry.get("expr", 0)), 0, 2)
	var side: String = str(entry.get("side", "left"))
	var other_id: String = str(entry.get("other", ""))
	var other_expr: int = int(entry.get("other_expr", 0))
	var ch := GameData.get_character(_current_speaker_id)

	speaker_lbl.text = str(ch.get("name", _current_speaker_id))
	var d_col := Color(GameData.disciplines.get(str(ch.get("discipline", "")), {}).get("color", "#DFC48C"))
	speaker_lbl.add_theme_color_override("font_color", d_col)
	title_lbl.text = "— " + str(ch.get("title", ""))

	var two_speakers := (other_id != "")
	_layout_portraits(two_speakers)
	if not two_speakers:
		_apply_portrait(left_panel, left_portrait, left_expr, _current_speaker_id, expr_idx, true)
		_apply_portrait(right_panel, right_portrait, right_expr, "", 0, false)
	elif side == "right":
		_apply_portrait(right_panel, right_portrait, right_expr, _current_speaker_id, expr_idx, true)
		_apply_portrait(left_panel, left_portrait, left_expr, other_id, other_expr, false)
	else:
		_apply_portrait(left_panel, left_portrait, left_expr, _current_speaker_id, expr_idx, true)
		_apply_portrait(right_panel, right_portrait, right_expr, other_id, other_expr, false)

	full_text = _reply_override if _reply_override != "" else str(entry.get("text", ""))
	_reply_override = ""
	_history_entries.append("[b]%s :[/b] %s" % [ch.get("name", _current_speaker_id), full_text])

	text_lbl.text = full_text
	text_lbl.visible_characters = 0
	visible_chars_f = 0.0
	is_typing = true
	next_hint.modulate.a = 1.0
	next_hint.text = "Réplique %d/%d — Clic / [Espace] pour afficher" % [line_idx + 1, lines.size()]
	if expr_idx == 2 or full_text.ends_with("!"):
		var tw := create_tween()
		for off in [-5.0, 5.0, -3.0, 0.0]:
			tw.tween_property(dialogue_box, "offset_left", _box_base_left + off, 0.035)


func _process(delta: float) -> void:
	if not visible:
		return
	if _active_mg_type != "":
		_mg_phase += delta * 2.5
		mg_stage.queue_redraw()
	if not is_typing:
		_hint_pulse_t += delta
		next_hint.modulate.a = 0.65 + 0.35 * sin(_hint_pulse_t * 3.8)
	if is_typing:
		visible_chars_f += delta * 52.0
		_blip_accum += delta
		if _blip_accum >= 0.075:
			_blip_accum = 0.0
			AudioManager.play_voice_blip(_current_speaker_id)
		var count := mini(full_text.length(), int(visible_chars_f))
		text_lbl.visible_characters = count
		if count >= full_text.length():
			_finish_typing()


func _finish_typing() -> void:
	is_typing = false
	text_lbl.visible_characters = -1
	var entry: Dictionary = lines[line_idx]

	if entry.has("choices") and entry["choices"] is Array and not entry["choices"].is_empty() and not entry.get("_choice_done", false):
		_waiting_interaction = true
		next_hint.text = "Faites un choix pour continuer l'histoire."
		for ch_opt in entry["choices"]:
			var btn := Button.new()
			btn.text = "▸ " + str(ch_opt.get("label", "..."))
			btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
			btn.pressed.connect(func():
				AudioManager.play_sfx("ui_confirm")
				if ch_opt.has("affinity"):
					var af: Array = ch_opt["affinity"]
					if af.size() >= 2:
						ProgressionManager.add_affinity(str(af[0]), int(af[1]))
				entry["_choice_done"] = true
				_reply_override = str(ch_opt.get("reply", ""))
				_show_current_line()
			)
			choices_box.add_child(btn)
		return

	if entry.has("mini_action") and entry["mini_action"] is Dictionary and not entry.get("_mini_done", false):
		_waiting_interaction = true
		var ma: Dictionary = entry["mini_action"]
		_launch_minigame(str(ma.get("type", "suture_fil")), str(ma.get("prompt", "Action Mnésique")), func():
			entry["_mini_done"] = true
			_reply_override = str(ma.get("success_text", "Souvenir synchronisé."))
			_show_current_line()
		)
		return

	next_hint.text = "Réplique %d/%d — Cliquez ou [Espace] pour continuer" % [line_idx + 1, lines.size()]


func _launch_minigame(mg_type: String, prompt: String, on_done: Callable) -> void:
	_active_mg_type = mg_type
	_mg_progress = 0
	_mg_phase = 0.0
	_mg_done_cb = on_done
	for c in mg_stage.get_children():
		c.queue_free()
	minigame_panel.visible = true
	stage_node.visible = false
	mg_title.text = "✦ ÉPREUVE MNÉSIQUE INTERACTIVE"

	if mg_type == "suture_fil":
		_mg_target = 4
		mg_desc.text = "%s\nCousez les 4 nœuds de fil d'argent dans l'ordre (1 → 2 → 3 → 4)." % prompt
		for i in range(4):
			var b := Button.new()
			b.text = str(i + 1)
			b.position = _suture_coords[i] - Vector2(22, 22)
			b.custom_minimum_size = Vector2(44, 44)
			b.pressed.connect(func():
				if i == _mg_progress:
					_mg_progress += 1
					b.disabled = true
					b.text = "✓"
					b.modulate = Color("#FFE27A")
					AudioManager.play_sfx("minigame_hit")
					mg_stage.queue_redraw()
					if _mg_progress >= _mg_target:
						_complete_minigame()
			)
			mg_stage.add_child(b)
	elif mg_type == "inspection_souvenir":
		_mg_target = 3
		mg_desc.text = "%s\nRecueillez les 3 éclats de verre doré dérivant dans la brume." % prompt
		var locs := [Vector2(70, 50), Vector2(240, 108), Vector2(410, 46)]
		for i in range(3):
			var b := Button.new()
			b.text = "✦ Éclat"
			b.modulate = Color("#FFE27A")
			b.position = locs[i]
			b.custom_minimum_size = Vector2(98, 40)
			b.pressed.connect(func():
				if not b.disabled:
					b.disabled = true
					b.text = "Recueilli ✓"
					b.modulate = Color("#7CC6FE")
					_mg_progress += 1
					AudioManager.play_sfx("minigame_hit")
					mg_stage.queue_redraw()
					if _mg_progress >= _mg_target:
						_complete_minigame()
			)
			mg_stage.add_child(b)
	elif mg_type == "ecoute_echo":
		_mg_target = 3
		mg_desc.text = "%s\nAppuyez sur [RÉSONNER] lorsque l'onde traverse le cœur doré (0/3)." % prompt
		var btn := Button.new()
		btn.text = "RÉSONNER (0/3)"
		btn.position = Vector2(190, 134)
		btn.custom_minimum_size = Vector2(200, 42)
		mg_stage.add_child(btn)
		btn.pressed.connect(func():
			if absf(sin(_mg_phase)) <= 0.45:
				_mg_progress += 1
				AudioManager.play_sfx("minigame_hit")
				btn.text = "RÉSONNER (%d/3)" % _mg_progress
				if _mg_progress >= _mg_target:
					_complete_minigame()
			else:
				AudioManager.play_sfx("ui_click")
		)
	else: # calibrage_horloge
		_mg_target = 2
		mg_desc.text = "%s\nFigez l'aiguille horlogère dans le secteur 03h59 en haut à droite (0/2)." % prompt
		var btn := Button.new()
		btn.text = "CALIBRER 03h59 (0/2)"
		btn.position = Vector2(180, 134)
		btn.custom_minimum_size = Vector2(220, 42)
		mg_stage.add_child(btn)
		btn.pressed.connect(func():
			var ang := fmod(_mg_phase * 1.45, TAU)
			# Secteur 03h59 sur cadran (autour de -PI/2 .. 0 -> rad ~ 4.4 .. 6.2)
			if ang >= 4.25 and ang <= 6.15:
				_mg_progress += 1
				AudioManager.play_sfx("minigame_hit")
				btn.text = "CALIBRER 03h59 (%d/2)" % _mg_progress
				if _mg_progress >= _mg_target:
					_complete_minigame()
			else:
				AudioManager.play_sfx("ui_click")
		)
	mg_stage.queue_redraw()


func _draw_mg_stage() -> void:
	if _active_mg_type == "":
		return
	var sz := mg_stage.size
	mg_stage.draw_rect(Rect2(Vector2.ZERO, sz), Color(0.03, 0.05, 0.10, 0.72), true)
	mg_stage.draw_rect(Rect2(Vector2.ZERO, sz), Color(0.79, 0.68, 0.45, 0.35), false, 1.5)

	if _active_mg_type == "suture_fil":
		for i in range(3):
			var p0: Vector2 = _suture_coords[i]
			var p1: Vector2 = _suture_coords[i + 1]
			var sewn: bool = i < (_mg_progress - 1)
			var col := Color("#FFE27A") if sewn else Color(0.48, 0.56, 0.72, 0.45)
			mg_stage.draw_line(p0, p1, col, 3.0 if sewn else 1.5, true)
		if _mg_progress < 4:
			var r := 28.0 + 5.0 * sin(_mg_phase * 2.5)
			mg_stage.draw_arc(_suture_coords[_mg_progress], r, 0.0, TAU, 32, Color("#7CC6FE", 0.8), 2.0)

	elif _active_mg_type == "ecoute_echo":
		var cy := 68.0
		var pts := PackedVector2Array()
		for px in range(24, int(sz.x) - 24, 6):
			var nx := float(px - 24) / maxf(1.0, sz.x - 48.0)
			var wy := cy + sin(nx * TAU * 2.0 + _mg_phase * 1.4) * 26.0 * sin(nx * PI)
			pts.append(Vector2(float(px), wy))
		mg_stage.draw_polyline(pts, Color(0.48, 0.78, 1.0, 0.75), 2.5, true)
		var center := Vector2(sz.x * 0.5, cy)
		mg_stage.draw_arc(center, 34.0, 0.0, TAU, 40, Color("#D9B66C", 0.85), 2.0)
		mg_stage.draw_arc(center, 18.0 + 6.0 * sin(_mg_phase * 2.0), 0.0, TAU, 32, Color("#5CE1E6", 0.7), 1.5)
		var cursor_x := sz.x * 0.5 + sin(_mg_phase) * (sz.x * 0.38)
		var hit_zone := absf(sin(_mg_phase)) <= 0.45
		mg_stage.draw_circle(Vector2(cursor_x, cy), 9.0, Color("#FFE27A") if hit_zone else Color("#7CC6FE"))

	elif _active_mg_type == "calibrage_horloge":
		var center := Vector2(sz.x * 0.5, 68.0)
		mg_stage.draw_circle(center, 56.0, Color(0.06, 0.09, 0.16, 0.9))
		mg_stage.draw_arc(center, 56.0, 0.0, TAU, 48, Color("#D9B66C"), 2.5)
		# Zone cible 03h59
		mg_stage.draw_arc(center, 46.0, 4.25, 6.15, 24, Color("#5CE1E6", 0.9), 5.0)
		for h in range(12):
			var a := float(h) * TAU / 12.0
			mg_stage.draw_line(center + Vector2(cos(a), sin(a)) * 46.0, center + Vector2(cos(a), sin(a)) * 54.0, Color("#D9B66C"), 1.5)
		var hand_a := fmod(_mg_phase * 1.45, TAU)
		var in_zone := (hand_a >= 4.25 and hand_a <= 6.15)
		mg_stage.draw_line(center, center + Vector2(cos(hand_a), sin(hand_a)) * 44.0, Color("#FFE27A") if in_zone else Color.WHITE, 3.0)
		mg_stage.draw_circle(center, 5.0, Color("#D9B66C"))

	else: # inspection_souvenir
		for k in range(18):
			var sx := fmod(float(k * 97 + 40) + sin(_mg_phase * 0.4 + float(k)) * 12.0, sz.x - 20.0) + 10.0
			var sy := fmod(float(k * 53 + 25) + cos(_mg_phase * 0.5 + float(k)) * 8.0, sz.y - 20.0) + 10.0
			mg_stage.draw_circle(Vector2(sx, sy), 2.0, Color(0.75, 0.88, 1.0, 0.45))


func _complete_minigame() -> void:
	_active_mg_type = ""
	mg_stage.queue_redraw()
	minigame_panel.visible = false
	stage_node.visible = true
	AudioManager.play_sfx("minigame_win")
	if _mg_done_cb.is_valid():
		_mg_done_cb.call()


func _gui_input(event: InputEvent) -> void:
	if not visible or minigame_panel.visible or log_panel.visible:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_advance()
	elif event is InputEventScreenTouch and event.pressed:
		_advance()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if log_panel.visible and (event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause")):
		log_panel.visible = false
		AudioManager.play_sfx("ui_click")
		get_viewport().set_input_as_handled()
		return
	if minigame_panel.visible or log_panel.visible:
		return
	if event.is_action_pressed("dodge") or event.is_action_pressed("interact") or event.is_action_pressed("ui_accept"):
		get_viewport().set_input_as_handled()
		_advance()


func _advance() -> void:
	if is_typing:
		_finish_typing()
		return
	if _waiting_interaction:
		return
	AudioManager.play_sfx("ui_click")
	line_idx += 1
	_show_current_line()
