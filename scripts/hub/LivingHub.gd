extends Control
## Hub Vivant V3.0 Studio :
## - Carte 640x360 pixel-perfect (scale 2.0) + Tramway Fantôme
## - NPCs chibis 64x64 bornés strictement dans la zone praticable (y: 235..440) avec pilules sombres
## - Personnage joueur déplaçable [ZQSD/Flèches] + [F] ou clic direct sur un allié pour lancer son Chapitre d'Affinité
## - Boutique d'Éclats d'Argent intégrée.

signal open_campaign
signal open_districts
signal open_gacha
signal open_roster
signal open_rift
signal open_boss_rush
signal open_archives
signal open_missions
signal open_settings
signal start_affinity_dialogue(char_id: String)

@onready var world_viewport: SubViewportContainer = $WorldViewport
@onready var floor_rect: Sprite2D = $WorldViewport/SubViewport/HubWorld/Floor
@onready var tram_sprite: Sprite2D = $WorldViewport/SubViewport/HubWorld/Tram
@onready var npcs_root: Node2D = $WorldViewport/SubViewport/HubWorld/NPCs
@onready var player_lead: Sprite2D = $WorldViewport/SubViewport/HubWorld/PlayerLead
@onready var ambient_fx: Node2D = $WorldViewport/SubViewport/HubWorld/AmbientFX
@onready var atmo_overlay: ColorRect = $AtmosphereOverlay
@onready var currency_lbl: Label = $UI/TopBar/CurrencyLbl
@onready var btn_shop: Button = $UI/TopBar/BtnShop
@onready var btn_missions: Button = $UI/TopBar/BtnMissions
@onready var time_btn: Button = $UI/TopBar/BtnCycle
@onready var char_hint_lbl: Label = $UI/NoticePill/HubNotice
@onready var affinity_list: HBoxContainer = $UI/AffinityBar/Scroll/List
@onready var shop_panel: PanelContainer = $UI/ShopPanel
@onready var shop_status: Label = $UI/ShopPanel/VBox/StatusLbl
@onready var shop_items: VBoxContainer = $UI/ShopPanel/VBox/Items
@onready var btn_close_shop: Button = $UI/ShopPanel/VBox/BtnCloseShop

var _npc_agents: Array = []
var _duo_timer: float = 4.0
var _lead_anim_t: float = 0.0
var _ambient_t: float = 0.0
var _nearest_npc_id: String = ""


func _ready() -> void:
	shop_panel.visible = false
	ambient_fx.draw.connect(_draw_ambient_fx)
	ProgressionManager.state_changed.connect(refresh)
	ProgressionManager.currency_changed.connect(_update_currencies)
	time_btn.pressed.connect(_toggle_time)
	btn_shop.pressed.connect(_open_shop)
	btn_missions.pressed.connect(func(): open_missions.emit())
	btn_close_shop.pressed.connect(func(): shop_panel.visible = false)
	world_viewport.gui_input.connect(_on_world_gui_input)

	$UI/NavDock/BtnCampaign.pressed.connect(func(): open_campaign.emit())
	$UI/NavDock/BtnDistricts.pressed.connect(func(): open_districts.emit())
	$UI/NavDock/BtnGacha.pressed.connect(func(): open_gacha.emit())
	$UI/NavDock/BtnRoster.pressed.connect(func(): open_roster.emit())
	$UI/NavDock/BtnRift.pressed.connect(func(): open_rift.emit())
	$UI/NavDock/BtnBossRush.pressed.connect(func(): open_boss_rush.emit())
	$UI/NavDock/BtnArchives.pressed.connect(func(): open_archives.emit())
	$UI/NavDock/BtnSettings.pressed.connect(func(): open_settings.emit())
	_populate_shop()
	refresh()


func _exit_tree() -> void:
	if ProgressionManager.state_changed.is_connected(refresh):
		ProgressionManager.state_changed.disconnect(refresh)
	if ProgressionManager.currency_changed.is_connected(_update_currencies):
		ProgressionManager.currency_changed.disconnect(_update_currencies)


