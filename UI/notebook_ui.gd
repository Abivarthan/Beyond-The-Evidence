extends Control
## Six-Section Detective Notebook UI.
## Updates cleanly on open and via CaseState signals (no _process polling).
## Supports Android safe-area margins, Tamil/English localization, and Normal/Large text scaling.

signal notebook_closed()
signal open_item_inspection(item_data: Dictionary)
signal open_cctv_requested(camera_id: String)
signal open_accusation_requested()

const SECTION_KEYS: Array[String] = [
	"NB_TAB_OVERVIEW",
	"NB_TAB_SUSPECTS",
	"NB_TAB_EVIDENCE",
	"NB_TAB_STATEMENTS",
	"NB_TAB_TIMELINE",
	"NB_TAB_CONNECTIONS",
]

const PRESET_NOTE_KEYS: Array[String] = [
	"NB_CONN_PRESET_CUSTOM",
	"NB_CONN_PRESET_PLACE_TIME",
	"NB_CONN_PRESET_MOTIVE",
	"NB_CONN_PRESET_METHOD",
	"NB_CONN_PRESET_ALIBI",
]

@onready var title_label: Label = $MarginSafe/BookPanel/OuterMargin/OuterVBox/HeaderRow/TitleLabel
@onready var text_size_btn: Button = $MarginSafe/BookPanel/OuterMargin/OuterVBox/HeaderRow/TextSizeButton
@onready var cctv_btn: Button = $MarginSafe/BookPanel/OuterMargin/OuterVBox/HeaderRow/CCTVButton
@onready var accuse_btn: Button = $MarginSafe/BookPanel/OuterMargin/OuterVBox/HeaderRow/AccuseButton
@onready var close_btn: Button = $MarginSafe/BookPanel/OuterMargin/OuterVBox/HeaderRow/CloseButton
@onready var tab_row: HBoxContainer = $MarginSafe/BookPanel/OuterMargin/OuterVBox/TabScroll/TabRow

@onready var overview_panel: ScrollContainer = $MarginSafe/BookPanel/OuterMargin/OuterVBox/ContentStack/OverviewScroll
@onready var overview_list: VBoxContainer = $MarginSafe/BookPanel/OuterMargin/OuterVBox/ContentStack/OverviewScroll/OverviewList
@onready var suspects_panel: ScrollContainer = $MarginSafe/BookPanel/OuterMargin/OuterVBox/ContentStack/SuspectsScroll
@onready var suspects_list: VBoxContainer = $MarginSafe/BookPanel/OuterMargin/OuterVBox/ContentStack/SuspectsScroll/SuspectsList
@onready var evidence_panel: ScrollContainer = $MarginSafe/BookPanel/OuterMargin/OuterVBox/ContentStack/EvidenceScroll
@onready var evidence_list: VBoxContainer = $MarginSafe/BookPanel/OuterMargin/OuterVBox/ContentStack/EvidenceScroll/EvidenceList
@onready var statements_panel: ScrollContainer = $MarginSafe/BookPanel/OuterMargin/OuterVBox/ContentStack/StatementsScroll
@onready var stmt_filter_row: HBoxContainer = $MarginSafe/BookPanel/OuterMargin/OuterVBox/ContentStack/StatementsScroll/StatementsRoot/FilterScroll/StmtFilterRow
@onready var statements_list: VBoxContainer = $MarginSafe/BookPanel/OuterMargin/OuterVBox/ContentStack/StatementsScroll/StatementsRoot/StatementsList
@onready var timeline_panel: ScrollContainer = $MarginSafe/BookPanel/OuterMargin/OuterVBox/ContentStack/TimelineScroll
@onready var timeline_list: VBoxContainer = $MarginSafe/BookPanel/OuterMargin/OuterVBox/ContentStack/TimelineScroll/TimelineRoot/TimelineList
@onready var tl_time_input: LineEdit = $MarginSafe/BookPanel/OuterMargin/OuterVBox/ContentStack/TimelineScroll/TimelineRoot/AddFactRow/TimeInput
@onready var tl_fact_input: LineEdit = $MarginSafe/BookPanel/OuterMargin/OuterVBox/ContentStack/TimelineScroll/TimelineRoot/AddFactRow/FactInput
@onready var tl_add_btn: Button = $MarginSafe/BookPanel/OuterMargin/OuterVBox/ContentStack/TimelineScroll/TimelineRoot/AddFactRow/AddFactButton
@onready var connections_panel: ScrollContainer = $MarginSafe/BookPanel/OuterMargin/OuterVBox/ContentStack/ConnectionsScroll
@onready var conn_picker_label: Label = $MarginSafe/BookPanel/OuterMargin/OuterVBox/ContentStack/ConnectionsScroll/ConnRoot/PickerTitleLabel
@onready var conn_picker_list: VBoxContainer = $MarginSafe/BookPanel/OuterMargin/OuterVBox/ContentStack/ConnectionsScroll/ConnRoot/PickerItemsBox
@onready var conn_preset_opt: OptionButton = $MarginSafe/BookPanel/OuterMargin/OuterVBox/ContentStack/ConnectionsScroll/ConnRoot/NoteControlsRow/PresetOption
@onready var conn_note_input: LineEdit = $MarginSafe/BookPanel/OuterMargin/OuterVBox/ContentStack/ConnectionsScroll/ConnRoot/NoteControlsRow/NoteInput
@onready var conn_save_btn: Button = $MarginSafe/BookPanel/OuterMargin/OuterVBox/ContentStack/ConnectionsScroll/ConnRoot/NoteControlsRow/SaveConnButton
@onready var conn_cancel_edit_btn: Button = $MarginSafe/BookPanel/OuterMargin/OuterVBox/ContentStack/ConnectionsScroll/ConnRoot/NoteControlsRow/CancelEditButton
@onready var conn_saved_title: Label = $MarginSafe/BookPanel/OuterMargin/OuterVBox/ContentStack/ConnectionsScroll/ConnRoot/SavedTitleLabel
@onready var conn_saved_list: VBoxContainer = $MarginSafe/BookPanel/OuterMargin/OuterVBox/ContentStack/ConnectionsScroll/ConnRoot/SavedList
@onready var matrix_panel: ScrollContainer = $MarginSafe/BookPanel/OuterMargin/OuterVBox/ContentStack/MatrixScroll
@onready var matrix_list: VBoxContainer = $MarginSafe/BookPanel/OuterMargin/OuterVBox/ContentStack/MatrixScroll/MatrixList

