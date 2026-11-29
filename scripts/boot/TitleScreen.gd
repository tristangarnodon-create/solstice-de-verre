extends Control
## Écran Titre V3.0 Studio — Solstice de Verre :
## Panorama nocturne pixel art 32-bit, Séraphine HD, cadran 03h59 animé et Options accessibles dès le menu.

@onready var bg_art: TextureRect = $BG
@onready var hero_art: TextureRect = $HBox/HeroSplash
@onready var dial: TextureRect = $ClockDial
@onready var save_info: Label = $HBox/Menu/SaveInfo
@onready var btn_continue: Button = $HBox/Menu/BtnContinue
@onready var btn_new: Button = $HBox/Menu/BtnNew
@onready var btn_options: Button = $HBox/Menu/BtnOptions
@onready var btn_quit: Button = $HBox/Menu/BtnQuit
@onready var settings_modal: Control = $SettingsModal
@onready var confirm_modal: PanelContainer = $ConfirmNewModal
@onready var btn_cancel_new: Button = $ConfirmNewModal/Margin/VBox/Buttons/BtnCancelNew
@onready var btn_confirm_new: Button = $ConfirmNewModal/Margin/VBox/Buttons/BtnConfirmNew

var _settings_scene := preload("res://scenes/ui/SettingsScreen.tscn")


func _ready() -> void:
	settings_modal.visible = false
	confirm_modal.visible = false
	AudioManager.play_music("theme_title")
	if ResourceLoader.exists("res://assets/pixel/ui/title_bg.png"):
		bg_art.texture = load("res://assets/pixel/ui/title_bg.png")
	if ResourceLoader.exists("res://assets/hd/01_seraphine_valmont_hd.png"):
		hero_art.texture = load("res://assets/hd/01_seraphine_valmont_hd.png")
	if dial and ResourceLoader.exists("res://assets/pixel/ui/clock_dial.png"):
		dial.texture = load("res://assets/pixel/ui/clock_dial.png")
		dial.pivot_offset = dial.size * 0.5

	var has_s := SaveManager.has_save()
	btn_continue.visible = has_s
	if has_s:
		var ch_done: int = ProgressionManager.state.get("completed_chapters", []).size()
		var owned_cnt: int = ProgressionManager.state.get("owned_chars", {}).size()
		save_info.text = "Sauvegarde locale : Acte %d · %d/16 Chapitres · %d/24 Personnages" % [
			ProgressionManager.current_act, ch_done, owned_cnt
		]
	else:
		save_info.text = "Édition Complète — 24 Personnages · 4 Actes · 100 % Hors-Ligne"

	btn_continue.pressed.connect(func():
		AudioManager.play_sfx("ui_confirm")
		get_tree().change_scene_to_file("res://scenes/boot/GameRoot.tscn")
	)
	btn_new.pressed.connect(func():
		if SaveManager.has_save():
			AudioManager.play_sfx("ui_click")
			confirm_modal.visible = true
		else:
			AudioManager.play_sfx("ui_confirm")
			ProgressionManager.init_new_game()
			get_tree().change_scene_to_file("res://scenes/boot/GameRoot.tscn")
	)
	btn_cancel_new.pressed.connect(func():
		AudioManager.play_sfx("ui_click")
		confirm_modal.visible = false
	)
	btn_confirm_new.pressed.connect(func():
		AudioManager.play_sfx("ui_confirm")
		confirm_modal.visible = false
		ProgressionManager.init_new_game()
		get_tree().change_scene_to_file("res://scenes/boot/GameRoot.tscn")
	)
	btn_options.pressed.connect(_open_options)
	btn_quit.visible = not OS.has_feature("mobile")
	btn_quit.pressed.connect(func(): get_tree().quit())
	(btn_continue if btn_continue.visible else btn_new).grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause"):
		if settings_modal.visible:
			get_viewport().set_input_as_handled()
			AudioManager.play_sfx("ui_click")
			settings_modal.visible = false
			for c in settings_modal.get_children():
				c.queue_free()
		elif confirm_modal.visible:
			get_viewport().set_input_as_handled()
			AudioManager.play_sfx("ui_click")
			confirm_modal.visible = false


func _open_options() -> void:
	AudioManager.play_sfx("ui_click")
	for c in settings_modal.get_children():
		c.queue_free()
	var st := _settings_scene.instantiate()
	settings_modal.add_child(st)
	settings_modal.visible = true
	st.back_to_hub.connect(func():
		settings_modal.visible = false
		st.queue_free()
	)


func _process(delta: float) -> void:
	if dial:
		dial.rotation += delta * 0.12
