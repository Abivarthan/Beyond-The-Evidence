extends Control
## Mobile-first Accusation Screen with neutral option ordering, confirmation warning,
## AccusationChecker integration, and strict B/C spoiler safety.

signal accusation_closed()
signal accusation_solved(result_bundle: Dictionary)
signal accusation_failed_case(reason_key: String)
signal accusation_feedback(message: String)

@onready var title_label: Label = $SafeMargin/MainPanel/InnerMargin/RootVBox/HeaderRow/TitleLabel
@onready var attempts_label: Label = $SafeMargin/MainPanel/InnerMargin/RootVBox/HeaderRow/AttemptsLabel
@onready var close_btn: Button = $SafeMargin/MainPanel/InnerMargin/RootVBox/HeaderRow/CloseButton

@onready var status_banner: Label = $SafeMargin/MainPanel/InnerMargin/RootVBox/StatusBanner
@onready var suspect_lbl: Label = $SafeMargin/MainPanel/InnerMargin/RootVBox/FormScroll/FormVBox/SuspectLabel
@onready var suspect_opt: OptionButton = $SafeMargin/MainPanel/InnerMargin/RootVBox/FormScroll/FormVBox/SuspectOption
@onready var motive_lbl: Label = $SafeMargin/MainPanel/InnerMargin/RootVBox/FormScroll/FormVBox/MotiveLabel
@onready var motive_opt: OptionButton = $SafeMargin/MainPanel/InnerMargin/RootVBox/FormScroll/FormVBox/MotiveOption
@onready var method_lbl: Label = $SafeMargin/MainPanel/InnerMargin/RootVBox/FormScroll/FormVBox/MethodLabel
@onready var method_opt: OptionButton = $SafeMargin/MainPanel/InnerMargin/RootVBox/FormScroll/FormVBox/MethodOption
@onready var ev_lbl: Label = $SafeMargin/MainPanel/InnerMargin/RootVBox/FormScroll/FormVBox/EvidenceLabel
@onready var ev_box: VBoxContainer = $SafeMargin/MainPanel/InnerMargin/RootVBox/FormScroll/FormVBox/EvidenceCheckList

@onready var submit_btn: Button = $SafeMargin/MainPanel/InnerMargin/RootVBox/FooterRow/SubmitButton

@onready var confirm_overlay: PanelContainer = $ConfirmOverlay
@onready var confirm_title: Label = $ConfirmOverlay/ConfirmMargin/ConfirmVBox/ConfirmTitle
@onready var confirm_body: Label = $ConfirmOverlay/ConfirmMargin/ConfirmVBox/ConfirmBody
@onready var confirm_cancel_btn: Button = $ConfirmOverlay/ConfirmMargin/ConfirmVBox/ConfirmBtns/CancelBtn
@onready var confirm_ok_btn: Button = $ConfirmOverlay/ConfirmMargin/ConfirmVBox/ConfirmBtns/ConfirmBtn

var _suspect_ids: Array[String] = []
var _motive_ids: Array[String] = []
var _method_ids: Array[String] = []
var _selected_ev_ids: Array[String] = []
var _submitting: bool = false


func _ready() -> void:
	visible = false
	confirm_overlay.visible = false
	close_btn.pressed.connect(close_accusation)
	submit_btn.pressed.connect(_on_submit_pressed)
	confirm_cancel_btn.pressed.connect(func(): confirm_overlay.visible = false)
	confirm_ok_btn.pressed.connect(_on_confirm_charge)
	LocalizationManager.language_changed.connect(func(_l):
		if visible:
			_refresh_all()
	)
	CaseState.accusations_changed.connect(func(_r, _m):
		if visible:
			_update_attempts_label()
	)


func open_accusation() -> void:
	if CaseState.active_case_id.is_empty():
		return
	_selected_ev_ids.clear()
	status_banner.visible = false
	confirm_overlay.visible = false
	_submitting = false
	visible = true
	_refresh_all()


func close_accusation() -> void:
	if not visible:
		return
	confirm_overlay.visible = false
	visible = false
	accusation_closed.emit()


