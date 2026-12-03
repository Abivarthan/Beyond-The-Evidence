extends Control
## Mobile-first dialogue panel with scrollable question list, evidence presentation, and live localization.

signal dialogue_closed(npc: Node)
signal open_cctv_requested(camera_id: String)

## Keep false in gameplay so NPC lying/truthful tags are never spoiled to the player.
@export var show_debug_answer_type: bool = false

@onready var panel_margin: MarginContainer = $PanelMargin
@onready var speaker_label: Label = $PanelMargin/DialoguePanel/MainVBox/HeaderRow/SpeakerLabel
@onready var answer_type_label: Label = $PanelMargin/DialoguePanel/MainVBox/HeaderRow/AnswerTypeLabel
@onready var view_cctv_btn: Button = $PanelMargin/DialoguePanel/MainVBox/HeaderRow/ViewCCTVButton
@onready var present_evidence_btn: Button = $PanelMargin/DialoguePanel/MainVBox/HeaderRow/PresentEvidenceButton
@onready var close_btn: Button = $PanelMargin/DialoguePanel/MainVBox/HeaderRow/CloseButton
@onready var npc_text_label: Label = $PanelMargin/DialoguePanel/MainVBox/NpcTextPanel/NpcTextLabel
@onready var list_title_label: Label = $PanelMargin/DialoguePanel/MainVBox/ListTitleLabel
@onready var option_list: VBoxContainer = $PanelMargin/DialoguePanel/MainVBox/OptionScroll/OptionList

var _active_npc: Node = null
var _npc_data: Dictionary = {}
var _current_answer_key: String = ""
var _current_answer_type: String = ""
var _showing_evidence: bool = false
var _owned_unlocked_camera_id: String = ""


func _ready() -> void:
	visible = false
	view_cctv_btn.pressed.connect(_on_view_cctv_pressed)
	present_evidence_btn.pressed.connect(_on_present_evidence_pressed)
	close_btn.pressed.connect(close_dialogue)
	LocalizationManager.language_changed.connect(_on_language_changed)


func apply_safe_margins(m_left: int, m_right: int, m_bottom: int) -> void:
	if panel_margin:
		panel_margin.add_theme_constant_override("margin_left", maxi(20, m_left))
		panel_margin.add_theme_constant_override("margin_right", maxi(20, m_right))
		panel_margin.add_theme_constant_override("margin_bottom", maxi(16, m_bottom))


func open_dialogue(npc: Node, npc_data: Dictionary) -> void:
	_active_npc = npc
	_npc_data = npc_data
	_showing_evidence = false
	_current_answer_key = str(npc_data.get("greeting_key", "UI_NO_QUESTIONS"))
	_current_answer_type = ""
	visible = true
	_refresh_ui()


func close_dialogue() -> void:
	if not visible:
		return
	visible = false
	var closed_npc := _active_npc
	_active_npc = null
	_npc_data = {}
	dialogue_closed.emit(closed_npc)


func _on_present_evidence_pressed() -> void:
	_showing_evidence = not _showing_evidence
	_refresh_options()


func _on_language_changed(_locale: String) -> void:
	if visible:
		_refresh_ui()


func _refresh_ui() -> void:
	var npc_name: String = str(_active_npc.get_display_name()) if _active_npc and _active_npc.has_method("get_display_name") else tr(str(_npc_data.get("name_key", "")))
	var role_str: String = tr(str(_npc_data.get("role_key", "")))
	speaker_label.text = "%s (%s)" % [npc_name, role_str] if not role_str.is_empty() else npc_name

	npc_text_label.text = tr(_current_answer_key)
	answer_type_label.text = _get_answer_type_text(_current_answer_type) if show_debug_answer_type else ""
	answer_type_label.visible = show_debug_answer_type and not _current_answer_type.is_empty()

	close_btn.text = tr("UI_END_CONV")
	view_cctv_btn.text = tr("UI_VIEW_CCTV")
	_refresh_owned_cctv_button()
	_refresh_options()


