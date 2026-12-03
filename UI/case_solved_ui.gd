extends Control
## Case Solved Result Screen (plain summary + unlocked solution + score & coin breakdown + reputation + next unlock).
## Includes a clearly marked Phase 8 hook placeholder for arrest cinematic & Velanur news broadcast.

signal solved_closed()

@onready var title_label: Label = $SafeMargin/Panel/InnerMargin/RootVBox/HeaderRow/TitleLabel
@onready var stars_label: Label = $SafeMargin/Panel/InnerMargin/RootVBox/HeaderRow/StarsLabel
@onready var close_btn: Button = $SafeMargin/Panel/InnerMargin/RootVBox/HeaderRow/CloseButton

@onready var summary_body: RichTextLabel = $SafeMargin/Panel/InnerMargin/RootVBox/BodyScroll/SummaryText
@onready var phase8_hook_label: Label = $SafeMargin/Panel/InnerMargin/RootVBox/Phase8HookSlot

@onready var next_case_btn: Button = $SafeMargin/Panel/InnerMargin/RootVBox/ActionRow/NextCaseButton
@onready var replay_btn: Button = $SafeMargin/Panel/InnerMargin/RootVBox/ActionRow/ReplayButton

var _summary: Dictionary = {}
var _next_case_id: String = ""


func _ready() -> void:
	visible = false
	close_btn.pressed.connect(close_solved)
	next_case_btn.pressed.connect(_on_next_case_pressed)
	replay_btn.pressed.connect(_on_replay_pressed)
	LocalizationManager.language_changed.connect(func(_l):
		if visible:
			_refresh_view()
	)


func open_solved(summary: Dictionary) -> void:
	_summary = summary.duplicate(true)
	visible = true
	_refresh_view()


func close_solved() -> void:
	if not visible:
		return
	visible = false
	# Keep post-solve town NPCs & case world active so player can hear post-solve reactions and watch town TVs.
	SaveManager.save_game("after_case_solved")
	solved_closed.emit()