func _refresh_all() -> void:
	title_label.text = tr("ACC_TITLE")
	close_btn.text = tr("UI_CLOSE")
	suspect_lbl.text = tr("ACC_STEP_SUSPECT")
	motive_lbl.text = tr("ACC_STEP_MOTIVE")
	method_lbl.text = tr("ACC_STEP_METHOD")
	ev_lbl.text = tr("ACC_STEP_EVIDENCE")
	submit_btn.text = tr("ACC_BTN_SUBMIT")
	confirm_title.text = tr("ACC_CONFIRM_TITLE")
	confirm_cancel_btn.text = tr("NB_CONN_CANCEL_EDIT")
	confirm_ok_btn.text = tr("ACC_BTN_CONFIRM_CHARGE")

	_update_attempts_label()
	_populate_suspects()
	_populate_motives()
	_populate_methods()
	_populate_evidence()


func _update_attempts_label() -> void:
	var diff_cfg: Dictionary = BalanceConfig.get_difficulty_config(SaveManager.difficulty)
	var diff_name: String = tr(str(diff_cfg.get("label_key", "DIFF_NORMAL")))
	if CaseState.max_accusations <= 0:
		attempts_label.text = "%s | %s" % [diff_name, tr("ACC_ATTEMPTS_UNLIMITED")]
	else:
		attempts_label.text = "%s | %s" % [diff_name, tr("ACC_ATTEMPTS_FMT") % [CaseState.remaining_accusations, CaseState.max_accusations]]


func _populate_suspects() -> void:
	suspect_opt.clear()
	_suspect_ids.clear()

	# Include suspects the player has met OR suspects linked to collected evidence.
	# Sorted alphabetically by translated display name so order never leaks the killer.
	var eligible: Dictionary = {}
	for sid in CaseState.met_suspects:
		eligible[sid] = true
	for cid in CaseState.discovered_clues:
		var clue: Dictionary = CaseState.get_clue_data(cid)
		for ls in clue.get("linked_suspects", []):
			eligible[str(ls)] = true

	var candidates: Array[Dictionary] = []
	for raw_s in CaseState.active_case_data.get("suspects", []):
		if typeof(raw_s) != TYPE_DICTIONARY:
			continue
		var s: Dictionary = raw_s
		var sid: String = str(s.get("id", ""))
		if eligible.has(sid):
			candidates.append({"id": sid, "label": tr(str(s.get("name_key", sid)))})

	candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return str(a["label"]) < str(b["label"])
	)

	if candidates.is_empty():
		suspect_opt.add_item(tr("ACC_NO_SUSPECTS_YET"))
		suspect_opt.disabled = true
	else:
		suspect_opt.disabled = false
		for c in candidates:
			_suspect_ids.append(str(c["id"]))
			suspect_opt.add_item(str(c["label"]))


func _populate_motives() -> void:
	motive_opt.clear()
	_motive_ids.clear()
	var list: Array[Dictionary] = []
	for raw_m in CaseState.active_case_data.get("motives", []):
		if typeof(raw_m) == TYPE_DICTIONARY:
			var m: Dictionary = raw_m
			list.append({"id": str(m.get("id", "")), "label": tr(str(m.get("label_key", "")))})
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return str(a["label"]) < str(b["label"])
	)
	for m_item in list:
		_motive_ids.append(str(m_item["id"]))
		motive_opt.add_item(str(m_item["label"]))


func _populate_methods() -> void:
	method_opt.clear()
	_method_ids.clear()
	var raw_methods: Array = CaseState.active_case_data.get("accusation_methods", [])
	var has_methods: bool = not raw_methods.is_empty()
	method_lbl.visible = has_methods
	method_opt.visible = has_methods
	if not has_methods:
		return

	var list: Array[Dictionary] = []
	for raw_mt in raw_methods:
		if typeof(raw_mt) == TYPE_DICTIONARY:
			var mt: Dictionary = raw_mt
			list.append({"id": str(mt.get("id", "")), "label": tr(str(mt.get("label_key", "")))})
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return str(a["label"]) < str(b["label"])
	)
	for item in list:
		_method_ids.append(str(item["id"]))
		method_opt.add_item(str(item["label"]))


