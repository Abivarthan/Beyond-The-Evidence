extends Control
## New Game / Continue / Difficulty / Manual Save & Delete Confirmation Menu.
## Also provides debug-only Coin & Crash-Recovery test hooks (hidden in release builds).

signal menu_closed()
signal menu_feedback(message: String)

@onready var title_label: Label = $SafeMargin/MainPanel/InnerMargin/RootVBox/HeaderRow/TitleLabel
@onready var close_btn: Button = $SafeMargin/MainPanel/InnerMargin/RootVBox/HeaderRow/CloseButton
@onready var summary_label: Label = $SafeMargin/MainPanel/InnerMargin/RootVBox/SummaryLabel
@onready var notice_label: Label = $SafeMargin/MainPanel/InnerMargin/RootVBox/NoticeLabel

@onready var continue_btn: Button = $SafeMargin/MainPanel/InnerMargin/RootVBox/Scroll/VBox/ActionRow1/ContinueButton
@onready var manual_save_btn: Button = $SafeMargin/MainPanel/InnerMargin/RootVBox/Scroll/VBox/ActionRow1/ManualSaveButton

@onready var diff_title_label: Label = $SafeMargin/MainPanel/InnerMargin/RootVBox/Scroll/VBox/DiffTitleLabel
@onready var diff_easy_btn: Button = $SafeMargin/MainPanel/InnerMargin/RootVBox/Scroll/VBox/DiffRow/EasyBtn
@onready var diff_normal_btn: Button = $SafeMargin/MainPanel/InnerMargin/RootVBox/Scroll/VBox/DiffRow/NormalBtn
@onready var diff_detective_btn: Button = $SafeMargin/MainPanel/InnerMargin/RootVBox/Scroll/VBox/DiffRow/DetectiveBtn
@onready var diff_desc_label: Label = $SafeMargin/MainPanel/InnerMargin/RootVBox/Scroll/VBox/DiffDescLabel

@onready var new_game_btn: Button = $SafeMargin/MainPanel/InnerMargin/RootVBox/Scroll/VBox/ActionRow2/NewGameButton
@onready var delete_save_btn: Button = $SafeMargin/MainPanel/InnerMargin/RootVBox/Scroll/VBox/ActionRow2/DeleteSaveButton
@onready var campaign_title_label: Label = $SafeMargin/MainPanel/InnerMargin/RootVBox/Scroll/VBox/CampaignTitleLabel
@onready var case_list_box: VBoxContainer = $SafeMargin/MainPanel/InnerMargin/RootVBox/Scroll/VBox/CaseListBox

@onready var dev_box: VBoxContainer = $SafeMargin/MainPanel/InnerMargin/RootVBox/Scroll/VBox/DevTestBox
@onready var dev_title: Label = $SafeMargin/MainPanel/InnerMargin/RootVBox/Scroll/VBox/DevTestBox/DevTitle
@onready var dev_grant_btn: Button = $SafeMargin/MainPanel/InnerMargin/RootVBox/Scroll/VBox/DevTestBox/DevBtns/GrantCoinsBtn
@onready var dev_reset_btn: Button = $SafeMargin/MainPanel/InnerMargin/RootVBox/Scroll/VBox/DevTestBox/DevBtns/ResetCoinsBtn
@onready var dev_crash_btn: Button = $SafeMargin/MainPanel/InnerMargin/RootVBox/Scroll/VBox/DevTestBox/DevBtns/CrashTestBtn
@onready var dev_output: Label = $SafeMargin/MainPanel/InnerMargin/RootVBox/Scroll/VBox/DevTestBox/DevOutput

@onready var confirm_panel: PanelContainer = $ConfirmOverlay
@onready var confirm_label: Label = $ConfirmOverlay/ConfirmMargin/ConfirmVBox/ConfirmLabel
@onready var confirm_cancel_btn: Button = $ConfirmOverlay/ConfirmMargin/ConfirmVBox/Btns/CancelBtn
@onready var confirm_ok_btn: Button = $ConfirmOverlay/ConfirmMargin/ConfirmVBox/Btns/OkBtn

var _selected_diff: String = "normal"
var _pending_confirm_action: String = "" # "new_game" | "delete"


