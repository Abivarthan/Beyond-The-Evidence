extends Control
## Lightweight CCTV Footage Viewer UI using timestamped still cards and observation text.
## Supports useful, incomplete, missing, wrong_timestamp, and misleading footage states.

signal viewer_closed()
signal cctv_feedback(message: String)

@onready var title_label: Label = $CenterContainer/MainPanel/MarginContainer/VBoxContainer/HeaderRow/TitleLabel
@onready var close_btn: Button = $CenterContainer/MainPanel/MarginContainer/VBoxContainer/HeaderRow/CloseButton
@onready var camera_tabs: HBoxContainer = $CenterContainer/MainPanel/MarginContainer/VBoxContainer/CameraScroll/CameraTabRow
@onready var empty_label: Label = $CenterContainer/MainPanel/MarginContainer/VBoxContainer/EmptyStateLabel
@onready var viewer_body: VBoxContainer = $CenterContainer/MainPanel/MarginContainer/VBoxContainer/ViewerBody
@onready var quality_banner: PanelContainer = $CenterContainer/MainPanel/MarginContainer/VBoxContainer/ViewerBody/QualityBanner
@onready var quality_label: Label = $CenterContainer/MainPanel/MarginContainer/VBoxContainer/ViewerBody/QualityBanner/QualityLabel
@onready var still_frame: PanelContainer = $CenterContainer/MainPanel/MarginContainer/VBoxContainer/ViewerBody/StillFrameCard
@onready var cam_rec_label: Label = $CenterContainer/MainPanel/MarginContainer/VBoxContainer/ViewerBody/StillFrameCard/StillVBox/TopMetaRow/CamIdLabel
@onready var timestamp_label: Label = $CenterContainer/MainPanel/MarginContainer/VBoxContainer/ViewerBody/StillFrameCard/StillVBox/TopMetaRow/TimestampLabel
@onready var still_icon_label: Label = $CenterContainer/MainPanel/MarginContainer/VBoxContainer/ViewerBody/StillFrameCard/StillVBox/StillIconLabel
@onready var observation_label: Label = $CenterContainer/MainPanel/MarginContainer/VBoxContainer/ViewerBody/StillFrameCard/StillVBox/ObservationLabel
@onready var prev_btn: Button = $CenterContainer/MainPanel/MarginContainer/VBoxContainer/ViewerBody/ScrubRow/PrevButton
@onready var time_pills_row: HBoxContainer = $CenterContainer/MainPanel/MarginContainer/VBoxContainer/ViewerBody/ScrubRow/TimeScroll/TimePillsRow
@onready var next_btn: Button = $CenterContainer/MainPanel/MarginContainer/VBoxContainer/ViewerBody/ScrubRow/NextButton
@onready var bookmark_btn: Button = $CenterContainer/MainPanel/MarginContainer/VBoxContainer/ViewerBody/ActionRow/BookmarkButton

var _cameras: Array[Dictionary] = []
var _selected_cam_idx: int = 0
var _selected_entry_idx: int = 0
var _quality_style: StyleBoxFlat = null
var _still_style: StyleBoxFlat = null


func _ready() -> void:
	visible = false
	close_btn.pressed.connect(close_viewer)
	prev_btn.pressed.connect(func(): _step_entry(-1))
	next_btn.pressed.connect(func(): _step_entry(1))
	bookmark_btn.pressed.connect(_on_bookmark_pressed)
	LocalizationManager.language_changed.connect(func(_loc):
		if visible:
			_refresh_all()
	)
	CaseState.text_size_changed.connect(func(_l):
		if visible:
			_apply_text_scale()
	)


func open_viewer(preferred_camera_id: String = "") -> void:
	_cameras = InvestigationLogic.get_unlocked_cctv_entries(CaseState.active_case_data, CaseState.flags)
	_selected_cam_idx = 0
	if not preferred_camera_id.is_empty():
		for i in range(_cameras.size()):
			if str(_cameras[i].get("id", "")) == preferred_camera_id:
				_selected_cam_idx = i
				break
	_selected_entry_idx = 0
	visible = true
	_refresh_all()
	_apply_text_scale()


func close_viewer() -> void:
	visible = false
	viewer_closed.emit()