var _current_tab: int = 0
var _selected_speaker_filter: String = "all"
var _selected_conn_ids: Array[String] = []
var _editing_conn_id: String = ""
var _card_style: StyleBoxFlat = null
var _alert_style: StyleBoxFlat = null


func _ready() -> void:
	visible = false
	_init_styles()

	close_btn.pressed.connect(close_notebook)
	text_size_btn.pressed.connect(_on_toggle_text_size)
	cctv_btn.pressed.connect(func():
		close_notebook()
		open_cctv_requested.emit("")
	)
	accuse_btn.pressed.connect(func():
		close_notebook()
		open_accusation_requested.emit()
	)
	tl_add_btn.pressed.connect(_on_add_timeline_fact)
	conn_preset_opt.item_selected.connect(_on_preset_selected)
	conn_save_btn.pressed.connect(_on_save_connection_pressed)
	conn_cancel_edit_btn.pressed.connect(_on_cancel_edit_pressed)

	# React purely to signals instead of polling.
	CaseState.case_loaded.connect(func(_id): _refresh_if_open())
	CaseState.case_unloaded.connect(func(_id): close_notebook())
	CaseState.clue_found.connect(func(_id): _refresh_if_open())
	CaseState.flag_set.connect(func(_f, _v): _refresh_if_open())
	CaseState.statement_heard.connect(func(_id): _refresh_if_open())
	CaseState.suspect_met.connect(func(_id): _refresh_if_open())
	CaseState.cctv_bookmarked.connect(func(_id): _refresh_if_open())
	CaseState.connections_changed.connect(func(): _refresh_if_open())
	CaseState.timeline_changed.connect(func(): _refresh_if_open())
	CaseState.contradiction_detected.connect(func(_c): _refresh_if_open())
	CaseState.hints_changed.connect(func(_u, _m): _refresh_if_open())
	CaseState.text_size_changed.connect(func(_l): _refresh_if_open())
	LocalizationManager.language_changed.connect(func(_l): _refresh_if_open())


func open_notebook(initial_tab: int = -1) -> void:
	if CaseState.active_case_id.is_empty():
		return
	if initial_tab >= 0 and initial_tab < SECTION_KEYS.size():
		_current_tab = initial_tab
	visible = true
	_refresh_all()


func close_notebook() -> void:
	if visible:
		visible = false
		notebook_closed.emit()


func _refresh_if_open() -> void:
	if visible:
		_refresh_all()


