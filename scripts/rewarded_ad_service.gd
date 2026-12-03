class_name RewardedAdService
extends RefCounted
## Phase 10 Rewarded-Ad Service wrapping Poing Studios godot-admob-plugin + UMP Consent SDK.
## Keeps Phase 7 simulate_watch_ad(host_node) interface intact and falls back safely in editor / offline.
## POLICY GUARANTEES:
##  - Opt-in only on CaseFailedUI retry path (never during exploration, dialogue, or cinematics).
##  - Never unlocks clues or reveals killer/solution.
##  - Early dismissal awards nothing; single-reward token prevents double-credits.
##  - Game remains 100% playable offline (non-ad Free Restart & Coin Resume always available).

const CONFIG_PATH := "res://config/ad_config.json"
const AD_SIMULATION_SECONDS := 1.5
const TEST_REWARDED_ANDROID := "ca-app-pub-3940256099942544/5224354917"

const POING_MOBILE_ADS := "res://addons/admob/src/api/MobileAds.gd"
const POING_AD_REQUEST := "res://addons/admob/src/api/core/AdRequest.gd"
const POING_REWARDED_LOADER := "res://addons/admob/src/api/RewardedAdLoader.gd"
const POING_LOAD_CB := "res://addons/admob/src/api/listeners/RewardedAdLoadCallback.gd"
const POING_REWARD_LISTENER := "res://addons/admob/src/api/listeners/OnUserEarnedRewardListener.gd"
const POING_FULLSCREEN_CB := "res://addons/admob/src/api/listeners/FullScreenContentCallback.gd"
const POING_CONSENT_INFO := "res://addons/admob/src/api/ConsentInformation.gd"
const POING_CONSENT_PARAMS := "res://addons/admob/src/api/core/ConsentRequestParameters.gd"
const POING_CONSENT_UPDATE_CB := "res://addons/admob/src/api/listeners/OnConsentInfoUpdateListener.gd"
const POING_CONSENT_FORM := "res://addons/admob/src/api/ConsentForm.gd"
const POING_CONSENT_DISMISS_CB := "res://addons/admob/src/api/listeners/OnConsentFormDismissedListener.gd"

static var _cfg_loaded: bool = false
static var _cfg: Dictionary = {}
static var _initialized: bool = false
static var _can_request_ads: bool = false
static var _privacy_options_required: bool = false
static var _rewarded_ad: Object = null
static var _is_loading: bool = false
static var _is_showing: bool = false
static var _ad_session_counter: int = 0


static func get_config() -> Dictionary:
	if not _cfg_loaded:
		_cfg_loaded = true
		if FileAccess.file_exists(CONFIG_PATH):
			var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(CONFIG_PATH))
			if typeof(parsed) == TYPE_DICTIONARY:
				_cfg = parsed
	return _cfg


static func is_poing_plugin_installed() -> bool:
	return OS.get_name() == "Android" \
		and ResourceLoader.exists(POING_MOBILE_ADS) \
		and ResourceLoader.exists(POING_REWARDED_LOADER)


static func is_test_mode() -> bool:
	var cfg: Dictionary = get_config()
	if OS.is_debug_build():
		return true
	return bool(cfg.get("test_mode", true)) or str(cfg.get("android_live_rewarded_unit_id", "")).strip_edges().is_empty()


static func get_active_rewarded_unit_id() -> String:
	var cfg: Dictionary = get_config()
	if is_test_mode():
		return str(cfg.get("android_test_rewarded_unit_id", TEST_REWARDED_ANDROID))
	return str(cfg.get("android_live_rewarded_unit_id", ""))


static func initialize_with_consent(host_node: Node) -> void:
	if _initialized or host_node == null:
		return
	_initialized = true

	if not is_poing_plugin_installed():
		# Running on Laptop / Editor or prior to AssetLib plugin installation: safe mock readiness.
		_can_request_ads = true
		return

	# Check UMP Consent before initializing MobileAds (required for EEA/UK/US Privacy Laws).
	if ResourceLoader.exists(POING_CONSENT_INFO) and ResourceLoader.exists(POING_CONSENT_PARAMS):
		var consent_info: Variant = load(POING_CONSENT_INFO)
		var params_cls: Variant = load(POING_CONSENT_PARAMS)
		var update_cb_cls: Variant = load(POING_CONSENT_UPDATE_CB)
		var form_cls: Variant = load(POING_CONSENT_FORM)
		var dismiss_cb_cls: Variant = load(POING_CONSENT_DISMISS_CB)

		var params: Object = params_cls.new()
		var update_cb: Object = update_cb_cls.new()
		update_cb.on_consent_info_update_success = func():
			_privacy_options_required = true
			if consent_info.has_method("is_consent_form_available") and consent_info.is_consent_form_available():
				var dismiss_cb: Object = dismiss_cb_cls.new()
				dismiss_cb.on_consent_form_dismissed = func(_err):
					_init_mobile_ads(consent_info)
				form_cls.load_and_show_consent_form_if_required(dismiss_cb)
			else:
				_init_mobile_ads(consent_info)
		update_cb.on_consent_info_update_failure = func(_err):
			# Offline or transient failure: initialize only if prior consent permits, otherwise stay safe offline.
			_init_mobile_ads(consent_info)
		consent_info.request_consent_info_update(params, update_cb)
	else:
		_can_request_ads = true
		_init_mobile_ads(null)


