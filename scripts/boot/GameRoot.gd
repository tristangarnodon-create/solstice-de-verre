extends Control
## Orchestrateur principal V2.0 reliant Hub, Campagne, Quartiers, Combat,
## Dialogue non-passable, Gacha, Roster, Faille 63e Minute, Boss Rush, Archives et Paramètres.

@onready var stage: Node = $Stage
@onready var dialogue: Control = $DialogueLayer/DialogueOverlay
@onready var transition_fade: ColorRect = $OverlayHUD/TransitionFade
@onready var fps_label: Label = $OverlayHUD/FpsLabel
var _fade_tween: Tween = null

var _active_screen: Node = null
var _pending_chapter: Dictionary = {}
var _combat_context: String = "" # "chapter" | "rift" | "boss_rush" | "patrol"
var _current_screen_key: String = ""

var _scenes := {
	"hub": preload("res://scenes/hub/LivingHub.tscn"),
	"campaign": preload("res://scenes/story/CampaignScreen.tscn"),
	"districts": preload("res://scenes/world/DistrictMap.tscn"),
	"combat": preload("res://scenes/combat/CombatArena.tscn"),
	"gacha": preload("res://scenes/gacha/GachaScreen.tscn"),
	"roster": preload("res://scenes/roster/RosterScreen.tscn"),
	"rift": preload("res://scenes/endgame/RiftRoguelite.tscn"),
	"boss_rush": preload("res://scenes/endgame/BossRush.tscn"),
	"archives": preload("res://scenes/ui/ArchivesScreen.tscn"),
	"missions": preload("res://scenes/ui/MissionsScreen.tscn"),
	"settings": preload("res://scenes/ui/SettingsScreen.tscn"),
}


func _ready() -> void:
	dialogue.visible = false
	if not ("act1_ch1" in ProgressionManager.state.get("completed_chapters", [])):
		var ch1 := GameData.get_chapter("act1_ch1")
		if not ch1.is_empty():
			_show_hub()
			_run_chapter(ch1)
			return
	_show_hub()


func _process(_delta: float) -> void:
	if is_instance_valid(fps_label):
		var show_fps: bool = bool(SaveManager.settings.get("show_fps", false))
		fps_label.visible = show_fps
		if show_fps:
			fps_label.text = "%d FPS" % Engine.get_frames_per_second()


func _swap_screen(key: String, before_add: Callable = Callable()) -> Node:
	_current_screen_key = key
	if _active_screen and is_instance_valid(_active_screen):
		_active_screen.queue_free()
	var inst: Node = _scenes[key].instantiate()
	if before_add.is_valid():
		before_add.call(inst)
	stage.add_child(inst)
	_active_screen = inst
	if is_instance_valid(transition_fade) and is_inside_tree():
		if _fade_tween and _fade_tween.is_valid():
			_fade_tween.kill()
		transition_fade.color.a = 0.72
		_fade_tween = create_tween()
		_fade_tween.tween_property(transition_fade, "color:a", 0.0, 0.18).set_trans(Tween.TRANS_SINE)
	return inst


func _unhandled_input(event: InputEvent) -> void:
	if dialogue.visible:
		return
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause"):
		if _current_screen_key != "" and _current_screen_key != "hub" and _current_screen_key != "combat":
			get_viewport().set_input_as_handled()
			AudioManager.play_sfx("ui_click")
			_show_hub()


func _show_hub() -> void:
	var hub := _swap_screen("hub")
	hub.open_campaign.connect(_show_campaign)
	hub.open_districts.connect(_show_districts)
	hub.open_gacha.connect(_show_gacha)
	hub.open_roster.connect(_show_roster)
	hub.open_rift.connect(_show_rift)
	hub.open_boss_rush.connect(_show_boss_rush)
	hub.open_archives.connect(_show_archives)
	hub.open_missions.connect(_show_missions)
	hub.open_settings.connect(_show_settings)
	hub.start_affinity_dialogue.connect(_run_affinity_chapter)


func _show_campaign() -> void:
	var camp := _swap_screen("campaign")
	camp.back_to_hub.connect(_show_hub)
	camp.launch_chapter.connect(_run_chapter)


