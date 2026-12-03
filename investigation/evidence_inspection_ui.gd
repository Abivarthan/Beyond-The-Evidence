extends Control
## Close-up Evidence Inspection UI (Illustrated Card + observation text).
## Used both when discovering a physical clue spot and when re-inspecting evidence from the Notebook.

signal inspection_closed()
signal evidence_collected_feedback(message: String)

const CATEGORY_VISUALS: Dictionary = {
	"blood": {"color": Color(0.58, 0.14, 0.16, 1.0), "badge": "[BLOOD]", "key": "EV_CAT_BLOOD"},
	"fingerprint": {"color": Color(0.20, 0.45, 0.56, 1.0), "badge": "[PRINT]", "key": "EV_CAT_FINGERPRINT"},
	"footprint": {"color": Color(0.45, 0.34, 0.24, 1.0), "badge": "[FOOT]", "key": "EV_CAT_FOOTPRINT"},
	"weapon": {"color": Color(0.46, 0.20, 0.20, 1.0), "badge": "[OBJECT]", "key": "EV_CAT_WEAPON"},
	"phone": {"color": Color(0.18, 0.38, 0.62, 1.0), "badge": "[PHONE]", "key": "EV_CAT_PHONE"},
	"document": {"color": Color(0.52, 0.44, 0.24, 1.0), "badge": "[DOC]", "key": "EV_CAT_DOCUMENT"},
	"broken_object": {"color": Color(0.55, 0.35, 0.16, 1.0), "badge": "[SHARD]", "key": "EV_CAT_BROKEN_OBJECT"},
	"personal_belonging": {"color": Color(0.32, 0.46, 0.36, 1.0), "badge": "[ITEM]", "key": "EV_CAT_PERSONAL"},
	"medical": {"color": Color(0.16, 0.52, 0.42, 1.0), "badge": "[MED]", "key": "EV_CAT_MEDICAL"},
	"financial": {"color": Color(0.38, 0.48, 0.22, 1.0), "badge": "[LEDGER]", "key": "EV_CAT_FINANCIAL"},
	"vehicle": {"color": Color(0.28, 0.34, 0.46, 1.0), "badge": "[VEHICLE]", "key": "EV_CAT_VEHICLE"},
	"cctv": {"color": Color(0.22, 0.28, 0.52, 1.0), "badge": "[CCTV]", "key": "EV_CAT_CCTV"},
}

@onready var card_banner: PanelContainer = $CenterContainer/CardPanel/MarginContainer/VBoxContainer/IllustrationBanner
@onready var badge_label: Label = $CenterContainer/CardPanel/MarginContainer/VBoxContainer/IllustrationBanner/BannerVBox/BadgeLabel
@onready var title_label: Label = $CenterContainer/CardPanel/MarginContainer/VBoxContainer/IllustrationBanner/BannerVBox/TitleLabel
@onready var type_label: Label = $CenterContainer/CardPanel/MarginContainer/VBoxContainer/MetaRow/TypeLabel
@onready var location_label: Label = $CenterContainer/CardPanel/MarginContainer/VBoxContainer/MetaRow/LocationLabel
@onready var status_label: Label = $CenterContainer/CardPanel/MarginContainer/VBoxContainer/StatusLabel
@onready var desc_label: Label = $CenterContainer/CardPanel/MarginContainer/VBoxContainer/DescScroll/DescriptionLabel
@onready var collect_btn: Button = $CenterContainer/CardPanel/MarginContainer/VBoxContainer/ButtonRow/CollectButton
@onready var close_btn: Button = $CenterContainer/CardPanel/MarginContainer/VBoxContainer/ButtonRow/CloseButton
@onready var chime_player: AudioStreamPlayer = $ChimePlayer

var _clue_data: Dictionary = {}
var _clue_spot: Node = null
var _already_collected: bool = false
var _banner_style: StyleBoxFlat = null


func _ready() -> void:
	visible = false
	collect_btn.pressed.connect(_on_collect_pressed)
	close_btn.pressed.connect(_on_close_pressed)
	LocalizationManager.language_changed.connect(func(_loc):
		if visible:
			_refresh_view()
	)
	CaseState.text_size_changed.connect(func(_is_large):
		if visible:
			_apply_text_scale()
	)
	_build_pickup_chime()


func open_for_spot(spot_node: Node, data: Dictionary) -> void:
	_clue_spot = spot_node
	_clue_data = data.duplicate(true)
	var cid: String = str(_clue_data.get("id", ""))
	_already_collected = CaseState.has_clue(cid)
	visible = true
	_refresh_view()
	_apply_text_scale()


func open_collected_item(item_data: Dictionary) -> void:
	_clue_spot = null
	_clue_data = item_data.duplicate(true)
	_already_collected = true
	visible = true
	_refresh_view()
	_apply_text_scale()


func close_inspection() -> void:
	visible = false
	_clue_spot = null
	_clue_data = {}
	inspection_closed.emit()


