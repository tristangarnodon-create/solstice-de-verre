extends Node2D
## Arène de combat Action-RPG 2D complète :
## Vagues d'ennemis ou Boss multi-phases, Passants Diurnes figés (Loi du Diurne),
## HUD d'équipe (1-4), Surcharge/Contrecoup, Cut-In HD d'Ultime et calcul de rang S/SS/SSS.

signal combat_finished(victory: bool, stats: Dictionary)

@onready var arena_bg: Sprite2D = $ArenaFloor
@onready var player: PlayerController = $PlayerController
@onready var enemies_root: Node2D = $Enemies
@onready var diurnes_root: Node2D = $Diurnes
@onready var fx_root: Node2D = $FloatingFX
@onready var team_bar: HBoxContainer = $HUD/TopLeft/TeamBar
@onready var fuel_btn: Button = $HUD/BottomLeft/FuelBtn
@onready var overheat_bar: ProgressBar = $HUD/BottomLeft/OverheatBar
@onready var boss_panel: PanelContainer = $HUD/TopCenter/BossPanel
@onready var boss_name_lbl: Label = $HUD/TopCenter/BossPanel/VBox/BossName
@onready var boss_hp_bar: ProgressBar = $HUD/TopCenter/BossPanel/VBox/BossHP
@onready var info_lbl: Label = $HUD/TopRight/InfoLabel
@onready var backlash_rect: ColorRect = $HUD/BacklashOverlay
@onready var cutin_panel: Control = $HUD/CutInOverlay
@onready var cutin_tex: TextureRect = $HUD/CutInOverlay/Splash
@onready var cutin_lbl: Label = $HUD/CutInOverlay/Title
@onready var result_panel: PanelContainer = $HUD/ResultPanel
@onready var result_lbl: Label = $HUD/ResultPanel/VBox/ResultText
@onready var btn_continue: Button = $HUD/ResultPanel/VBox/BtnContinue

var config: Dictionary = {}
var total_waves: int = 1
var current_wave: int = 0
var elapsed_time: float = 0.0
var perfect_count: int = 0
var diurne_broken: int = 0
var active_boss: EnemyUnit = null
var _finished: bool = false

var _enemy_scene := preload("res://scenes/combat/EnemyUnit.tscn")
var _diurne_scene := preload("res://scenes/combat/FrozenDiurne.tscn")


func _ready() -> void:
	result_panel.visible = false
	cutin_panel.visible = false
	boss_panel.visible = false
	player.hp_changed.connect(_refresh_team_hud)
	player.active_char_changed.connect(func(_id, _i): _refresh_team_hud({}))
	player.fuel_changed.connect(_on_fuel_changed)
	player.ultimate_cutin.connect(_on_ultimate_cutin)
	player.reaction_triggered.connect(_on_reaction_triggered)
	player.perfect_action.connect(_on_perfect_action)
	player.player_defeated.connect(_on_player_defeated)
	fuel_btn.pressed.connect(player.cycle_fuel)
	btn_continue.pressed.connect(_on_continue_pressed)

	if config.is_empty():
		config = {"district": "pont_brise", "type": "wave", "enemies": ["echo_errant", "dissonance_mineure"], "diurnes": 2}
	start_encounter(config)


func start_encounter(cfg: Dictionary) -> void:
	config = cfg
	_finished = false
	elapsed_time = 0.0
	perfect_count = 0
	diurne_broken = 0
	result_panel.visible = false

	var dist_id: String = cfg.get("district", "pont_brise")
	var ts_path := "res://assets/pixel/tilesets/%s_white.png" % dist_id
	if ResourceLoader.exists(ts_path):
		arena_bg.texture = load(ts_path)
		arena_bg.region_enabled = true
		arena_bg.region_rect = Rect2(0, 0, 960, 540)

	# Musique adaptée
	var ctype: String = cfg.get("type", "wave")
	if ctype == "boss":
		var bid: String = cfg.get("boss_id", "")
		AudioManager.play_music("combat_eclipse" if bid == "eclipse_de_verre" else "combat_boss")
	else:
		AudioManager.play_music("combat_standard")

	# Spawner Diurnes figés (Loi du Diurne)
	for child in diurnes_root.get_children():
		child.queue_free()
	var d_count := int(cfg.get("diurnes", 1))
	for i in range(d_count):
		var d_node := _diurne_scene.instantiate()
		diurnes_root.add_child(d_node)
		d_node.position = Vector2(-220 + i * 440, -110 + (i % 2) * 200)
		d_node.integrity_broken.connect(func(): diurne_broken += 1)

	player.position = Vector2(0, 80)
	player.init_team(ProgressionManager.state.get("active_team", ["seraphine"]))
	_build_team_hud()

	current_wave = 0
	total_waves = 2 if ctype == "wave" and not cfg.has("single_wave") else 1
	_spawn_current_encounter()


