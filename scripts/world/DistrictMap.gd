extends Node2D
## Carte explorable pour chacun des 6 quartiers de Val-d'Orphée.
## Permet de se déplacer en pixel art chibi, basculer Jour / Heure Blanche,
## collecter les secrets mnésiques du quartier et lancer une patrouille de combat.

signal exit_to_hub
signal start_patrol_combat(cfg: Dictionary)

@onready var floor_sprite: Sprite2D = $Floor
@onready var player: PlayerController = $PlayerController
@onready var interactables_root: Node2D = $Interactables
@onready var rain_particles: CPUParticles2D = $WhiteHourRain
@onready var dist_lbl: Label = $HUD/TopBar/DistrictLabel
@onready var prompt_lbl: Label = $HUD/BottomPrompt
@onready var btn_cycle: Button = $HUD/TopBar/BtnToggleTime
@onready var btn_hub: Button = $HUD/TopBar/BtnHub
@onready var btn_district_prev: Button = $HUD/TopBar/BtnPrev
@onready var btn_district_next: Button = $HUD/TopBar/BtnNext

var district_idx: int = 0
var _nearby_action: Callable = Callable()


func _ready() -> void:
	btn_cycle.pressed.connect(_toggle_white_hour)
	btn_hub.pressed.connect(func(): exit_to_hub.emit())
	btn_district_prev.pressed.connect(func(): _switch_district(-1))
	btn_district_next.pressed.connect(func(): _switch_district(1))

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
	var ts_path := "res://assets/pixel/tilesets/%s_%s.png" % [dist["id"], suffix]
	if ResourceLoader.exists(ts_path):
		floor_sprite.texture = load(ts_path)
		floor_sprite.region_enabled = true
		floor_sprite.region_rect = Rect2(0, 0, 900, 520)

	rain_particles.emitting = white_hour and SaveManager.settings.get("quality_mode", "high") == "high"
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
		chest.position = Vector2(-260 + i * 260, -130 + (i % 2) * 180)
		chest.set_meta("kind", "secret")
		chest.set_meta("secret_name", sname)
		interactables_root.add_child(chest)

	# Portail de patrouille / combat
	var portal := Sprite2D.new()
	portal.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	portal.texture = load("res://assets/pixel/props/quest_portal.png")
	portal.position = Vector2(280, 30)
	portal.set_meta("kind", "combat")
	interactables_root.add_child(portal)

	# Passants Diurnes figés la nuit
	if white_hour:
		for j in range(3):
			var di := Sprite2D.new()
			di.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			di.texture = load("res://assets/pixel/props/diurne_frozen.png")
			di.position = Vector2(-180 + j * 170, 120)
			di.set_meta("kind", "diurne")
			interactables_root.add_child(di)


func _process(_delta: float) -> void:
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
			elif kind == "diurne":
				prompt_lbl.text = "Un Diurne figé à 03h59. Ses lèvres murmurent un prénom oublié…"

	if Input.is_action_just_pressed("interact") and _nearby_action.is_valid():
		_nearby_action.call()