func _populate_evidence() -> void:
	for child in ev_box.get_children():
		child.queue_free()
	var items: Array[Dictionary] = CaseState.get_collected_evidence_items()
	if items.is_empty():
		var lbl := Label.new()
		lbl.text = tr("UI_NO_EVIDENCE_COLLECTED")
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		ev_box.add_child(lbl)
		return

	for item in items:
		var iid: String = str(item.get("id", ""))
		var prefix: String = "[CCTV] " if bool(item.get("is_cctv", false)) else ""
		var cb := CheckBox.new()
		cb.custom_minimum_size = Vector2(0, 44)
		cb.text = prefix + tr(str(item.get("title_key", iid)))
		cb.button_pressed = _selected_ev_ids.has(iid)
		cb.toggled.connect(func(pressed: bool):
			if pressed:
				if not _selected_ev_ids.has(iid):
					_selected_ev_ids.append(iid)
			else:
				_selected_ev_ids.erase(iid)
		)
		ev_box.add_child(cb)


func _on_submit_pressed() -> void:
	if _suspect_ids.is_empty():
		_show_status(tr("ACC_ERR_NO_SUSPECT"), Color(1.0, 0.72, 0.4, 1.0))
		return
	if _selected_ev_ids.is_empty():
		_show_status(tr("ACC_ERR_NO_EVIDENCE"), Color(1.0, 0.72, 0.4, 1.0))
		return

	var suspect_name: String = suspect_opt.get_item_text(suspect_opt.selected)
	var motive_name: String = motive_opt.get_item_text(motive_opt.selected) if not _motive_ids.is_empty() else "-"
	var method_name: String = method_opt.get_item_text(method_opt.selected) if not _method_ids.is_empty() else "-"

	var cost: Dictionary = ScoringEngine.get_scaled_wrong_accusation_cost(SaveManager.difficulty)
	var warn_txt: String = tr("ACC_CONFIRM_WARN_FMT") % [int(cost["coins"]), int(cost["reputation_loss"])]

	confirm_body.text = "%s: %s\n%s: %s\n%s: %s\n%s: %d\n\n%s" % [
		tr("NB_ROLE_SUSPECT"), suspect_name,
		tr("ACC_LABEL_MOTIVE"), motive_name,
		tr("ACC_LABEL_METHOD"), method_name,
		tr("NB_TAB_EVIDENCE"), _selected_ev_ids.size(),
		warn_txt,
	]
	confirm_overlay.visible = true