func _spawn_current_encounter() -> void:
	for child in enemies_root.get_children():
		child.queue_free()
	active_boss = null
	var ctype: String = config.get("type", "wave")
	var scale_mult := float(config.get("scale_mult", 1.0))

	if ctype == "boss":
		var bid: String = config.get("boss_id", "dissonance_quai")
		var boss: EnemyUnit = _enemy_scene.instantiate()
		enemies_root.add_child(boss)
		boss.position = Vector2(0, -120)
		boss.setup(bid, true, scale_mult)
		boss.damaged.connect(_spawn_floating_text)
		boss.died.connect(_on_enemy_died)
		boss.phase_changed.connect(_on_boss_phase)
		active_boss = boss
		boss_panel.visible = true
		boss_name_lbl.text = "%s — Phase 1" % boss.unit_name
		boss_hp_bar.max_value = boss.max_hp
		boss_hp_bar.value = boss.hp
	else:
		boss_panel.visible = false
		var list: Array = config.get("enemies", ["echo_errant", "dissonance_mineure"])
		for i in range(list.size()):
			var eid: String = str(list[i])
			var en: EnemyUnit = _enemy_scene.instantiate()
			enemies_root.add_child(en)
			var angle := (float(i) / maxf(1.0, float(list.size()))) * TAU
			en.position = Vector2(cos(angle) * 210.0, sin(angle) * 120.0 - 40.0)
			en.setup(eid, false, scale_mult)
			en.damaged.connect(_spawn_floating_text)
			en.died.connect(_on_enemy_died)


func _process(delta: float) -> void:
	if _finished:
		return
	elapsed_time += delta
	if active_boss and is_instance_valid(active_boss):
		boss_hp_bar.value = active_boss.hp
	info_lbl.text = "Temps: %02d:%02d | Parades/Esq: %d | Diurnes indemnes: %s" % [
		int(elapsed_time) / 60, int(elapsed_time) % 60, perfect_count, ("OUI" if diurne_broken == 0 else "NON")
	]


func _build_team_hud() -> void:
	for c in team_bar.get_children():
		c.queue_free()
	for i in range(player.team_ids.size()):
		var cid: String = player.team_ids[i]
		var ch := GameData.get_character(cid)
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(148, 54)
		btn.text = "[%d] %s" % [i + 1, ch.get("name", cid).split(" ")[0]]
		btn.pressed.connect(player.switch_to.bind(i))
		team_bar.add_child(btn)
	_refresh_team_hud({})


func _refresh_team_hud(_hp_dict: Dictionary) -> void:
	var btns := team_bar.get_children()
	for i in range(mini(btns.size(), player.team_ids.size())):
		var cid: String = player.team_ids[i]
		var ch := GameData.get_character(cid)
		var hp := int(player.team_hp.get(cid, 0))
		var mhp := maxi(1, int(player.team_max_hp.get(cid, 1)))
		var en := int(player.team_energy.get(cid, 0))
		var btn := btns[i] as Button
		var prefix := "▶ " if i == player.active_idx else ""
		btn.text = "%s[%d] %s\nPV %d/%d | ULT %d%%" % [prefix, i + 1, ch.get("name", cid).split(" ")[0], hp, mhp, en]
		btn.modulate = Color(1.0, 0.92, 0.72) if i == player.active_idx else Color(0.78, 0.82, 0.9)


func _on_fuel_changed(fuel_id: String, heat: float, backlash_left: float) -> void:
	var fdata: Dictionary = GameData.fuels.get(fuel_id, {})
	fuel_btn.text = "Carburant [R] : %s" % fdata.get("short", fuel_id)
	overheat_bar.value = heat
	var mat := backlash_rect.material as ShaderMaterial
	if mat:
		mat.set_shader_parameter("intensity", clampf(backlash_left / 3.0, 0.0, 1.0))
		mat.set_shader_parameter("time_slow", 0.7 if Engine.time_scale < 0.8 else 0.0)


