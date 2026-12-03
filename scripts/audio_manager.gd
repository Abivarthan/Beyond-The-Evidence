extends Node
## Lightweight AudioManager autoload handling Music crossfades, Ambience layers, SFX,
## separate saved Music / SFX / Voice volume sliders, graphics presets, and Android pause/resume.
## Reads optional drop-in .ogg/.wav paths from res://audio/audio_manifest.json; falls back cleanly to pre-baked soft PCM clips.

const SETTINGS_PATH := "user://settings.cfg"
const MANIFEST_PATH := "res://audio/audio_manifest.json"

signal quality_changed(preset: String)

var music_volume: float = 0.75
var sfx_volume: float = 0.85
var voice_volume: float = 0.90
var graphics_quality: String = "medium" # "low" | "medium"

var _manifest: Dictionary = {}
var _stream_cache: Dictionary = {}

var _music_a: AudioStreamPlayer
var _music_b: AudioStreamPlayer
var _music_active_is_a: bool = true
var _current_music_id: String = ""
var _music_tween: Tween = null

var _ambience_player: AudioStreamPlayer
var _current_ambience_id: String = ""

var _sfx_pool: Array[AudioStreamPlayer] = []
var _sfx_cursor: int = 0
var _voice_player: AudioStreamPlayer
var _paused_by_os: bool = false


func _ready() -> void:
	_setup_audio_buses()
	_setup_players()
	_load_manifest()
	_load_settings()
	_apply_bus_volumes()
	set_music("calm_town")
	set_ambience("town_day")


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_paused_by_os = true
		_set_all_paused(true)
	elif what == NOTIFICATION_APPLICATION_RESUMED or what == NOTIFICATION_APPLICATION_FOCUS_IN:
		_paused_by_os = false
		_set_all_paused(false)


func _setup_audio_buses() -> void:
	for bus_name in ["Music", "SFX", "Voice"]:
		if AudioServer.get_bus_index(bus_name) == -1:
			var idx: int = AudioServer.bus_count
			AudioServer.add_bus(idx)
			AudioServer.set_bus_name(idx, bus_name)
			AudioServer.set_bus_send(idx, "Master")


func _setup_players() -> void:
	_music_a = AudioStreamPlayer.new()
	_music_a.bus = "Music"
	add_child(_music_a)

	_music_b = AudioStreamPlayer.new()
	_music_b.bus = "Music"
	add_child(_music_b)

	_ambience_player = AudioStreamPlayer.new()
	_ambience_player.bus = "SFX"
	_ambience_player.volume_db = -10.0
	add_child(_ambience_player)

	for i in range(6):
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		_sfx_pool.append(p)

	_voice_player = AudioStreamPlayer.new()
	_voice_player.bus = "Voice"
	add_child(_voice_player)


func _load_manifest() -> void:
	if not FileAccess.file_exists(MANIFEST_PATH):
		return
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST_PATH))
	if typeof(parsed) == TYPE_DICTIONARY:
		_manifest = parsed


func set_volumes(music_val: float, sfx_val: float, voice_val: float, save_now: bool = true) -> void:
	music_volume = clampf(music_val, 0.0, 1.0)
	sfx_volume = clampf(sfx_val, 0.0, 1.0)
	voice_volume = clampf(voice_val, 0.0, 1.0)
	_apply_bus_volumes()
	if save_now:
		_save_settings()


func set_graphics_quality(preset: String, save_now: bool = true) -> void:
	var norm: String = "low" if preset == "low" else "medium"
	graphics_quality = norm
	quality_changed.emit(graphics_quality)
	if save_now:
		_save_settings()


func _apply_bus_volumes() -> void:
	_set_bus_linear("Music", music_volume)
	_set_bus_linear("SFX", sfx_volume)
	_set_bus_linear("Voice", voice_volume)