func _init_styles() -> void:
	_card_style = StyleBoxFlat.new()
	_card_style.bg_color = Color(0.14, 0.18, 0.25, 0.96)
	_card_style.border_width_left = 1
	_card_style.border_width_top = 1
	_card_style.border_width_right = 1
	_card_style.border_width_bottom = 1
	_card_style.border_color = Color(0.32, 0.42, 0.56, 0.75)
	_card_style.corner_radius_top_left = 8
	_card_style.corner_radius_top_right = 8
	_card_style.corner_radius_bottom_left = 8
	_card_style.corner_radius_bottom_right = 8
	_card_style.content_margin_left = 12
	_card_style.content_margin_right = 12
	_card_style.content_margin_top = 10
	_card_style.content_margin_bottom = 10

	_alert_style = _card_style.duplicate()
	_alert_style.bg_color = Color(0.26, 0.18, 0.12, 0.96)
	_alert_style.border_color = Color(0.95, 0.68, 0.24, 0.9)


func _body_font_size() -> int:
	return 19 if CaseState.notebook_large_text else 15


func _heading_font_size() -> int:
	return 22 if CaseState.notebook_large_text else 18


func _refresh_all() -> void:
	var case_title: String = tr(str(CaseState.active_case_data.get("title_key", CaseState.active_case_id)))
	title_label.text = "%s — %s" % [tr("NB_TITLE"), case_title]
	title_label.add_theme_font_size_override("font_size", _heading_font_size())

	text_size_btn.text = tr("NB_TEXT_LARGE") if CaseState.notebook_large_text else tr("NB_TEXT_NORMAL")
	cctv_btn.text = tr("NB_OPEN_CCTV_BTN")
	accuse_btn.text = tr("NB_OPEN_ACCUSE_BTN")
	close_btn.text = tr("UI_CLOSE")

	_rebuild_tab_buttons()
	_show_active_tab_panel()

	match _current_tab:
		0:
			_populate_overview()
		1:
			_populate_suspects()
		2:
			_populate_evidence()
		3:
			_populate_statements()
		4:
			_populate_timeline()
		5:
			_populate_connections()
		6:
			_populate_case_board()


func _rebuild_tab_buttons() -> void:
	for child in tab_row.get_children():
		child.queue_free()
	var keys: Array[String] = SECTION_KEYS.duplicate()
	var board: Dictionary = CaseState.active_case_data.get("case_board", {})
	if not board.is_empty():
		keys.append(str(board.get("tab_title_key", "NB_TAB_MATRIX")))
	elif _current_tab == 6:
		_current_tab = 0

	for i in range(keys.size()):
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(138, 44)
		btn.text = tr(keys[i])
		btn.disabled = (i == _current_tab)
		btn.add_theme_font_size_override("font_size", _body_font_size())
		var idx: int = i
		btn.pressed.connect(func():
			_current_tab = idx
			_refresh_all()
		)
		tab_row.add_child(btn)


func _show_active_tab_panel() -> void:
	overview_panel.visible = (_current_tab == 0)
	suspects_panel.visible = (_current_tab == 1)
	evidence_panel.visible = (_current_tab == 2)
	statements_panel.visible = (_current_tab == 3)
	timeline_panel.visible = (_current_tab == 4)
	connections_panel.visible = (_current_tab == 5)
	if matrix_panel:
		matrix_panel.visible = (_current_tab == 6)


func _populate_case_board() -> void:
	if matrix_list == null:
		return
	_clear_container(matrix_list)
	var board: Dictionary = CaseState.active_case_data.get("case_board", {})
	if board.is_empty():
		return

	var intro_card := _make_card_panel()
	var iv := VBoxContainer.new()
	iv.add_child(_make_label(tr(str(board.get("title_key", "NB_TAB_MATRIX"))), Color(1.0, 0.88, 0.45, 1.0), true))
	var desc_k: String = str(board.get("description_key", ""))
	if not desc_k.is_empty():
		iv.add_child(_make_label(tr(desc_k)))
	intro_card.add_child(iv)
	matrix_list.add_child(intro_card)

	for row_item in board.get("rows", []):
		if typeof(row_item) != TYPE_DICTIONARY:
			continue
		var r_dict: Dictionary = row_item
		var card := _make_card_panel()
		var rv := VBoxContainer.new()
		rv.add_theme_constant_override("separation", 6)
		rv.add_child(_make_label(tr(str(r_dict.get("label_key", ""))), Color(0.65, 0.90, 1.0, 1.0), true))
		for cell in r_dict.get("cells", []):
			if typeof(cell) != TYPE_DICTIONARY:
				continue
			var c_dict: Dictionary = cell
			var req_clue: String = str(c_dict.get("required_clue", ""))
			var req_stmt: String = str(c_dict.get("required_statement", ""))
			var req_flag: String = str(c_dict.get("required_flag", ""))
			var ok: bool = true
			if not req_clue.is_empty() and not CaseState.discovered_clues.has(req_clue):
				ok = false
			if not req_stmt.is_empty() and not CaseState.heard_statements.has(req_stmt):
				ok = false
			if not req_flag.is_empty() and not bool(CaseState.case_flags.get(req_flag, false)):
				ok = false
			var slot_lbl: String = tr(str(c_dict.get("slot_key", "")))
			var val_lbl: String = tr(str(c_dict.get("text_key", ""))) if ok else tr("NB_MATRIX_UNVERIFIED")
			var col: Color = Color(0.58, 0.96, 0.68, 1.0) if ok else Color(0.75, 0.78, 0.85, 1.0)
			rv.add_child(_make_label("• %s: %s" % [slot_lbl, val_lbl], col))
		card.add_child(rv)
		matrix_list.add_child(card)


