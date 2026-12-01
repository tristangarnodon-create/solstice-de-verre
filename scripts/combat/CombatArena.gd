extends Node2D
## Arène de combat Action-RPG 2D V3.0 Studio :
## - Cartes 640x360 (1280x720) à cadrage Camera2D borné (Boss jamais coupé par le HUD)
## - TeamBar par cartes avec avatars HD 44x44 non-écrasés + barres PV/ULT individuelles
## - BossPanel avec diamants de phase, pastille Discipline et barre de Posture dorée
## - Style/Combo Counter, ActionBar à cooldowns numériques et Tutoriel interactif Acte 1 Ch 1.

signal combat_finished(victory: bool, stats: Dictionary)

@onready var arena_bg: Sprite2D = $ArenaFloor
@onready var player: PlayerController = $PlayerController
@onready var cam: Camera2D = $PlayerController/Camera2D
@onready var enemies_root: Node2D = $Enemies
@onready var diurnes_root: Node2D = $Diurnes
@onready var fx_root: Node2D = $FloatingFX
@onready var team_bar: HBoxContainer = $HUD/TopLeft/TeamBar
@onready var fuel_btn: Button = $HUD/BottomLeft/FuelBtn
@onready var overheat_bar: ProgressBar = $HUD/BottomLeft/OverheatBar
@onready var boss_panel: PanelContainer = $HUD/TopCenter/BossPanel
@onready var boss_name_lbl: Label = $HUD/TopCenter/BossPanel/VBox/Header/BossName
@onready var phase_lbl: Label = $HUD/TopCenter/BossPanel/VBox/Header/PhaseLabel
@onready var boss_disc_lbl: Label = $HUD/TopCenter/BossPanel/VBox/Header/DiscBadge
@onready var boss_delay_bar: ProgressBar = $HUD/TopCenter/BossPanel/VBox/BossHPWrap/BossHPDelay
@onready var boss_hp_bar: ProgressBar = $HUD/TopCenter/BossPanel/VBox/BossHPWrap/BossHP
@onready var boss_posture_bar: ProgressBar = $HUD/TopCenter/BossPanel/VBox/BossPosture
@onready var info_lbl: Label = $HUD/TopRight/HBox/InfoLabel
@onready var btn_pause: Button = $HUD/TopRight/HBox/BtnPause
@onready var style_panel: PanelContainer = $HUD/TopRight/StylePanel
@onready var style_lbl: Label = $HUD/TopRight/StylePanel/StyleLabel
@onready var action_bar: HBoxContainer = $HUD/BottomRight
@onready var btn_atk: Button = $HUD/BottomRight/BtnAtk
@onready var btn_skill: Button = $HUD/BottomRight/BtnSkill
@onready var btn_ult: Button = $HUD/BottomRight/BtnUlt
@onready var btn_parry: Button = $HUD/BottomRight/BtnParry
@onready var btn_dodge: Button = $HUD/BottomRight/BtnDodge
@onready var tut_banner: PanelContainer = $HUD/TutorialBanner
@onready var tut_lbl: Label = $HUD/TutorialBanner/Label
@onready var pause_panel: PanelContainer = $HUD/PausePanel
@onready var atmo_overlay: ColorRect = $HUD/AtmosphereOverlay
@onready var backlash_rect: ColorRect = $HUD/BacklashOverlay
@onready var phase_banner: PanelContainer = $HUD/PhaseBanner
@onready var phase_banner_lbl: Label = $HUD/PhaseBanner/Label
@onready var cutin_panel: Control = $HUD/CutInOverlay
@onready var cutin_tex: TextureRect = $HUD/CutInOverlay/Splash
@onready var cutin_lbl: Label = $HUD/CutInOverlay/Title
@onready var result_panel: PanelContainer = $HUD/ResultPanel
@onready var result_lbl: Label = $HUD/ResultPanel/VBox/ResultText
@onready var btn_retry: Button = $HUD/ResultPanel/VBox/BtnRetry
@onready var btn_continue: Button = $HUD/ResultPanel/VBox/BtnContinue

var config: Dictionary = {}
var total_waves: int = 1
var current_wave: int = 0
var elapsed_time: float = 0.0
var perfect_count: int = 0
var diurne_broken: int = 0
var active_boss: EnemyUnit = null
var _finished: bool = false
var _last_victory: bool = false
var _wave_advancing: bool = false
var _shake_amount: float = 0.0