func _set_bus_linear(bus_name: String, lin: float) -> void:
	var idx: int = AudioServer.get_bus_index(bus_name)
	if idx == -1:
		return
	AudioServer.set_bus_mute(idx, lin <= 0.005)
	AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(0.005, lin)))


func set_music(track_id: String) -> void:
	if track_id == _current_music_id or track_id.is_empty():
		return
	_current_music_id = track_id
	var stream: AudioStream = _resolve_stream("music", track_id)
	if stream == null:
		return

	var incoming: AudioStreamPlayer = _music_b if _music_active_is_a else _music_a
	var outgoing: AudioStreamPlayer = _music_a if _music_active_is_a else _music_b
	_music_active_is_a = not _music_active_is_a

	incoming.stream = stream
	incoming.volume_db = -28.0
	incoming.play()

	if _music_tween and _music_tween.is_valid():
		_music_tween.kill()
	_music_tween = create_tween().set_parallel(true)
	_music_tween.tween_property(incoming, "volume_db", -8.0, 1.1)
	if outgoing.playing:
		_music_tween.tween_property(outgoing, "volume_db", -34.0, 1.0)
		_music_tween.chain().tween_callback(func(): outgoing.stop())


func set_ambience(amb_id: String) -> void:
	if amb_id == _current_ambience_id or amb_id.is_empty():
		return
	_current_ambience_id = amb_id
	var stream: AudioStream = _resolve_stream("ambience", amb_id)
	if stream:
		_ambience_player.stream = stream
		_ambience_player.play()


func play_sfx(sfx_id: String, volume_db_offset: float = 0.0) -> void:
	if _paused_by_os or sfx_id.is_empty():
		return
	var stream: AudioStream = _resolve_stream("sfx", sfx_id)
	if stream == null:
		return
	var p: AudioStreamPlayer = _sfx_pool[_sfx_cursor]
	_sfx_cursor = (_sfx_cursor + 1) % _sfx_pool.size()
	p.stream = stream
	p.volume_db = volume_db_offset
	p.play()


func play_voice(path: String) -> void:
	_voice_player.stop()
	if path.is_empty() or not ResourceLoader.exists(path):
		return
	var stream := ResourceLoader.load(path) as AudioStream
	if stream:
		_voice_player.stream = stream
		_voice_player.play()


func _set_all_paused(paused: bool) -> void:
	_music_a.stream_paused = paused
	_music_b.stream_paused = paused
	_ambience_player.stream_paused = paused
	_voice_player.stream_paused = paused
	for p in _sfx_pool:
		p.stream_paused = paused


func _resolve_stream(category: String, id: String) -> AudioStream:
	var cache_key: String = "%s::%s" % [category, id]
	if _stream_cache.has(cache_key):
		return _stream_cache[cache_key]

	var cat_dict: Dictionary = _manifest.get(category, {})
	var path: String = str(cat_dict.get(id, ""))
	if not path.is_empty() and ResourceLoader.exists(path):
		var loaded := ResourceLoader.load(path) as AudioStream
		if loaded:
			_stream_cache[cache_key] = loaded
			return loaded

	var baked: AudioStream = _generate_fallback_stream(category, id)
	_stream_cache[cache_key] = baked
	return baked


