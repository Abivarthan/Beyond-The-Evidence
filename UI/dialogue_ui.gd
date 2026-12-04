extends Control
## Mobile-first dialogue panel with multi-turn back-and-forth exchanges, speaker/portrait shifts,
## scrollable question/evidence lists, voice cues, audio ducking, and live EN/TA localization.

signal dialogue_closed(npc: Node)
signal open_cctv_requested(camera_id: String)

const INSPECTOR_PORTRAIT := "res://assets/portraits/inspector.png"

@onready var panel_margin: MarginContainer = $PanelMargin
@onready var portrait_rect: TextureRect = $PanelMargin/DialoguePanel/MainVBox/HeaderRow/PortraitRect
@onready var speaker_label: Label = $PanelMargin/DialoguePanel/MainVBox/HeaderRow/SpeakerLabel
@onready var answer_type_label: Label = $PanelMargin/DialoguePanel/MainVBox/HeaderRow/AnswerTypeLabel
@onready var view_cctv_btn: Button = $PanelMargin/DialoguePanel/MainVBox/HeaderRow/ViewCCTVButton
@onready var present_evidence_btn: Button = $PanelMargin/DialoguePanel/MainVBox/HeaderRow/PresentEvidenceButton
@onready var close_btn: Button = $PanelMargin/DialoguePanel/MainVBox/HeaderRow/CloseButton
@onready var npc_text_label: Label = $PanelMargin/DialoguePanel/MainVBox/NpcTextPanel/NpcTextLabel
@onready var list_title_label: Label = $PanelMargin/DialoguePanel/MainVBox/ListTitleLabel
@onready var option_list: VBoxContainer = $PanelMargin/DialoguePanel/MainVBox/OptionScroll/OptionList

var _current_npc: Node = null
var _npc_data: Dictionary = {}
var _current_answer_key: String = ""
var _current_answer_type: String = ""
var _showing_evidence: bool = false
var _owned_unlocked_camera_id: String = ""

var _turn_lines: Array[Dictionary] = []
var _turn_idx: int = 0
var _npc_portrait_path: String = INSPECTOR_PORTRAIT


func _ready() -> void:
	visible = false
	close_btn.pressed.connect(close_dialogue)
	view_cctv_btn.pressed.connect(_on_view_cctv_pressed)
	present_evidence_btn.pressed.connect(_on_present_evidence_pressed)
	LocalizationManager.language_changed.connect(_on_language_changed)
	LocalizationManager.text_scale_changed.connect(_apply_text_scale)
	_apply_text_scale(LocalizationManager.text_scale)


func _unhandled_input(event: InputEvent) -> void:
	if not visible or _turn_lines.is_empty():
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_SPACE or event.keycode == KEY_ENTER:
			_advance_turn()
			get_viewport().set_input_as_handled()


func _apply_text_scale(scale_val: float) -> void:
	if speaker_label:
		speaker_label.add_theme_font_size_override("font_size", int(round(19.0 * scale_val)))
	if answer_type_label:
		answer_type_label.add_theme_font_size_override("font_size", int(round(15.0 * scale_val)))
	if npc_text_label:
		npc_text_label.add_theme_font_size_override("font_size", int(round(17.0 * scale_val)))
	if list_title_label:
		list_title_label.add_theme_font_size_override("font_size", int(round(15.0 * scale_val)))


func apply_safe_margins(m_left: int, m_right: int, m_bottom: int) -> void:
	if panel_margin:
		panel_margin.add_theme_constant_override("margin_left", maxi(18, m_left))
		panel_margin.add_theme_constant_override("margin_right", maxi(18, m_right))
		panel_margin.add_theme_constant_override("margin_bottom", maxi(16, m_bottom))


func open_dialogue(npc: Node, npc_data: Dictionary) -> void:
	_current_npc = npc
	_npc_data = npc_data
	_showing_evidence = false
	_turn_lines.clear()
	_turn_idx = 0
	_current_answer_key = str(npc_data.get("greeting_key", ""))
	_current_answer_type = ""

	var nid: String = str(_npc_data.get("npc_id", ""))
	var nrole: String = str(_npc_data.get("role_key", ""))
	_npc_portrait_path = CharacterRigHelper.get_portrait_path(nid, nrole)

	visible = true
	if AudioManager:
		AudioManager.play_sfx("dialogue_open")
		if AudioManager.has_method("set_dialogue_ducking"):
			AudioManager.set_dialogue_ducking(true)
	_refresh_ui()


