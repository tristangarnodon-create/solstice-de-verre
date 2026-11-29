extends Control
## Faille de la 63e Minute V3.0 Studio :
## Donjon Roguelite infini persistant + Sanctuaire de Soin + Encaisser & Rentrer sécurisé.

signal back_to_hub
signal launch_rift_combat(cfg: Dictionary)

@onready var btn_back: Button = $Margin/VBox/Header/BtnBack
@onready var record_lbl: Label = $Margin/VBox/Header/RecordLbl
@onready var floor_lbl: Label = $Margin/VBox/FloorLbl
@onready var perks_lbl: Label = $Margin/VBox/PerksLbl
@onready var choices_box: HBoxContainer = $Margin/VBox/ChoicesBox
@onready var btn_cashout: Button = $Margin/VBox/BtnCashOut


func _ready() -> void:
	btn_back.pressed.connect(func(): back_to_hub.emit())
	btn_cashout.pressed.connect(_cash_out)
	refresh()


func refresh() -> void:
	var run := ProgressionManager.active_rift_run
	var cur_floor := int(run.get("floor", 1))
	var perks: Array = run.get("perks", [])
	record_lbl.text = "Meilleur Étage : %d" % int(ProgressionManager.state.get("endgame", {}).get("rift_best_floor", 0))
	floor_lbl.text = "Étage actuel : %d (Ennemis x%.2f)" % [cur_floor, 1.0 + float(cur_floor - 1) * 0.18]
	perks_lbl.text = "Bénédictions actives (%d) : %s" % [perks.size(), (", ".join(perks) if not perks.is_empty() else "Aucune")]

	btn_cashout.visible = cur_floor >= 2
	btn_cashout.text = "Encaisser & Rentrer (+%d Perles & +1 Éclat)" % (cur_floor * 40)

	for c in choices_box.get_children():
		c.queue_free()

	var last_heal := int(run.get("last_heal_floor", 0))
	var allow_heal := (cur_floor >= 3 and cur_floor % 3 == 0 and last_heal < cur_floor)
	var boss_list: Array = GameData.bosses
	var boss_idx: int = (int(float(cur_floor) / 3.0) - 1) % maxi(1, boss_list.size()) if cur_floor >= 3 else 0
	var rift_boss: Dictionary = boss_list[boss_idx] if not boss_list.is_empty() else {"id": "dissonance_quai", "name": "Dissonance du Quai"}
	var is_boss_floor := (cur_floor % 3 == 0)

	var room_3 := {
		"category": "✦ SANCTUAIRE",
		"accent": "#8CE8A8",
		"title": "Sanctuaire de Soin",
		"subtitle": "Récupération sûre (palier 3)",
		"perk": "+25% Souffle & Protection Diurne",
		"type": "heal",
		"icon_path": "res://assets/pixel/props/memory_chest.png",
		"enemies": [],
	} if allow_heal else {
		"category": "◆ PATROUILLE",
		"accent": "#82B8FF",
		"title": "Patrouille d'Horlogerie",
		"subtitle": "3 automates de garde",
		"perk": "+15% Taux Critique (Cadran Blanc)",
		"type": "wave",
		"icon_path": "res://assets/pixel/enemies/automate_sentinelle_sheet.png",
		"enemies": ["automate_sentinelle", "censeur_renegat", "dissonance_mineure"],
	}

	var boss_id_str: String = str(rift_boss.get("id", "dissonance_quai"))
	var rooms := [
		{
			"category": "◆ COMBAT",
			"accent": "#82B8FF",
			"title": "Brèche Hostile",
			"subtitle": "3 ennemis en vague serrée",
			"perk": "+15% ATQ (Écho de Braise)",
			"type": "wave",
			"icon_path": "res://assets/pixel/enemies/dissonance_mineure_sheet.png",
			"enemies": ["dissonance_mineure", "mercenaire_cour", "censeur_renegat"],
		},
		{
			"category": "◆ BIBLIOTHÈQUE",
			"accent": "#C299FF",
			"title": "Bibliothèque Suspendue",
			"subtitle": "3 échos & censeurs",
			"perk": "+20% Recharge Ultime",
			"type": "wave",
			"icon_path": "res://assets/pixel/enemies/echo_errant_sheet.png",
			"enemies": ["echo_errant", "automate_sentinelle", "dissonance_noble"],
		},
		room_3,
		{
			"category": ("♛ BOSS DE PALIER" if is_boss_floor else "◆ ÉLITE DU QUAI 13"),
			"accent": ("#FF7A7A" if is_boss_floor else "#FFA94D"),
			"title": ("Boss : %s" % rift_boss.get("name", "Anomalie")) if is_boss_floor else "Anomalie du Quai 13",
			"subtitle": ("Affrontement Souverain" if is_boss_floor else "Élite & escorte renforcée"),
			"perk": "+15% ATQ & Éclat Bonus",
			"type": ("boss" if is_boss_floor else "wave"),
			"boss_id": boss_id_str,
			"icon_path": ("res://assets/pixel/bosses/%s_sheet.png" % boss_id_str) if is_boss_floor else "res://assets/pixel/enemies/dissonance_noble_sheet.png",
			"enemies": ["dissonance_noble", "censeur_renegat"],
		},
	]
	for r in rooms:
		var accent_col := Color(str(r.get("accent", "#C9AE74")))
		var card := PanelContainer.new()
		card.custom_minimum_size = Vector2(0, 390)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var card_sb := StyleBoxFlat.new()
		card_sb.bg_color = Color(0.055, 0.075, 0.13, 0.94)
		card_sb.border_width_left = 1
		card_sb.border_width_top = 2
		card_sb.border_width_right = 1
		card_sb.border_width_bottom = 1
		card_sb.border_color = Color(accent_col.r, accent_col.g, accent_col.b, 0.72)
		card_sb.set_corner_radius_all(8)
		card_sb.content_margin_left = 14.0
		card_sb.content_margin_top = 12.0
		card_sb.content_margin_right = 14.0
		card_sb.content_margin_bottom = 14.0
		card.add_theme_stylebox_override("panel", card_sb)

		var vbox := VBoxContainer.new()
		vbox.add_theme_constant_override("separation", 10)
		card.add_child(vbox)

		var cat_lbl := Label.new()
		cat_lbl.text = str(r.get("category", "◆ SALLE"))
		cat_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cat_lbl.add_theme_font_size_override("font_size", 13)
		cat_lbl.add_theme_color_override("font_color", accent_col)
		vbox.add_child(cat_lbl)

		var preview_center := CenterContainer.new()
		preview_center.custom_minimum_size = Vector2(0, 102)
		vbox.add_child(preview_center)

		var preview_frame := PanelContainer.new()
		preview_frame.custom_minimum_size = Vector2(96, 96)
		var p_sb := StyleBoxFlat.new()
		p_sb.bg_color = Color(0.03, 0.045, 0.08, 0.92)
		p_sb.border_width_left = 1
		p_sb.border_width_top = 1
		p_sb.border_width_right = 1
		p_sb.border_width_bottom = 1
		p_sb.border_color = Color(accent_col.r, accent_col.g, accent_col.b, 0.45)
		p_sb.set_corner_radius_all(6)
		preview_frame.add_theme_stylebox_override("panel", p_sb)
		preview_center.add_child(preview_frame)

		var icon_tr := TextureRect.new()
		icon_tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		icon_tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon_tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		var icon_path: String = str(r.get("icon_path", ""))
		if ResourceLoader.exists(icon_path):
			var raw_tex: Texture2D = load(icon_path)
			if "_sheet.png" in icon_path and raw_tex != null:
				var atlas := AtlasTexture.new()
				atlas.atlas = raw_tex
				atlas.region = Rect2(0.0, 0.0, float(raw_tex.get_width()) / 4.0, float(raw_tex.get_height()) / 4.0)
				icon_tr.texture = atlas
			else:
				icon_tr.texture = raw_tex
		preview_frame.add_child(icon_tr)

		var title_lbl := Label.new()
		title_lbl.text = str(r["title"])
		title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
		title_lbl.add_theme_font_size_override("font_size", 18)
		vbox.add_child(title_lbl)

		var sub_lbl := Label.new()
		sub_lbl.text = str(r.get("subtitle", ""))
		sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		sub_lbl.add_theme_font_size_override("font_size", 13)
		sub_lbl.add_theme_color_override("font_color", Color("#A6B8D4"))
		vbox.add_child(sub_lbl)

		var perk_box := PanelContainer.new()
		var pk_sb := StyleBoxFlat.new()
		pk_sb.bg_color = Color(0.09, 0.11, 0.17, 0.85)
		pk_sb.border_width_left = 1
		pk_sb.border_width_top = 1
		pk_sb.border_width_right = 1
		pk_sb.border_width_bottom = 1
		pk_sb.border_color = Color(0.82, 0.70, 0.45, 0.45)
		pk_sb.set_corner_radius_all(5)
		pk_sb.content_margin_left = 8.0
		pk_sb.content_margin_top = 6.0
		pk_sb.content_margin_right = 8.0
		pk_sb.content_margin_bottom = 6.0
		perk_box.add_theme_stylebox_override("panel", pk_sb)
		var perk_lbl := Label.new()
		perk_lbl.text = "Bénédiction :\n%s" % str(r["perk"])
		perk_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		perk_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
		perk_lbl.add_theme_font_size_override("font_size", 13)
		perk_lbl.add_theme_color_override("font_color", Color("#FFE27A"))
		perk_box.add_child(perk_lbl)
		vbox.add_child(perk_box)

		var rew_lbl := Label.new()
		rew_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		rew_lbl.add_theme_font_size_override("font_size", 13)
		rew_lbl.add_theme_color_override("font_color", Color("#D4E4FA"))
		if r["type"] == "heal":
			rew_lbl.text = "Récompense : +40 Perles · Étage +1"
		else:
			rew_lbl.text = "Récompense : +%d Perles · +1 Éclat" % (60 + cur_floor * 15)
		vbox.add_child(rew_lbl)

		var spacer := Control.new()
		spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
		vbox.add_child(spacer)

		var btn := Button.new()
		btn.custom_minimum_size = Vector2(0, 42)
		if r["type"] == "heal":
			btn.text = "Se Recueillir"
			btn.modulate = Color("#8CE8A8")
			btn.pressed.connect(func():
				AudioManager.play_sfx("ui_confirm")
				ProgressionManager.add_rift_perk(r["perk"])
				ProgressionManager.add_pearls(40)
				ProgressionManager.active_rift_run["last_heal_floor"] = cur_floor
				ProgressionManager.active_rift_run["floor"] = cur_floor + 1
				var endgame: Dictionary = ProgressionManager.state.get("endgame", {})
				if cur_floor > int(endgame.get("rift_best_floor", 0)):
					endgame["rift_best_floor"] = cur_floor
				ProgressionManager.save_now()
				refresh()
			)
		else:
			btn.text = "Défier le Boss" if r["type"] == "boss" else "Entrer dans la Salle"
			btn.pressed.connect(func():
				ProgressionManager.add_rift_perk(r["perk"])
				var cfg := {
					"district": GameData.districts[cur_floor % GameData.districts.size()]["id"],
					"type": r["type"],
					"enemies": r["enemies"],
					"boss_id": r.get("boss_id", "dissonance_quai"),
					"scale_mult": 1.0 + float(cur_floor - 1) * 0.18,
					"diurnes": 1,
					"single_wave": true,
					"rift_floor": cur_floor,
				}
				launch_rift_combat.emit(cfg)
			)
		vbox.add_child(btn)
		choices_box.add_child(card)


func _cash_out() -> void:
	var cur_floor := int(ProgressionManager.active_rift_run.get("floor", 1))
	ProgressionManager.add_pearls(cur_floor * 40)
	ProgressionManager.grant_memory_shard()
	ProgressionManager.reset_rift_run()
	ProgressionManager.save_now()
	AudioManager.play_sfx("minigame_win")
	back_to_hub.emit()