func _clear_container(box: Control) -> void:
	for child in box.get_children():
		child.queue_free()


func _make_card_panel(use_alert: bool = false) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _alert_style if use_alert else _card_style)
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return panel


func _make_label(txt: String, col: Color = Color(0.92, 0.94, 0.98, 1.0), is_heading: bool = false) -> Label:
	var lbl := Label.new()
	lbl.text = txt
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.add_theme_color_override("font_color", col)
	lbl.add_theme_font_size_override("font_size", _heading_font_size() if is_heading else _body_font_size())
	return lbl


# ------------------------------------------------------------------------------
# TAB 1: CASE OVERVIEW
# ------------------------------------------------------------------------------
func _populate_overview() -> void:
	_clear_container(overview_list)
	var data: Dictionary = CaseState.active_case_data
	var victim: Dictionary = data.get("victim", {})
	var pct: float = CaseState.get_completeness_percent()

	var summary_card := _make_card_panel()
	var sv := VBoxContainer.new()
	sv.add_theme_constant_override("separation", 6)
	sv.add_child(_make_label(tr(str(data.get("title_key", CaseState.active_case_id))), Color(1.0, 0.88, 0.45, 1.0), true))

	var victim_name: String = tr(str(victim.get("name_key", "NB_UNKNOWN")))
	var victim_occ: String = tr(str(victim.get("occupation_key", "NB_UNKNOWN")))
	var tod: String = str(victim.get("estimated_time_of_death", tr("NB_UNKNOWN")))
	var crime_loc: String = LocationManager.get_location_name(str(data.get("crime_location_id", "")))
	if crime_loc.is_empty():
		crime_loc = str(data.get("crime_location_id", ""))

	sv.add_child(_make_label("%s: %s (%s)" % [tr("NB_VICTIM_LABEL"), victim_name, victim_occ]))
	sv.add_child(_make_label("%s: %s   |   %s: %s" % [tr("NB_LOCATION_LABEL"), crime_loc, tr("NB_EST_TOD_LABEL"), tod], Color(0.78, 0.9, 1.0, 1.0)))
	sv.add_child(_make_label(tr(str(data.get("initial_description_key", "")))))
	sv.add_child(_make_label("%s: %.1f%%" % [tr("NB_PROGRESS_LABEL"), pct], Color(0.55, 0.95, 0.65, 1.0), true))
	summary_card.add_child(sv)
	overview_list.add_child(summary_card)

	# Contradiction Alerts (strictly shows claim vs evidence + "Needs verification", never names a liar or killer).
	var contradictions: Array[Dictionary] = CaseState.get_detectable_contradictions()
	var contra_header := _make_label("%s (%d)" % [tr("NB_CONTRADICTIONS_TITLE"), contradictions.size()], Color(1.0, 0.78, 0.38, 1.0), true)
	overview_list.add_child(contra_header)

	if contradictions.is_empty():
		var empty_c := _make_card_panel()
		empty_c.add_child(_make_label(tr("NB_NO_CONTRADICTIONS"), Color(0.75, 0.8, 0.88, 1.0)))
		overview_list.add_child(empty_c)
	else:
		for c in contradictions:
			var cc := _make_card_panel(true)
			var cv := VBoxContainer.new()
			cv.add_theme_constant_override("separation", 4)
			cv.add_child(_make_label("%s  [%s]" % [tr(str(c.get("title_key", ""))), tr("NB_NEEDS_VERIFICATION")], Color(1.0, 0.86, 0.42, 1.0), true))
			cv.add_child(_make_label("%s: %s" % [tr("NB_CLAIM_LABEL"), tr(str(c.get("claim_a_key", "")) )]))
			cv.add_child(_make_label("%s: %s" % [tr("NB_EVIDENCE_LABEL"), tr(str(c.get("evidence_b_key", "")) )], Color(0.78, 0.92, 1.0, 1.0)))
			cc.add_child(cv)
			overview_list.add_child(cc)

	# Phase 7 Hint Hook implemented: difficulty-limited escalating hints without revealing the killer.
	var hint_text: String = CaseState.get_phase7_hint_hook()
	var hint_limit: int = CaseState.get_hint_limit()
	var hints_left: int = CaseState.get_hints_remaining()
	var hint_card := _make_card_panel()
	var hv := VBoxContainer.new()
	hv.add_theme_constant_override("separation", 6)
	var hint_hdr := HBoxContainer.new()
	hint_hdr.add_child(_make_label(tr("NB_HINT_SLOT_TITLE"), Color(0.72, 0.82, 0.95, 1.0), true))
	var ask_hint_btn := Button.new()
	ask_hint_btn.custom_minimum_size = Vector2(180, 42)
	if hint_limit <= 0:
		ask_hint_btn.text = tr("HINT_NONE_DETECTIVE")
		ask_hint_btn.disabled = true
	elif hints_left <= 0:
		ask_hint_btn.text = tr("HINT_USED_ALL_BTN")
		ask_hint_btn.disabled = true
	else:
		ask_hint_btn.text = tr("HINT_BTN_ASK_FMT") % [hints_left, hint_limit]
		ask_hint_btn.pressed.connect(func():
			CaseState.request_next_hint()
			SaveManager.save_game("hint_used")
			_populate_overview()
		)
	hint_hdr.add_child(ask_hint_btn)
	hv.add_child(hint_hdr)
	var body_hint: String = hint_text if not hint_text.is_empty() else (tr("HINT_DISABLED_DIFFICULTY") if hint_limit <= 0 else tr("NB_HINT_SLOT_EMPTY"))
	hv.add_child(_make_label(body_hint, Color(0.84, 0.9, 0.96, 1.0)))
	hint_card.add_child(hv)
	overview_list.add_child(hint_card)