func _ready() -> void:
	visible = false
	confirm_panel.visible = false
	dev_box.visible = OS.is_debug_build()

	close_btn.pressed.connect(close_menu)
	continue_btn.pressed.connect(_on_continue_pressed)
	manual_save_btn.pressed.connect(_on_manual_save_pressed)
	new_game_btn.pressed.connect(_on_new_game_pressed)
	delete_save_btn.pressed.connect(_on_delete_pressed)

	diff_easy_btn.pressed.connect(func(): _pick_difficulty("easy"))
	diff_normal_btn.pressed.connect(func(): _pick_difficulty("normal"))
	diff_detective_btn.pressed.connect(func(): _pick_difficulty("detective"))

	confirm_cancel_btn.pressed.connect(func():
		confirm_panel.visible = false
		_pending_confirm_action = ""
	)
	confirm_ok_btn.pressed.connect(_on_confirm_action)

	if OS.is_debug_build():
		dev_grant_btn.pressed.connect(func():
			CoinManager.dev_grant_coins(100)
			dev_output.text = "Dev: +100 coins -> Balance: %d | Ledger: %d entries" % [CoinManager.balance, CoinManager.ledger.size()]
			_refresh_view()
		)
		dev_reset_btn.pressed.connect(func():
			CoinManager.dev_reset_coins()
			dev_output.text = "Dev: Coin balance & ledger reset to 0."
			_refresh_view()
		)
		dev_crash_btn.pressed.connect(func():
			var res: Dictionary = SaveManager.dev_run_crash_recovery_test()
			dev_output.text = "Crash Test -> ok=%s | used_backup=%s | balance_ok=%s | key=%s" % [
				str(res.get("ok", false)),
				str(res.get("used_backup", false)),
				str(res.get("balance_preserved", false)),
				str(res.get("message_key", "")),
			]
			_refresh_view()
		)

	SaveManager.save_notice.connect(func(msg_key: String, is_err: bool):
		notice_label.text = tr(msg_key)
		notice_label.add_theme_color_override("font_color", Color(1.0, 0.72, 0.4, 1.0) if is_err else Color(0.6, 0.95, 0.7, 1.0))
		notice_label.visible = true
	)
	SaveManager.save_state_changed.connect(func():
		if visible:
			_refresh_view()
	)
	LocalizationManager.language_changed.connect(func(_l):
		if visible:
			_refresh_view()
	)


func open_menu() -> void:
	_selected_diff = SaveManager.difficulty
	confirm_panel.visible = false
	notice_label.visible = false
	visible = true
	_refresh_view()


func close_menu() -> void:
	if not visible:
		return
	confirm_panel.visible = false
	visible = false
	menu_closed.emit()


func _refresh_view() -> void:
	var has_save: bool = SaveManager.save_exists()
	var can_edit_diff: bool = SaveManager.can_change_difficulty()
	var diff_cfg: Dictionary = BalanceConfig.get_difficulty_config(_selected_diff)

	title_label.text = tr("MENU_TITLE")
	close_btn.text = tr("UI_CLOSE")
	continue_btn.text = tr("MENU_BTN_CONTINUE")
	continue_btn.disabled = not has_save

	manual_save_btn.text = tr("MENU_BTN_SAVE_NOW")
	manual_save_btn.disabled = not SaveManager.campaign_started and CaseState.active_case_id.is_empty()

	new_game_btn.text = tr("MENU_BTN_NEW_GAME")
	delete_save_btn.text = tr("MENU_BTN_DELETE_SAVE")
	delete_save_btn.disabled = not has_save

	diff_easy_btn.text = tr("DIFF_EASY")
	diff_normal_btn.text = tr("DIFF_NORMAL")
	diff_detective_btn.text = tr("DIFF_DETECTIVE")
	diff_easy_btn.disabled = (_selected_diff == "easy")
	diff_normal_btn.disabled = (_selected_diff == "normal")
	diff_detective_btn.disabled = (_selected_diff == "detective")

	var diff_label: String = tr(str(diff_cfg.get("label_key", "DIFF_NORMAL")))
	var status_note: String = "" if can_edit_diff else ("  [" + tr("MENU_DIFF_LOCKED_MIDCASE") + "]")
	diff_title_label.text = tr("MENU_DIFF_TITLE") + status_note
	diff_desc_label.text = "%s — %s" % [diff_label, tr(str(diff_cfg.get("desc_key", "")))]

	summary_label.text = tr("MENU_STATUS_FMT") % [
		CoinManager.balance,
		SaveManager.reputation,
		SaveManager.completed_cases.size(),
		tr(BalanceConfig.get_difficulty_config(SaveManager.difficulty).get("label_key", "DIFF_NORMAL")),
	]

	dev_title.text = tr("MENU_DEV_TITLE")
	confirm_cancel_btn.text = tr("NB_CONN_CANCEL_EDIT")
	confirm_ok_btn.text = tr("MENU_BTN_CONFIRM")
	campaign_title_label.text = tr("MENU_CAMPAIGN_LEVELS_TITLE")
	_rebuild_case_list()