func _refresh_view() -> void:
	var win: Dictionary = _summary.get("win_bundle", {})
	var sol: Dictionary = _summary.get("solution_summary", {})
	var txn: Dictionary = _summary.get("coin_txn", {})
	var level_num: int = int(_summary.get("level_number", 1))
	var case_id: String = str(_summary.get("case_id", ""))
	var stars: int = clampi(int(win.get("stars", 1)), 1, 3)

	title_label.text = "%s — %s" % [tr("SOLVED_TITLE"), tr(str(CaseState.active_case_data.get("title_key", case_id)))]
	stars_label.text = "%s %d/3" % [tr("SOLVED_STARS_PREFIX"), stars]
	close_btn.text = tr("UI_CLOSE")
	replay_btn.text = tr("SOLVED_BTN_REPLAY")
	phase8_hook_label.text = tr("SOLVED_PHASE8_HOOK")

	var lines: Array[String] = []

	# 1. Revealed Solution (displayed ONLY after win)
	lines.append("[b]%s[/b]" % tr("SOLVED_SEC_TRUTH"))
	lines.append("%s: %s" % [tr("NB_ROLE_SUSPECT"), _resolve_suspect_name(str(sol.get("killer_id", "")))])
	lines.append("%s: %s" % [tr("ACC_LABEL_MOTIVE"), _resolve_motive_label(str(sol.get("true_motive_id", "")))])
	lines.append("%s: %s" % [tr("ACC_LABEL_METHOD"), _resolve_method_label(str(sol.get("true_method_id", "")))])
	var ending_key: String = str(CaseState.active_case_data.get("ending", {}).get("ending_text_key", ""))
	if not ending_key.is_empty():
		lines.append(tr(ending_key))
	for tl in sol.get("true_timeline", []):
		lines.append("• %s" % str(tl))

	# 2. Score Breakdown
	lines.append("")
	lines.append("[b]%s: %d (%d/3 ★)[/b]" % [tr("SOLVED_SEC_SCORE"), int(win.get("total_score", 0)), stars])
	for sline in win.get("score_lines", []):
		if typeof(sline) == TYPE_DICTIONARY:
			var pts: int = int(sline.get("points", 0))
			if pts != 0:
				lines.append("  • %s: %+d" % [tr(str(sline.get("key", ""))), pts])

	# 3. Coin Breakdown + Transaction Reference
	lines.append("")
	lines.append("[b]%s[/b]" % tr("SOLVED_SEC_COINS"))
	if not bool(win.get("first_clear_eligible", true)):
		lines.append("  • %s" % tr("SOLVED_REPLAY_NO_COINS"))
	else:
		lines.append("  • %s: +%d" % [tr("SOLVED_BASE_COINS"), int(win.get("base_coins", 0))])
		for bline in win.get("bonus_lines", []):
			if typeof(bline) == TYPE_DICTIONARY:
				lines.append("  • %s: +%d" % [tr(str(bline.get("key", ""))), int(bline.get("coins", 0))])
		lines.append("  • [b]%s: +%d[/b] (%s: %d)" % [
			tr("SOLVED_TOTAL_COINS"),
			int(txn.get("actual_delta", win.get("total_coins", 0))),
			tr("HUD_COINS_WORD"),
			CoinManager.balance,
		])
		if not str(txn.get("txn_id", "")).is_empty():
			lines.append("  • Txn: %s" % str(txn.get("txn_id", "")))

	# 4. Reputation & Next Case Unlock
	lines.append("")
	lines.append("[b]%s[/b]" % tr("SOLVED_SEC_REP"))
	lines.append("  • %+d (%s: %d)" % [int(_summary.get("reputation_delta", 0)), tr("HUD_REP_WORD"), SaveManager.reputation])

	_next_case_id = ""
	if level_num < 50:
		var next_slot: Dictionary = CaseRegistry.get_slot_by_level(level_num + 1)
		var n_folder: String = str(next_slot.get("folder", ""))
		lines.append("  • %s" % (tr("SOLVED_NEXT_UNLOCKED_FMT") % (level_num + 1)))
		if not n_folder.is_empty():
			_next_case_id = str(next_slot.get("case_id", ""))
	else:
		lines.append("  • %s" % tr("SOLVED_CAMPAIGN_ALL_50"))

	next_case_btn.visible = not _next_case_id.is_empty()
	next_case_btn.text = tr("SOLVED_BTN_NEXT_CASE")
	summary_body.text = "\n".join(lines)


func _resolve_suspect_name(sid: String) -> String:
	for s in CaseState.active_case_data.get("suspects", []):
		if typeof(s) == TYPE_DICTIONARY and str(s.get("id", "")) == sid:
			return tr(str(s.get("name_key", sid)))
	return sid


func _resolve_motive_label(mid: String) -> String:
	for m in CaseState.active_case_data.get("motives", []):
		if typeof(m) == TYPE_DICTIONARY and str(m.get("id", "")) == mid:
			return tr(str(m.get("label_key", mid)))
	return mid


func _resolve_method_label(mtid: String) -> String:
	for mt in CaseState.active_case_data.get("accusation_methods", []):
		if typeof(mt) == TYPE_DICTIONARY and str(mt.get("id", "")) == mtid:
			return tr(str(mt.get("label_key", mtid)))
	return mtid


func _on_next_case_pressed() -> void:
	visible = false
	if not _next_case_id.is_empty():
		CaseLoader.load_case(_next_case_id)
		SaveManager.save_game("start_next_case")
	solved_closed.emit()


func _on_replay_pressed() -> void:
	var cid: String = str(_summary.get("case_id", CaseState.active_case_id))
	visible = false
	if not cid.is_empty():
		CaseLoader.load_case(cid)
		SaveManager.save_game("replay_case")
	solved_closed.emit()