func _unhandled_input(event: InputEvent) -> void:
	if shop_panel.visible and (event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause")):
		shop_panel.visible = false
		AudioManager.play_sfx("ui_click")
		get_viewport().set_input_as_handled()


func _populate_shop() -> void:
	for c in shop_items.get_children():
		c.queue_free()
	var catalog := [
		{"id": "pearls_160", "label": "160 Perles de Verre  —  30 Éclats d'Argent"},
		{"id": "pearls_1600", "label": "1 600 Perles de Verre (10x Résonance)  —  250 Éclats d'Argent"},
		{"id": "ink_40", "label": "40 Encre Mnésique (Évolution)  —  15 Éclats d'Argent"},
		{"id": "rare_memory", "label": "Forger 1 Éclat de Mémoire Rare  —  40 Éclats d'Argent"},
	]
	for item in catalog:
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(0, 42)
		btn.text = item["label"]
		var iid: String = str(item["id"])
		btn.pressed.connect(func():
			var res := ProgressionManager.buy_shop_item(iid)
			if res.get("ok", false):
				AudioManager.play_sfx("ui_confirm")
				shop_status.text = str(res.get("msg", "Achat effectué !"))
				shop_status.modulate = Color("#7CE89B")
			else:
				AudioManager.play_sfx("ui_click")
				shop_status.text = str(res.get("error", "Échec"))
				shop_status.modulate = Color("#FF8080")
		)
		shop_items.add_child(btn)


func _open_shop() -> void:
	shop_status.text = "Éclats disponibles : %d  |  Échange instantané" % int(ProgressionManager.state.get("silver_shards", 0))
	shop_status.modulate = Color("#C9AE74")
	shop_panel.visible = true


func refresh() -> void:
	_update_currencies()
	var white := bool(ProgressionManager.state.get("is_white_hour", true))
	var amat := atmo_overlay.material as ShaderMaterial if atmo_overlay else null
	if amat:
		amat.set_shader_parameter("white_hour", 1.0 if white else 0.0)
		amat.set_shader_parameter("eco_mode", 1.0 if SaveManager.settings.get("quality_mode", "high") == "eco" else 0.0)
	time_btn.text = "Heure Blanche (03h59)" if white else "Monde Diurne (Jour)"
	AudioManager.play_music("theme_hub_white" if white else "theme_hub_day")
	var map_path := "res://assets/pixel/maps/hub_refuge_%s.png" % ("white" if white else "day")
	if ResourceLoader.exists(map_path):
		floor_rect.texture = load(map_path)
		floor_rect.region_enabled = false
		floor_rect.position = Vector2(640, 360)
		floor_rect.scale = Vector2(2.0, 2.0)

	if tram_sprite and tram_sprite.texture == null and ResourceLoader.exists("res://assets/pixel/props/ghost_tram.png"):
		tram_sprite.texture = load("res://assets/pixel/props/ghost_tram.png")
	if tram_sprite:
		tram_sprite.visible = white

	var team: Array = ProgressionManager.state.get("active_team", ["seraphine"])
	var lead_id: String = str(team[0]) if not team.is_empty() else "seraphine"
	var lead_ch := GameData.get_character(lead_id)
	var lead_sh: String = str(lead_ch.get("assets", {}).get("spritesheet", ""))
	if ResourceLoader.exists(lead_sh):
		player_lead.texture = load(lead_sh)
		player_lead.hframes = 6
		player_lead.vframes = 7

	for n in npcs_root.get_children():
		n.queue_free()
	_npc_agents.clear()
	for b in affinity_list.get_children():
		b.queue_free()

	var owned_ids: Array = ProgressionManager.state.get("owned_chars", {}).keys()
	owned_ids.sort()
	var idx := 0
	for cid in owned_ids:
		var ch := GameData.get_character(cid)
		if ch.is_empty():
			continue
		if cid != lead_id:
			var agent := Node2D.new()
			agent.position = Vector2(145 + (idx % 6) * 192, 330 + (int(float(idx) / 6.0) % 2) * 112)
			var sp := Sprite2D.new()
			sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			sp.scale = Vector2(1.5, 1.5)
			var sheet_p: String = str(ch.get("assets", {}).get("spritesheet", ""))
			if ResourceLoader.exists(sheet_p):
				sp.texture = load(sheet_p)
				sp.hframes = 6
				sp.vframes = 7
			agent.add_child(sp)

			# Pilule sombre derrière le nom pour lisibilité studio
			var pill := PanelContainer.new()
			pill.position = Vector2(-68, -74)
			pill.custom_minimum_size = Vector2(136, 22)
			var sb := StyleBoxFlat.new()
			sb.bg_color = Color(0.04, 0.06, 0.11, 0.86)
			sb.border_color = Color(0.79, 0.68, 0.45, 0.7)
			sb.border_width_left = 1
			sb.border_width_top = 1
			sb.border_width_right = 1
			sb.border_width_bottom = 1
			sb.corner_radius_top_left = 5
			sb.corner_radius_top_right = 5
			sb.corner_radius_bottom_left = 5
			sb.corner_radius_bottom_right = 5
			sb.content_margin_left = 6
			sb.content_margin_right = 6
			sb.content_margin_top = 2
			sb.content_margin_bottom = 2
			pill.add_theme_stylebox_override("panel", sb)

			var bark := Label.new()
			bark.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			bark.add_theme_font_size_override("font_size", 11)
			bark.text = str(ch.get("short_name", ch["name"]))
			pill.add_child(bark)
			agent.add_child(pill)

			npcs_root.add_child(agent)
			_npc_agents.append({
				"node": agent, "sprite": sp, "bark": bark, "char_id": cid,
				"dir": Vector2(randf_range(-1, 1), randf_range(-0.4, 0.4)).normalized(),
				"timer": randf_range(0.5, 3.0), "frame_t": 0.0,
			})
			idx += 1

		var btn := Button.new()
		var done: bool = cid in ProgressionManager.state.get("completed_affinity", [])
		var aff := int(ProgressionManager.state.get("affinity_points", {}).get(cid, 0))
		btn.text = "%s (%d)%s" % [ch.get("short_name", cid), aff, (" ✓" if done else " ★")]
		btn.pressed.connect(func():
			AudioManager.play_sfx("ui_confirm")
			start_affinity_dialogue.emit(cid)
		)
		affinity_list.add_child(btn)

	var pearls := int(ProgressionManager.state.get("pearls", 0))
	$UI/NavDock/BtnGacha.text = "Résonance (Gacha) !" if pearls >= 160 else "Résonance (Gacha)"
	var comp_cnt: int = ProgressionManager.state.get("completed_chapters", []).size()
	$UI/NavDock/BtnCampaign.text = "Histoire (%d/16) !" % comp_cnt if comp_cnt < 16 else "Histoire (16/16)"
	if btn_missions:
		var claimable := ProgressionManager.has_claimable_missions()
		btn_missions.text = "Missions (!)" if claimable else "Missions"
		btn_missions.modulate = Color("#FFE27A") if claimable else Color.WHITE
	char_hint_lbl.text = "Refuge — %d/24 Alliés | Déplacez-vous [ZQSD] ou cliquez directement sur un allié pour son Chapitre d'Affinité" % owned_ids.size()


func _on_world_gui_input(event: InputEvent) -> void:
	if shop_panel.visible:
		return
	var click_pos := Vector2(-9999, -9999)
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		click_pos = event.position
	elif event is InputEventScreenTouch and event.pressed:
		click_pos = event.position
	else:
		return
	for ag in _npc_agents:
		var n: Node2D = ag["node"]
		if n.position.distance_to(click_pos) <= 44.0:
			AudioManager.play_sfx("ui_confirm")
			start_affinity_dialogue.emit(str(ag["char_id"]))
			return


func _update_currencies() -> void:
	var s := ProgressionManager.state
	currency_lbl.text = "Perles: %d  |  Éclats: %d  |  Encre: %d" % [
		int(s.get("pearls", 0)), int(s.get("silver_shards", 0)), int(s.get("mnemonic_ink", 0))
	]


func _toggle_time() -> void:
	ProgressionManager.state["is_white_hour"] = not bool(ProgressionManager.state.get("is_white_hour", true))
	ProgressionManager.save_now()
	refresh()


func _process(delta: float) -> void:
	var white := bool(ProgressionManager.state.get("is_white_hour", true))
	_ambient_t += delta
	if tram_sprite and tram_sprite.visible:
		tram_sprite.position.y = 165.0 + sin(_ambient_t * 1.8) * 2.5
	if ambient_fx:
		ambient_fx.queue_redraw()

	# Déplacement du leader dans le Refuge
	var move_v := InputManager.get_move_vector() if not shop_panel.visible else Vector2.ZERO
	_lead_anim_t += delta
	if move_v.length() > 0.1:
		player_lead.position += move_v * 180.0 * delta
		player_lead.position.x = clampf(player_lead.position.x, 110.0, 1130.0)
		player_lead.position.y = clampf(player_lead.position.y, 320.0, 525.0)
		player_lead.flip_h = move_v.x < -0.05
		player_lead.frame = 6 + (int(_lead_anim_t * 10.0) % 6)
	else:
		player_lead.frame = int(_lead_anim_t * 6.0) % 6

	_nearest_npc_id = ""
	for ag in _npc_agents:
		var n: Node2D = ag["node"]
		var sp: Sprite2D = ag["sprite"]
		if n.position.distance_to(player_lead.position) <= 62.0 and _nearest_npc_id == "":
			_nearest_npc_id = str(ag["char_id"])
			var ch := GameData.get_character(_nearest_npc_id)
			char_hint_lbl.text = "[F] Parler à %s (Chapitre d'Affinité)" % str(ch.get("name", _nearest_npc_id))

		ag["timer"] -= delta
		ag["frame_t"] += delta
		if ag["timer"] <= 0.0:
			ag["timer"] = randf_range(2.4, 5.0)
			ag["dir"] = Vector2(randf_range(-1, 1), randf_range(-0.35, 0.35)).normalized() if randf() < 0.6 else Vector2.ZERO
			ag["bark"].modulate = Color.WHITE
			if randf() < 0.40:
				var barks: Array = GameData.hub_barks.get(ag["char_id"], {}).get("white_hour" if white else "day", [])
				if not barks.is_empty():
					ag["bark"].modulate = Color("#FFE27A")
					if _nearest_npc_id == "":
						var ch_b := GameData.get_character(str(ag["char_id"]))
						char_hint_lbl.text = "%s : « %s »" % [str(ch_b.get("short_name", ag["char_id"])), str(barks[randi() % barks.size()])]
		var dvec: Vector2 = ag["dir"]
		n.position += dvec * 28.0 * delta
		n.position.x = clampf(n.position.x, 110.0, 1130.0)
		n.position.y = clampf(n.position.y, 320.0, 525.0)
		if dvec.length() > 0.1:
			sp.flip_h = dvec.x < 0.0
			sp.frame = 6 + (int(ag["frame_t"] * 7.0) % 6)
		else:
			sp.frame = int(ag["frame_t"] * 4.0) % 6

	if _nearest_npc_id != "" and Input.is_action_just_pressed("interact"):
		AudioManager.play_sfx("ui_confirm")
		start_affinity_dialogue.emit(_nearest_npc_id)

	_duo_timer -= delta
	if _duo_timer <= 0.0:
		_duo_timer = 7.5
		if _nearest_npc_id == "":
			for duo in GameData.hub_duos:
				if ProgressionManager.is_char_owned(duo["a"]) and ProgressionManager.is_char_owned(duo["b"]) and randf() < 0.45:
					char_hint_lbl.text = "%s   |   %s" % [duo["lines"][0], duo["lines"][1]]
					break


func _draw_ambient_fx() -> void:
	if ambient_fx == null:
		return
	var white := bool(ProgressionManager.state.get("is_white_hour", true))
	var pulse := 0.5 + 0.5 * sin(_ambient_t * 2.4)
	# Halos chaleureux de lanternes
	for lp in [Vector2(448, 168), Vector2(888, 168)]:
		ambient_fx.draw_circle(lp, 44.0 + pulse * 8.0, Color(1.0, 0.78, 0.40, 0.10 + 0.04 * pulse))
	# Faisceau du phare du Tramway Fantôme durant l'Heure Blanche
	if white and tram_sprite and tram_sprite.visible:
		var head := tram_sprite.position + Vector2(-114, 14)
		var cone := PackedVector2Array([head, head + Vector2(-210, -34), head + Vector2(-210, 44)])
		ambient_fx.draw_polygon(cone, PackedColorArray([Color(1.0, 0.90, 0.62, 0.14), Color(1.0, 0.90, 0.62, 0.0), Color(1.0, 0.90, 0.62, 0.0)]))
	# Poussières mnésiques flottantes
	for i in range(12):
		var fi := float(i)
		var mx := fmod(120.0 + fi * 97.0 + _ambient_t * (12.0 + float(i % 3) * 4.0), 1180.0) + 50.0
		var my := 180.0 + sin(_ambient_t * 1.3 + fi * 1.7) * 55.0 + float((i % 4) * 70)
		var ma := 0.25 + 0.22 * sin(_ambient_t * 2.5 + fi)
		ambient_fx.draw_circle(Vector2(mx, my), 2.2, Color(0.75, 0.90, 1.0, ma) if white else Color(1.0, 0.92, 0.72, ma))
	# Anneau doré sous l'allié interactif le plus proche
	if _nearest_npc_id != "":
		for ag in _npc_agents:
			if str(ag["char_id"]) == _nearest_npc_id:
				var n: Node2D = ag["node"]
				ambient_fx.draw_arc(n.position + Vector2(0, 26), 28.0 + pulse * 4.0, 0.0, TAU, 32, Color(0.98, 0.85, 0.42, 0.75), 2.0, true)
				break