func close_dialogue() -> void:
	if not visible:
		return
	visible = false
	_turn_lines.clear()
	var closed_npc: Node = _current_npc
	_current_npc = null
	_npc_data = {}
	if AudioManager:
		AudioManager.play_sfx("ui_tap")
		if AudioManager.has_method("set_dialogue_ducking"):
			AudioManager.set_dialogue_ducking(false)
	dialogue_closed.emit(closed_npc)


func _on_present_evidence_pressed() -> void:
	_turn_lines.clear()
	_showing_evidence = not _showing_evidence
	if AudioManager:
		AudioManager.play_sfx("ui_tap")
	_refresh_options()
	_refresh_turn_or_answer_ui()


func _on_language_changed(_locale: String) -> void:
	if visible:
		_refresh_ui()


func _refresh_ui() -> void:
	_refresh_turn_or_answer_ui()
	close_btn.text = tr("UI_CLOSE")
	view_cctv_btn.text = tr("UI_VIEW_CCTV")
	_refresh_owned_cctv_button()
	_refresh_options()


func _refresh_turn_or_answer_ui() -> void:
	var nname: String = tr(str(_npc_data.get("name_key", "")))
	var nrole: String = tr(str(_npc_data.get("role_key", "")))

	if not _turn_lines.is_empty() and _turn_idx < _turn_lines.size():
		var line: Dictionary = _turn_lines[_turn_idx]
		var sp: String = str(line.get("speaker", "npc"))
		var mood: String = str(line.get("mood", ""))
		var is_last: bool = (_turn_idx >= _turn_lines.size() - 1)

		if sp == "player":
			speaker_label.text = "%s (%s)" % [tr("PLAYER_INSPECTOR_NAME") if tr("PLAYER_INSPECTOR_NAME") != "PLAYER_INSPECTOR_NAME" else "Inspector Aravind", tr("UI_YOU") if tr("UI_YOU") != "UI_YOU" else "You"]
			_set_portrait(INSPECTOR_PORTRAIT)
		else:
			speaker_label.text = "%s (%s)" % [nname, nrole] if not nrole.is_empty() else nname
			_set_portrait(_npc_portrait_path)

		if is_last and not _current_answer_type.is_empty():
			answer_type_label.text = _get_answer_type_text(_current_answer_type)
		elif not mood.is_empty():
			answer_type_label.text = "[%s]" % mood.capitalize()
		else:
			answer_type_label.text = ""

		npc_text_label.text = _resolve_line_text(line)
		return

	speaker_label.text = "%s (%s)" % [nname, nrole] if not nrole.is_empty() else nname
	_set_portrait(_npc_portrait_path)
	answer_type_label.text = _get_answer_type_text(_current_answer_type)
	npc_text_label.text = tr(_current_answer_key) if not _current_answer_key.is_empty() else ""


func _resolve_line_text(line: Dictionary) -> String:
	var is_ta: bool = TranslationServer.get_locale().to_lower().begins_with("ta")
	if is_ta and line.has("text_ta") and not str(line["text_ta"]).is_empty():
		return str(line["text_ta"])
	if line.has("text_en") and not str(line["text_en"]).is_empty():
		return str(line["text_en"])
	if line.has("text") and not str(line["text"]).is_empty():
		return tr(str(line["text"]))
	if line.has("text_key"):
		return tr(str(line["text_key"]))
	return tr(_current_answer_key)


func _set_portrait(path: String) -> void:
	if portrait_rect == null:
		return
	if ResourceLoader.exists(path):
		portrait_rect.texture = ResourceLoader.load(path) as Texture2D
		portrait_rect.visible = true
	else:
		portrait_rect.visible = false


func _refresh_owned_cctv_button() -> void:
	_owned_unlocked_camera_id = ""
	var nid: String = str(_npc_data.get("npc_id", ""))
	if not CaseState.active_case_id.is_empty():
		var unlocked_cams: Array[Dictionary] = InvestigationLogic.get_unlocked_cctv_entries(CaseState.active_case_data, CaseState.flags)
		for cam in unlocked_cams:
			if str(cam.get("owner_npc", "")) == nid:
				_owned_unlocked_camera_id = str(cam.get("id", ""))
				break
	view_cctv_btn.visible = not _owned_unlocked_camera_id.is_empty()


func _on_view_cctv_pressed() -> void:
	if _owned_unlocked_camera_id.is_empty():
		return
	var target_cam: String = _owned_unlocked_camera_id
	close_dialogue()
	open_cctv_requested.emit(target_cam)