func _refresh_all() -> void:
	title_label.text = tr("CCTV_VIEWER_TITLE")
	close_btn.text = tr("UI_CLOSE")
	prev_btn.text = tr("CCTV_PREV_TIME")
	next_btn.text = tr("CCTV_NEXT_TIME")

	for child in camera_tabs.get_children():
		child.queue_free()

	if _cameras.is_empty():
		empty_label.text = tr("CCTV_NONE_UNLOCKED")
		empty_label.visible = true
		viewer_body.visible = false
		return

	empty_label.visible = false
	viewer_body.visible = true

	for i in range(_cameras.size()):
		var cam: Dictionary = _cameras[i]
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(150, 44)
		btn.text = tr(str(cam.get("name_key", cam.get("id", ""))))
		btn.disabled = (i == _selected_cam_idx)
		var idx: int = i
		btn.pressed.connect(func():
			_selected_cam_idx = idx
			_selected_entry_idx = 0
			_refresh_all()
		)
		camera_tabs.add_child(btn)

	_refresh_selected_camera()


func _refresh_selected_camera() -> void:
	if _selected_cam_idx < 0 or _selected_cam_idx >= _cameras.size():
		return
	var cam: Dictionary = _cameras[_selected_cam_idx]
	var entries: Array = cam.get("entries", [])
	var cam_name: String = tr(str(cam.get("name_key", cam.get("id", ""))))
	var cam_quality: String = str(cam.get("quality", "useful"))

	for child in time_pills_row.get_children():
		child.queue_free()

	if entries.is_empty():
		# Fallback if a camera only defines top-level quality/summary without detailed entries (e.g., missing camera).
		_render_quality_banner(cam_quality, str(cam.get("note_key", "")))
		cam_rec_label.text = "%s  [CAM]" % cam_name
		timestamp_label.text = "--:--"
		still_icon_label.text = "[NO FOOTAGE]" if cam_quality == "missing" else "[STILL FRAME]"
		var summary_key: String = str(cam.get("summary_key", cam.get("note_key", "CCTV_MISSING_DESC")))
		observation_label.text = tr(summary_key)
		prev_btn.disabled = true
		next_btn.disabled = true
		bookmark_btn.disabled = true
		bookmark_btn.text = tr("CCTV_NO_BOOKMARK")
		return

	_selected_entry_idx = clampi(_selected_entry_idx, 0, entries.size() - 1)

	for i in range(entries.size()):
		var ent: Dictionary = entries[i] if typeof(entries[i]) == TYPE_DICTIONARY else {}
		var pill := Button.new()
		pill.custom_minimum_size = Vector2(88, 42)
		pill.text = str(ent.get("time", "--:--"))
		pill.disabled = (i == _selected_entry_idx)
		var idx: int = i
		pill.pressed.connect(func():
			_selected_entry_idx = idx
			_refresh_selected_camera()
		)
		time_pills_row.add_child(pill)

	prev_btn.disabled = (_selected_entry_idx <= 0)
	next_btn.disabled = (_selected_entry_idx >= entries.size() - 1)

	var current_entry: Dictionary = entries[_selected_entry_idx] if typeof(entries[_selected_entry_idx]) == TYPE_DICTIONARY else {}
	var entry_quality: String = str(current_entry.get("quality", cam_quality))
	var quality_note_key: String = str(current_entry.get("quality_note_key", cam.get("note_key", "")))
	_render_quality_banner(entry_quality, quality_note_key)

	cam_rec_label.text = "%s  [REC]" % cam_name
	timestamp_label.text = "%s %s" % [tr("CCTV_TIME_LABEL"), str(current_entry.get("time", "--:--"))]
	still_icon_label.text = _get_still_glyph(str(current_entry.get("still_icon_type", entry_quality)))

	var obs_text: String = tr(str(current_entry.get("observation_key", "CCTV_MISSING_DESC")))
	var clock_note_key: String = str(current_entry.get("clock_note_key", ""))
	if not clock_note_key.is_empty():
		var clock_flag: String = str(current_entry.get("clock_note_flag", ""))
		if clock_flag.is_empty() or CaseState.has_flag(clock_flag):
			obs_text += "\n\n[%s] %s" % [tr("CCTV_CLOCK_NOTICE"), tr(clock_note_key)]
	observation_label.text = obs_text

	if entry_quality == "missing":
		bookmark_btn.disabled = true
		bookmark_btn.text = tr("CCTV_NO_BOOKMARK")
	else:
		var entry_id: String = str(current_entry.get("id", ""))
		var already: bool = CaseState.is_cctv_entry_bookmarked(entry_id)
		bookmark_btn.disabled = already
		bookmark_btn.text = tr("CCTV_BOOKMARKED_BTN") if already else tr("CCTV_BOOKMARK_BTN")