# ------------------------------------------------------------------------------
# TAB 2: SUSPECT PROFILES
# ------------------------------------------------------------------------------
func _populate_suspects() -> void:
	_clear_container(suspects_list)
	var profiles: Array[Dictionary] = CaseState.get_met_suspect_profiles()
	if profiles.is_empty():
		var card := _make_card_panel()
		card.add_child(_make_label(tr("NB_NO_SUSPECTS_MET")))
		suspects_list.add_child(card)
		return

	for p in profiles:
		var card := _make_card_panel()
		var pv := VBoxContainer.new()
		pv.add_theme_constant_override("separation", 5)

		var npc_id: String = str(p.get("id", ""))
		var role_txt: String = tr("NB_ROLE_WITNESS") if str(p.get("profile_role", "")) == "witness" else tr("NB_ROLE_SUSPECT")
		pv.add_child(_make_label("%s  (%s)" % [tr(str(p.get("name_key", npc_id))), role_txt], Color(1.0, 0.9, 0.5, 1.0), true))

		var loc_txt: String = tr(str(p.get("location_id", "NB_UNKNOWN")))
		pv.add_child(_make_label("%s: %s" % [tr("NB_LOCATION_LABEL"), loc_txt], Color(0.76, 0.9, 1.0, 1.0)))

		var rel_flag: String = str(p.get("relationship_flag", ""))
		var rel_txt: String = tr(str(p.get("relationship_key", "NB_UNKNOWN"))) if (rel_flag.is_empty() or CaseState.has_flag(rel_flag)) else tr("NB_UNKNOWN")
		pv.add_child(_make_label("%s: %s" % [tr("NB_RELATION_LABEL"), rel_txt]))

		var alibi_flag: String = str(p.get("alibi_flag", ""))
		var alibi_txt: String = tr(str(p.get("claimed_alibi_key", "NB_UNKNOWN"))) if (alibi_flag.is_empty() or CaseState.has_flag(alibi_flag)) else tr("NB_UNKNOWN")
		pv.add_child(_make_label("%s: %s" % [tr("NB_ALIBI_LABEL"), alibi_txt], Color(0.84, 0.88, 0.95, 1.0)))

		# Show recorded statements linked to this NPC.
		var count_stmt: int = 0
		for rec in CaseState.heard_statement_records:
			if str(rec.get("npc_id", "")) == npc_id:
				count_stmt += 1
				pv.add_child(_make_label("• [%s] %s" % [str(rec.get("time_str", "")), tr(str(rec.get("text_key", "")))], Color(0.74, 0.92, 0.78, 1.0)))
		if count_stmt == 0:
			pv.add_child(_make_label("%s: %s" % [tr("NB_STATEMENTS_LABEL"), tr("NB_NONE_YET")], Color(0.68, 0.72, 0.8, 1.0)))

		card.add_child(pv)
		suspects_list.add_child(card)


