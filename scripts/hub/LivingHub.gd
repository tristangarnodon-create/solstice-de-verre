extends Control
## Hub Vivant (Le Refuge / Librairie / Quai du Tramway) :
## Tous les personnages obtenus déambulent en pixel art chibi, discutent selon le cycle
## Jour / Heure Blanche, et donnent accès à leurs 24 Chapitres d'Affinité.

signal open_campaign
signal open_districts
signal open_gacha
signal open_roster
signal open_rift
signal open_boss_rush
signal open_archives
signal open_settings
signal start_affinity_dialogue(char_id: String)

@onready var floor_rect: Sprite2D = $WorldViewport/SubViewport/HubWorld/Floor
@onready var npcs_root: Node2D = $WorldViewport/SubViewport/HubWorld/NPCs
@onready var currency_lbl: Label = $UI/TopBar/CurrencyLbl
@onready var time_btn: Button = $UI/TopBar/BtnCycle
@onready var char_hint_lbl: Label = $UI/HubNotice
@onready var affinity_list: HBoxContainer = $UI/AffinityBar/Scroll/List

var _npc_agents: Array = []


func _ready() -> void:
	ProgressionManager.state_changed.connect(refresh)
	ProgressionManager.currency_changed.connect(_update_currencies)
	time_btn.pressed.connect(_toggle_time)
	$UI/NavDock/BtnCampaign.pressed.connect(func(): open_campaign.emit())
	$UI/NavDock/BtnDistricts.pressed.connect(func(): open_districts.emit())
	$UI/NavDock/BtnGacha.pressed.connect(func(): open_gacha.emit())
	$UI/NavDock/BtnRoster.pressed.connect(func(): open_roster.emit())
	$UI/NavDock/BtnRift.pressed.connect(func(): open_rift.emit())
	$UI/NavDock/BtnBossRush.pressed.connect(func(): open_boss_rush.emit())
	$UI/NavDock/BtnArchives.pressed.connect(func(): open_archives.emit())
	$UI/NavDock/BtnSettings.pressed.connect(func(): open_settings.emit())
	refresh()


func refresh() -> void:
	_update_currencies()
	var white := bool(ProgressionManager.state.get("is_white_hour", true))
	time_btn.text = "Heure Blanche (03h59)" if white else "Monde Diurne (Jour)"
	AudioManager.play_music("theme_hub_white" if white else "theme_hub_day")
	var ts_path := "res://assets/pixel/tilesets/grande_verriere_%s.png" % ("white" if white else "day")
	if ResourceLoader.exists(ts_path):
		floor_rect.texture = load(ts_path)
		floor_rect.region_enabled = true
		floor_rect.region_rect = Rect2(0, 0, 720, 380)
	var tram := $WorldViewport/SubViewport/HubWorld/Tram as Sprite2D
	if tram and tram.texture == null and ResourceLoader.exists("res://assets/pixel/props/ghost_tram.png"):
		tram.texture = load("res://assets/pixel/props/ghost_tram.png")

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
		# Sprite chibi animé qui déambule
		var agent := Node2D.new()
		agent.position = Vector2(120 + (idx % 6) * 145, 130 + (idx / 6) * 85)
		var sp := Sprite2D.new()
		sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sp.scale = Vector2(2.0, 2.0)
		var sheet_p: String = ch.get("assets", {}).get("spritesheet", "")
		if ResourceLoader.exists(sheet_p):
			sp.texture = load(sheet_p)
			sp.hframes = 6
			sp.vframes = 7
		agent.add_child(sp)
		var bark := Label.new()
		bark.position = Vector2(-70, -64)
		bark.custom_minimum_size = Vector2(140, 20)
		bark.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		bark.add_theme_font_size_override("font_size", 11)
		bark.text = ch["name"].split(" ")[0]
		agent.add_child(bark)
		npcs_root.add_child(agent)
		_npc_agents.append({
			"node": agent,
			"sprite": sp,
			"bark": bark,
			"char_id": cid,
			"dir": Vector2(randf_range(-1, 1), randf_range(-0.5, 0.5)).normalized(),
			"timer": randf_range(0.5, 3.0),
			"frame_t": 0.0,
		})

		# Bouton Chapitre d'Affinité dans la barre inférieure
		var btn := Button.new()
		var done: bool = cid in ProgressionManager.state.get("completed_affinity", [])
		var aff := int(ProgressionManager.state.get("affinity_points", {}).get(cid, 0))
		btn.text = "%s (%d)%s" % [ch["name"].split(" ")[0], aff, (" ✓" if done else " ★")]
		btn.pressed.connect(func():
			AudioManager.play_sfx("ui_confirm")
			start_affinity_dialogue.emit(cid)
		)
		affinity_list.add_child(btn)
		idx += 1

	char_hint_lbl.text = "Refuge de Val-d'Orphée — %d/24 Alliés présents | Acte %d | Cliquez un allié en bas pour son Chapitre d'Affinité" % [
		owned_ids.size(), ProgressionManager.current_act
	]


func _update_currencies() -> void:
	var s := ProgressionManager.state
	currency_lbl.text = "Perles: %d  |  Éclats d'Argent: %d  |  Encre: %d" % [
		int(s.get("pearls", 0)), int(s.get("silver_shards", 0)), int(s.get("mnemonic_ink", 0))
	]


func _toggle_time() -> void:
	ProgressionManager.state["is_white_hour"] = not bool(ProgressionManager.state.get("is_white_hour", true))
	ProgressionManager.save_now()
	refresh()


func _process(delta: float) -> void:
	var white := bool(ProgressionManager.state.get("is_white_hour", true))
	for ag in _npc_agents:
		var n: Node2D = ag["node"]
		var sp: Sprite2D = ag["sprite"]
		ag["timer"] -= delta
		ag["frame_t"] += delta
		if ag["timer"] <= 0.0:
			ag["timer"] = randf_range(2.2, 4.8)
			ag["dir"] = Vector2(randf_range(-1, 1), randf_range(-0.5, 0.5)).normalized() if randf() < 0.65 else Vector2.ZERO
			if randf() < 0.45:
				var barks: Array = GameData.hub_barks.get(ag["char_id"], {}).get("white_hour" if white else "day", [])
				if not barks.is_empty():
					ag["bark"].text = str(barks[randi() % barks.size()]).substr(0, 34) + "…"
		var dvec: Vector2 = ag["dir"]
		n.position += dvec * 28.0 * delta
		n.position.x = clampf(n.position.x, 70.0, 1180.0)
		n.position.y = clampf(n.position.y, 90.0, 340.0)
		if dvec.length() > 0.1:
			sp.flip_h = dvec.x < 0.0
			sp.frame = 6 + (int(ag["frame_t"] * 7.0) % 6)
		else:
			sp.frame = int(ag["frame_t"] * 4.0) % 6