func _refresh_options() -> void:
	for child in option_list.get_children():
		child.queue_free()

	if not _turn_lines.is_empty():
		present_evidence_btn.text = tr("UI_PRESENT_EVIDENCE")
		var is_last: bool = (_turn_idx >= _turn_lines.size() - 1)
		list_title_label.text = tr("UI_CONVERSATION") if tr("UI_CONVERSATION") != "UI_CONVERSATION" else "Conversation"
		var next_lbl: String = ""
		if is_last:
			next_lbl = tr("UI_BACK_QUESTIONS") if tr("UI_BACK_QUESTIONS") != "UI_BACK_QUESTIONS" else "Back to Questions"
		else:
			var step_num := "%d/%d" % [_turn_idx + 1, _turn_lines.size()]
			next_lbl = "%s (%s) >" % [tr("UI_CONTINUE") if tr("UI_CONTINUE") != "UI_CONTINUE" else "Continue", step_num]
		var next_btn := _make_option_button(next_lbl)
		next_btn.pressed.connect(_advance_turn)
		option_list.add_child(next_btn)
		return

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
				return
			for item in collected:
				var ev_id: String = str(item.get("id", ""))
				var prefix: String = "[CCTV] " if bool(item.get("is_cctv", false)) else ""
				var btn := _make_option_button(prefix + tr(str(item.get("name_key", ev_id))))
				btn.pressed.connect(func(): _on_evidence_selected(ev_id))
				option_list.add_child(btn)
		else:
			var lbl := Label.new()
			lbl.text = tr("UI_NO_CASE_EVIDENCE")
			lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			option_list.add_child(lbl)
	else:
		present_evidence_btn.text = tr("UI_PRESENT_EVIDENCE")
		list_title_label.text = tr("UI_ASK_QUESTION")
		var questions: Array[Dictionary] = DialogueManager.get_available_questions(_npc_data)
		if questions.is_empty():
			var lbl := Label.new()
			lbl.text = tr("UI_NO_QUESTIONS")
			lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			option_list.add_child(lbl)
			return
		for q in questions:
			var btn := _make_option_button(tr(str(q.get("question_key", q.get("text_key", "")))))
			btn.pressed.connect(func(): _on_question_selected(q))
			option_list.add_child(btn)


func _make_option_button(label_text: String) -> Button:
	var btn := Button.new()
	btn.text = label_text
	btn.custom_minimum_size = Vector2(0, 44)
	btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	btn.add_theme_font_size_override("font_size", int(round(15.0 * LocalizationManager.text_scale)))
	return btn


func _on_question_selected(question: Dictionary) -> void:
	var resp := DialogueManager.evaluate_question(_npc_data, question)
	_apply_response(resp)


func _on_evidence_selected(evidence_id: String) -> void:
	var reaction := DialogueManager.get_evidence_reaction(_npc_data, evidence_id)
	_showing_evidence = false
	_apply_response(reaction)


func _apply_response(resp: Dictionary) -> void:
	_current_answer_key = str(resp.get("answer_key", ""))
	_current_answer_type = str(resp.get("answer_type", ""))
	_turn_lines.clear()
	_turn_idx = 0

	var raw_lines = resp.get("lines", [])
	if typeof(raw_lines) == TYPE_ARRAY and not (raw_lines as Array).is_empty():
		for item in (raw_lines as Array):
			if typeof(item) == TYPE_DICTIONARY:
				_turn_lines.append(item as Dictionary)

	if _turn_lines.is_empty():
		var nid: String = str(_npc_data.get("npc_id", ""))
		if AudioManager:
			AudioManager.play_voice_cue(nid)
	else:
		_play_turn_voice_cue()

	_refresh_ui()


func _advance_turn() -> void:
	if _turn_lines.is_empty():
		return
	if _turn_idx < _turn_lines.size() - 1:
		_turn_idx += 1
		_play_turn_voice_cue()
		_refresh_turn_or_answer_ui()
		_refresh_options()
	else:
		_turn_lines.clear()
		_turn_idx = 0
		if AudioManager:
			AudioManager.play_sfx("ui_tap")
		_refresh_turn_or_answer_ui()
		_refresh_options()


func _play_turn_voice_cue() -> void:
	if AudioManager == null or _turn_lines.is_empty() or _turn_idx >= _turn_lines.size():
		return
	var line: Dictionary = _turn_lines[_turn_idx]
	var sp: String = str(line.get("speaker", "npc"))
	var mood: String = str(line.get("mood", "neutral"))
	var nid: String = "player" if sp == "player" else str(_npc_data.get("npc_id", ""))
	AudioManager.play_voice_cue(nid, mood)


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