func _on_confirm_charge() -> void:
	if _submitting or _suspect_ids.is_empty():
		return
	_submitting = true
	confirm_overlay.visible = false

	var suspect_id: String = _suspect_ids[clampi(suspect_opt.selected, 0, _suspect_ids.size() - 1)]
	var motive_id: String = _motive_ids[clampi(motive_opt.selected, 0, _motive_ids.size() - 1)] if not _motive_ids.is_empty() else ""
	var method_id: String = _method_ids[clampi(method_opt.selected, 0, _method_ids.size() - 1)] if not _method_ids.is_empty() else ""

	var diff_cfg: Dictionary = BalanceConfig.get_difficulty_config(SaveManager.difficulty)
	var extra_proof: int = int(diff_cfg.get("extra_proof_clues", 0))

	CaseState.record_accusation_attempt()
	var verdict: Dictionary = AccusationChecker.check_accusation(
		CaseState.active_case_folder,
		suspect_id,
		motive_id,
		_selected_ev_ids,
		method_id,
		extra_proof
	)
	var res_code: String = str(verdict.get("result", "wrong"))
	var case_id: String = CaseState.active_case_id

	if res_code == "correct":
		var is_extra: bool = bool(verdict.get("extra_proof", false))
		var already_done: bool = SaveManager.is_case_completed(case_id)
		var level_num: int = int(CaseState.active_case_data.get("level_number", 1))

		var win_bundle: Dictionary = ScoringEngine.evaluate_case_win(
			CaseState.active_case_data,
			CaseState,
			level_num,
			SaveManager.difficulty,
			is_extra,
			already_done
		)
		var post_solution: Dictionary = AccusationChecker.get_solved_summary_only_after_win(CaseState.active_case_folder, true)

		var coins_to_pay: int = int(win_bundle.get("total_coins", 0))
		var txn_info: Dictionary = {"applied": false, "txn_id": "", "actual_delta": 0}
		if coins_to_pay > 0:
			var clear_txn_id: String = "reward::%s::first_clear" % case_id
			var txn_res: Dictionary = CoinManager.apply_transaction(
				clear_txn_id,
				coins_to_pay,
				"TXN_CASE_SOLVED",
				"case_reward",
				case_id
			)
			txn_info = {
				"applied": bool(txn_res.get("applied", false)),
				"txn_id": clear_txn_id,
				"actual_delta": int(txn_res.get("actual_delta", 0)),
			}

		var rep_gain: int = int(win_bundle.get("reputation_delta", 0))
		var actual_rep_delta: int = SaveManager.adjust_reputation(rep_gain)
		SaveManager.record_case_completion(case_id, int(win_bundle.get("stars", 1)), int(win_bundle.get("total_score", 0)))
		CaseRegistry.complete_case(case_id)
		SaveManager.current_level = mini(50, level_num + 1)

		var full_summary: Dictionary = {
			"case_id": case_id,
			"level_number": level_num,
			"win_bundle": win_bundle,
			"solution_summary": post_solution,
			"coin_txn": txn_info,
			"reputation_delta": actual_rep_delta,
			"reputation_total": SaveManager.reputation,
			"coin_balance": CoinManager.balance,
		}
		CaseState.mark_case_solved(full_summary)
		SaveManager.save_game("case_solved")

		visible = false
		_submitting = false
		accusation_solved.emit(full_summary)
		return

	# B ("correct_insufficient_evidence") or C ("wrong"): NEVER reveal killer, motive, or method.
	var wrong_num: int = CaseState.wrong_accusation_count + 1
	var fail_epoch: int = SaveManager.get_case_failure_count(case_id)
	var penalty: Dictionary = ScoringEngine.get_scaled_wrong_accusation_cost(SaveManager.difficulty)
	var coin_pen: int = int(penalty.get("coins", 0))
	var rep_loss: int = int(penalty.get("reputation_loss", 0))

	if coin_pen > 0:
		var pen_txn_id: String = "penalty::%s::f%d_w%d" % [case_id, fail_epoch, wrong_num]
		CoinManager.apply_transaction(pen_txn_id, -coin_pen, "TXN_WRONG_ACCUSATION", "case_penalty", case_id)
	if rep_loss > 0:
		SaveManager.adjust_reputation(-rep_loss)

	var triggered_fail: bool = CaseState.consume_wrong_accusation()
	SaveManager.save_game("wrong_accusation")

	if triggered_fail:
		visible = false
		_submitting = false
		accusation_failed_case.emit("FAIL_OUT_OF_ACCUSATIONS")
		return

	# Show B gentle hint ONLY if allowed on Easy; Normal & Detective use identical neutral message.
	if res_code == "correct_insufficient_evidence" and bool(diff_cfg.get("allow_b_nudge", false)):
		_show_status(tr("ACC_RESULT_B_EASY"), Color(1.0, 0.86, 0.42, 1.0))
	else:
		_show_status(tr("ACC_RESULT_NEUTRAL_FAIL"), Color(1.0, 0.56, 0.48, 1.0))

	_update_attempts_label()
	_submitting = false
	accusation_feedback.emit(tr("ACC_PENALTY_APPLIED_FMT") % [coin_pen, rep_loss])


func _show_status(msg: String, col: Color) -> void:
	status_banner.text = msg
	status_banner.add_theme_color_override("font_color", col)
	status_banner.visible = true