func _refresh_view() -> void:
	var cid: String = str(_clue_data.get("id", ""))
	var title_key: String = str(_clue_data.get("name_key", _clue_data.get("title_key", cid)))
	var desc_key: String = str(_clue_data.get("description_key", title_key))
	var category: String = str(_clue_data.get("type", _clue_data.get("category", "document")))
	var loc_id: String = str(_clue_data.get("discovery_location_id", _clue_data.get("location_id", _clue_data.get("location_key", ""))))
	var method: String = str(_clue_data.get("discovery_method", ""))

	var vis: Dictionary = CATEGORY_VISUALS.get(category, CATEGORY_VISUALS["document"])
	var banner_col: Color = vis.get("color", Color(0.32, 0.36, 0.45, 1.0))
	if _banner_style == null:
		_banner_style = StyleBoxFlat.new()
		_banner_style.corner_radius_top_left = 8
		_banner_style.corner_radius_top_right = 8
		_banner_style.corner_radius_bottom_left = 8
		_banner_style.corner_radius_bottom_right = 8
		_banner_style.content_margin_left = 14
		_banner_style.content_margin_right = 14
		_banner_style.content_margin_top = 14
		_banner_style.content_margin_bottom = 14
	_banner_style.bg_color = banner_col
	card_banner.add_theme_stylebox_override("panel", _banner_style)

	badge_label.text = str(vis.get("badge", "[CLUE]"))
	title_label.text = tr(title_key) if not title_key.is_empty() else cid

	var cat_name: String = tr(str(vis.get("key", "EV_CAT_DOCUMENT")))
	type_label.text = "%s %s" % [tr("INSP_TYPE_PREFIX"), cat_name]

	var loc_display: String = _resolve_location_text(loc_id)
	location_label.text = "%s %s" % [tr("INSP_FOUND_AT_PREFIX"), loc_display]

	if _already_collected:
		status_label.text = tr("INSP_STATUS_RECORDED")
		collect_btn.visible = false
	else:
		if method == "container_search":
			status_label.text = tr("INSP_STATUS_SEARCHED")
		else:
			status_label.text = tr("INSP_STATUS_UNCOLLECTED")
		collect_btn.visible = true

	var body_txt: String = tr(desc_key) if not desc_key.is_empty() else ""
	var cctv_time: String = str(_clue_data.get("cctv_time", ""))
	if not cctv_time.is_empty():
		body_txt = "%s %s\n\n%s" % [tr("CCTV_TIME_LABEL"), cctv_time, body_txt]
	desc_label.text = body_txt

	collect_btn.text = tr("INSP_BTN_COLLECT")
	close_btn.text = tr("UI_CLOSE")


func _resolve_location_text(loc_id: String) -> String:
	if loc_id.is_empty():
		return tr("INSP_LOC_UNKNOWN")
	var loc_name: String = LocationManager.get_location_name(loc_id)
	if not loc_name.is_empty() and loc_name != loc_id:
		return loc_name
	return tr(loc_id)


func _on_collect_pressed() -> void:
	var msg: String = ""
	if _clue_spot != null and is_instance_valid(_clue_spot) and _clue_spot.has_method("confirm_collect"):
		msg = str(_clue_spot.confirm_collect())
	else:
		var cid: String = str(_clue_data.get("id", ""))
		if CaseState.discover_clue(cid):
			var title_key: String = str(_clue_data.get("name_key", _clue_data.get("title_key", cid)))
			msg = tr("UI_CLUE_FOUND_FMT") % tr(title_key)

	_play_pickup_chime()
	close_inspection()
	if not msg.is_empty():
		evidence_collected_feedback.emit(msg)


func _on_close_pressed() -> void:
	close_inspection()


func _apply_text_scale() -> void:
	var large: bool = CaseState.notebook_large_text
	title_label.add_theme_font_size_override("font_size", 26 if large else 22)
	desc_label.add_theme_font_size_override("font_size", 21 if large else 17)
	type_label.add_theme_font_size_override("font_size", 18 if large else 15)
	location_label.add_theme_font_size_override("font_size", 18 if large else 15)


func _play_pickup_chime() -> void:
	if AudioManager:
		AudioManager.play_sfx("evidence_pickup")
	elif chime_player and chime_player.stream:
		chime_player.play()


func _build_pickup_chime() -> void:
	# Generate a tiny 0.14s 8-bit PCM WAV chime once at startup (zero streaming CPU cost on Android).
	var sample_rate: int = 22050
	var duration_s: float = 0.14
	var sample_count: int = int(float(sample_rate) * duration_s)
	var data := PackedByteArray()
	data.resize(sample_count)
	for i in range(sample_count):
		var t: float = float(i) / float(sample_rate)
		var freq: float = 660.0 if t < 0.06 else 880.0
		var env: float = clampf(1.0 - (t / duration_s), 0.0, 1.0)
		var val: float = sin(TAU * freq * t) * env * 0.35
		data[i] = int(clampf(val * 127.0 + 128.0, 0.0, 255.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_8_BITS
	wav.mix_rate = sample_rate
	wav.stereo = false
	wav.data = data
	chime_player.stream = wav
	chime_player.volume_db = -6.0