func _refresh_owned_cctv_button() -> void:
	_owned_unlocked_camera_id = ""
	if not CaseState.active_case_id.is_empty():
		var npc_id: String = str(_npc_data.get("npc_id", ""))
		var unlocked_cams: Array[Dictionary] = InvestigationLogic.get_unlocked_cctv_entries(CaseState.active_case_data, CaseState.flags)
		for cam in unlocked_cams:
			if str(cam.get("owner_npc_id", "")) == npc_id:
				_owned_unlocked_camera_id = str(cam.get("id", ""))
				break
	view_cctv_btn.visible = not _owned_unlocked_camera_id.is_empty()


func _on_view_cctv_pressed() -> void:
	var target_cam: String = _owned_unlocked_camera_id
	close_dialogue()
	open_cctv_requested.emit(target_cam)


func _refresh_options() -> void:
	for child in option_list.get_children():
		child.queue_free()

	if _showing_evidence:
		present_evidence_btn.text = tr("UI_BACK_QUESTIONS")
		list_title_label.text = tr("UI_CHOOSE_EVIDENCE")
		if not CaseState.active_case_id.is_empty():
			var collected: Array[Dictionary] = CaseState.get_collected_evidence_items()
			if collected.is_empty():
				var lbl := Label.new()
				lbl.text = tr("UI_NO_EVIDENCE_COLLECTED")
				lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				option_list.add_child(lbl)
			else:
				for item in collected:
					var prefix: String = "[CCTV] " if bool(item.get("is_cctv", false)) else ""
					var btn := _make_option_button(prefix + tr(str(item.get("title_key", ""))))
					var ev_id: String = str(item.get("id", ""))
					btn.pressed.connect(func(): _on_evidence_selected(ev_id))
					option_list.add_child(btn)
		else:
			for ev in DialogueManager.get_placeholder_evidence_list():
				var btn := _make_option_button(tr(str(ev["label_key"])))
				var ev_id: String = str(ev["id"])
				btn.pressed.connect(func(): _on_evidence_selected(ev_id))
				option_list.add_child(btn)
	else:
		present_evidence_btn.text = tr("UI_PRESENT_EVIDENCE")
		list_title_label.text = tr("UI_CHOOSE_QUESTION")
		var questions := DialogueManager.get_available_questions(_npc_data)
		if questions.is_empty():
			var lbl := Label.new()
			lbl.text = tr("UI_NO_QUESTIONS")
			option_list.add_child(lbl)
		else:
			for q in questions:
				var btn := _make_option_button(tr(str(q.get("question_key", ""))))
				var q_copy: Dictionary = q
				btn.pressed.connect(func(): _on_question_selected(q_copy))
				option_list.add_child(btn)


func _make_option_button(label_text: String) -> Button:
	var btn := Button.new()
	btn.text = label_text
	btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	btn.custom_minimum_size = Vector2(0, 52)
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return btn


func _on_question_selected(question: Dictionary) -> void:
	var resp := DialogueManager.evaluate_question(_npc_data, question)
	_current_answer_key = str(resp.get("answer_key", "UI_NO_QUESTIONS"))
	_current_answer_type = str(resp.get("answer_type", ""))
	_refresh_ui()


func _on_evidence_selected(evidence_id: String) -> void:
	var reaction := DialogueManager.get_evidence_reaction(_npc_data, evidence_id)
	_current_answer_key = str(reaction.get("answer_key", "DLG_GENERIC_EV_UNKNOWN"))
	_current_answer_type = str(reaction.get("answer_type", ""))
	_showing_evidence = false
	_refresh_ui()


func _get_answer_type_text(ans_type: String) -> String:
	match ans_type:
		"truthful":
			return "[%s]" % tr("ANS_TYPE_TRUTHFUL")
		"lying":
			return "[%s]" % tr("ANS_TYPE_LYING")
		"incomplete":
			return "[%s]" % tr("ANS_TYPE_INCOMPLETE")
		"evasive":
			return "[%s]" % tr("ANS_TYPE_EVASIVE")
		"reveals_more_later":
			return "[%s]" % tr("ANS_TYPE_REVEALS_LATER")
	return ""
