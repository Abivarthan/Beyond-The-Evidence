extends Node
## Event-driven AudioManager autoload: clean buses (Music, SFX, Ambience, Voice, UI),
## pooled 2D & distance-attenuated 3D SFX with anti-spam cooldowns, dialogue ducking,
## mute/volume controls, zero continuous boot sine drones, and mobile lifecycle safety.

const MANIFEST_PATH := "res://audio/audio_manifest.json"
const BUS_MUSIC := "Music"
const BUS_SFX := "SFX"
const BUS_AMBIENCE := "Ambience"
const BUS_VOICE := "Voice"
const BUS_UI := "UI"

const COOLDOWN_BY_ID := {
	"ui_tap": 0.05,
	"footstep_road": 0.16,
	"footstep_dirt": 0.16,
	"dialogue_tick": 0.12,
	"horn_auto": 0.45,
	"horn_car": 0.45,
	"horn_bike": 0.35,
	"vehicle_horn": 0.45,
	"park_kids_play": 4.0,
	"tea_shop_murmur": 4.0,
}

signal quality_changed(preset: String)
signal mute_changed(muted: bool)

var music_volume: float = 0.70
var sfx_volume: float = 0.85
var voice_volume: float = 0.90
var ambience_volume: float = 0.72
var master_muted: bool = false
var graphics_quality: String = "medium"

var _manifest: Dictionary = {}
var _stream_cache: Dictionary = {}
var _last_play_msec: Dictionary = {}
var _active_music_id: String = ""
var _active_ambience_id: String = ""
var _dialogue_ducked: bool = false

var _music_a: AudioStreamPlayer
var _music_b: AudioStreamPlayer
var _using_music_a: bool = true
var _ambience_player: AudioStreamPlayer
var _voice_player: AudioStreamPlayer
var _sfx_pool: Array[AudioStreamPlayer] = []
var _sfx_3d_pool: Array[AudioStreamPlayer3D] = []
var _sfx_cursor: int = 0
var _sfx_3d_cursor: int = 0
var _duck_tween: Tween = null


func _ready() -> void:
	_ensure_buses()
	_setup_players()
	_load_manifest()
	# Respect Android platform defaultPreset silently while keeping desktop Crisp
	if OS.has_feature("mobile"):
		graphics_quality = "medium"
	_apply_bus_volumes()
	# Deliberately DO NOT start continuous music or ambience drones at boot.


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		AudioServer.set_bus_mute(0, true)
	elif what == NOTIFICATION_APPLICATION_RESUMED or what == NOTIFICATION_APPLICATION_FOCUS_IN:
		AudioServer.set_bus_mute(0, master_muted)


func _ensure_buses() -> void:
	for bus_name in [BUS_MUSIC, BUS_SFX, BUS_AMBIENCE, BUS_VOICE, BUS_UI]:
		if AudioServer.get_bus_index(bus_name) == -1:
			AudioServer.add_bus(AudioServer.bus_count)
			AudioServer.set_bus_name(AudioServer.bus_count - 1, bus_name)


func _setup_players() -> void:
	_music_a = AudioStreamPlayer.new()
	_music_a.bus = BUS_MUSIC
	_music_a.volume_db = -8.0
	add_child(_music_a)

	_music_b = AudioStreamPlayer.new()
	_music_b.bus = BUS_MUSIC
	_music_b.volume_db = -80.0
	add_child(_music_b)

	_ambience_player = AudioStreamPlayer.new()
	_ambience_player.bus = BUS_AMBIENCE
	_ambience_player.volume_db = -14.0
	add_child(_ambience_player)

	_voice_player = AudioStreamPlayer.new()
	_voice_player.bus = BUS_VOICE
	add_child(_voice_player)

	for i in range(6):
		var p := AudioStreamPlayer.new()
		p.bus = BUS_SFX
		add_child(p)
		_sfx_pool.append(p)

	for i in range(6):
		var p3d := AudioStreamPlayer3D.new()
		p3d.bus = BUS_SFX
		p3d.unit_size = 4.5
		p3d.max_distance = 36.0
		p3d.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		add_child(p3d)
		_sfx_3d_pool.append(p3d)


func _load_manifest() -> void:
	if not FileAccess.file_exists(MANIFEST_PATH):
		return
	var file := FileAccess.open(MANIFEST_PATH, FileAccess.READ)
	if file == null:
		return
	var parsed = JSON.parse_string(file.get_as_text())
	if typeof(parsed) == TYPE_DICTIONARY:
		_manifest = parsed


