extends Node
## Gestionnaire de sauvegarde locale sécurisée avec checksum SHA-256, backup et export/import Base64.

const SAVE_PATH := "user://save_slot_1.dat"
const SAVE_TMP_PATH := "user://save_slot_1.tmp"
const BACKUP_PATH := "user://save_slot_1.bak"
const SETTINGS_PATH := "user://settings.json"
const SETTINGS_TMP_PATH := "user://settings.tmp"
const SAVE_SALT := "SOLSTICE_DE_VERRE_03H59_VAL_DORPHEE"
const SAVE_VERSION := 1

var settings: Dictionary = {
	"music_volume": 0.78,
	"sfx_volume": 0.85,
	"voice_volume": 0.80,
	"quality_mode": "high", # "high" ou "eco" (garantit 30+ FPS partout)
	"touch_opacity": 0.72,
	"touch_scale": 1.0,
	"fullscreen": false,
	"show_fps": false,
}


func _ready() -> void:
	load_settings()
	apply_display_mode()


func apply_display_mode() -> void:
	if DisplayServer.get_name() == "headless" or OS.has_feature("mobile"):
		return
	var target_mode := DisplayServer.WINDOW_MODE_FULLSCREEN if bool(settings.get("fullscreen", false)) else DisplayServer.WINDOW_MODE_WINDOWED
	if DisplayServer.window_get_mode() != target_mode:
		DisplayServer.window_set_mode(target_mode)


func save_settings() -> void:
	var raw := JSON.stringify(settings, "\t")
	var ft := FileAccess.open(SETTINGS_TMP_PATH, FileAccess.WRITE)
	if ft:
		ft.store_string(raw)
		ft.close()
		var err := DirAccess.rename_absolute(ProjectSettings.globalize_path(SETTINGS_TMP_PATH), ProjectSettings.globalize_path(SETTINGS_PATH))
		if err == OK:
			return
	var f := FileAccess.open(SETTINGS_PATH, FileAccess.WRITE)
	if f:
		f.store_string(raw)
		f.close()


func _parse_json_dict(raw: String) -> Dictionary:
	if raw.strip_edges() == "":
		return {}
	var j := JSON.new()
	if j.parse(raw) != OK:
		return {}
	return j.data if typeof(j.data) == TYPE_DICTIONARY else {}


func load_settings() -> void:
	if FileAccess.file_exists(SETTINGS_PATH):
		var parsed := _parse_json_dict(FileAccess.get_file_as_string(SETTINGS_PATH))
		for k in parsed.keys():
			settings[k] = parsed[k]


func _compute_signature(payload_json: String) -> String:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update((payload_json + "|" + SAVE_SALT).to_utf8_buffer())
	return ctx.finish().hex_encode()


func _is_valid_save_raw(raw: String) -> bool:
	var env := _parse_json_dict(raw)
	if env.is_empty():
		return false
	var payload: String = str(env.get("payload", ""))
	var sig: String = str(env.get("sig", ""))
	if payload == "" or sig != _compute_signature(payload):
		return false
	var wrapper := _parse_json_dict(payload)
	return wrapper.has("data")


func save_game(state: Dictionary) -> bool:
	var wrapper := {
		"version": SAVE_VERSION,
		"saved_at": Time.get_unix_time_from_system(),
		"data": state,
	}
	var payload := JSON.stringify(wrapper)
	var envelope := {
		"sig": _compute_signature(payload),
		"payload": payload,
	}
	var raw := JSON.stringify(envelope)

	if FileAccess.file_exists(SAVE_PATH):
		var old_raw := FileAccess.get_file_as_string(SAVE_PATH)
		if _is_valid_save_raw(old_raw):
			var fb := FileAccess.open(BACKUP_PATH, FileAccess.WRITE)
			if fb:
				fb.store_string(old_raw)
				fb.close()

	var ft := FileAccess.open(SAVE_TMP_PATH, FileAccess.WRITE)
	if ft == null:
		return false
	ft.store_string(raw)
	ft.close()
	var err := DirAccess.rename_absolute(ProjectSettings.globalize_path(SAVE_TMP_PATH), ProjectSettings.globalize_path(SAVE_PATH))
	if err == OK:
		return true

	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(raw)
	f.close()
	return true


func load_game() -> Dictionary:
	for path in [SAVE_PATH, BACKUP_PATH]:
		if not FileAccess.file_exists(path):
			continue
		var raw := FileAccess.get_file_as_string(path)
		var env := _parse_json_dict(raw)
		if env.is_empty():
			continue
		var payload: String = str(env.get("payload", ""))
		var sig: String = str(env.get("sig", ""))
		if payload != "" and sig == _compute_signature(payload):
			var wrapper := _parse_json_dict(payload)
			if wrapper.has("data") and typeof(wrapper["data"]) == TYPE_DICTIONARY:
				return wrapper["data"]
	return {}


func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH) or FileAccess.file_exists(BACKUP_PATH)


func delete_save() -> void:
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(SAVE_PATH)
	if FileAccess.file_exists(BACKUP_PATH):
		DirAccess.remove_absolute(BACKUP_PATH)


func export_save_string(state: Dictionary) -> String:
	var payload := JSON.stringify({"version": SAVE_VERSION, "data": state})
	var env := JSON.stringify({"sig": _compute_signature(payload), "payload": payload})
	return Marshalls.utf8_to_base64(env)


func import_save_string(b64: String) -> Dictionary:
	var cleaned := b64.strip_edges()
	if cleaned == "":
		return {}
	var raw := Marshalls.base64_to_utf8(cleaned)
	var env := _parse_json_dict(raw)
	if env.is_empty():
		return {}
	var payload: String = str(env.get("payload", ""))
	var sig: String = str(env.get("sig", ""))
	if payload == "" or sig != _compute_signature(payload):
		return {}
	var wrapper := _parse_json_dict(payload)
	if wrapper.has("data") and typeof(wrapper["data"]) == TYPE_DICTIONARY:
		var data: Dictionary = wrapper["data"]
		save_game(data)
		return data
	return {}