var _combo_hits: int = 0
var _max_combo: int = 0
var _combo_decay: float = 0.0
var _tut_active: bool = false
var _tut_step: int = 0
var _tut_attacks: int = 0
var _team_cards: Array = []
var _ult_fx_disc: String = ""
var _ult_fx_timer: float = 0.0
var _ult_fx_origin: Vector2 = Vector2.ZERO
var _fx_rings: Array = []
var _fx_sparks: Array = []

var _enemy_scene := preload("res://scenes/combat/EnemyUnit.tscn")
var _diurne_scene := preload("res://scenes/combat/FrozenDiurne.tscn")


func _ready() -> void:
	result_panel.visible = false
	cutin_panel.visible = false
	boss_panel.visible = false
	pause_panel.visible = false
	style_panel.visible = false
	tut_banner.visible = false
	if phase_banner:
		phase_banner.visible = false
	boss_hp_bar.add_theme_stylebox_override("background", StyleBoxEmpty.new())
	fx_root.draw.connect(_draw_ultimate_fx)

	player.hp_changed.connect(_refresh_team_hud)
	player.active_char_changed.connect(func(_id, _i): _refresh_team_hud({}))
	player.fuel_changed.connect(_on_fuel_changed)
	player.ultimate_cutin.connect(_on_ultimate_cutin)
	player.reaction_triggered.connect(_on_reaction_triggered)
	player.perfect_action.connect(_on_perfect_action)
	player.combo_hit.connect(_on_combo_hit)
	player.action_performed.connect(_on_action_performed)
	player.camera_shake.connect(func(amt): _shake_amount = maxf(_shake_amount, amt))
	player.player_defeated.connect(_on_player_defeated)

	fuel_btn.pressed.connect(player.cycle_fuel)
	btn_atk.pressed.connect(player.perform_attack)
	btn_skill.pressed.connect(player.perform_skill)
	btn_ult.pressed.connect(player.perform_ultimate)
	btn_parry.pressed.connect(player.perform_parry)
	btn_dodge.pressed.connect(player.perform_dodge)
	btn_retry.pressed.connect(_on_retry_pressed)
	btn_continue.pressed.connect(_on_continue_pressed)
	btn_pause.pressed.connect(_toggle_pause)
	$HUD/PausePanel/VBox/BtnResume.pressed.connect(_toggle_pause)
	$HUD/PausePanel/VBox/BtnRetreat.pressed.connect(func():
		get_tree().paused = false
		_finish_combat(false)
	)
	InputManager.input_mode_changed.connect(_on_input_mode_changed)
	_refresh_action_bar_visibility()

	if config.is_empty():
		config = {"district": "pont_brise", "type": "wave", "enemies": ["echo_errant", "dissonance_mineure"], "diurnes": 2}
	start_encounter(config)


func _on_input_mode_changed(_m: String) -> void:
	_refresh_action_bar_visibility()


func _exit_tree() -> void:
	if InputManager.input_mode_changed.is_connected(_on_input_mode_changed):
		InputManager.input_mode_changed.disconnect(_on_input_mode_changed)
	Engine.time_scale = 1.0
	if get_tree():
		get_tree().paused = false
	AudioManager.set_backlash_muffle(false)


func _refresh_action_bar_visibility() -> void:
	if action_bar:
		action_bar.visible = not InputManager.is_touch_visible()


func _toggle_pause() -> void:
	if _finished:
		return
	var p := not get_tree().paused
	if p:
		Engine.time_scale = 1.0
	get_tree().paused = p
	pause_panel.visible = p


