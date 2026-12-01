extends Control
## Paramètres, Performance (30+ FPS garanti), Tactile, Sauvegarde Export/Import et Packs DLC (.pck).

signal back_to_hub

@onready var btn_back: Button = $Margin/VBox/Header/BtnBack
@onready var s_music: HSlider = $Margin/VBox/List/MusicRow/Slider
@onready var s_sfx: HSlider = $Margin/VBox/List/SfxRow/Slider
@onready var s_voice: HSlider = $Margin/VBox/List/VoiceRow/Slider
@onready var btn_quality: Button = $Margin/VBox/List/PerfRow/BtnQuality
@onready var btn_fps: Button = $Margin/VBox/List/PerfRow/BtnFps
@onready var btn_fullscreen: Button = $Margin/VBox/List/PerfRow/BtnFullscreen
@onready var btn_touch: Button = $Margin/VBox/List/TouchRow/BtnTouch
@onready var s_touch_opacity: HSlider = $Margin/VBox/List/TouchOpacityRow/Slider
@onready var s_touch_scale: HSlider = $Margin/VBox/List/TouchScaleRow/Slider
@onready var save_edit: LineEdit = $Margin/VBox/List/SaveBox/SaveCode
@onready var btn_export: Button = $Margin/VBox/List/SaveBox/BtnExport
@onready var btn_import: Button = $Margin/VBox/List/SaveBox/BtnImport
@onready var dlc_lbl: Label = $Margin/VBox/List/DlcLbl
@onready var status_lbl: Label = $Margin/VBox/List/StatusLbl


func _ready() -> void:
	btn_back.pressed.connect(func(): back_to_hub.emit())
	s_music.value = float(SaveManager.settings.get("music_volume", 0.78))
	s_sfx.value = float(SaveManager.settings.get("sfx_volume", 0.85))
	s_voice.value = float(SaveManager.settings.get("voice_volume", 0.80))
	s_touch_opacity.value = float(SaveManager.settings.get("touch_opacity", 0.72))
	s_touch_scale.value = float(SaveManager.settings.get("touch_scale", 1.0))

	s_music.value_changed.connect(func(v): _set_vol("music_volume", v))
	s_sfx.value_changed.connect(func(v): _set_vol("sfx_volume", v))
	s_voice.value_changed.connect(func(v): _set_vol("voice_volume", v))
	s_touch_opacity.value_changed.connect(func(v):
		SaveManager.settings["touch_opacity"] = v
		SaveManager.save_settings()
		InputManager.input_mode_changed.emit(InputManager.current_mode)
	)
	s_touch_scale.value_changed.connect(func(v):
		SaveManager.settings["touch_scale"] = v
		SaveManager.save_settings()
		InputManager.input_mode_changed.emit(InputManager.current_mode)
	)

	btn_quality.pressed.connect(func():
		var cur: String = SaveManager.settings.get("quality_mode", "high")
		SaveManager.settings["quality_mode"] = "eco" if cur == "high" else "high"
		SaveManager.save_settings()
		_refresh_labels()
	)
	btn_fps.pressed.connect(func():
		SaveManager.settings["show_fps"] = not bool(SaveManager.settings.get("show_fps", false))
		SaveManager.save_settings()
		_refresh_labels()
	)
	btn_fullscreen.visible = not OS.has_feature("mobile")
	btn_fullscreen.pressed.connect(func():
		SaveManager.settings["fullscreen"] = not bool(SaveManager.settings.get("fullscreen", false))
		SaveManager.save_settings()
		SaveManager.apply_display_mode()
		_refresh_labels()
	)
	btn_touch.pressed.connect(func():
		InputManager.force_touch_overlay = not InputManager.force_touch_overlay
		InputManager.input_mode_changed.emit(InputManager.current_mode)
		_refresh_labels()
	)
	btn_export.pressed.connect(func():
		save_edit.text = SaveManager.export_save_string(ProgressionManager.state)
		DisplayServer.clipboard_set(save_edit.text)
		status_lbl.text = "Code de sauvegarde copié dans le presse-papiers !"
	)
	btn_import.pressed.connect(func():
		var data := SaveManager.import_save_string(save_edit.text)
		if data.is_empty():
			status_lbl.text = "⚠ Code de sauvegarde invalide ou corrompu."
		else:
			ProgressionManager.import_state(data)
			status_lbl.text = "✓ Sauvegarde importée avec succès !"
	)
	_refresh_labels()


func _set_vol(key: String, val: float) -> void:
	SaveManager.settings[key] = val
	SaveManager.save_settings()
	AudioManager.apply_volumes()


func _refresh_labels() -> void:
	var q: String = SaveManager.settings.get("quality_mode", "high")
	btn_quality.text = "Qualité Graphique : %s" % ("Haute (Particules)" if q == "high" else "Éco (30+ FPS Mobile)")
	btn_fps.text = "Compteur FPS : %s" % ("Activé" if bool(SaveManager.settings.get("show_fps", false)) else "Désactivé")
	btn_fullscreen.text = "Plein Écran : %s" % ("Activé" if bool(SaveManager.settings.get("fullscreen", false)) else "Désactivé")
	btn_touch.text = "Overlay Tactile : %s" % ("Forcé (Activé)" if InputManager.force_touch_overlay else "Auto (Détection)")
	var packs := GameData.loaded_dlc_packs
	var app_ver: String = str(ProjectSettings.get_setting("application/config/version", "1.0.0"))
	dlc_lbl.text = "Extensions (.pck dans user://dlc/) chargées : %s" % (", ".join(packs) if not packs.is_empty() else "Aucune (jeu de base v%s)" % app_ver)