func _generate_fallback_stream(category: String, id: String) -> AudioStreamWAV:
	# Tiny offline-baked 8-bit PCM streams (looped pads for music/ambience, short chimes/clicks for SFX).
	var sample_rate: int = 16000
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_8_BITS
	wav.mix_rate = sample_rate
	wav.stereo = false

	if category == "music":
		var dur: float = 4.0
		var count: int = int(float(sample_rate) * dur)
		var buf := PackedByteArray()
		buf.resize(count)
		var base_f: float = 220.0
		var fifth_f: float = 330.0
		if id == "investigation":
			base_f = 196.0
			fifth_f = 293.66
		elif id == "tense_scene":
			base_f = 146.83
			fifth_f = 207.65
		for i in range(count):
			var t: float = float(i) / float(sample_rate)
			var pulse: float = 0.55 + 0.45 * sin(TAU * 0.5 * t)
			var val: float = (sin(TAU * base_f * t) * 0.14 + sin(TAU * fifth_f * t) * 0.08) * pulse
			buf[i] = int(clampf(val * 127.0 + 128.0, 0.0, 255.0))
		wav.data = buf
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_end = count
		return wav

	if category == "ambience":
		var dur_a: float = 3.0
		var count_a: int = int(float(sample_rate) * dur_a)
		var buf_a := PackedByteArray()
		buf_a.resize(count_a)
		var hum_f: float = 110.0 if id == "town_night" else (85.0 if id == "crime_scene" else 130.0)
		for i in range(count_a):
			var t: float = float(i) / float(sample_rate)
			var val: float = sin(TAU * hum_f * t) * 0.05 + sin(TAU * (hum_f * 1.5) * t) * 0.025
			buf_a[i] = int(clampf(val * 127.0 + 128.0, 0.0, 255.0))
		wav.data = buf_a
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_end = count_a
		return wav

	# Short crisp SFX
	var sfx_dur: float = 0.14
	var f1: float = 520.0
	var f2: float = 680.0
	var gain: float = 0.28
	match id:
		"ui_tap":
			sfx_dur = 0.06; f1 = 760.0; f2 = 760.0; gain = 0.22
		"notebook_open":
			sfx_dur = 0.12; f1 = 440.0; f2 = 660.0
		"notebook_close":
			sfx_dur = 0.11; f1 = 620.0; f2 = 420.0
		"evidence_pickup":
			sfx_dur = 0.18; f1 = 660.0; f2 = 990.0
		"doorbell":
			sfx_dur = 0.35; f1 = 659.25; f2 = 523.25
		"coin_gain":
			sfx_dur = 0.20; f1 = 880.0; f2 = 1318.5
		"coin_loss":
			sfx_dur = 0.22; f1 = 360.0; f2 = 240.0
		"purchase_confirm":
			sfx_dur = 0.26; f1 = 587.3; f2 = 880.0
		"cinematic_sting":
			sfx_dur = 0.45; f1 = 220.0; f2 = 196.0; gain = 0.32
		"vehicle_horn":
			sfx_dur = 0.22; f1 = 392.0; f2 = 493.88; gain = 0.30
		"footstep_road":
			sfx_dur = 0.07; f1 = 150.0; f2 = 95.0; gain = 0.18
		"footstep_dirt":
			sfx_dur = 0.08; f1 = 120.0; f2 = 80.0; gain = 0.16

	var sc: int = int(float(sample_rate) * sfx_dur)
	var sbuf := PackedByteArray()
	sbuf.resize(sc)
	for i in range(sc):
		var t: float = float(i) / float(sample_rate)
		var freq: float = f1 if t < (sfx_dur * 0.45) else f2
		var env: float = clampf(1.0 - (t / sfx_dur), 0.0, 1.0)
		var v: float = sin(TAU * freq * t) * env * gain
		sbuf[i] = int(clampf(v * 127.0 + 128.0, 0.0, 255.0))
	wav.data = sbuf
	return wav


func _load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) == OK:
		music_volume = float(cfg.get_value("audio", "music_volume", 0.75))
		sfx_volume = float(cfg.get_value("audio", "sfx_volume", 0.85))
		voice_volume = float(cfg.get_value("audio", "voice_volume", 0.90))
		graphics_quality = str(cfg.get_value("graphics", "quality", "medium"))


func _save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS_PATH)
	cfg.set_value("audio", "music_volume", music_volume)
	cfg.set_value("audio", "sfx_volume", sfx_volume)
	cfg.set_value("audio", "voice_volume", voice_volume)
	cfg.set_value("graphics", "quality", graphics_quality)
	cfg.save(SETTINGS_PATH)
