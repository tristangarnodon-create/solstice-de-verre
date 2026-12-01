extends Node2D
## Carte explorable pour chacun des 6 quartiers de Val-d'Orphée.
## Permet de se déplacer en pixel art chibi, basculer Jour / Heure Blanche,
## collecter les secrets mnésiques du quartier et lancer une patrouille de combat.

signal exit_to_hub
signal start_patrol_combat(cfg: Dictionary)

@onready var floor_sprite: Sprite2D = $Floor
@onready var world_fx: Node2D = $WorldFX
@onready var atmo_overlay: ColorRect = $HUD/AtmosphereOverlay
@onready var player: PlayerController = $PlayerController
@onready var interactables_root: Node2D = $Interactables
@onready var rain_particles: CPUParticles2D = $WhiteHourRain
@onready var dist_lbl: Label = $HUD/TopBar/DistrictLabel
@onready var btn_interact: Button = $HUD/BtnInteract
@onready var prompt_lbl: Label = $HUD/BottomPrompt
@onready var btn_cycle: Button = $HUD/TopBar/BtnToggleTime
@onready var btn_hub: Button = $HUD/TopBar/BtnHub
@onready var btn_district_prev: Button = $HUD/TopBar/BtnPrev
@onready var btn_district_next: Button = $HUD/TopBar/BtnNext
@onready var minimap_canvas: Control = $HUD/MinimapPanel/MinimapCanvas
@onready var lore_modal: PanelContainer = $HUD/LoreModal
@onready var lore_title: Label = $HUD/LoreModal/Margin/VBox/Title
@onready var lore_body: Label = $HUD/LoreModal/Margin/VBox/Body
@onready var btn_lore_close: Button = $HUD/LoreModal/Margin/VBox/BtnClose

var district_idx: int = 0
var _nearby_action: Callable = Callable()
var _fx_t: float = 0.0


func _ready() -> void:
	world_fx.draw.connect(_draw_world_fx)
	btn_cycle.pressed.connect(_toggle_white_hour)
	btn_hub.pressed.connect(func(): exit_to_hub.emit())
	btn_district_prev.pressed.connect(func(): _switch_district(-1))
	btn_district_next.pressed.connect(func(): _switch_district(1))
	minimap_canvas.draw.connect(_draw_minimap)
	btn_lore_close.pressed.connect(func(): lore_modal.visible = false)
	btn_interact.visible = false
	btn_interact.modulate = Color("#FFE27A")
	btn_interact.pressed.connect(func():
		if _nearby_action.is_valid():
			_nearby_action.call()
	)

	var sel_id: String = ProgressionManager.state.get("selected_district", "grande_verriere")
	for i in range(GameData.districts.size()):
		if GameData.districts[i]["id"] == sel_id:
			district_idx = i
			break
	_load_district()


func _switch_district(delta_idx: int) -> void:
	if GameData.districts.is_empty():
		return
	district_idx = posmod(district_idx + delta_idx, GameData.districts.size())
	ProgressionManager.state["selected_district"] = GameData.districts[district_idx]["id"]
	ProgressionManager.save_now()
	_load_district()


func _toggle_white_hour() -> void:
	ProgressionManager.state["is_white_hour"] = not bool(ProgressionManager.state.get("is_white_hour", true))
	ProgressionManager.save_now()
	_load_district()


