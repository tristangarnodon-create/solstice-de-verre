extends Control
## Écran Campagne Principale (4 Actes, 16 chapitres interactifs).

signal back_to_hub
signal launch_chapter(chapter_data: Dictionary)

@onready var acts_list: VBoxContainer = $Margin/VBox/Scroll/ActsList
@onready var btn_back: Button = $Margin/VBox/Header/BtnBack
@onready var progress_lbl: Label = $Margin/VBox/Header/ProgressLbl


func _ready() -> void:
	btn_back.pressed.connect(func(): back_to_hub.emit())
	refresh()


func refresh() -> void:
	for c in acts_list.get_children():
		c.queue_free()

	var completed: Array = ProgressionManager.state.get("completed_chapters", [])
	progress_lbl.text = "Progression Histoire : %d / 16 chapitres (Acte actuel : %d)" % [completed.size(), ProgressionManager.current_act]

	var prev_done := true
	for act in GameData.story_acts:
		var act_lbl := Label.new()
		act_lbl.text = "\n%s — %s" % [act["title"], act["subtitle"]]
		act_lbl.add_theme_font_size_override("font_size", 20)
		act_lbl.modulate = Color("#DFC48C")
		acts_list.add_child(act_lbl)

		for ch in act.get("chapters", []):
			var cid: String = ch["id"]
			var is_done: bool = cid in completed
			var unlocked: bool = prev_done or is_done
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 12)

			var status := "✓ Terminé" if is_done else ("▶ Disponible" if unlocked else "🔒 Verrouillé")
			var has_combat := " [Combat/Boss]" if ch.get("combat", null) != null else " [Narration]"
			var info := Label.new()
			info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			info.text = "%s — %s%s (%d Perles)" % [status, ch["title"], has_combat, int(ch.get("reward_pearls", 0))]
			row.add_child(info)

			var btn := Button.new()
			btn.text = "Rejouer" if is_done else "Lancer"
			btn.disabled = not unlocked
			btn.pressed.connect(func():
				AudioManager.play_sfx("ui_confirm")
				launch_chapter.emit(ch)
			)
			row.add_child(btn)
			acts_list.add_child(row)
			prev_done = is_done
