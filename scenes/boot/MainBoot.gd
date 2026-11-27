extends Control

func _ready() -> void:
	await get_tree().process_frame
	if ResourceLoader.exists("res://scenes/boot/TitleScreen.tscn"):
		get_tree().change_scene_to_file("res://scenes/boot/TitleScreen.tscn")