func start_encounter(cfg: Dictionary) -> void:
	Engine.time_scale = 1.0
	get_tree().paused = false
	config = cfg
	_finished = false
	_wave_advancing = false
	elapsed_time = 0.0
	perfect_count = 0
	diurne_broken = 0
	_combo_hits = 0
	_max_combo = 0
	_combo_decay = 0.0
	style_panel.visible = false
	result_panel.visible = false
	pause_panel.visible = false
	cutin_panel.visible = false
	if phase_banner:
		phase_banner.visible = false
	_fx_rings.clear()
	_fx_sparks.clear()
	_ult_fx_timer = 0.0
	for child in get_children():
		if child is CombatProjectile or child is SlashVFX:
			child.queue_free()
	for child in enemies_root.get_children():
		if child is CombatProjectile or child is SlashVFX:
			child.queue_free()

	_tut_active = str(cfg.get("chapter_id", "")) == "act1_ch1"
	_tut_step = 0
	_tut_attacks = 0
	_refresh_tutorial_banner()

	var dist_id: String = str(cfg.get("district", "pont_brise"))
	var amat := atmo_overlay.material as ShaderMaterial if atmo_overlay else null
	if amat:
		amat.set_shader_parameter("white_hour", 1.0)
		amat.set_shader_parameter("eco_mode", 1.0 if SaveManager.settings.get("quality_mode", "high") == "eco" else 0.0)
	var map_path := "res://assets/pixel/maps/%s_white.png" % dist_id
	if ResourceLoader.exists(map_path):
		arena_bg.texture = load(map_path)
		arena_bg.region_enabled = false

	var ctype: String = str(cfg.get("type", "wave"))
	if ctype == "boss":
		var bid: String = str(cfg.get("boss_id", ""))
		AudioManager.play_music("combat_eclipse" if bid == "eclipse_de_verre" else "combat_boss")
	else:
		AudioManager.play_music("combat_standard")

	for child in diurnes_root.get_children():
		child.queue_free()
	var d_count := int(cfg.get("diurnes", 1))
	for i in range(d_count):
		var d_node := _diurne_scene.instantiate()
		diurnes_root.add_child(d_node)
		d_node.position = Vector2(-320 + i * 640, 20 + (i % 2) * 50)
		d_node.integrity_broken.connect(func(): diurne_broken += 1)

	player.position = Vector2(0, 135)
	player.rift_perks = ProgressionManager.active_rift_run.get("perks", []) if cfg.has("rift_floor") else []
	player.init_team(ProgressionManager.state.get("active_team", ["seraphine"]))
	_build_team_hud()

	current_wave = 0
	total_waves = 2 if ctype == "wave" and not cfg.has("single_wave") else 1
	_spawn_current_encounter()


func _spawn_current_encounter() -> void:
	_wave_advancing = false
	for child in enemies_root.get_children():
		child.queue_free()
	active_boss = null
	var ctype: String = str(config.get("type", "wave"))
	var scale_mult := float(config.get("scale_mult", 1.0))

	if ctype == "boss":
		var bid: String = str(config.get("boss_id", "dissonance_quai"))
		var boss: EnemyUnit = _enemy_scene.instantiate()
		enemies_root.add_child(boss)
		boss.position = Vector2(0, -15)
		boss.setup(bid, true, scale_mult)
		boss.damaged.connect(_spawn_floating_text)
		boss.died.connect(_on_enemy_died)
		boss.phase_changed.connect(_on_boss_phase)
		active_boss = boss
		boss_panel.visible = true
		boss_name_lbl.text = "%s" % boss.unit_name
		_refresh_boss_phases(boss)
		boss_hp_bar.max_value = boss.max_hp
		boss_hp_bar.value = boss.hp
		boss_hp_bar.modulate = Color("#E84A4A")
		boss_delay_bar.max_value = boss.max_hp
		boss_delay_bar.value = boss.hp
		boss_posture_bar.max_value = boss.max_posture
		boss_posture_bar.value = boss.posture
		boss_disc_lbl.text = ""
	else:
		boss_panel.visible = false
		var list: Array = config.get("enemies", ["echo_errant", "dissonance_mineure"])
		for i in range(list.size()):
			var eid: String = str(list[i])
			var en: EnemyUnit = _enemy_scene.instantiate()
			enemies_root.add_child(en)
			var angle := (float(i) / maxf(1.0, float(list.size()))) * TAU
			en.position = Vector2(cos(angle) * 230.0, sin(angle) * 65.0 - 20.0)
			en.setup(eid, false, scale_mult)
			en.damaged.connect(_spawn_floating_text)
			en.died.connect(_on_enemy_died)


func _refresh_boss_phases(boss: EnemyUnit) -> void:
	var diamonds := ""
	for p in range(boss.phases):
		diamonds += "◆ " if (p + 1) <= boss.current_phase else "◇ "
	phase_lbl.text = "Phase %d/%d  %s" % [boss.current_phase, boss.phases, diamonds.strip_edges()]