func set_music(track_id: String, fade_sec: float = 0.8) -> void:
	if track_id == _active_music_id:
		return
	_active_music_id = track_id
	var stream := _get_optional_stream("music", track_id)
	if stream == null:
		# Silence cleanly instead of playing an artificial sine drone.
		if _music_a.playing:
			_music_a.stop()
		if _music_b.playing:
			_music_b.stop()
		return

	var incoming := _music_b if _using_music_a else _music_a
	var outgoing := _music_a if _using_music_a else _music_b
	_using_music_a = not _using_music_a

	incoming.stream = stream
	incoming.volume_db = -40.0
	incoming.play()

	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(incoming, "volume_db", -10.0, fade_sec)
	if outgoing.playing:
		tw.tween_property(outgoing, "volume_db", -45.0, fade_sec)
		tw.chain().tween_callback(func(): outgoing.stop())


func set_ambience(amb_id: String) -> void:
	if amb_id == _active_ambience_id:
		return
	_active_ambience_id = amb_id
	var stream := _get_optional_stream("ambience", amb_id)
	if stream == null:
		if _ambience_player.playing:
			_ambience_player.stop()
		return
	_ambience_player.stream = stream
	_ambience_player.volume_db = -16.0
	_ambience_player.play()


func play_sfx(sfx_id: String, volume_offset_db: float = 0.0) -> void:
	if master_muted or sfx_volume <= 0.01:
		return
	if not _check_sfx_cooldown(sfx_id):
		return
	var stream := _get_sfx_stream(sfx_id)
	if stream == null:
		return
	var p := _sfx_pool[_sfx_cursor]
	_sfx_cursor = (_sfx_cursor + 1) % _sfx_pool.size()
	p.bus = BUS_UI if sfx_id.begins_with("ui_") or sfx_id.begins_with("notebook_") else BUS_SFX
	p.stream = stream
	p.volume_db = volume_offset_db
	p.pitch_scale = randf_range(0.96, 1.04) if sfx_id.begins_with("footstep_") else 1.0
	p.play()


func play_sfx_at(sfx_id: String, world_pos: Vector3, volume_offset_db: float = 0.0) -> void:
	if master_muted or sfx_volume <= 0.01:
		return
	if not _check_sfx_cooldown(sfx_id):
		return
	var stream := _get_sfx_stream(sfx_id)
	if stream == null:
		return
	var p3d := _sfx_3d_pool[_sfx_3d_cursor]
	_sfx_3d_cursor = (_sfx_3d_cursor + 1) % _sfx_3d_pool.size()
	p3d.global_position = world_pos
	p3d.stream = stream
	p3d.volume_db = volume_offset_db
	p3d.pitch_scale = randf_range(0.95, 1.05)
	p3d.play()


func set_dialogue_ducking(active: bool) -> void:
	if _dialogue_ducked == active:
		return
	_dialogue_ducked = active
	if _duck_tween and _duck_tween.is_running():
		_duck_tween.kill()
	_duck_tween = create_tween()
	var target_music_db := _linear_to_db(music_volume * (0.42 if active else 1.0))
	var target_amb_db := _linear_to_db(ambience_volume * (0.42 if active else 1.0))
	_set_bus_db(BUS_MUSIC, target_music_db)
	_set_bus_db(BUS_AMBIENCE, target_amb_db)


func play_voice_cue(speaker_id: String = "", mood: String = "neutral") -> void:
	if master_muted or voice_volume <= 0.01:
		return
	# Prefer a soft natural marimba cadence cue over harsh oscillator tones
	var s := _get_sfx_stream("dialogue_tick")
	if s == null:
		return
	var pitch := 1.0
	var key := speaker_id.to_lower()
	if key.contains("kavitha") or key.contains("meena") or key.contains("revathi") or key.contains("rani"):
		pitch = 1.16
	elif key.contains("murugan") or key.contains("muthu") or key.contains("constable"):
		pitch = 0.88
	if mood == "tense" or mood == "angry":
		pitch *= 1.06
	elif mood == "sad" or mood == "worried":
		pitch *= 0.94
	_voice_player.stream = s
	_voice_player.pitch_scale = clampf(pitch, 0.80, 1.25)
	_voice_player.volume_db = -6.0
	_voice_player.play()


