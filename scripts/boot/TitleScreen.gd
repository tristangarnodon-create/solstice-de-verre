extends Control
## Écran Titre — Solstice de Verre.

@onready var hero_art: TextureRect = $HBox/HeroSplash
@onready var btn_continue: Button = $HBox/Menu/BtnContinue
@onready var btn_new: Button = $HBox/Menu/BtnNew
@onready var btn_quit: Button = $HBox/Menu/BtnQuit


func _ready() -> void:
	AudioManager.play_music("theme_title")
	if ResourceLoader.exists("res://assets/hd/01_seraphine_valmont_hd.png"):
		hero_art.texture = load("res://assets/hd/01_seraphine_valmont_hd.png")
	btn_continue.visible = SaveManager.has_save()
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