func _process(delta: float) -> void:
	if Input.is_action_just_pressed("pause"):
		_toggle_pause()
	if _shake_amount > 0.05:
		cam.offset = Vector2(randf_range(-_shake_amount, _shake_amount), randf_range(-_shake_amount, _shake_amount))
		_shake_amount = lerpf(_shake_amount, 0.0, delta * 12.0)
	else:
		cam.offset = Vector2.ZERO

	if _finished or get_tree().paused:
		return
	elapsed_time += delta

	if _combo_decay > 0.0:
		_combo_decay -= delta
		if _combo_decay <= 0.0:
			_combo_hits = 0
			style_panel.visible = false

	if _ult_fx_timer > 0.0:
		_ult_fx_timer = maxf(0.0, _ult_fx_timer - delta)
	_tick_fx(delta)

	if active_boss and is_instance_valid(active_boss):
		boss_hp_bar.value = active_boss.hp
		boss_delay_bar.value = lerpf(boss_delay_bar.value, boss_hp_bar.value, delta * 3.2)
		boss_posture_bar.value = active_boss.posture
		if active_boss.stagger_timer > 0.0:
			boss_posture_bar.modulate = Color("#FFE26A")
		else:
			boss_posture_bar.modulate = Color("#D9B66C")
		var has_debuff := active_boss.def_debuff_timer > 0.0
		if active_boss.primed_discipline != "":
			var dinfo: Dictionary = GameData.disciplines.get(active_boss.primed_discipline, {})
			var d_txt := "✦ %s" % str(dinfo.get("name", active_boss.primed_discipline)).split("(")[0].strip_edges()
			boss_disc_lbl.text = (d_txt + " · DÉF -20%") if has_debuff else d_txt
			boss_disc_lbl.modulate = Color(dinfo.get("color", "#FFFFFF"))
		elif has_debuff:
			boss_disc_lbl.text = "✦ DÉF -20%"
			boss_disc_lbl.modulate = Color("#FFD966")
		else:
			boss_disc_lbl.text = ""

	_refresh_action_cooldowns()
	var buffs: Array[String] = []
	if player.shield_hp > 0:
		buffs.append("Bouclier:%d" % player.shield_hp)
	if player.c2_atk_buff > 0.0 or player.reaction_atk_buff > 0.0 or player.quai13_atk_buff > 0.0 or player.lanterne_atk_buff > 0.0 or player.seraphine_atk_buff > 0.0 or player.viktorien_atk_buff > 0.0:
		buffs.append("ATQ+")
	if player.meridien_haste_timer > 0.0:
		buffs.append("Hâte")
	if player.c6_crit_buff > 0.0:
		buffs.append("Crit+")
	var buff_str := ("  |  " + " ".join(buffs)) if not buffs.is_empty() else ""
	info_lbl.text = "Temps: %02d:%02d  |  Parades/Esq: %d  |  Diurnes: %s%s" % [
		int(float(elapsed_time) / 60.0), int(elapsed_time) % 60, perfect_count, ("Intacts" if diurne_broken == 0 else "Touchés"), buff_str
	]


func _refresh_action_cooldowns() -> void:
	var cid := player.get_active_id()
	var sk_cd := float(player.skill_cooldowns.get(cid, 0.0))
	var ult_en := int(player.team_energy.get(cid, 0.0))
	btn_skill.text = "[E] Comp\n%.1fs" % sk_cd if sk_cd > 0.05 else "[E] Comp\nPRÊT"
	btn_skill.modulate = Color(0.65, 0.72, 0.85) if sk_cd > 0.05 else Color(0.85, 0.96, 1.0)
	btn_ult.text = "[Q] Ultime\nPRÊT !" if ult_en >= 100 else "[Q] Ultime\n%d%%" % ult_en
	btn_ult.modulate = Color("#FFE27A") if ult_en >= 100 else Color(0.76, 0.80, 0.88)
	btn_parry.text = "[K] Parer\n%.1fs" % player.parry_cooldown if player.parry_cooldown > 0.05 else "[K] Parer\nPRÊT"
	btn_dodge.text = "[Esp] Esq\n%.1fs" % player.dodge_cooldown if player.dodge_cooldown > 0.05 else "[Esp] Esq\nPRÊT"