func set_volumes(music_val: float, sfx_val: float, voice_val: float, amb_val: float = -1.0) -> void:
	music_volume = clampf(music_val, 0.0, 1.0)
	sfx_volume = clampf(sfx_val, 0.0, 1.0)
	voice_volume = clampf(voice_val, 0.0, 1.0)
	if amb_val >= 0.0:
		ambience_volume = clampf(amb_val, 0.0, 1.0)
	else:
		ambience_volume = clampf(music_volume * 0.9, 0.0, 1.0)
	_apply_bus_volumes()


func set_master_muted(muted: bool) -> void:
	master_muted = muted
	AudioServer.set_bus_mute(0, master_muted)
	mute_changed.emit(master_muted)


func set_graphics_quality(preset: String) -> void:
	var normalized := "low" if preset == "low" else "medium"
	if graphics_quality == normalized:
		return
	graphics_quality = normalized
	quality_changed.emit(graphics_quality)


func export_settings() -> Dictionary:
	return {
		"music_volume": music_volume,
		"sfx_volume": sfx_volume,
		"voice_volume": voice_volume,
		"ambience_volume": ambience_volume,
		"master_muted": master_muted,
		"graphics_quality": graphics_quality,
	}


func import_settings(data: Dictionary) -> void:
	if data.has("music_volume"):
		music_volume = clampf(float(data["music_volume"]), 0.0, 1.0)
	if data.has("sfx_volume"):
		sfx_volume = clampf(float(data["sfx_volume"]), 0.0, 1.0)
	if data.has("voice_volume"):
		voice_volume = clampf(float(data["voice_volume"]), 0.0, 1.0)
	if data.has("ambience_volume"):
		ambience_volume = clampf(float(data["ambience_volume"]), 0.0, 1.0)
	if data.has("master_muted"):
		set_master_muted(bool(data["master_muted"]))
	if data.has("graphics_quality"):
		set_graphics_quality(str(data["graphics_quality"]))
	_apply_bus_volumes()


func _apply_bus_volumes() -> void:
	var duck_mul := 0.42 if _dialogue_ducked else 1.0
	_set_bus_db(BUS_MUSIC, _linear_to_db(music_volume * duck_mul))
	_set_bus_db(BUS_AMBIENCE, _linear_to_db(ambience_volume * duck_mul))
	_set_bus_db(BUS_SFX, _linear_to_db(sfx_volume))
	_set_bus_db(BUS_UI, _linear_to_db(sfx_volume * 0.9))
	_set_bus_db(BUS_VOICE, _linear_to_db(voice_volume))


func _linear_to_db(v: float) -> float:
	return -80.0 if v <= 0.01 else linear_to_db(v)


func _set_bus_db(bus_name: String, db: float) -> void:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx >= 0:
		AudioServer.set_bus_volume_db(idx, db)


func _check_sfx_cooldown(sfx_id: String) -> bool:
	var cd_sec: float = float(COOLDOWN_BY_ID.get(sfx_id, 0.04))
	var now: int = Time.get_ticks_msec()
	var prev: int = int(_last_play_msec.get(sfx_id, -999999))
	if float(now - prev) / 1000.0 < cd_sec:
		return false
	_last_play_msec[sfx_id] = now
	return true


func _get_optional_stream(category: String, key: String) -> AudioStream:
	var cache_key := "%s/%s" % [category, key]
	if _stream_cache.has(cache_key):
		return _stream_cache[cache_key] as AudioStream
	var cat_dict: Dictionary = _manifest.get(category, {})
	var path: String = str(cat_dict.get(key, ""))
	if not path.is_empty() and ResourceLoader.exists(path):
		var loaded := load(path) as AudioStream
		if loaded:
			_stream_cache[cache_key] = loaded
			return loaded
	return null


func _get_sfx_stream(key: String) -> AudioStream:
	var cache_key := "sfx/%s" % key
	if _stream_cache.has(cache_key):
		return _stream_cache[cache_key] as AudioStream
	var cat_dict: Dictionary = _manifest.get("sfx", {})
	var path: String = str(cat_dict.get(key, ""))
	if not path.is_empty() and ResourceLoader.exists(path):
		var loaded := load(path) as AudioStream
		if loaded:
			_stream_cache[cache_key] = loaded
			return loaded
	return null