# ------------------------------------------------------------------------------
# TAB 3: COLLECTED EVIDENCE
# ------------------------------------------------------------------------------
func _populate_evidence() -> void:
	_clear_container(evidence_list)
	var items: Array[Dictionary] = CaseState.get_collected_evidence_items()
	if items.is_empty():
		var card := _make_card_panel()
		card.add_child(_make_label(tr("NB_NO_EVIDENCE")))
		evidence_list.add_child(card)
		return

	for item in items:
		var card := _make_card_panel()
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)

		var info_v := VBoxContainer.new()
		info_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var title_txt: String = tr(str(item.get("title_key", "")))
		var loc_id: String = str(item.get("location_key", ""))
		var loc_txt: String = LocationManager.get_location_name(loc_id)
		if loc_txt.is_empty() or loc_txt == loc_id:
			loc_txt = tr(loc_id) if not loc_id.is_empty() else tr("INSP_LOC_UNKNOWN")
		var badge: String = "[CCTV]" if bool(item.get("is_cctv", false)) else "[%s]" % str(item.get("category", "clue")).to_upper()

		info_v.add_child(_make_label("%s  %s" % [badge, title_txt], Color(1.0, 0.9, 0.52, 1.0), true))
		info_v.add_child(_make_label("%s %s" % [tr("INSP_FOUND_AT_PREFIX"), loc_txt], Color(0.78, 0.88, 0.96, 1.0)))
		row.add_child(info_v)

		var inspect_btn := Button.new()
		inspect_btn.custom_minimum_size = Vector2(130, 46)
		inspect_btn.text = tr("NB_BTN_INSPECT")
		inspect_btn.add_theme_font_size_override("font_size", _body_font_size())
		var captured: Dictionary = item.duplicate(true)
		inspect_btn.pressed.connect(func():
			open_item_inspection.emit(captured)
		)
		row.add_child(inspect_btn)

		card.add_child(row)
		evidence_list.add_child(card)


# ------------------------------------------------------------------------------
# TAB 4: WITNESS STATEMENTS
# ------------------------------------------------------------------------------
func _populate_statements() -> void:
	_clear_container(stmt_filter_row)
	_clear_container(statements_list)

	var records: Array[Dictionary] = CaseState.heard_statement_records
	if records.is_empty():
		var card := _make_card_panel()
		card.add_child(_make_label(tr("NB_NO_STATEMENTS")))
		statements_list.add_child(card)
		return

	# Collect unique speakers for filter pills.
	var speakers: Array[Dictionary] = []
	var seen_ids: Array[String] = []
	for rec in records:
		var nid: String = str(rec.get("npc_id", ""))
		if not seen_ids.has(nid):
			seen_ids.append(nid)
			speakers.append({"id": nid, "name_key": str(rec.get("speaker_key", nid))})

	var all_btn := Button.new()
	all_btn.custom_minimum_size = Vector2(96, 42)
	all_btn.text = tr("NB_FILTER_ALL")
	all_btn.disabled = (_selected_speaker_filter == "all")
	all_btn.pressed.connect(func():
		_selected_speaker_filter = "all"
		_populate_statements()
	)
	stmt_filter_row.add_child(all_btn)

	for sp in speakers:
		var sid: String = str(sp["id"])
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(130, 42)
		btn.text = tr(str(sp["name_key"]))
		btn.disabled = (_selected_speaker_filter == sid)
		btn.pressed.connect(func():
			_selected_speaker_filter = sid
			_populate_statements()
		)
		stmt_filter_row.add_child(btn)

	for rec in records:
		var nid: String = str(rec.get("npc_id", ""))
		if _selected_speaker_filter != "all" and nid != _selected_speaker_filter:
			continue
		var card := _make_card_panel()
		var sv := VBoxContainer.new()
		sv.add_theme_constant_override("separation", 4)
		var speaker_name: String = tr(str(rec.get("speaker_key", nid)))
		sv.add_child(_make_label("%s  •  %s" % [speaker_name, str(rec.get("time_str", ""))], Color(0.68, 0.92, 1.0, 1.0), true))
		sv.add_child(_make_label(tr(str(rec.get("text_key", "")))))
		card.add_child(sv)
		statements_list.add_child(card)


