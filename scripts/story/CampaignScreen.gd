extends Control
## Écran Campagne Principale (4 Actes, 16 chapitres interactifs).

signal back_to_hub
signal launch_chapter(chapter_data: Dictionary)

@onready var act_nav: VBoxContainer = $Margin/VBox/HSplit/LeftPanel/LeftMargin/LeftVBox/ActNav
@onready var act_synopsis: Label = $Margin/VBox/HSplit/LeftPanel/LeftMargin/LeftVBox/ActSynopsis
@onready var acts_list: VBoxContainer = $Margin/VBox/HSplit/Scroll/ActsList
@onready var btn_back: Button = $Margin/VBox/Header/BtnBack
@onready var progress_lbl: Label = $Margin/VBox/Header/ProgressLbl

var _selected_act_idx: int = 0
var _act_synopses: Array[String] = [
	"Acte I — L'Heure Blanche s'étire à 63 minutes. Séraphine et Noémi croisent Kaelen Moreau et Orphée-Zéro tandis que les enlèvements de Diurnes se multiplient.",
	"Acte II — Grand Gala d'Hiver au Pavillon Valserose. La Cour met aux enchères un souvenir volé de Séraphine et Hadrien Rostand révèle son horloge souveraine.",
	"Acte III — Au Septième Niveau interdit de la Grande Verrière éclate la vérité de 2022 : le sceau d'Iris Valmont brise l'unité des Archivistes.",
	"Acte IV — L'Heure Blanche franchit 120 minutes. Ultime trajet du Tramway Fantôme jusqu'au Quai 13 face au dilemme de l'aube.",
]


func _ready() -> void:
	btn_back.pressed.connect(func(): back_to_hub.emit())
	_selected_act_idx = clampi(ProgressionManager.current_act - 1, 0, maxi(0, GameData.story_acts.size() - 1))
	refresh()


func refresh() -> void:
	for c in act_nav.get_children():
		c.queue_free()
	for c in acts_list.get_children():
		c.queue_free()

	var completed: Array = ProgressionManager.state.get("completed_chapters", [])
	progress_lbl.text = "%d / 16 chapitres (Acte %d)" % [completed.size(), ProgressionManager.current_act]

	# Calcul global du verrouillage séquentiel et construction du sélecteur d'Acte gauche
	var unlocked_by_id: Dictionary = {}
	var prev_done := true
	for a_idx in range(GameData.story_acts.size()):
		var act: Dictionary = GameData.story_acts[a_idx]
		var act_done_cnt := 0
		var chapters: Array = act.get("chapters", [])
		for ch in chapters:
			var cid: String = str(ch["id"])
			var is_done: bool = (cid in completed)
			unlocked_by_id[cid] = (prev_done or is_done)
			if is_done:
				act_done_cnt += 1
			prev_done = is_done

		var abtn := Button.new()
		abtn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		abtn.custom_minimum_size = Vector2(0, 54)
		abtn.text = "%s (%d/%d)\n%s" % [str(act["title"]), act_done_cnt, chapters.size(), str(act["subtitle"])]
		if a_idx == _selected_act_idx:
			abtn.modulate = Color(1.0, 0.90, 0.58)
		else:
			abtn.modulate = Color(0.80, 0.86, 0.96)
		abtn.pressed.connect(func():
			_selected_act_idx = a_idx
			AudioManager.play_sfx("ui_click")
			refresh()
		)
		act_nav.add_child(abtn)

	if GameData.story_acts.is_empty():
		return
	var cur_act_idx: int = clampi(_selected_act_idx, 0, GameData.story_acts.size() - 1)
	if cur_act_idx < _act_synopses.size():
		act_synopsis.text = _act_synopses[cur_act_idx]

	var sel_act: Dictionary = GameData.story_acts[cur_act_idx]
	var head_lbl := Label.new()
	head_lbl.text = "%s — %s" % [sel_act["title"], sel_act["subtitle"]]
	head_lbl.add_theme_font_size_override("font_size", 21)
	head_lbl.add_theme_color_override("font_color", Color("#DFC48C"))
	acts_list.add_child(head_lbl)

	for ch in sel_act.get("chapters", []):
		acts_list.add_child(_build_chapter_card(ch, completed, unlocked_by_id))


func _build_chapter_card(ch: Dictionary, completed: Array, unlocked_by_id: Dictionary) -> PanelContainer:
	var cid: String = str(ch["id"])
	var is_done: bool = (cid in completed)
	var unlocked: bool = bool(unlocked_by_id.get(cid, false))

	var card := PanelContainer.new()
	var margin := MarginContainer.new()
	for side in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 10)
	card.add_child(margin)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	margin.add_child(row)

	# Vignette quartier 128x72
	var dist_id: String = str(ch.get("district", "grande_verriere"))
	var suffix := "white" if bool(ch.get("white_hour", true)) else "day"
	var map_path := "res://assets/pixel/maps/%s_%s.png" % [dist_id, suffix]
	if not ResourceLoader.exists(map_path):
		map_path = "res://assets/pixel/maps/hub_refuge_white.png"
	var thumb := TextureRect.new()
	thumb.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	thumb.custom_minimum_size = Vector2(128, 72)
	thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	thumb.texture = load(map_path)
	row.add_child(thumb)

	# Portrait 52x52 du personnage clé
	var portrait_rect := TextureRect.new()
	portrait_rect.custom_minimum_size = Vector2(52, 52)
	portrait_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var dlg: Array = ch.get("dialogue", [])
	if not dlg.is_empty():
		var spk_id: String = str(dlg[0].get("speaker", ""))
		var spk: Dictionary = GameData.get_character(spk_id)
		var p_path: String = str(spk.get("assets", {}).get("avatar", ""))
		if ResourceLoader.exists(p_path):
			portrait_rect.texture = load(p_path)
	row.add_child(portrait_rect)

	var vinfo := VBoxContainer.new()
	vinfo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vinfo.add_theme_constant_override("separation", 4)
	row.add_child(vinfo)

	var combat_data: Variant = ch.get("combat", null)
	var badge_txt := "[Narration]"
	if typeof(combat_data) == TYPE_DICTIONARY:
		badge_txt = "[BOSS]" if combat_data.get("type", "") == "boss" else "[Combat]"
	var status_txt := "✓ Terminé" if is_done else ("▶ Disponible" if unlocked else "🔒 Verrouillé")

	var t_lbl := Label.new()
	t_lbl.text = "%s  —  %s  %s" % [status_txt, str(ch["title"]), badge_txt]
	t_lbl.add_theme_font_size_override("font_size", 16)
	t_lbl.add_theme_color_override("font_color", Color(0.62, 0.96, 0.72) if is_done else (Color(0.95, 0.84, 0.48) if unlocked else Color(0.55, 0.60, 0.68)))
	vinfo.add_child(t_lbl)

	var rew_lbl := Label.new()
	rew_lbl.text = "Récompenses : +%d Perles · +%d Encres (%d répliques)" % [
		int(ch.get("reward_pearls", 0)), int(ch.get("reward_ink", 0)), dlg.size()
	]
	rew_lbl.add_theme_font_size_override("font_size", 13)
	rew_lbl.add_theme_color_override("font_color", Color(0.78, 0.84, 0.94))
	vinfo.add_child(rew_lbl)

	var btn := Button.new()
	btn.custom_minimum_size = Vector2(118, 42)
	btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	btn.text = "Rejouer" if is_done else "Lancer"
	btn.disabled = not unlocked
	btn.pressed.connect(func():
		AudioManager.play_sfx("ui_confirm")
		launch_chapter.emit(ch)
	)
	row.add_child(btn)
	return card