func _rebuild_case_list() -> void:
	for ch in case_list_box.get_children():
		ch.queue_free()

	var slots: Array[Dictionary] = CaseRegistry.get_all_slots()
	for slot in slots:
		var lvl: int = int(slot.get("level_number", 0))
		var cid: String = str(slot.get("case_id", ""))
		var st: String = str(slot.get("status", "locked"))
		var folder: String = str(slot.get("folder", ""))
		var t_key: String = str(slot.get("title_key", ""))
		var title_txt: String = tr(t_key) if not t_key.is_empty() else (tr("CASE_COMING_SOON_TITLE") % lvl)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)

		var lbl := Label.new()
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

		var btn := Button.new()
		btn.custom_minimum_size = Vector2(120, 40)

		if st == "coming_soon" or folder.is_empty():
			lbl.text = "%02d. %s" % [lvl, tr("CASE_COMING_SOON_BADGE")]
			lbl.add_theme_color_override("font_color", Color(0.65, 0.70, 0.78, 1.0))
			btn.text = tr("CASE_BTN_SOON")
			btn.disabled = true
		elif st == "locked":
			lbl.text = "%02d. %s (%s)" % [lvl, title_txt, tr("CASE_STATUS_LOCKED")]
			lbl.add_theme_color_override("font_color", Color(0.75, 0.75, 0.80, 1.0))
			btn.text = tr("WARDROBE_BTN_LOCKED")
			btn.disabled = true
		else:
			var star_txt: String = ""
			if SaveManager.completed_cases.has(cid):
				var rec: Dictionary = SaveManager.completed_cases[cid]
				star_txt = " [%d/3 ★]" % int(rec.get("stars", 1))
			elif st == "active":
				star_txt = " [%s]" % tr("CASE_STATUS_ACTIVE")
			lbl.text = "%02d. %s%s" % [lvl, title_txt, star_txt]
			lbl.add_theme_color_override("font_color", Color(0.88, 0.96, 0.84, 1.0))
			btn.text = tr("CASE_BTN_REPLAY") if st == "completed" else tr("CASE_BTN_PLAY")
			var target_cid: String = cid
			btn.pressed.connect(func():
				if AudioManager:
					AudioManager.play_sfx("ui_tap")
				if not SaveManager.campaign_started:
					SaveManager.start_new_game(_selected_diff, true)
				if CaseLoader.load_case(target_cid):
					SaveManager.save_game("select_case")
					close_menu()
					menu_feedback.emit(tr("CASE_LOADED_FMT") % title_txt)
			)

		row.add_child(lbl)
		row.add_child(btn)
		case_list_box.add_child(row)


func _pick_difficulty(diff_id: String) -> void:
	_selected_diff = diff_id
	# If currently between cases and campaign started, apply immediately and autosave.
	if SaveManager.campaign_started and SaveManager.can_change_difficulty():
		SaveManager.set_difficulty(diff_id)
		SaveManager.save_game("difficulty_change")
	_refresh_view()


func _on_continue_pressed() -> void:
	var res: Dictionary = SaveManager.load_game()
	if bool(res.get("ok", false)):
		close_menu()
		menu_feedback.emit(tr(str(res.get("message_key", "SAVE_LOADED_OK"))))
	else:
		notice_label.text = tr(str(res.get("message_key", "SAVE_CORRUPTED_ERROR")))
		notice_label.add_theme_color_override("font_color", Color(1.0, 0.5, 0.48, 1.0))
		notice_label.visible = true


func _on_manual_save_pressed() -> void:
	var ok: bool = SaveManager.save_game("manual")
	if ok:
		menu_feedback.emit(tr("SAVE_MANUAL_OK"))
		notice_label.text = tr("SAVE_MANUAL_OK")
		notice_label.add_theme_color_override("font_color", Color(0.58, 0.96, 0.68, 1.0))
		notice_label.visible = true
	_refresh_view()


func _on_new_game_pressed() -> void:
	if SaveManager.save_exists():
		_pending_confirm_action = "new_game"
		confirm_label.text = tr("MENU_CONFIRM_NEW_OVERWRITE")
		confirm_panel.visible = true
	else:
		SaveManager.start_new_game(_selected_diff, true)
		close_menu()
		menu_feedback.emit(tr("MENU_NEW_STARTED"))


func _on_delete_pressed() -> void:
	if not SaveManager.save_exists():
		return
	_pending_confirm_action = "delete"
	confirm_label.text = tr("MENU_CONFIRM_DELETE_SAVE")
	confirm_panel.visible = true


func _on_confirm_action() -> void:
	confirm_panel.visible = false
	if _pending_confirm_action == "new_game":
		_pending_confirm_action = ""
		SaveManager.start_new_game(_selected_diff, true)
		close_menu()
		menu_feedback.emit(tr("MENU_NEW_STARTED"))
	elif _pending_confirm_action == "delete":
		_pending_confirm_action = ""
		SaveManager.delete_save_files()
		_refresh_view()
		notice_label.text = tr("MENU_SAVE_DELETED")
		notice_label.add_theme_color_override("font_color", Color(1.0, 0.8, 0.45, 1.0))
		notice_label.visible = true