func _load_district() -> void:
	var dist: Dictionary = GameData.districts[district_idx]
	var white_hour := bool(ProgressionManager.state.get("is_white_hour", true))
	var suffix := "white" if white_hour else "day"
	var ts_path := "res://assets/pixel/maps/%s_%s.png" % [dist["id"], suffix]
	if ResourceLoader.exists(ts_path):
		floor_sprite.texture = load(ts_path)
		floor_sprite.region_enabled = false

	rain_particles.emitting = white_hour and SaveManager.settings.get("quality_mode", "high") == "high"
	var amat := atmo_overlay.material as ShaderMaterial if atmo_overlay else null
	if amat:
		amat.set_shader_parameter("white_hour", 1.0 if white_hour else 0.0)
		amat.set_shader_parameter("eco_mode", 1.0 if SaveManager.settings.get("quality_mode", "high") == "eco" else 0.0)
	dist_lbl.text = "%s — %s (%s)" % [
		dist["name"], dist["key_place"], ("Heure Blanche 03h59" if white_hour else "Monde Diurne")
	]
	btn_cycle.text = "Basculer -> %s" % ("Monde Diurne" if white_hour else "Heure Blanche")
	AudioManager.play_music(dist.get("theme_music", "district_verriere"))

	for c in interactables_root.get_children():
		c.queue_free()

	# Secrets à ramasser (3 par quartier)
	var secrets: Array = dist.get("secrets", [])
	var collected: Array = ProgressionManager.state.get("collected_secrets", [])
	for i in range(secrets.size()):
		var sname := str(secrets[i])
		if sname in collected:
			continue
		var chest := Sprite2D.new()
		chest.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		chest.texture = load("res://assets/pixel/props/memory_chest.png")
		chest.position = Vector2(-340 + i * 340, -90 + (i % 2) * 180)
		chest.set_meta("kind", "secret")
		chest.set_meta("secret_name", sname)
		interactables_root.add_child(chest)

	# Portail de patrouille / combat
	var portal := Sprite2D.new()
	portal.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	portal.texture = load("res://assets/pixel/props/quest_portal.png")
	portal.position = Vector2(360, 40)
	portal.set_meta("kind", "combat")
	interactables_root.add_child(portal)

	# Passants Diurnes figés la nuit
	if white_hour:
		for j in range(3):
			var di := Sprite2D.new()
			di.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			di.texture = load("res://assets/pixel/props/diurne_frozen.png")
			di.position = Vector2(-240 + j * 220, 145)
			di.set_meta("kind", "diurne")
			interactables_root.add_child(di)

	# Stèle du Lieu Clé du quartier
	var stele := Sprite2D.new()
	stele.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	stele.texture = _make_stele_texture()
	stele.position = Vector2(-40, -145)
	stele.set_meta("kind", "stele")
	stele.set_meta("title", str(dist.get("key_place", dist.get("name", "Lieu"))))
	stele.set_meta("lore", "%s\n\nQuartier : %s\nSecrets découverts : %d/%d" % [
		str(dist.get("desc", "")), str(dist.get("name", "")),
		_count_collected_in_district(dist), dist.get("secrets", []).size()
	])
	interactables_root.add_child(stele)
	lore_modal.visible = false
	minimap_canvas.queue_redraw()


func _count_collected_in_district(dist: Dictionary) -> int:
	var collected: Array = ProgressionManager.state.get("collected_secrets", [])
	var cnt := 0
	for s in dist.get("secrets", []):
		if s in collected:
			cnt += 1
	return cnt