# ------------------------------------------------------------------------------
# TAB 5: INVESTIGATION TIMELINE
# ------------------------------------------------------------------------------
func _populate_timeline() -> void:
	_clear_container(timeline_list)
	tl_time_input.placeholder_text = tr("NB_TIMELINE_TIME_HINT")
	tl_fact_input.placeholder_text = tr("NB_TIMELINE_FACT_HINT")
	tl_add_btn.text = tr("NB_TIMELINE_ADD_BTN")

	var entries: Array[Dictionary] = CaseState.timeline_entries
	if entries.is_empty():
		var card := _make_card_panel()
		card.add_child(_make_label(tr("NB_NO_TIMELINE")))
		timeline_list.add_child(card)
		return

	var evals: Array[Dictionary] = CaseState.get_timeline_evaluations()
	for i in range(entries.size()):
		var ent: Dictionary = entries[i]
		var ev: Dictionary = evals[i] if i < evals.size() else {"status": "unverified", "feedback_key": "NB_TIMELINE_NEEDS_TIME"}
		var status: String = str(ev.get("status", "unverified"))

		var card := _make_card_panel(status == "conflict")
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)

		var text_v := VBoxContainer.new()
		text_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var t_str: String = str(ent.get("time_str", ""))
		var t_badge: String = t_str if not t_str.is_empty() else "??:??"
		var body: String = str(ent.get("custom_text", ""))
		if body.is_empty():
			body = tr(str(ent.get("label_key", "")))
		text_v.add_child(_make_label("[%s]  %s" % [t_badge, body], Color(1.0, 0.92, 0.6, 1.0), true))

		var fb_text: String = tr(str(ev.get("feedback_key", "NB_TIMELINE_NEEDS_TIME")))
		if status == "conflict":
			fb_text = fb_text % str(ev.get("conflict_time", ""))
			text_v.add_child(_make_label(fb_text, Color(1.0, 0.72, 0.38, 1.0)))
		elif status == "consistent":
			text_v.add_child(_make_label(fb_text, Color(0.55, 0.92, 0.65, 1.0)))
		else:
			text_v.add_child(_make_label(fb_text, Color(0.72, 0.78, 0.88, 1.0)))
		row.add_child(text_v)

		var up_btn := Button.new()
		up_btn.custom_minimum_size = Vector2(56, 44)
		up_btn.text = tr("NB_BTN_UP")
		up_btn.disabled = (i == 0)
		var idx: int = i
		up_btn.pressed.connect(func(): CaseState.move_timeline_entry(idx, -1))
		row.add_child(up_btn)

		var down_btn := Button.new()
		down_btn.custom_minimum_size = Vector2(56, 44)
		down_btn.text = tr("NB_BTN_DOWN")
		down_btn.disabled = (i == entries.size() - 1)
		down_btn.pressed.connect(func(): CaseState.move_timeline_entry(idx, 1))
		row.add_child(down_btn)

		card.add_child(row)
		timeline_list.add_child(card)


func _on_add_timeline_fact() -> void:
	var fact: String = tl_fact_input.text.strip_edges()
	if fact.is_empty():
		return
	var time_val: String = tl_time_input.text.strip_edges()
	CaseState.add_timeline_fact("", fact, time_val)
	tl_time_input.text = ""
	tl_fact_input.text = ""