func _build_team_hud() -> void:
	for c in team_bar.get_children():
		c.queue_free()
	_team_cards.clear()

	for i in range(player.team_ids.size()):
		var cid: String = player.team_ids[i]
		var ch := GameData.get_character(cid)
		var card := PanelContainer.new()
		card.custom_minimum_size = Vector2(150, 62)

		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.06, 0.08, 0.14, 0.92)
		sb.border_width_left = 2
		sb.border_width_top = 2
		sb.border_width_right = 2
		sb.border_width_bottom = 2
		sb.corner_radius_top_left = 6
		sb.corner_radius_top_right = 6
		sb.corner_radius_bottom_left = 6
		sb.corner_radius_bottom_right = 6
		sb.content_margin_left = 6
		sb.content_margin_top = 4
		sb.content_margin_right = 6
		sb.content_margin_bottom = 4
		card.add_theme_stylebox_override("panel", sb)

		var hbox := HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 6)
		card.add_child(hbox)

		var av := TextureRect.new()
		av.custom_minimum_size = Vector2(44, 44)
		av.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		av.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		var av_path: String = ch.get("assets", {}).get("avatar", "")
		if ResourceLoader.exists(av_path):
			av.texture = load(av_path)
		hbox.add_child(av)

		var vb := VBoxContainer.new()
		vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vb.add_theme_constant_override("separation", 3)
		hbox.add_child(vb)

		var name_lbl := Label.new()
		name_lbl.text = "[%d] %s" % [i + 1, ch.get("short_name", cid)]
		name_lbl.add_theme_font_size_override("font_size", 12)
		vb.add_child(name_lbl)

		var hp_pb := ProgressBar.new()
		hp_pb.custom_minimum_size = Vector2(0, 7)
		hp_pb.show_percentage = false
		hp_pb.modulate = Color("#5CD97B")
		vb.add_child(hp_pb)

		var en_pb := ProgressBar.new()
		en_pb.custom_minimum_size = Vector2(0, 6)
		en_pb.max_value = 100.0
		en_pb.show_percentage = false
		en_pb.modulate = Color("#7CC6FE")
		vb.add_child(en_pb)

		var click_btn := Button.new()
		click_btn.flat = true
		click_btn.set_anchors_preset(Control.PRESET_FULL_RECT)
		click_btn.pressed.connect(player.switch_to.bind(i))
		card.add_child(click_btn)

		team_bar.add_child(card)
		_team_cards.append({"card": card, "sb": sb, "name": name_lbl, "hp": hp_pb, "en": en_pb})
	_refresh_team_hud({})


func _refresh_team_hud(_hp_dict: Dictionary) -> void:
	for i in range(mini(_team_cards.size(), player.team_ids.size())):
		var cid: String = player.team_ids[i]
		var ch := GameData.get_character(cid)
		var hp := int(player.team_hp.get(cid, 0))
		var mhp := maxi(1, int(player.team_max_hp.get(cid, 1)))
		var en := float(player.team_energy.get(cid, 0.0))
		var rec: Dictionary = _team_cards[i]
		var sb: StyleBoxFlat = rec["sb"]
		var is_act: bool = (i == player.active_idx)
		sb.border_color = Color("#F2D27A") if is_act else Color(0.32, 0.38, 0.52, 0.65)
		rec["card"].modulate = Color.WHITE if hp > 0 else Color(0.45, 0.45, 0.5, 0.75)
		rec["name"].text = "%s%s (%d)" % [("▶ " if is_act else ""), ch.get("short_name", cid), hp]
		rec["hp"].max_value = mhp
		rec["hp"].value = hp
		rec["en"].value = en
		rec["en"].modulate = Color("#FFE27A") if en >= 100.0 else Color("#7CC6FE")


func _on_fuel_changed(fuel_id: String, heat: float, backlash_left: float) -> void:
	var fdata: Dictionary = GameData.fuels.get(fuel_id, {})
	fuel_btn.text = "Carburant [R] : %s" % fdata.get("short", fuel_id)
	overheat_bar.value = heat
	var mat := backlash_rect.material as ShaderMaterial
	if mat:
		mat.set_shader_parameter("intensity", clampf(backlash_left / 3.0, 0.0, 1.0))
		mat.set_shader_parameter("time_slow", 0.7 if Engine.time_scale < 0.8 else 0.0)


