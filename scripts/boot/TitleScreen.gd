extends Control
## Écran Titre V2.0 — Solstice de Verre :
## Cadran 03h59 animé, pluie cristalline, résumé de progression et lancement direct.

@onready var hero_art: TextureRect = $HBox/HeroSplash
@onready var dial: TextureRect = $ClockDial
@onready var save_info: Label = $HBox/Menu/SaveInfo
@onready var btn_continue: Button = $HBox/Menu/BtnContinue
@onready var btn_new: Button = $HBox/Menu/BtnNew
@onready var btn_quit: Button = $HBox/Menu/BtnQuit


func _ready() -> void:
	AudioManager.play_music("theme_title")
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
		AudioManager.play_sfx("ui_confirm")
		ProgressionManager.init_new_game()
		get_tree().change_scene_to_file("res://scenes/boot/GameRoot.tscn")
	)
	btn_quit.visible = not OS.has_feature("mobile")
	btn_quit.pressed.connect(func(): get_tree().quit())


func _process(delta: float) -> void:
	if dial:
		dial.rotation += delta * 0.12