func _render_quality_banner(quality: String, extra_note_key: String) -> void:
	if _quality_style == null:
		_quality_style = StyleBoxFlat.new()
		_quality_style.corner_radius_top_left = 6
		_quality_style.corner_radius_top_right = 6
		_quality_style.corner_radius_bottom_left = 6
		_quality_style.corner_radius_bottom_right = 6
		_quality_style.content_margin_left = 10
		_quality_style.content_margin_right = 10
		_quality_style.content_margin_top = 6
		_quality_style.content_margin_bottom = 6
	if _still_style == null:
		_still_style = StyleBoxFlat.new()
		_still_style.corner_radius_top_left = 8
		_still_style.corner_radius_top_right = 8
		_still_style.corner_radius_bottom_left = 8
		_still_style.corner_radius_bottom_right = 8
		_still_style.content_margin_left = 16
		_still_style.content_margin_right = 16
		_still_style.content_margin_top = 14
		_still_style.content_margin_bottom = 14

	var banner_key: String = "CCTV_QUAL_USEFUL"
	var banner_col := Color(0.14, 0.42, 0.32, 1.0)
	var still_col := Color(0.08, 0.12, 0.16, 1.0)

	match quality:
		"incomplete":
			banner_key = "CCTV_QUAL_INCOMPLETE"
			banner_col = Color(0.55, 0.38, 0.12, 1.0)
			still_col = Color(0.14, 0.12, 0.1, 1.0)
		"missing":
			banner_key = "CCTV_QUAL_MISSING"
			banner_col = Color(0.45, 0.16, 0.16, 1.0)
			still_col = Color(0.14, 0.14, 0.15, 1.0)
		"wrong_timestamp":
			banner_key = "CCTV_QUAL_WRONG_TIME"
			banner_col = Color(0.52, 0.34, 0.16, 1.0)
			still_col = Color(0.1, 0.12, 0.18, 1.0)
		"misleading":
			banner_key = "CCTV_QUAL_MISLEADING"
			banner_col = Color(0.36, 0.28, 0.52, 1.0)
			still_col = Color(0.11, 0.1, 0.18, 1.0)

	_quality_style.bg_color = banner_col
	_still_style.bg_color = still_col
	quality_banner.add_theme_stylebox_override("panel", _quality_style)
	still_frame.add_theme_stylebox_override("panel", _still_style)

	var text: String = tr(banner_key)
	if not extra_note_key.is_empty():
		text += " — " + tr(extra_note_key)
	quality_label.text = text


func _get_still_glyph(icon_type: String) -> String:
	match icon_type:
		"figure":
			return "[ STILL: SILHOUETTE AT ENTRANCE ]"
		"vehicle":
			return "[ STILL: VEHICLE ON ROAD ]"
		"gap", "incomplete":
			return "[ RECORDING GAP / DROPPED FRAMES ]"
		"missing":
			return "[ NO SIGNAL / FILE CORRUPT ]"
		"blur", "misleading":
			return "[ LOW-RES / UNCLEAR SILHOUETTE ]"
		_:
			return "[ SECURITY STILL FRAME ]"


func _step_entry(delta: int) -> void:
	if _selected_cam_idx < 0 or _selected_cam_idx >= _cameras.size():
		return
	var entries: Array = _cameras[_selected_cam_idx].get("entries", [])
	if entries.is_empty():
		return
	_selected_entry_idx = clampi(_selected_entry_idx + delta, 0, entries.size() - 1)
	_refresh_selected_camera()


func _on_bookmark_pressed() -> void:
	if _selected_cam_idx < 0 or _selected_cam_idx >= _cameras.size():
		return
	var cam: Dictionary = _cameras[_selected_cam_idx]
	var entries: Array = cam.get("entries", [])
	if _selected_entry_idx < 0 or _selected_entry_idx >= entries.size():
		return
	var entry: Dictionary = entries[_selected_entry_idx]
	if typeof(entry) != TYPE_DICTIONARY:
		return
	CaseState.bookmark_cctv_entry(cam, entry)
	_refresh_selected_camera()
	cctv_feedback.emit(tr("CCTV_BOOKMARK_SAVED_MSG"))


func _apply_text_scale() -> void:
	var large: bool = CaseState.notebook_large_text
	observation_label.add_theme_font_size_override("font_size", 21 if large else 17)
	quality_label.add_theme_font_size_override("font_size", 17 if large else 14)
	timestamp_label.add_theme_font_size_override("font_size", 20 if large else 17)