func _on_combo_hit(hits: int) -> void:
	_combo_hits += hits
	_max_combo = maxi(_max_combo, _combo_hits)
	_combo_decay = 4.5
	var rank := "D"
	var col := Color("#C8D4E6")
	if _combo_hits >= 30:
		rank = "SSS"; col = Color("#FFE27A")
	elif _combo_hits >= 20:
		rank = "SS"; col = Color("#FFA94D")
	elif _combo_hits >= 14:
		rank = "S"; col = Color("#7CC6FE")
	elif _combo_hits >= 9:
		rank = "A"; col = Color("#7CE89B")
	elif _combo_hits >= 5:
		rank = "B"; col = Color("#DDE2EA")
	elif _combo_hits >= 2:
		rank = "C"; col = Color("#B8C2D4")
	style_panel.visible = true
	style_lbl.text = "%d HITS  |  RANG %s" % [_combo_hits, rank]
	style_lbl.modulate = col


func _on_action_performed(kind: String) -> void:
	if not _tut_active or _tut_step >= 4:
		return
	if _tut_step == 0 and kind == "attack":
		_tut_attacks += 1
		if _tut_attacks >= 3:
			_tut_step = 1
			AudioManager.play_sfx("minigame_hit")
	elif _tut_step == 1 and kind == "skill":
		_tut_step = 2
		AudioManager.play_sfx("minigame_hit")
	elif _tut_step == 2 and kind in ["dodge", "parry"]:
		_tut_step = 3
		AudioManager.play_sfx("minigame_hit")
	elif _tut_step == 3 and kind == "fuel":
		_tut_step = 4
		AudioManager.play_sfx("minigame_win")
	_refresh_tutorial_banner()


func _refresh_tutorial_banner() -> void:
	if not _tut_active:
		tut_banner.visible = false
		return
	tut_banner.visible = true
	match _tut_step:
		0: tut_lbl.text = "Tutoriel 1/4 : Enchaînez 3 attaques [J / Clic Gauche] (%d/3)" % _tut_attacks
		1: tut_lbl.text = "Tutoriel 2/4 : Lancez votre Compétence Mnésique [E]"
		2: tut_lbl.text = "Tutoriel 3/4 : Esquivez [Espace] ou Parez une attaque [K / Clic Droit]"
		3: tut_lbl.text = "Tutoriel 4/4 : Changez de Carburant Mnésique [R]"
		_: tut_lbl.text = "✦ Bases maîtrisées ! Vainquez les Échos tout en protégeant les Diurnes figés."


func _on_ultimate_cutin(char_data: Dictionary) -> void:
	_ult_fx_disc = str(char_data.get("discipline", "reliure"))
	_ult_fx_timer = 0.85
	_ult_fx_origin = player.global_position
	fx_root.queue_redraw()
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
	var rx_col := Color(rx.get("color", "#FFFFFF"))
	_spawn_shockwave(pos, rx_col, 96.0, 0.42)
	_spawn_sparks(pos, rx_col, 14)
	_spawn_floating_text(0, true, pos + Vector2(0, -38), "★ " + rx.get("name", "Réaction"), rx_col)


func _on_perfect_action(kind: String, pos: Vector2) -> void:
	perfect_count += 1
	var col := Color("#7CC6FE") if "Esquive" in kind else Color("#F2E29B")
	_spawn_shockwave(pos, col, 86.0, 0.36)
	_spawn_sparks(pos, col, 12)
	_spawn_floating_text(0, true, pos + Vector2(0, -40), kind, col)


func _on_boss_phase(new_phase: int, boss_name: String) -> void:
	if active_boss and is_instance_valid(active_boss):
		_refresh_boss_phases(active_boss)
		_spawn_shockwave(active_boss.global_position, Color("#FF4A5A"), 160.0, 0.55)
		_spawn_sparks(active_boss.global_position, Color("#FFE27A"), 18)
	_spawn_floating_text(0, true, Vector2(0, -85), "PHASE %d !" % new_phase, Color("#FF5C5C"))
	_shake_amount = 8.5
	if phase_banner and phase_banner_lbl:
		phase_banner_lbl.text = "✦ PHASE %d — %s ✦" % [new_phase, boss_name]
		phase_banner.visible = true
		phase_banner.modulate.a = 0.0
		var tw := create_tween()
		tw.tween_property(phase_banner, "modulate:a", 1.0, 0.16)
		tw.tween_interval(1.35)
		tw.tween_property(phase_banner, "modulate:a", 0.0, 0.25)
		tw.tween_callback(func(): phase_banner.visible = false)


