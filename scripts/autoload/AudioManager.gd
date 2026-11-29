extends Node
## Gestionnaire Audio Studio : OST bouclable avec crossfade, pool SFX, timbres vocaux et filtre Contrecoup.

var music_player_a: AudioStreamPlayer
var music_player_b: AudioStreamPlayer
var active_is_a: bool = true
var current_track: String = ""

var sfx_pool: Array[AudioStreamPlayer] = []
var voice_player: AudioStreamPlayer
var _stream_cache: Dictionary = {}

var music_bus_idx: int = -1
var sfx_bus_idx: int = -1
var voice_bus_idx: int = -1
var _lowpass_effect: AudioEffectLowPassFilter = null
var _backlash_active: bool = false
var _music_tween: Tween = null


func _ready() -> void:
	_setup_buses()
	music_player_a = AudioStreamPlayer.new()
	music_player_b = AudioStreamPlayer.new()
	music_player_a.bus = "Music"
	music_player_b.bus = "Music"
	add_child(music_player_a)
	add_child(music_player_b)

	for i in range(10):
		var sp := AudioStreamPlayer.new()
		sp.bus = "SFX"
		add_child(sp)
		sfx_pool.append(sp)

	voice_player = AudioStreamPlayer.new()
	voice_player.bus = "Voices"
	add_child(voice_player)

	apply_volumes()


func _setup_buses() -> void:
	for bus_name in ["Music", "SFX", "Voices"]:
		if AudioServer.get_bus_index(bus_name) == -1:
			var idx := AudioServer.bus_count
			AudioServer.add_bus(idx)
			AudioServer.set_bus_name(idx, bus_name)
	music_bus_idx = AudioServer.get_bus_index("Music")
	sfx_bus_idx = AudioServer.get_bus_index("SFX")
	voice_bus_idx = AudioServer.get_bus_index("Voices")

	_lowpass_effect = AudioEffectLowPassFilter.new()
	_lowpass_effect.cutoff_hz = 20000.0
	AudioServer.add_bus_effect(music_bus_idx, _lowpass_effect, 0)
	AudioServer.set_bus_effect_enabled(music_bus_idx, 0, false)


func apply_volumes() -> void:
	var s := SaveManager.settings
	_set_bus_vol(music_bus_idx, float(s.get("music_volume", 0.78)))
	_set_bus_vol(sfx_bus_idx, float(s.get("sfx_volume", 0.85)))
	_set_bus_vol(voice_bus_idx, float(s.get("voice_volume", 0.80)))


func _set_bus_vol(idx: int, linear: float) -> void:
	if idx < 0:
		return
	AudioServer.set_bus_volume_db(idx, linear_to_db(clampf(linear, 0.0001, 1.0)))


func _load_audio(path: String) -> AudioStream:
	if _stream_cache.has(path):
		return _stream_cache[path]
	if not ResourceLoader.exists(path):
		return null
	var st: AudioStream = load(path)
	if st is AudioStreamOggVorbis:
		st.loop = true
	_stream_cache[path] = st
	return st


func play_music(track_id: String, fade_sec: float = 0.8) -> void:
	if track_id == "" or track_id == current_track:
		return
	var path := "res://assets/audio/music/%s.ogg" % track_id
	var st := _load_audio(path)
	if st == null:
		return
	current_track = track_id
	var incoming := music_player_b if active_is_a else music_player_a
	var outgoing := music_player_a if active_is_a else music_player_b
	active_is_a = not active_is_a

	incoming.stream = st
	incoming.volume_db = -40.0
	if DisplayServer.get_name() != "headless":
		incoming.play()

	if _music_tween != null and _music_tween.is_valid():
		_music_tween.kill()
	_music_tween = create_tween()
	_music_tween.set_parallel(true)
	_music_tween.tween_property(incoming, "volume_db", 0.0, fade_sec)
	if outgoing.playing:
		_music_tween.tween_property(outgoing, "volume_db", -40.0, fade_sec)
		_music_tween.chain().tween_callback(outgoing.stop)


func play_sfx(sfx_id: String, pitch_jitter: float = 0.05) -> void:
	var path := "res://assets/audio/sfx/%s.ogg" % sfx_id
	if not ResourceLoader.exists(path):
		return
	var st: AudioStream = _stream_cache.get(path, null)
	if st == null:
		st = load(path)
		if st is AudioStreamOggVorbis:
			st.loop = false
		_stream_cache[path] = st
	if st == null:
		return
	if DisplayServer.get_name() == "headless":
		return
	for p in sfx_pool:
		if not p.playing:
			p.stream = st
			p.pitch_scale = randf_range(1.0 - pitch_jitter, 1.0 + pitch_jitter)
			p.play()
			return
	sfx_pool[0].stream = st
	sfx_pool[0].play()


func play_voice_blip(char_id: String) -> void:
	var path := "res://assets/audio/voices/%s_blip.ogg" % char_id
	if not ResourceLoader.exists(path):
		return
	var st: AudioStream = _stream_cache.get(path, null)
	if st == null:
		st = load(path)
		if st is AudioStreamOggVorbis:
			st.loop = false
		_stream_cache[path] = st
	if st != null and DisplayServer.get_name() != "headless":
		voice_player.stream = st
		voice_player.pitch_scale = randf_range(0.95, 1.06)
		voice_player.play()


func set_backlash_muffle(enabled: bool) -> void:
	if _backlash_active == enabled or music_bus_idx < 0:
		return
	_backlash_active = enabled
	AudioServer.set_bus_effect_enabled(music_bus_idx, 0, enabled)
	if enabled:
		_lowpass_effect.cutoff_hz = 620.0
	else:
		_lowpass_effect.cutoff_hz = 20000.0


func stop_all() -> void:
	current_track = ""
	if _music_tween != null and _music_tween.is_valid():
		_music_tween.kill()
	_music_tween = null
	for p in [music_player_a, music_player_b, voice_player]:
		if is_instance_valid(p):
			p.stop()
			p.stream = null
	for sp in sfx_pool:
		if is_instance_valid(sp):
			sp.stop()
			sp.stream = null
	_stream_cache.clear()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_PREDELETE:
		stop_all()


func _exit_tree() -> void:
	stop_all()
	if music_bus_idx >= 0 and AudioServer.get_bus_effect_count(music_bus_idx) > 0:
		AudioServer.remove_bus_effect(music_bus_idx, 0)
	_lowpass_effect = null
