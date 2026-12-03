extends Control
## Case Failed & Retry UI.
## Handles failure penalties, RewardedAdService stub retry, coin resume option, and free fresh restart.
## NEVER reveals killer, motive, method, or solution.

signal retry_completed()

@onready var title_label: Label = $CenterBox/Panel/Margin/VBox/TitleLabel
@onready var reason_label: Label = $CenterBox/Panel/Margin/VBox/ReasonLabel
@onready var penalty_label: Label = $CenterBox/Panel/Margin/VBox/PenaltyLabel
@onready var mode_info_label: Label = $CenterBox/Panel/Margin/VBox/ModeInfoLabel
@onready var ad_status_label: Label = $CenterBox/Panel/Margin/VBox/AdStatusLabel
@onready var ad_retry_btn: Button = $CenterBox/Panel/Margin/VBox/BtnRow/AdRetryButton
@onready var coin_retry_btn: Button = $CenterBox/Panel/Margin/VBox/BtnRow/CoinRetryButton
@onready var free_restart_btn: Button = $CenterBox/Panel/Margin/VBox/BtnRow/FreeRestartButton

var _busy: bool = false
var _last_fail_coins: int = 0
var _last_fail_rep: int = 0
var _reason_key: String = "FAIL_OUT_OF_ACCUSATIONS"


func _ready() -> void:
	visible = false
	ad_retry_btn.pressed.connect(_on_ad_retry_pressed)
	coin_retry_btn.pressed.connect(_on_coin_retry_pressed)
	free_restart_btn.pressed.connect(_on_free_restart_pressed)
	LocalizationManager.language_changed.connect(func(_l):
		if visible:
			_refresh_texts()
	)


func open_failed(reason_key: String) -> void:
	_reason_key = reason_key if not reason_key.is_empty() else "FAIL_OUT_OF_ACCUSATIONS"
	_busy = false
	ad_status_label.visible = false

	var case_id: String = CaseState.active_case_id
	var fail_num: int = SaveManager.increment_case_failure(case_id)
	var cost: Dictionary = ScoringEngine.get_scaled_failure_cost(SaveManager.difficulty, fail_num)
	_last_fail_coins = int(cost.get("coins", 0))
	_last_fail_rep = int(cost.get("reputation_loss", 0))

	if _last_fail_coins > 0:
		var fail_txn_id: String = "penalty::%s::case_fail_%d" % [case_id, fail_num]
		CoinManager.apply_transaction(fail_txn_id, -_last_fail_coins, "TXN_CASE_FAILED", "case_penalty", case_id)
	if _last_fail_rep > 0:
		SaveManager.adjust_reputation(-_last_fail_rep)

	SaveManager.save_game("case_failed")
	visible = true
	_refresh_texts()


func _refresh_texts() -> void:
	var diff_cfg: Dictionary = BalanceConfig.get_difficulty_config(SaveManager.difficulty)
	var retry_mode: String = str(diff_cfg.get("retry_mode", "resume"))
	var retry_cost: int = ScoringEngine.get_scaled_retry_coin_cost(SaveManager.difficulty)

	title_label.text = tr("FAIL_TITLE")
	reason_label.text = tr(_reason_key)
	penalty_label.text = tr("FAIL_PENALTY_FMT") % [_last_fail_coins, _last_fail_rep, CoinManager.balance, SaveManager.reputation]

	if retry_mode == "resume":
		mode_info_label.text = tr("FAIL_MODE_RESUME_INFO")
		ad_retry_btn.text = tr("FAIL_BTN_AD_RESUME")
		coin_retry_btn.visible = true
		coin_retry_btn.text = tr("FAIL_BTN_COIN_RESUME_FMT") % retry_cost
		coin_retry_btn.disabled = (not CoinManager.can_afford(retry_cost)) or _busy
	else:
		mode_info_label.text = tr("FAIL_MODE_RESTART_INFO")
		ad_retry_btn.text = tr("FAIL_BTN_AD_RESTART")
		coin_retry_btn.visible = false

	free_restart_btn.text = tr("FAIL_BTN_FREE_RESTART")
	var ad_ok: bool = RewardedAdService.is_ad_available()
	ad_retry_btn.disabled = _busy or not ad_ok
	if not ad_ok and not _busy:
		ad_retry_btn.text = tr("FAIL_BTN_AD_OFFLINE")
	free_restart_btn.disabled = _busy


func _on_ad_retry_pressed() -> void:
	if _busy:
		return
	_busy = true
	ad_status_label.text = tr("FAIL_AD_WATCHING")
	ad_status_label.visible = true
	_refresh_texts()

	var ad_res: Dictionary = await RewardedAdService.simulate_watch_ad(self)
	if not bool(ad_res.get("watched", false)):
		ad_status_label.text = tr("FAIL_AD_FAILED")
		_busy = false
		_refresh_texts()
		return

	_execute_retry(true)


func _on_coin_retry_pressed() -> void:
	if _busy:
		return
	var retry_cost: int = ScoringEngine.get_scaled_retry_coin_cost(SaveManager.difficulty)
	if not CoinManager.can_afford(retry_cost):
		return
	var case_id: String = CaseState.active_case_id
	var txn_id: String = "retry_fee::%s::r%d" % [case_id, CaseState.retry_count + 1]
	CoinManager.apply_transaction(txn_id, -retry_cost, "TXN_RETRY_RESUME", "retry_cost", case_id)
	_execute_retry(true)


func _on_free_restart_pressed() -> void:
	if _busy:
		return
	_execute_retry(false)


func _execute_retry(allow_resume: bool) -> void:
	var diff_cfg: Dictionary = BalanceConfig.get_difficulty_config(SaveManager.difficulty)
	var retry_mode: String = str(diff_cfg.get("retry_mode", "resume"))
	var case_id: String = CaseState.active_case_id

	if allow_resume and retry_mode == "resume":
		var bonus: int = maxi(1, int(diff_cfg.get("retry_bonus_accusations", 1)))
		CaseState.grant_retry_accusations(bonus)
	else:
		if not case_id.is_empty():
			CaseLoader.load_case(case_id)

	SaveManager.save_game("case_retry")
	visible = false
	_busy = false
	retry_completed.emit()