func _spawn_floating_text(amount: int, is_crit: bool, pos: Vector2, custom_label: String, col: Color) -> void:
	if amount > 0:
		_spawn_sparks(pos + Vector2(0, 14), Color("#FFE066") if is_crit else Color(0.86, 0.92, 1.0), 8 if is_crit else 4)
	var lbl := Label.new()
	lbl.position = pos + Vector2(randf_range(-16, 16), -10)
	lbl.text = custom_label if custom_label != "" else ("%d!" % amount if is_crit else str(amount))
	var final_col := col if custom_label != "" else (Color("#FFE066") if is_crit else Color.WHITE)
	lbl.add_theme_color_override("font_color", final_col)
	lbl.add_theme_color_override("font_outline_color", Color(0.03, 0.04, 0.08, 0.96))
	lbl.add_theme_constant_override("outline_size", 4)
	lbl.add_theme_font_size_override("font_size", 22 if is_crit else 17)
	lbl.scale = Vector2(1.45, 1.45) if is_crit else Vector2(1.1, 1.1)
	fx_root.add_child(lbl)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(lbl, "position:y", lbl.position.y - 38.0, 0.68).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(lbl, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK)
	tw.tween_property(lbl, "modulate:a", 0.0, 0.68)
	tw.chain().tween_callback(lbl.queue_free)


func _spawn_shockwave(pos: Vector2, col: Color, max_r: float, dur: float) -> void:
	_fx_rings.append({"pos": pos, "col": col, "max_r": max_r, "t": 0.0, "dur": dur})


func _spawn_sparks(pos: Vector2, col: Color, count: int) -> void:
	for _i in range(count):
		var ang := randf() * TAU
		var spd := randf_range(75.0, 210.0)
		_fx_sparks.append({"pos": pos, "vel": Vector2(cos(ang), sin(ang)) * spd, "col": col, "t": 0.0, "dur": randf_range(0.22, 0.42)})


func _tick_fx(delta: float) -> void:
	var need_draw := (_ult_fx_timer > 0.0) or (not _fx_rings.is_empty()) or (not _fx_sparks.is_empty())
	for i in range(_fx_rings.size() - 1, -1, -1):
		var r: Dictionary = _fx_rings[i]
		r["t"] = float(r["t"]) + delta
		if float(r["t"]) >= float(r["dur"]):
			_fx_rings.remove_at(i)
	for i in range(_fx_sparks.size() - 1, -1, -1):
		var s: Dictionary = _fx_sparks[i]
		s["t"] = float(s["t"]) + delta
		s["pos"] = (s["pos"] as Vector2) + (s["vel"] as Vector2) * delta
		s["vel"] = (s["vel"] as Vector2) * (1.0 - minf(0.9, delta * 4.5))
		if float(s["t"]) >= float(s["dur"]):
			_fx_sparks.remove_at(i)
	if need_draw:
		fx_root.queue_redraw()


func _on_enemy_died(_unit: EnemyUnit) -> void:
	if _finished or _wave_advancing:
		return
	_wave_advancing = true
	await get_tree().process_frame
	if not is_inside_tree() or _finished:
		return
	if get_tree().get_nodes_in_group("enemies").is_empty():
		current_wave += 1
		if current_wave < total_waves:
			_spawn_current_encounter()
		else:
			_finish_combat(true)
	else:
		_wave_advancing = false


func _on_player_defeated() -> void:
	if not _finished:
		_finish_combat(false)


