extends Control
## Lecteur de dialogues cinématique V2.0 — strictement non-passable et hautement interactif :
## - 2 portraits HD simultanés (Gauche / Droite) avec mise en lumière du locuteur actif
## - 4 vrais mini-jeux mnésiques jouables intégrés (Suture de Fil, Écoute d'Écho, Inspection, Calibrage)
## - Historique consultable des répliques

signal sequence_finished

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

# État des mini-jeux
var _active_mg_type: String = ""
var _mg_progress: int = 0
var _mg_target: int = 3
var _mg_phase: float = 0.0
var _mg_done_cb: Callable = Callable()


func _ready() -> void:
	minigame_panel.visible = false
	log_panel.visible = false
	btn_log.pressed.connect(func():
		log_text.text = "\n\n".join(_history_entries)
		log_panel.visible = not log_panel.visible
	)
	btn_close_log.pressed.connect(func(): log_panel.visible = false)


func start_dialogue(dialogue_lines: Array) -> void:
	lines = dialogue_lines.duplicate(true)
	line_idx = 0
	_history_entries.clear()
	minigame_panel.visible = false
	log_panel.visible = false
	visible = true
	AudioManager.play_music("story_lullaby")
	_show_current_line()


func _apply_portrait(panel: PanelContainer, tex_rect: TextureRect, expr_lbl: Label, char_id: String, expr_idx: int, is_active: bool) -> void:
	if char_id == "":
		panel.visible = false
		return
	panel.visible = true
	var ch := GameData.get_character(char_id)
	var e_idx := clampi(expr_idx, 0, 2)
	var p_path: String = ch.get("assets", {}).get("portrait_%d" % e_idx, "")
	if ResourceLoader.exists(p_path):
		tex_rect.texture = load(p_path)
	var expr_list: Array = ch.get("expressions", [])
	expr_lbl.text = expr_list[e_idx].get("label", "") if e_idx < expr_list.size() else ""
	panel.modulate = Color.WHITE if is_active else Color(0.48, 0.52, 0.62, 0.85)
	panel.scale = Vector2(1.03, 1.03) if is_active else Vector2(0.95, 0.95)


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

	speaker_lbl.text = ch.get("name", _current_speaker_id)
	title_lbl.text = "— " + ch.get("title", "")

	if side == "right":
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
	next_hint.text = "Réplique %d/%d — Clic / [Espace] pour afficher" % [line_idx + 1, lines.size()]


func _process(delta: float) -> void:
	if not visible:
		return
	if _active_mg_type == "ecoute_echo" or _active_mg_type == "calibrage_horloge":
		_mg_phase += delta * 2.4
		mg_stage.queue_redraw()
	if is_typing:
		visible_chars_f += delta * 52.0
		_blip_accum += delta
		if _blip_accum >= 0.072:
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
	mg_title.text = "✦ ÉPREUVE MNÉSIQUE INTERACTIVE"

	if mg_type == "suture_fil":
		_mg_target = 4
		mg_desc.text = "%s\nCliquez les 4 nœuds d'argent dans l'ordre (1 → 2 → 3 → 4)." % prompt
		var coords := [Vector2(50, 30), Vector2(180, 105), Vector2(310, 35), Vector2(440, 100)]
		for i in range(4):
			var b := Button.new()
			b.text = str(i + 1)
			b.position = coords[i]
			b.custom_minimum_size = Vector2(44, 44)
			b.pressed.connect(func():
				if i == _mg_progress:
					_mg_progress += 1
					b.disabled = true
					b.text = "✓"
					AudioManager.play_sfx("minigame_hit")
					if _mg_progress >= _mg_target:
						_complete_minigame()
			)
			mg_stage.add_child(b)
	elif mg_type == "inspection_souvenir":
		_mg_target = 3
		mg_desc.text = "%s\nTrouvez et cliquez les 3 éclats de verre doré cachés." % prompt
		for i in range(3):
			var b := Button.new()
			b.text = "✦ Éclat"
			b.position = Vector2(40 + i * 165, 25 + ((i * 53) % 70))
			b.custom_minimum_size = Vector2(88, 38)
			b.pressed.connect(func():
				if not b.disabled:
					b.disabled = true
					b.text = "Recueilli ✓"
					_mg_progress += 1
					AudioManager.play_sfx("minigame_hit")
					if _mg_progress >= _mg_target:
						_complete_minigame()
			)
			mg_stage.add_child(b)
	elif mg_type == "ecoute_echo":
		_mg_target = 3
		mg_desc.text = "%s\nAppuyez sur [RÉSONNER] quand la barre entre dans la zone centrale (0/3)." % prompt
		var bar := ProgressBar.new()
		bar.position = Vector2(40, 34)
		bar.custom_minimum_size = Vector2(440, 26)
		bar.max_value = 100.0
		mg_stage.add_child(bar)
		var btn := Button.new()
		btn.text = "RÉSONNER (0/3)"
		btn.position = Vector2(170, 82)
		btn.custom_minimum_size = Vector2(180, 44)
		mg_stage.add_child(btn)
		btn.pressed.connect(func():
			var val := 50.0 + 50.0 * sin(_mg_phase)
			if absf(val - 50.0) <= 26.0:
				_mg_progress += 1
				AudioManager.play_sfx("minigame_hit")
				btn.text = "RÉSONNER (%d/3)" % _mg_progress
				if _mg_progress >= _mg_target:
					_complete_minigame()
			else:
				AudioManager.play_sfx("ui_click")
		)
		# Mettre à jour la barre chaque frame via un timer/process léger
		var upd := Timer.new()
		upd.wait_time = 0.03
		upd.autostart = true
		mg_stage.add_child(upd)
		upd.timeout.connect(func():
			if is_instance_valid(bar):
				bar.value = 50.0 + 50.0 * sin(_mg_phase)
		)
	else: # calibrage_horloge
		_mg_target = 2
		mg_desc.text = "%s\nArrêtez le pendule sur la zone 03h59 (entre 70%% et 100%%) (0/2)." % prompt
		var bar := ProgressBar.new()
		bar.position = Vector2(40, 34)
		bar.custom_minimum_size = Vector2(440, 26)
		bar.max_value = 100.0
		mg_stage.add_child(bar)
		var btn := Button.new()
		btn.text = "CALIBRER 03h59 (0/2)"
		btn.position = Vector2(160, 82)
		btn.custom_minimum_size = Vector2(200, 44)
		mg_stage.add_child(btn)
		btn.pressed.connect(func():
			var val := 50.0 + 50.0 * sin(_mg_phase * 1.2)
			if val >= 66.0:
				_mg_progress += 1
				AudioManager.play_sfx("minigame_hit")
				btn.text = "CALIBRER 03h59 (%d/2)" % _mg_progress
				if _mg_progress >= _mg_target:
					_complete_minigame()
			else:
				AudioManager.play_sfx("ui_click")
		)
		var upd := Timer.new()
		upd.wait_time = 0.03
		upd.autostart = true
		mg_stage.add_child(upd)
		upd.timeout.connect(func():
			if is_instance_valid(bar):
				bar.value = 50.0 + 50.0 * sin(_mg_phase * 1.2)
		)


func _complete_minigame() -> void:
	_active_mg_type = ""
	minigame_panel.visible = false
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
	if not visible or minigame_panel.visible or log_panel.visible:
		return
	if event.is_action_pressed("dodge") or event.is_action_pressed("interact"):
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