func _on_ultimate_cutin(char_data: Dictionary) -> void:
	var hd_path: String = char_data.get("assets", {}).get("hd", "")
	if ResourceLoader.exists(hd_path):
		cutin_tex.texture = load(hd_path)
	cutin_lbl.text = "%s\n« %s »" % [char_data.get("name", ""), char_data.get("kit", {}).get("ultimate", {}).get("name", "ULTIME")]
	cutin_panel.visible = true
	cutin_panel.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(cutin_panel, "modulate:a", 1.0, 0.14)
	tw.tween_interval(0.75)
	tw.tween_property(cutin_panel, "modulate:a", 0.0, 0.20)
	tw.tween_callback(func(): cutin_panel.visible = false)


func _on_reaction_triggered(rx: Dictionary, pos: Vector2) -> void:
	_spawn_floating_text(0, true, pos + Vector2(0, -38), "★ " + rx.get("name", "Réaction"), Color(rx.get("color", "#FFFFFF")))


func _on_perfect_action(kind: String, pos: Vector2) -> void:
	perfect_count += 1
	_spawn_floating_text(0, true, pos + Vector2(0, -40), kind, Color("#F2E29B"))


func _on_boss_phase(new_phase: int, boss_name: String) -> void:
	boss_name_lbl.text = "%s — Phase %d" % [boss_name, new_phase]
	_spawn_floating_text(0, true, Vector2(0, -100), "PHASE %d !" % new_phase, Color("#FF5C5C"))


func _spawn_floating_text(amount: int, is_crit: bool, pos: Vector2, custom_label: String, col: Color) -> void:
	var lbl := Label.new()
	lbl.position = pos + Vector2(randf_range(-16, 16), -8)
	lbl.text = custom_label if custom_label != "" else ("%d!" % amount if is_crit else str(amount))
	lbl.modulate = col if custom_label != "" else (Color("#FFE066") if is_crit else Color.WHITE)
	lbl.scale = Vector2(1.25, 1.25) if is_crit else Vector2.ONE
	fx_root.add_child(lbl)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(lbl, "position:y", lbl.position.y - 34.0, 0.65)
	tw.tween_property(lbl, "modulate:a", 0.0, 0.65)
	tw.chain().tween_callback(lbl.queue_free)


func _on_enemy_died(_unit: EnemyUnit) -> void:
	await get_tree().process_frame
	if get_tree().get_nodes_in_group("enemies").is_empty() and not _finished:
		current_wave += 1
		if current_wave < total_waves:
			_spawn_current_encounter()
		else:
			_finish_combat(true)


func _on_player_defeated() -> void:
	if not _finished:
		_finish_combat(false)


func _finish_combat(victory: bool) -> void:
	_finished = true
	AudioManager.set_backlash_muffle(false)
	var rank := _compute_rank() if victory else "E"
	result_panel.visible = true
	if victory:
		AudioManager.play_sfx("ui_confirm")
		result_lbl.text = "VICTOIRE — RANG %s\nTemps : %02d:%02d\nParades & Esquives Parfaites : %d\nLoi du Diurne respectée : %s" % [
			rank, int(elapsed_time) / 60, int(elapsed_time) % 60, perfect_count, ("Oui (+Bonus)" if diurne_broken == 0 else "Non")
		]
	else:
		result_lbl.text = "DÉFAITE — Vos souvenirs vacillent…\nAméliorez votre équipe ou maîtrisez la Parade [K] et l'Esquive [Espace]."


func _compute_rank() -> String:
	var score := 100
	if elapsed_time > 90.0:
		score -= 20
	score += perfect_count * 12
	if diurne_broken > 0:
		score -= 25 * diurne_broken
	if score >= 120:
		return "SSS"
	elif score >= 100:
		return "SS"
	elif score >= 80:
		return "S"
	elif score >= 60:
		return "A"
	return "B"


func _on_continue_pressed() -> void:
	var victory := result_lbl.text.begins_with("VICTOIRE")
	combat_finished.emit(victory, {
		"rank": _compute_rank() if victory else "E",
		"time": elapsed_time,
		"perfect_count": perfect_count,
		"diurne_ok": diurne_broken == 0,
	})