# ------------------------------------------------------------------------------
# TAB 6: EVIDENCE CONNECTIONS
# ------------------------------------------------------------------------------
func _populate_connections() -> void:
	conn_picker_label.text = tr("NB_CONN_PICK_PROMPT")
	conn_picker_label.add_theme_font_size_override("font_size", _heading_font_size())
	conn_note_input.placeholder_text = tr("NB_CONN_NOTE_HINT")
	conn_save_btn.text = tr("NB_CONN_UPDATE_BTN") if not _editing_conn_id.is_empty() else tr("NB_CONN_SAVE_BTN")
	conn_cancel_edit_btn.text = tr("NB_CONN_CANCEL_EDIT")
	conn_cancel_edit_btn.visible = not _editing_conn_id.is_empty()
	conn_saved_title.text = tr("NB_CONN_SAVED_TITLE")
	conn_saved_title.add_theme_font_size_override("font_size", _heading_font_size())

	if conn_preset_opt.item_count != PRESET_NOTE_KEYS.size():
		conn_preset_opt.clear()
		for k in PRESET_NOTE_KEYS:
			conn_preset_opt.add_item(tr(k))
	else:
		for i in range(PRESET_NOTE_KEYS.size()):
			conn_preset_opt.set_item_text(i, tr(PRESET_NOTE_KEYS[i]))

	_clear_container(conn_picker_list)
	var selectable: Array[Dictionary] = _get_connectable_items()
	if selectable.is_empty():
		conn_picker_list.add_child(_make_label(tr("NB_NO_EVIDENCE")))
	else:
		for item in selectable:
			var iid: String = str(item["id"])
			var cb := CheckBox.new()
			cb.custom_minimum_size = Vector2(0, 42)
			cb.text = str(item["label"])
			cb.button_pressed = _selected_conn_ids.has(iid)
			cb.add_theme_font_size_override("font_size", _body_font_size())
			cb.toggled.connect(func(pressed: bool):
				if pressed:
					if not _selected_conn_ids.has(iid):
						_selected_conn_ids.append(iid)
				else:
					_selected_conn_ids.erase(iid)
			)
			conn_picker_list.add_child(cb)

	conn_save_btn.disabled = false

	_clear_container(conn_saved_list)
	if CaseState.saved_connections.is_empty():
		var empty_c := _make_card_panel()
		empty_c.add_child(_make_label(tr("NB_CONN_NONE_SAVED")))
		conn_saved_list.add_child(empty_c)
		return

	var lookup: Dictionary = {}
	for s_item in selectable:
		lookup[str(s_item["id"])] = str(s_item["label"])

	for conn in CaseState.saved_connections:
		var status: String = str(conn.get("status", "invalid"))
		var card := _make_card_panel(status == "partial")
		var cv := VBoxContainer.new()
		cv.add_theme_constant_override("separation", 6)

		var labels: Array[String] = []
		for raw_id in conn.get("item_ids", []):
			var sid: String = str(raw_id)
			labels.append(str(lookup.get(sid, sid)))
		cv.add_child(_make_label(" + ".join(labels), Color(1.0, 0.9, 0.52, 1.0), true))

		var note_txt: String = str(conn.get("note_text", ""))
		if not note_txt.is_empty():
			cv.add_child(_make_label("%s: %s" % [tr("NB_CONN_NOTE_LABEL"), note_txt]))

		var status_key: String = "NB_CONN_STATUS_INVALID"
		var status_col := Color(0.85, 0.65, 0.65, 1.0)
		if status == "valid":
			status_key = "NB_CONN_STATUS_VALID"
			status_col = Color(0.55, 0.95, 0.65, 1.0)
		elif status == "partial":
			status_key = "NB_CONN_STATUS_PARTIAL"
			status_col = Color(1.0, 0.82, 0.42, 1.0)
		var eval_note: String = tr(str(conn.get("note_key", "")))
		cv.add_child(_make_label("%s — %s" % [tr(status_key), eval_note], status_col))

		var btn_row := HBoxContainer.new()
		btn_row.add_theme_constant_override("separation", 10)
		var cid: String = str(conn.get("id", ""))
		var edit_btn := Button.new()
		edit_btn.custom_minimum_size = Vector2(100, 42)
		edit_btn.text = tr("NB_BTN_EDIT")
		var conn_copy: Dictionary = conn.duplicate(true)
		edit_btn.pressed.connect(func():
			_editing_conn_id = str(conn_copy.get("id", ""))
			_selected_conn_ids.clear()
			for x in conn_copy.get("item_ids", []):
				_selected_conn_ids.append(str(x))
			conn_note_input.text = str(conn_copy.get("note_text", ""))
			_populate_connections()
		)
		btn_row.add_child(edit_btn)

		var del_btn := Button.new()
		del_btn.custom_minimum_size = Vector2(100, 42)
		del_btn.text = tr("NB_BTN_REMOVE")
		del_btn.pressed.connect(func():
			if _editing_conn_id == cid:
				_editing_conn_id = ""
				_selected_conn_ids.clear()
			CaseState.remove_connection(cid)
		)
		btn_row.add_child(del_btn)
		cv.add_child(btn_row)

		card.add_child(cv)
		conn_saved_list.add_child(card)


func _get_connectable_items() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for item in CaseState.get_collected_evidence_items():
		var iid: String = str(item.get("id", ""))
		out.append({
			"id": iid,
			"label": "[%s] %s" % [tr("NB_BADGE_CLUE"), tr(str(item.get("title_key", iid)))],
		})
	for st_id in CaseState.heard_statements:
		out.append({
			"id": st_id,
			"label": "[%s] %s" % [tr("NB_BADGE_STMT"), st_id],
		})
	return out


func _on_preset_selected(index: int) -> void:
	if index > 0 and index < PRESET_NOTE_KEYS.size():
		conn_note_input.text = tr(PRESET_NOTE_KEYS[index])


func _on_save_connection_pressed() -> void:
	if _selected_conn_ids.size() < 2:
		conn_note_input.placeholder_text = tr("LOGIC_LINK_NEED_TWO")
		return
	var note_txt: String = conn_note_input.text.strip_edges()
	CaseState.add_or_update_connection(_editing_conn_id, _selected_conn_ids, note_txt)
	_editing_conn_id = ""
	_selected_conn_ids.clear()
	conn_note_input.text = ""
	conn_preset_opt.select(0)


func _on_cancel_edit_pressed() -> void:
	_editing_conn_id = ""
	_selected_conn_ids.clear()
	conn_note_input.text = ""
	_populate_connections()


func _on_toggle_text_size() -> void:
	CaseState.set_notebook_large_text(not CaseState.notebook_large_text)