func _show_districts() -> void:
	var dist := _swap_screen("districts")
	dist.exit_to_hub.connect(_show_hub)
	dist.start_patrol_combat.connect(func(cfg):
		_combat_context = "patrol"
		_start_combat(cfg)
	)


func _show_gacha() -> void:
	var g := _swap_screen("gacha")
	g.back_to_hub.connect(_show_hub)


func _show_roster() -> void:
	var r := _swap_screen("roster")
	r.back_to_hub.connect(_show_hub)


func _show_rift() -> void:
	var rf := _swap_screen("rift")
	rf.back_to_hub.connect(_show_hub)
	rf.launch_rift_combat.connect(func(cfg):
		_combat_context = "rift"
		_start_combat(cfg)
	)


func _show_boss_rush() -> void:
	var br := _swap_screen("boss_rush")
	br.back_to_hub.connect(_show_hub)
	br.launch_boss.connect(func(cfg):
		_combat_context = "boss_rush"
		_start_combat(cfg)
	)


func _show_archives() -> void:
	var ar := _swap_screen("archives")
	ar.back_to_hub.connect(_show_hub)


func _show_missions() -> void:
	var ms := _swap_screen("missions")
	ms.back_to_hub.connect(_show_hub)


func _show_settings() -> void:
	var st := _swap_screen("settings")
	st.back_to_hub.connect(_show_hub)


func _run_chapter(ch: Dictionary) -> void:
	_pending_chapter = ch
	var lines: Array = ch.get("dialogue", [])
	for conn in dialogue.sequence_finished.get_connections():
		dialogue.sequence_finished.disconnect(conn["callable"])
	dialogue.sequence_finished.connect(_on_chapter_dialogue_done, CONNECT_ONE_SHOT)
	dialogue.start_dialogue(lines, {
		"district": ch.get("district", "grande_verriere"),
		"white_hour": bool(ch.get("white_hour", true)),
	})


func _on_chapter_dialogue_done() -> void:
	var ch := _pending_chapter
	var combat_cfg: Variant = ch.get("combat", null)
	if combat_cfg is Dictionary and not combat_cfg.is_empty():
		var cfg: Dictionary = combat_cfg.duplicate(true)
		cfg["district"] = ch.get("district", "pont_brise")
		cfg["chapter_id"] = ch.get("id", "")
		_combat_context = "chapter"
		_start_combat(cfg)
	else:
		ProgressionManager.complete_chapter(ch["id"])
		_show_campaign()


func _run_affinity_chapter(char_id: String) -> void:
	var q: Dictionary = GameData.affinity_quests.get(char_id, {})
	if q.is_empty():
		return
	for conn in dialogue.sequence_finished.get_connections():
		dialogue.sequence_finished.disconnect(conn["callable"])
	dialogue.sequence_finished.connect(func():
		ProgressionManager.complete_affinity_quest(char_id)
		_show_hub()
	, CONNECT_ONE_SHOT)
	dialogue.start_dialogue(q.get("dialogue", []), {
		"district": "hub_refuge",
		"white_hour": bool(ProgressionManager.state.get("is_white_hour", true)),
	})


func _start_combat(cfg: Dictionary) -> void:
	# Passage de config AVANT _ready() -> élimine tout double-spawn !
	var arena := _swap_screen("combat", func(inst): inst.config = cfg)
	arena.combat_finished.connect(func(victory: bool, stats: Dictionary):
		if _combat_context == "chapter":
			if victory and not _pending_chapter.is_empty():
				ProgressionManager.complete_chapter(_pending_chapter["id"])
			_show_campaign()
		elif _combat_context == "rift":
			if victory:
				ProgressionManager.advance_rift_run()
			else:
				ProgressionManager.reset_rift_run()
			_show_rift()
		elif _combat_context == "boss_rush":
			if victory:
				ProgressionManager.record_boss_rank(cfg.get("boss_rush_id", ""), stats.get("rank", "B"))
			_show_boss_rush()
		else:
			if victory:
				ProgressionManager.add_pearls(80)
				ProgressionManager.add_mnemonic_ink(15)
				ProgressionManager.save_now()
			_show_districts()
	)
