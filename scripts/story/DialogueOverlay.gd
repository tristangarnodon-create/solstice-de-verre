extends Control
## Lecteur de dialogues narratifs non-passables et interactifs.
## Aucun bouton "Passer" : les joueurs suivent l'histoire grâce aux expressions HD dynamiques,
## aux timbres vocaux, aux choix interactifs et aux mini-actions mnésiques.

signal sequence_finished

@onready var portrait_rect: TextureRect = $Stage/PortraitPanel/Portrait
@onready var expr_tag: Label = $Stage/PortraitPanel/ExprLabel
@onready var speaker_lbl: Label = $DialogueBox/VBox/Header/SpeakerName
@onready var title_lbl: Label = $DialogueBox/VBox/Header/SpeakerTitle
@onready var text_lbl: RichTextLabel = $DialogueBox/VBox/BodyText
@onready var choices_box: VBoxContainer = $DialogueBox/VBox/ChoicesBox
@onready var mini_btn: Button = $DialogueBox/VBox/MiniActionBtn
@onready var next_hint: Label = $DialogueBox/VBox/NextHint

var lines: Array = []
var line_idx: int = 0
var full_text: String = ""
var visible_chars_f: float = 0.0
var is_typing: bool = false
var _blip_accum: float = 0.0
var _current_speaker_id: String = "seraphine"
var _waiting_interaction: bool = false
var _reply_override: String = ""


func start_dialogue(dialogue_lines: Array) -> void:
	lines = dialogue_lines.duplicate(true)
	line_idx = 0
	visible = true
	AudioManager.play_music("story_lullaby")
	_show_current_line()


func _show_current_line() -> void:
	for c in choices_box.get_children():
		c.queue_free()
	mini_btn.visible = false
	_waiting_interaction = false

	if line_idx >= lines.size():
		visible = false
		sequence_finished.emit()
		return

	var entry: Dictionary = lines[line_idx]
	_current_speaker_id = str(entry.get("speaker", "seraphine"))
	var expr_idx: int = clampi(int(entry.get("expr", 0)), 0, 2)
	var ch := GameData.get_character(_current_speaker_id)

	speaker_lbl.text = ch.get("name", _current_speaker_id)
	title_lbl.text = "— " + ch.get("title", "")
	var expr_list: Array = ch.get("expressions", [])
	expr_tag.text = expr_list[expr_idx].get("label", "") if expr_idx < expr_list.size() else ""

	var p_path: String = ch.get("assets", {}).get("portrait_%d" % expr_idx, "")
	if ResourceLoader.exists(p_path):
		portrait_rect.texture = load(p_path)

	full_text = _reply_override if _reply_override != "" else str(entry.get("text", ""))
	_reply_override = ""
	text_lbl.text = full_text
	text_lbl.visible_characters = 0
	visible_chars_f = 0.0
	is_typing = true
	next_hint.text = "Lecture en cours… (clic/Espace pour afficher la réplique)"


func _process(delta: float) -> void:
	if not visible or not is_typing:
		return
	visible_chars_f += delta * 46.0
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
		next_hint.text = "Choisissez une réponse ci-dessus pour continuer."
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
		mini_btn.text = "✦ ACTION MNÉSIQUE : " + str(ma.get("prompt", "Examiner"))
		mini_btn.visible = true
		next_hint.text = "Accomplissez l'action mnésique pour révéler la suite."
		for conn in mini_btn.pressed.get_connections():
			mini_btn.pressed.disconnect(conn["callable"])
		mini_btn.pressed.connect(func():
			AudioManager.play_sfx("reaction_trigger")
			entry["_mini_done"] = true
			mini_btn.visible = false
			_reply_override = str(ma.get("success_text", "Souvenir synchronisé."))
			_show_current_line()
		)
		return

	next_hint.text = "Cliquez ou appuyez sur [Espace] pour continuer (dialogue non-passable)."


func _gui_input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_advance()
	elif event is InputEventScreenTouch and event.pressed:
		_advance()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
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
