extends Control
## Épreuves des Rémanences V3.0 Studio :
## Cartes Boss Rush enrichies avec aperçu pixel art 112x112 + légende des rangs B / A / S / SS / SSS.

signal back_to_hub
signal launch_boss(cfg: Dictionary)

@onready var btn_back: Button = $Margin/VBox/Header/BtnBack
@onready var boss_grid: GridContainer = $Margin/VBox/Scroll/BossGrid


func _ready() -> void:
	btn_back.pressed.connect(func(): back_to_hub.emit())
	refresh()


func refresh() -> void:
	for c in boss_grid.get_children():
		c.queue_free()
	var ranks: Dictionary = ProgressionManager.state.get("endgame", {}).get("boss_ranks", {})
	for b in GameData.bosses:
		var bid: String = str(b["id"])
		var best: String = str(ranks.get(bid, "—"))
		var disc_name: String = str(GameData.disciplines.get(b["discipline"], {}).get("name", b["discipline"])).split("(")[0].strip_edges()

		var card := PanelContainer.new()
		card.custom_minimum_size = Vector2(540, 152)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL

		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 14)
		card.add_child(hb)

		var preview := TextureRect.new()
		preview.custom_minimum_size = Vector2(112, 112)
		preview.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		var sh_p := "res://assets/pixel/bosses/%s_sheet.png" % bid
		if ResourceLoader.exists(sh_p):
			var atlas := AtlasTexture.new()
			atlas.atlas = load(sh_p)
			atlas.region = Rect2(0, 0, 112, 112)
			preview.texture = atlas
		hb.add_child(preview)

		var vb := VBoxContainer.new()
		vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vb.add_theme_constant_override("separation", 4)
		hb.add_child(vb)

		var title := Label.new()
		title.add_theme_font_size_override("font_size", 16)
		title.autowrap_mode = TextServer.AUTOWRAP_WORD
		title.text = "%s — %s" % [b["name"], b["title"]]
		vb.add_child(title)

		var info := Label.new()
		info.text = "Phases : %d  |  Discipline : %s\nMeilleur Rang : %s  |  Récompense : +%d Perles" % [
			int(b["phases"]), disc_name, best, int(b.get("reward_pearls", 300))
		]
		vb.add_child(info)

		var btn := Button.new()
		btn.text = "Défier %s" % b["name"]
		btn.pressed.connect(func():
			AudioManager.play_sfx("ui_confirm")
			launch_boss.emit({
				"district": b["district"],
				"type": "boss",
				"boss_id": bid,
				"diurnes": 2,
				"boss_rush_id": bid,
			})
		)
		vb.add_child(btn)
		boss_grid.add_child(card)