static func _init_mobile_ads(consent_info: Variant) -> void:
	if consent_info != null and consent_info.has_method("can_request_ads"):
		_can_request_ads = bool(consent_info.can_request_ads())
	else:
		_can_request_ads = true

	if not _can_request_ads:
		return

	var mobile_ads: Variant = load(POING_MOBILE_ADS)
	if mobile_ads and mobile_ads.has_method("initialize"):
		mobile_ads.initialize()
	preload_rewarded_ad()


static func is_privacy_options_available() -> bool:
	if not is_poing_plugin_installed():
		return OS.is_debug_build()
	return _privacy_options_required


static func show_privacy_options(host_node: Node) -> void:
	if not is_poing_plugin_installed():
		if host_node and host_node.has_method("show_feedback"):
			host_node.show_feedback(TranslationServer.translate("AD_PRIVACY_PREVIEW_MSG"), 3.5)
		return
	if ResourceLoader.exists(POING_CONSENT_FORM) and ResourceLoader.exists(POING_CONSENT_DISMISS_CB):
		var form_cls: Variant = load(POING_CONSENT_FORM)
		var dismiss_cb: Object = load(POING_CONSENT_DISMISS_CB).new()
		dismiss_cb.on_consent_form_dismissed = func(_err):
			var consent_info: Variant = load(POING_CONSENT_INFO) if ResourceLoader.exists(POING_CONSENT_INFO) else null
			_init_mobile_ads(consent_info)
		if form_cls.has_method("show_privacy_options_form"):
			form_cls.show_privacy_options_form(dismiss_cb)


static func preload_rewarded_ad() -> void:
	if _is_loading or _rewarded_ad != null or not is_poing_plugin_installed() or not _can_request_ads:
		return
	var unit_id: String = get_active_rewarded_unit_id()
	if unit_id.is_empty():
		return

	_is_loading = true
	var loader: Object = load(POING_REWARDED_LOADER).new()
	var req: Object = load(POING_AD_REQUEST).new()
	var cb: Object = load(POING_LOAD_CB).new()
	cb.on_ad_loaded = func(ad_obj: Object):
		_is_loading = false
		_rewarded_ad = ad_obj
	cb.on_ad_failed_to_load = func(_err):
		_is_loading = false
		_rewarded_ad = null
	loader.load(unit_id, req, cb)


static func is_ad_available() -> bool:
	if _is_showing:
		return false
	if is_poing_plugin_installed():
		return _can_request_ads and _rewarded_ad != null
	# Stub/Test fallback works in editor/desktop tests (except when live offline without plugin).
	return OS.is_debug_build() or OS.get_name() != "Android"


static func simulate_watch_ad(host_node: Node) -> Dictionary:
	if _is_showing:
		return {"watched": false, "reason": "busy", "ad_ref_id": "", "provider": "guard"}
	_is_showing = true
	_ad_session_counter += 1
	var session_id: int = _ad_session_counter

	if not is_poing_plugin_installed():
		# Editor / Laptop / Pre-plugin Test Simulation
		if OS.get_name() == "Android" and not OS.is_debug_build():
			_is_showing = false
			return {"watched": false, "reason": "offline_or_no_sdk", "ad_ref_id": "", "provider": "none"}
		if host_node != null and host_node.is_inside_tree():
			await host_node.get_tree().create_timer(AD_SIMULATION_SECONDS).timeout
		_is_showing = false
		var stub_ref: String = "ad_test_%d_%d" % [session_id, int(Time.get_unix_time_from_system())]
		return {
			"watched": true,
			"ad_ref_id": stub_ref,
			"provider": "test_stub",
		}

	if _rewarded_ad == null or not _can_request_ads:
		_is_showing = false
		preload_rewarded_ad()
		return {"watched": false, "reason": "not_loaded", "ad_ref_id": "", "provider": "poing_admob"}

	# Real Poing Studios AdMob Rewarded Ad flow with strict single-grant & early-close protection.
	var state: Dictionary = {"done": false, "earned": false, "failed": false}
	var fs_cb: Object = load(POING_FULLSCREEN_CB).new()
	fs_cb.on_ad_dismissed_full_screen_content = func():
		state["done"] = true
	fs_cb.on_ad_failed_to_show_full_screen_content = func(_err):
		state["failed"] = true
		state["done"] = true

	var reward_cb: Object = load(POING_REWARD_LISTENER).new()
	reward_cb.on_user_earned_reward = func(_item):
		state["earned"] = true

	_rewarded_ad.full_screen_content_callback = fs_cb
	var ad_instance: Object = _rewarded_ad
	_rewarded_ad = null # Consume single-use ad instance immediately to prevent replay.
	ad_instance.show(reward_cb)

	while not bool(state["done"]) and host_node != null and host_node.is_inside_tree():
		await host_node.get_tree().create_timer(0.15).timeout

	_is_showing = false
	preload_rewarded_ad()

	if bool(state["earned"]) and not bool(state["failed"]):
		return {
			"watched": true,
			"ad_ref_id": "admob_s%d_%d" % [session_id, int(Time.get_unix_time_from_system())],
			"provider": "poing_admob_test" if is_test_mode() else "poing_admob_live",
		}
	return {
		"watched": false,
		"reason": "closed_early_or_failed",
		"ad_ref_id": "",
		"provider": "poing_admob",
	}