func _draw_ultimate_fx() -> void:
	for r in _fx_rings:
		var p := clampf(float(r["t"]) / maxf(0.01, float(r["dur"])), 0.0, 1.0)
		var rad := lerpf(14.0, float(r["max_r"]), p)
		var rc: Color = r["col"]
		rc.a = (1.0 - p) * 0.90
		fx_root.draw_arc(r["pos"], rad, 0.0, TAU, 36, rc, 3.0 * (1.0 - p * 0.5), true)
	for s in _fx_sparks:
		var sp := clampf(float(s["t"]) / maxf(0.01, float(s["dur"])), 0.0, 1.0)
		var sc: Color = s["col"]
		sc.a = 1.0 - sp
		fx_root.draw_circle(s["pos"], 2.8 * (1.0 - sp * 0.5), sc)
	if _ult_fx_timer <= 0.0:
		return
	var p := 1.0 - (_ult_fx_timer / 0.85)
	var a := clampf(1.0 - p, 0.0, 1.0)
	var o := _ult_fx_origin
	match _ult_fx_disc:
		"reliure":
			for i in range(12):
				var ang := float(i) * TAU / 12.0 + p * 0.4
				var r := 60.0 + p * 220.0
				fx_root.draw_line(o - Vector2(cos(ang), sin(ang)) * r, o + Vector2(cos(ang), sin(ang)) * r, Color(0.84, 0.90, 1.0, a * 0.85), 2.5)
		"dissonance":
			for ring in range(3):
				var r := (45.0 + float(ring) * 35.0) + p * 185.0
				var pts := PackedVector2Array()
				for k in range(17):
					var ang := float(k) * TAU / 16.0
					var jag := 1.0 + (0.16 if k % 2 == 0 else -0.14)
					pts.append(o + Vector2(cos(ang), sin(ang)) * r * jag)
				fx_root.draw_polyline(pts, Color(0.95, 0.28, 0.22, a * 0.85), 3.0)
		"transmutation":
			for i in range(8):
				var ang := float(i) * TAU / 8.0 + p * 2.4
				var dist := 35.0 + p * 175.0
				var dp := o + Vector2(cos(ang), sin(ang)) * dist
				fx_root.draw_polygon(PackedVector2Array([dp + Vector2(0, -14), dp + Vector2(10, 0), dp + Vector2(0, 14), dp + Vector2(-10, 0)]), PackedColorArray([Color(0.96, 0.84, 0.45, a * 0.85)]))
		"horlogerie":
			var r := 40.0 + p * 210.0
			fx_root.draw_arc(o, r, 0.0, TAU, 48, Color(0.36, 0.90, 0.94, a * 0.9), 3.5)
			fx_root.draw_arc(o, r * 0.72, 0.0, TAU, 36, Color(0.95, 0.84, 0.45, a * 0.8), 2.0)
			fx_root.draw_line(o, o + Vector2(cos(-PI * 0.5 + p * 3.0), sin(-PI * 0.5 + p * 3.0)) * r, Color.WHITE * Color(1, 1, 1, a), 3.0)
		_:
			for i in range(14):
				var ang := float(i) * TAU / 14.0 + sin(p * 4.0) * 0.2
				var pos_b := o + Vector2(cos(ang) * (40.0 + p * 165.0), sin(ang) * (30.0 + p * 120.0) - p * 48.0)
				fx_root.draw_circle(pos_b, 6.0, Color(0.55, 0.82, 1.0, a * 0.85))


func _finish_combat(victory: bool) -> void:
	_finished = true
	_last_victory = victory
	pause_panel.visible = false
	AudioManager.set_backlash_muffle(false)
	var rank := _compute_rank() if victory else "E"
	result_panel.visible = true
	btn_retry.visible = not config.has("rift_floor")
	if victory:
		AudioManager.play_sfx("ui_confirm")
		ProgressionManager.record_stat("combats_won", 1)
		btn_retry.text = "↻ Rejouer (améliorer le Rang)"
		result_lbl.text = "VICTOIRE — RANG %s\nTemps : %02d:%02d\nCombo max / Parades & Esquives : %d coups · %d parades\nLoi du Diurne respectée : %s" % [
			rank, int(float(elapsed_time) / 60.0), int(elapsed_time) % 60, _max_combo, perfect_count, ("Oui (+Bonus)" if diurne_broken == 0 else "Non")
		]
	else:
		btn_retry.text = "↻ Réessayer le combat"
		result_lbl.text = "DÉFAITE — Vos souvenirs vacillent…\nAméliorez votre équipe ou maîtrisez la Parade [K] et l'Esquive [Espace]."


func _on_retry_pressed() -> void:
	AudioManager.play_sfx("ui_click")
	start_encounter(config)


func _compute_rank() -> String:
	var score := 100
	if elapsed_time > 90.0:
		score -= 20
	score += perfect_count * 12
	if diurne_broken > 0:
		score -= 25 * diurne_broken
	if score >= 120: return "SSS"
	elif score >= 100: return "SS"
	elif score >= 80: return "S"
	elif score >= 60: return "A"
	return "B"


func _on_continue_pressed() -> void:
	var victory := _last_victory
	combat_finished.emit(victory, {
		"rank": _compute_rank() if victory else "E",
		"time": elapsed_time,
		"perfect_count": perfect_count,
		"diurne_ok": diurne_broken == 0,
	})
