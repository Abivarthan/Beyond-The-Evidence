extends Control
## Lightweight in-engine scripted Camera3D + Tween + Subtitle & optional Voice Director.
## Pauses safely on Android pause/focus-out, skips cleanly once allowed, and emits finished signal.

signal cinematic_started(seq_id: String)
signal cinematic_finished(seq_id: String)

@onready var cut_camera: Camera3D = $CutCamera
@onready var fade_rect: ColorRect = $FadeRect
@onready var subtitle_panel: PanelContainer = $SubtitleMargin/SubtitlePanel
@onready var speaker_label: Label = $SubtitleMargin/SubtitlePanel/Margin/VBox/HeaderRow/SpeakerLabel
@onready var skip_btn: Button = $SubtitleMargin/SubtitlePanel/Margin/VBox/HeaderRow/SkipButton
@onready var subtitle_label: Label = $SubtitleMargin/SubtitlePanel/Margin/VBox/SubtitleLabel
@onready var voice_player: AudioStreamPlayer = $VoicePlayer

var _is_playing: bool = false
var _current_seq_id: String = ""
var _shots: Array = []
var _shot_idx: int = 0
var _active_tween: Tween = null
var _shot_elapsed: float = 0.0
var _shot_duration: float = 1.0
var _shot_from: Vector3 = Vector3.ZERO
var _shot_to: Vector3 = Vector3.ZERO
var _shot_look: Vector3 = Vector3.ZERO
var _paused_by_os: bool = false
var _prev_camera: Camera3D = null
var _loaded_path: String = ""
var _cached_sequences: Dictionary = {}


func _ready() -> void:
	visible = false
	cut_camera.current = false
	skip_btn.pressed.connect(_on_skip_pressed)
	LocalizationManager.language_changed.connect(func(_l):
		if _is_playing:
			_refresh_current_subtitle()
	)


func _notification(what: int) -> void:
	if not _is_playing:
		return
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_paused_by_os = true
		if _active_tween and _active_tween.is_valid():
			_active_tween.pause()
		if voice_player.playing:
			voice_player.stream_paused = true
	elif what == NOTIFICATION_APPLICATION_RESUMED or what == NOTIFICATION_APPLICATION_FOCUS_IN:
		_paused_by_os = false
		if _active_tween and _active_tween.is_valid():
			_active_tween.play()
		if voice_player.stream_paused:
			voice_player.stream_paused = false


func _process(delta: float) -> void:
	if not _is_playing or _paused_by_os:
		return
	_shot_elapsed += delta
	var t: float = clampf(_shot_elapsed / maxf(0.1, _shot_duration), 0.0, 1.0)
	var smooth_t: float = t * t * (3.0 - 2.0 * t)
	cut_camera.global_position = _shot_from.lerp(_shot_to, smooth_t)
	cut_camera.look_at(_shot_look, Vector3.UP)

	if t >= 1.0:
		_advance_shot()


func play_sequence(case_folder: String, seq_id: String) -> bool:
	var data: Dictionary = _load_cinematics_data(case_folder)
	var sequences: Dictionary = data.get("sequences", {})
	if not sequences.has(seq_id) or typeof(sequences[seq_id]) != TYPE_DICTIONARY:
		return false

	var seq: Dictionary = sequences[seq_id]
	var shots: Array = seq.get("shots", [])
	if shots.is_empty():
		return false

	_current_seq_id = seq_id
	_shots = shots
	_shot_idx = 0
	_is_playing = true
	_paused_by_os = false

	_prev_camera = get_viewport().get_camera_3d()
	cut_camera.current = true
	visible = true

	var first_watch_req: bool = bool(seq.get("require_first_watch", false))
	var already_seen: bool = SaveManager.has_seen_cinematic(seq_id)
	skip_btn.disabled = (first_watch_req and not already_seen)
	skip_btn.text = tr("CIN_BTN_SKIP") if not skip_btn.disabled else tr("CIN_FIRST_WATCH")

	cinematic_started.emit(seq_id)
	_start_shot(0)
	return true


func is_playing_cinematic() -> bool:
	return _is_playing


func _start_shot(index: int) -> void:
	if index < 0 or index >= _shots.size():
		_finish_cinematic()
		return

	_shot_idx = index
	var shot: Dictionary = _shots[_shot_idx] if typeof(_shots[_shot_idx]) == TYPE_DICTIONARY else {}
	_shot_from = _vec3_from_arr(shot.get("cam_from", [0, 3, 5]))
	_shot_to = _vec3_from_arr(shot.get("cam_to", _shot_from))
	_shot_look = _vec3_from_arr(shot.get("look_at", Vector3.ZERO))
	_shot_duration = maxf(1.0, float(shot.get("duration", 3.5)))
	_shot_elapsed = 0.0

	cut_camera.global_position = _shot_from
	cut_camera.look_at(_shot_look, Vector3.UP)
	_refresh_current_subtitle()
	_play_optional_voice(str(shot.get("voice_path", "")))

	fade_rect.color = Color(0, 0, 0, 0.75)
	if _active_tween and _active_tween.is_valid():
		_active_tween.kill()
	_active_tween = create_tween()
	_active_tween.tween_property(fade_rect, "color:a", 0.0, 0.35)


func _advance_shot() -> void:
	_start_shot(_shot_idx + 1)


func _refresh_current_subtitle() -> void:
	if _shot_idx < 0 or _shot_idx >= _shots.size():
		return
	var shot: Dictionary = _shots[_shot_idx]
	var spk_key: String = str(shot.get("speaker_key", ""))
	var txt_key: String = str(shot.get("text_key", ""))
	speaker_label.text = tr(spk_key) if not spk_key.is_empty() else ""
	subtitle_label.text = tr(txt_key) if not txt_key.is_empty() else ""


func _play_optional_voice(path: String) -> void:
	voice_player.stop()
	voice_player.stream_paused = false
	if path.is_empty() or not ResourceLoader.exists(path):
		return
	var stream := ResourceLoader.load(path) as AudioStream
	if stream:
		voice_player.stream = stream
		voice_player.play()


func _on_skip_pressed() -> void:
	if skip_btn.disabled:
		return
	_finish_cinematic()


func _finish_cinematic() -> void:
	if not _is_playing:
		return
	_is_playing = false
	if _active_tween and _active_tween.is_valid():
		_active_tween.kill()
	voice_player.stop()

	var finished_id: String = _current_seq_id
	SaveManager.mark_cinematic_seen(finished_id)
	cut_camera.current = false
	if _prev_camera and is_instance_valid(_prev_camera):
		_prev_camera.current = true
	visible = false
	cinematic_finished.emit(finished_id)


func _load_cinematics_data(case_folder: String) -> Dictionary:
	var path: String = case_folder.path_join("cinematics.json")
	if path == _loaded_path and not _cached_sequences.is_empty():
		return _cached_sequences
	if not FileAccess.file_exists(path):
		return {}
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(parsed) == TYPE_DICTIONARY:
		_loaded_path = path
		_cached_sequences = parsed
		return _cached_sequences
	return {}


func _vec3_from_arr(val: Variant) -> Vector3:
	if typeof(val) == TYPE_ARRAY:
		var a: Array = val
		if a.size() >= 3:
			return Vector3(float(a[0]), float(a[1]), float(a[2]))
	return Vector3.ZERO