func _make_stele_texture() -> ImageTexture:
	var img := Image.create(20, 30, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in range(4, 28):
		for x in range(4, 16):
			var c := Color(0.18, 0.24, 0.34, 1.0)
			if x == 4 or x == 15 or y == 4 or y == 27:
				c = Color(0.62, 0.85, 0.98, 1.0)
			elif y in [8, 9, 13, 14, 18, 19] and x >= 7 and x <= 12:
				c = Color(0.95, 0.84, 0.42, 1.0)
			elif x < 9:
				c = Color(0.25, 0.33, 0.46, 1.0)
			img.set_pixel(x, y, c)
	return ImageTexture.create_from_image(img)


func _draw_minimap() -> void:
	var r := minimap_canvas.get_rect()
	var w := r.size.x
	var h := r.size.y
	if w <= 2.0 or h <= 2.0:
		return
	minimap_canvas.draw_rect(Rect2(Vector2.ZERO, r.size), Color(0.04, 0.06, 0.11, 0.88), true)
	minimap_canvas.draw_rect(Rect2(Vector2.ZERO, r.size), Color(0.55, 0.72, 0.92, 0.75), false, 1.5)
	minimap_canvas.draw_line(Vector2(0, h * 0.5), Vector2(w, h * 0.5), Color(0.35, 0.45, 0.6, 0.25), 1.0)
	minimap_canvas.draw_line(Vector2(w * 0.5, 0), Vector2(w * 0.5, h), Color(0.35, 0.45, 0.6, 0.25), 1.0)

	var to_map := func(world_pos: Vector2) -> Vector2:
		var nx := clampf((world_pos.x + 580.0) / 1160.0, 0.04, 0.96)
		var ny := clampf((world_pos.y + 280.0) / 560.0, 0.06, 0.94)
		return Vector2(nx * w, ny * h)

	for child in interactables_root.get_children():
		if not (child is Node2D):
			continue
		var mp: Vector2 = to_map.call(child.position)
		var kind: String = str(child.get_meta("kind", ""))
		if kind == "secret":
			minimap_canvas.draw_circle(mp, 3.0, Color(1.0, 0.84, 0.25, 1.0))
		elif kind == "combat":
			minimap_canvas.draw_circle(mp, 3.6, Color(0.95, 0.28, 0.35, 1.0))
		elif kind == "stele":
			minimap_canvas.draw_rect(Rect2(mp - Vector2(3, 3), Vector2(6, 6)), Color(0.45, 0.92, 1.0, 1.0), true)
		elif kind == "diurne":
			minimap_canvas.draw_circle(mp, 2.0, Color(0.68, 0.75, 0.86, 0.65))

	var p_pos: Vector2 = to_map.call(player.position)
	minimap_canvas.draw_circle(p_pos, 4.2, Color(0.95, 0.80, 0.35, 1.0))
	minimap_canvas.draw_circle(p_pos, 2.5, Color(1.0, 1.0, 1.0, 1.0))


func _draw_world_fx() -> void:
	var pulse := 0.5 + 0.5 * sin(_fx_t * 3.2)
	for child in interactables_root.get_children():
		if not (child is Node2D):
			continue
		var kind: String = str(child.get_meta("kind", ""))
		if kind == "secret":
			world_fx.draw_circle(child.position + Vector2(0, 6), 24.0 + pulse * 5.0, Color(1.0, 0.85, 0.35, 0.16 + 0.10 * pulse))
			world_fx.draw_arc(child.position + Vector2(0, 6), 22.0 + pulse * 4.0, 0.0, TAU, 28, Color(1.0, 0.88, 0.45, 0.55), 1.5, true)
		elif kind == "stele":
			world_fx.draw_arc(child.position + Vector2(0, 4), 22.0 + pulse * 5.0, 0.0, TAU, 28, Color(0.45, 0.92, 1.0, 0.52), 1.5, true)
		elif kind == "combat":
			world_fx.draw_arc(child.position, 30.0 + pulse * 6.0, 0.0, TAU, 32, Color(0.95, 0.35, 0.42, 0.45), 1.5, true)


func _unhandled_input(event: InputEvent) -> void:
	if not lore_modal.visible:
		return
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause") or event.is_action_pressed("interact"):
		lore_modal.visible = false
		AudioManager.play_sfx("ui_click")
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	_fx_t += delta
	world_fx.queue_redraw()
	minimap_canvas.queue_redraw()
	if lore_modal.visible:
		btn_interact.visible = false
		return
	_nearby_action = Callable()
	prompt_lbl.text = "Explorez le quartier avec [ZQSD/Flèches] ou le joystick."
	for child in interactables_root.get_children():
		if not (child is Node2D):
			continue
		if player.global_position.distance_to(child.global_position) <= 56.0:
			var kind: String = child.get_meta("kind", "")
			if kind == "secret":
				var sname: String = child.get_meta("secret_name", "")
				prompt_lbl.text = "[F] Recueillir le souvenir : %s (+80 Perles)" % sname
				_nearby_action = func():
					if ProgressionManager.collect_secret(sname):
						AudioManager.play_sfx("ui_confirm")
						_load_district()
				break
			elif kind == "combat":
				prompt_lbl.text = "[F] Lancer une patrouille Mnésique dans ce quartier"
				_nearby_action = func():
					var dist: Dictionary = GameData.districts[district_idx]
					start_patrol_combat.emit({
						"district": dist["id"],
						"type": "wave",
						"enemies": dist.get("enemies", ["echo_errant", "dissonance_mineure"]),
						"diurnes": 2,
					})
				break
			elif kind == "stele":
				var stitle: String = child.get_meta("title", "Lieu clé")
				prompt_lbl.text = "[F] Examiner la stèle : %s" % stitle
				_nearby_action = func():
					lore_title.text = stitle
					lore_body.text = str(child.get_meta("lore", ""))
					lore_modal.visible = true
					AudioManager.play_sfx("ui_click")
				break
			elif kind == "diurne":
				prompt_lbl.text = "Un Diurne figé à 03h59. Ses lèvres murmurent un prénom oublié…"

	if _nearby_action.is_valid():
		btn_interact.visible = true
		btn_interact.text = prompt_lbl.text
	else:
		btn_interact.visible = false

	if Input.is_action_just_pressed("interact") and _nearby_action.is_valid():
		_nearby_action.call()
