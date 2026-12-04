extends CanvasLayer
## Phase 4 HUD (stabilized): safe-area layout, compact 2-row top-right bar, edge-to-edge modals, and Esc support.

signal camera_switch_requested
signal interact_requested
signal look_dragged(relative: Vector2)
signal sensitivity_changed(multiplier: float)
signal debug_lock_toggled
signal debug_car_toggled
signal debug_flag_toggled
signal reset_vehicle_requested
signal dialogue_closed(npc: Node)
signal modal_state_changed(is_open: bool)

@export var force_show_touch_controls: bool = false
@export var min_safe_padding_px: int = 12

@onready var safe_area_margin: MarginContainer = $SafeAreaMargin
@onready var fps_label: Label = $SafeAreaMargin/RootUI/DebugPanel/DebugVBox/FPSLabel
@onready var camera_mode_label: Label = $SafeAreaMargin/RootUI/DebugPanel/DebugVBox/CameraModeLabel
@onready var speed_label: Label = $SafeAreaMargin/RootUI/DebugPanel/DebugVBox/SpeedLabel
@onready var economy_label: Label = $SafeAreaMargin/RootUI/DebugPanel/DebugVBox/EconomyLabel
@onready var clock_label: Label = $SafeAreaMargin/RootUI/DebugPanel/DebugVBox/ClockLabel
@onready var prompt_panel: PanelContainer = $SafeAreaMargin/RootUI/PromptPanel
@onready var prompt_label: Label = $SafeAreaMargin/RootUI/PromptPanel/PromptLabel
@onready var feedback_label: Label = $SafeAreaMargin/RootUI/FeedbackLabel

@onready var sens_minus_button: PanelContainer = $SafeAreaMargin/RootUI/TopRightPanel/TopRightVBox/Row1/SensMinusButton
@onready var sens_label: Label = $SafeAreaMargin/RootUI/TopRightPanel/TopRightVBox/Row1/SensLabel
@onready var sens_plus_button: PanelContainer = $SafeAreaMargin/RootUI/TopRightPanel/TopRightVBox/Row1/SensPlusButton
@onready var notebook_button: PanelContainer = $SafeAreaMargin/RootUI/TopRightPanel/TopRightVBox/Row1/NotebookButton
@onready var map_button: PanelContainer = $SafeAreaMargin/RootUI/TopRightPanel/TopRightVBox/Row1/MapButton
@onready var settings_button: PanelContainer = $SafeAreaMargin/RootUI/TopRightPanel/TopRightVBox/Row1/SettingsButton
@onready var minimap_widget: Control = $SafeAreaMargin/RootUI/MinimapWidget
@onready var debug_lock_button: PanelContainer = $SafeAreaMargin/RootUI/TopRightPanel/TopRightVBox/Row2/DebugLockButton
@onready var debug_car_button: PanelContainer = $SafeAreaMargin/RootUI/TopRightPanel/TopRightVBox/Row2/DebugCarButton
@onready var debug_flag_button: PanelContainer = $SafeAreaMargin/RootUI/TopRightPanel/TopRightVBox/Row2/DebugFlagButton
@onready var dev_case_button: PanelContainer = $SafeAreaMargin/RootUI/TopRightPanel/TopRightVBox/Row2/DevCaseButton

@onready var touch_controls: Control = $SafeAreaMargin/RootUI/TouchControls
@onready var look_drag_area: Control = $SafeAreaMargin/RootUI/TouchControls/LookDragArea
@onready var virtual_joystick: VirtualJoystick = $SafeAreaMargin/RootUI/TouchControls/VirtualJoystick
@onready var run_button: PanelContainer = $SafeAreaMargin/RootUI/TouchControls/ActionButtons/RunButton
@onready var switch_cam_button: PanelContainer = $SafeAreaMargin/RootUI/TouchControls/ActionButtons/SwitchCameraButton
@onready var interact_button: PanelContainer = $SafeAreaMargin/RootUI/TouchControls/ActionButtons/InteractButton

@onready var driving_touch_controls: Control = $SafeAreaMargin/RootUI/DrivingTouchControls
@onready var drive_look_area: Control = $SafeAreaMargin/RootUI/DrivingTouchControls/DriveLookArea
@onready var steer_left_button: PanelContainer = $SafeAreaMargin/RootUI/DrivingTouchControls/SteerButtons/SteerLeftButton
@onready var steer_right_button: PanelContainer = $SafeAreaMargin/RootUI/DrivingTouchControls/SteerButtons/SteerRightButton
@onready var throttle_button: PanelContainer = $SafeAreaMargin/RootUI/DrivingTouchControls/DriveActionButtons/ThrottleButton
@onready var brake_button: PanelContainer = $SafeAreaMargin/RootUI/DrivingTouchControls/DriveActionButtons/BrakeButton
@onready var exit_vehicle_button: PanelContainer = $SafeAreaMargin/RootUI/DrivingTouchControls/DriveActionButtons/ExitVehicleButton
@onready var reset_vehicle_button: PanelContainer = $SafeAreaMargin/RootUI/DrivingTouchControls/DriveActionButtons/ResetVehicleButton

@onready var dialogue_ui: Control = $DialogueUI
@onready var notebook_ui: Control = $NotebookUI
@onready var cctv_viewer_ui: Control = $CCTVViewerUI
@onready var evidence_inspection_ui: Control = $EvidenceInspectionUI
@onready var accusation_ui: Control = $AccusationUI
@onready var case_failed_ui: Control = $CaseFailedUI
@onready var case_solved_ui: Control = $CaseSolvedUI
@onready var start_menu_ui: Control = $StartMenuUI
@onready var case_registration_ui: Control = $CaseRegistrationUI
@onready var wardrobe_ui: Control = $WardrobeUI
@onready var news_broadcast_ui: Control = $NewsBroadcastUI
@onready var cinematic_director: Control = $CinematicDirector
@onready var tutorial_banner: PanelContainer = $TutorialBannerUI
@onready var settings_overlay: Control = $SettingsOverlay
@onready var settings_title_label: Label = $SettingsOverlay/CenterBox/SettingsPanel/SettingsVBox/SettingsTitle
@onready var settings_lang_label: Label = $SettingsOverlay/CenterBox/SettingsPanel/SettingsVBox/LanguageLabel
@onready var lang_en_btn: Button = $SettingsOverlay/CenterBox/SettingsPanel/SettingsVBox/LangRow/EnglishButton
@onready var lang_ta_btn: Button = $SettingsOverlay/CenterBox/SettingsPanel/SettingsVBox/LangRow/TamilButton
@onready var music_label: Label = $SettingsOverlay/CenterBox/SettingsPanel/SettingsVBox/MusicRow/MusicLabel
@onready var music_slider: HSlider = $SettingsOverlay/CenterBox/SettingsPanel/SettingsVBox/MusicRow/MusicSlider
@onready var sfx_label: Label = $SettingsOverlay/CenterBox/SettingsPanel/SettingsVBox/SFXRow/SFXLabel
@onready var sfx_slider: HSlider = $SettingsOverlay/CenterBox/SettingsPanel/SettingsVBox/SFXRow/SFXSlider
@onready var voice_label: Label = $SettingsOverlay/CenterBox/SettingsPanel/SettingsVBox/VoiceRow/VoiceLabel
@onready var voice_slider: HSlider = $SettingsOverlay/CenterBox/SettingsPanel/SettingsVBox/VoiceRow/VoiceSlider
@onready var quality_label: Label = $SettingsOverlay/CenterBox/SettingsPanel/SettingsVBox/QualityLabel
@onready var quality_low_btn: Button = $SettingsOverlay/CenterBox/SettingsPanel/SettingsVBox/QualityRow/QualityLowBtn
@onready var quality_med_btn: Button = $SettingsOverlay/CenterBox/SettingsPanel/SettingsVBox/QualityRow/QualityMedBtn
@onready var text_size_label: Label = $SettingsOverlay/CenterBox/SettingsPanel/SettingsVBox/TextSizeLabel
@onready var text_normal_btn: Button = $SettingsOverlay/CenterBox/SettingsPanel/SettingsVBox/TextSizeRow/TextNormalBtn
@onready var text_large_btn: Button = $SettingsOverlay/CenterBox/SettingsPanel/SettingsVBox/TextSizeRow/TextLargeBtn
@onready var text_xl_btn: Button = $SettingsOverlay/CenterBox/SettingsPanel/SettingsVBox/TextSizeRow/TextXLBtn
@onready var save_now_btn: Button = $SettingsOverlay/CenterBox/SettingsPanel/SettingsVBox/ActionRow/SaveNowButton
@onready var open_menu_btn: Button = $SettingsOverlay/CenterBox/SettingsPanel/SettingsVBox/ActionRow/OpenMenuButton
@onready var credits_btn: Button = $SettingsOverlay/CenterBox/SettingsPanel/SettingsVBox/CreditsButton
@onready var privacy_options_btn: Button = $SettingsOverlay/CenterBox/SettingsPanel/SettingsVBox/UtilRow/PrivacyOptionsButton
@onready var report_problem_btn: Button = $SettingsOverlay/CenterBox/SettingsPanel/SettingsVBox/UtilRow/ReportProblemButton
@onready var credits_scroll: ScrollContainer = $SettingsOverlay/CenterBox/SettingsPanel/SettingsVBox/CreditsScroll
@onready var credits_text: Label = $SettingsOverlay/CenterBox/SettingsPanel/SettingsVBox/CreditsScroll/CreditsText
@onready var settings_close_btn: Button = $SettingsOverlay/CenterBox/SettingsPanel/SettingsVBox/CloseSettingsButton
@onready var dev_case_panel: Control = $DevCaseDebugPanel
@onready var map_ui: Control = $MapUI

var _has_touch: bool = false
var _is_driving: bool = false
var _is_modal_open: bool = false

var _look_touch_index: int = -1
var _run_touch_index: int = -1
var _steer_left_index: int = -1
var _steer_right_index: int = -1
var _throttle_index: int = -1
var _brake_index: int = -1

var _feedback_timer: float = 0.0
var _fps_update_timer: float = 0.0
var _sensitivity_multiplier: float = 1.0
var _last_mode_text: String = ""
var _cinematic_queue: Array[String] = []
var _cinematic_folder: String = ""
var _pending_solved_summary: Dictionary = {}
var _pending_news_payload: Dictionary = {}
var _open_solved_after_cinematics: bool = false
var _show_news_after_solved: bool = false


func _ready() -> void:
	if OS.has_feature("mobile"):
		DisplayServer.screen_set_orientation(DisplayServer.SCREEN_SENSOR_LANDSCAPE)

	_has_touch = force_show_touch_controls or DisplayServer.is_touchscreen_available()
	_refresh_touch_visibility()

	get_viewport().size_changed.connect(_apply_safe_area)
	LocalizationManager.language_changed.connect(_on_language_changed)
	LocalizationManager.text_scale_changed.connect(_apply_text_scale)

	dialogue_ui.dialogue_closed.connect(_on_dialogue_ui_closed)
	dialogue_ui.open_cctv_requested.connect(_on_dialogue_open_cctv_requested)
	notebook_ui.notebook_closed.connect(_sync_modal_flag)
	notebook_ui.open_item_inspection.connect(open_collected_inspection)
	notebook_ui.open_cctv_requested.connect(open_cctv_viewer)
	notebook_ui.open_accusation_requested.connect(open_accusation)
	cctv_viewer_ui.viewer_closed.connect(_sync_modal_flag)
	cctv_viewer_ui.cctv_feedback.connect(func(msg: String): show_feedback(msg, 3.0))
	evidence_inspection_ui.inspection_closed.connect(_sync_modal_flag)
	evidence_inspection_ui.evidence_collected_feedback.connect(func(msg: String): show_feedback(msg, 3.0))

	accusation_ui.accusation_closed.connect(_sync_modal_flag)
	accusation_ui.accusation_feedback.connect(func(msg: String): show_feedback(msg, 3.5))
	accusation_ui.accusation_solved.connect(_on_accusation_solved_flow)
	accusation_ui.accusation_failed_case.connect(open_case_failed)
	case_failed_ui.retry_completed.connect(_sync_modal_flag)
	case_solved_ui.solved_closed.connect(_on_case_solved_closed)
	start_menu_ui.menu_closed.connect(_sync_modal_flag)
	start_menu_ui.menu_feedback.connect(func(msg: String): show_feedback(msg, 3.5))
	case_registration_ui.registration_closed.connect(_sync_modal_flag)
	case_registration_ui.registration_confirmed.connect(_on_case_registration_confirmed)
	wardrobe_ui.wardrobe_closed.connect(func():
		_sync_modal_flag()
		if AudioManager and TimeManager:
			AudioManager.set_ambience("town_night" if TimeManager.is_night_time() else "town_day")
	)
	wardrobe_ui.wardrobe_feedback.connect(func(msg: String): show_feedback(msg, 3.0))
	news_broadcast_ui.news_closed.connect(_sync_modal_flag)
	cinematic_director.cinematic_finished.connect(_on_cinematic_finished)

	CaseState.case_loaded.connect(func(_id: String):
		_refresh_notebook_button_visibility()
		_refresh_economy_label()
		if AudioManager:
			AudioManager.set_music("investigation")
	)
	CaseState.case_unloaded.connect(func(_id: String):
		_refresh_notebook_button_visibility()
		_refresh_economy_label()
		if AudioManager:
			AudioManager.set_music("calm_town")
	)
	CaseState.accusations_changed.connect(func(_r: int, _m: int): _refresh_economy_label())
	CaseState.contradiction_detected.connect(_on_contradiction_detected)
	CaseState.case_failed_triggered.connect(open_case_failed)
	CoinManager.balance_changed.connect(func(_b: int, d: int, _k: String):
		_refresh_economy_label()
		if AudioManager:
			if d > 0:
				AudioManager.play_sfx("coin_gain")
			elif d < 0:
				AudioManager.play_sfx("coin_loss")
	)
	if TimeManager:
		TimeManager.time_changed.connect(func(_h: int, _m: int, _fmt: String, _n: bool): _refresh_clock_label())
	if AudioManager:
		AudioManager.quality_changed.connect(func(_p: String): _sync_settings_controls())
	SaveManager.reputation_changed.connect(func(_r: int, _d: int): _refresh_economy_label())
	SaveManager.difficulty_changed.connect(func(_d: String): _refresh_economy_label())
	SaveManager.save_notice.connect(func(msg_key: String, _is_err: bool): show_feedback(tr(msg_key), 4.0))

	lang_en_btn.pressed.connect(func(): LocalizationManager.apply_language("en"))
	lang_ta_btn.pressed.connect(func(): LocalizationManager.apply_language("ta"))
	music_slider.value_changed.connect(func(_v: float): _apply_audio_sliders())
	sfx_slider.value_changed.connect(func(_v: float): _apply_audio_sliders())
	voice_slider.value_changed.connect(func(_v: float): _apply_audio_sliders())
	quality_low_btn.pressed.connect(func():
		if AudioManager:
			AudioManager.play_sfx("ui_tap")
			AudioManager.set_graphics_quality("low")
	)
	quality_med_btn.pressed.connect(func():
		if AudioManager:
			AudioManager.play_sfx("ui_tap")
			AudioManager.set_graphics_quality("medium")
	)
	text_normal_btn.pressed.connect(func():
		if AudioManager:
			AudioManager.play_sfx("ui_tap")
		LocalizationManager.apply_text_scale(1.0)
	)
	text_large_btn.pressed.connect(func():
		if AudioManager:
			AudioManager.play_sfx("ui_tap")
		LocalizationManager.apply_text_scale(1.15)
	)
	text_xl_btn.pressed.connect(func():
		if AudioManager:
			AudioManager.play_sfx("ui_tap")
		LocalizationManager.apply_text_scale(1.30)
	)
	credits_btn.pressed.connect(func():
		if AudioManager:
			AudioManager.play_sfx("ui_tap")
		credits_scroll.visible = not credits_scroll.visible
	)
	privacy_options_btn.pressed.connect(func():
		if AudioManager:
			AudioManager.play_sfx("ui_tap")
		RewardedAdService.show_privacy_options(self)
	)
	report_problem_btn.pressed.connect(_on_report_problem_pressed)
	save_now_btn.pressed.connect(func():
		if SaveManager.save_game("manual"):
			show_feedback(tr("SAVE_MANUAL_OK"), 3.0)
	)
	open_menu_btn.pressed.connect(func():
		_close_settings()
		open_start_menu()
	)
	settings_close_btn.pressed.connect(_close_settings)

	# Release Build Security: strictly hide/disable all debug buttons & readouts outside debug builds.
	var is_dbg: bool = OS.is_debug_build()
	fps_label.visible = is_dbg
	camera_mode_label.visible = is_dbg
	debug_lock_button.visible = is_dbg
	debug_car_button.visible = is_dbg
	debug_flag_button.visible = is_dbg
	dev_case_button.visible = is_dbg
	if dev_case_panel:
		dev_case_panel.closed.connect(_on_dev_panel_closed)
	if map_ui:
		map_ui.map_closed.connect(_sync_modal_flag)
	if minimap_widget:
		minimap_widget.minimap_tapped.connect(open_full_map)
	if LocationManager:
		LocationManager.destination_pin_changed.connect(func():
			if LocationManager.has_destination_pin and map_ui and map_ui.visible:
				show_feedback(tr("UI_MAP_PIN_SET") % tr(LocationManager.destination_pin_name_key), 2.2)
		)

	call_deferred("_init_rewarded_ads")

	_refresh_notebook_button_visibility()
	_refresh_economy_label()
	_refresh_clock_label()
	_sync_settings_controls()
	_apply_safe_area()
	_apply_text_scale(LocalizationManager.text_scale)
	_refresh_localized_texts()


func _process(delta: float) -> void:
	if OS.is_debug_build():
		_fps_update_timer -= delta
		if _fps_update_timer <= 0.0:
			_fps_update_timer = 0.5
			fps_label.text = tr("UI_FPS_FMT") % Engine.get_frames_per_second()

	if _feedback_timer > 0.0:
		_feedback_timer -= delta
		if _feedback_timer <= 0.0:
			feedback_label.visible = false


func _exit_tree() -> void:
	_release_all_virtual_actions()


func _input(event: InputEvent) -> void:
	if _is_modal_open:
		return

	if event is InputEventScreenTouch:
		_handle_screen_touch(event)
	elif event is InputEventScreenDrag:
		if _has_touch and event.index == _look_touch_index:
			look_dragged.emit(event.relative)
			get_viewport().set_input_as_handled()

	elif event is InputEventMouseButton and event.device != InputEvent.DEVICE_ID_EMULATION:
		if Input.mouse_mode == Input.MOUSE_MODE_VISIBLE and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			if _try_handle_common_button_tap(event.position):
				get_viewport().set_input_as_handled()
			elif _has_touch and not _is_driving:
				if switch_cam_button.visible and switch_cam_button.get_global_rect().has_point(event.position):
					camera_switch_requested.emit()
					get_viewport().set_input_as_handled()
				elif interact_button.visible and interact_button.get_global_rect().has_point(event.position):
					interact_requested.emit()
					get_viewport().set_input_as_handled()
			elif _has_touch and _is_driving:
				if exit_vehicle_button.get_global_rect().has_point(event.position):
					interact_requested.emit()
					get_viewport().set_input_as_handled()
				elif reset_vehicle_button.get_global_rect().has_point(event.position):
					reset_vehicle_requested.emit()
					get_viewport().set_input_as_handled()


func _handle_screen_touch(event: InputEventScreenTouch) -> void:
	if event.pressed:
		if _try_handle_common_button_tap(event.position):
			get_viewport().set_input_as_handled()
			return

		if not _has_touch:
			return

		if _is_driving:
			_handle_driving_touch_down(event)
		else:
			_handle_on_foot_touch_down(event)
	else:
		_handle_touch_release(event.index)


func _handle_on_foot_touch_down(event: InputEventScreenTouch) -> void:
	if switch_cam_button.visible and switch_cam_button.get_global_rect().has_point(event.position):
		camera_switch_requested.emit()
		get_viewport().set_input_as_handled()
		return

	if interact_button.visible and interact_button.get_global_rect().has_point(event.position):
		interact_requested.emit()
		get_viewport().set_input_as_handled()
		return

	if run_button.visible and run_button.get_global_rect().has_point(event.position):
		_run_touch_index = event.index
		Input.action_press("run")
		get_viewport().set_input_as_handled()
		return

	if _look_touch_index == -1 \
			and look_drag_area.get_global_rect().has_point(event.position) \
			and not virtual_joystick.get_global_rect().has_point(event.position):
		_look_touch_index = event.index


func _handle_driving_touch_down(event: InputEventScreenTouch) -> void:
	if exit_vehicle_button.get_global_rect().has_point(event.position):
		interact_requested.emit()
		get_viewport().set_input_as_handled()
		return

	if reset_vehicle_button.get_global_rect().has_point(event.position):
		reset_vehicle_requested.emit()
		get_viewport().set_input_as_handled()
		return

	if steer_left_button.get_global_rect().has_point(event.position):
		_steer_left_index = event.index
		Input.action_press("move_left")
		get_viewport().set_input_as_handled()
		return

	if steer_right_button.get_global_rect().has_point(event.position):
		_steer_right_index = event.index
		Input.action_press("move_right")
		get_viewport().set_input_as_handled()
		return

	if throttle_button.get_global_rect().has_point(event.position):
		_throttle_index = event.index
		Input.action_press("move_forward")
		get_viewport().set_input_as_handled()
		return

	if brake_button.get_global_rect().has_point(event.position):
		_brake_index = event.index
		Input.action_press("move_back")
		get_viewport().set_input_as_handled()
		return

	if _look_touch_index == -1 and drive_look_area.get_global_rect().has_point(event.position):
		_look_touch_index = event.index


func _handle_touch_release(idx: int) -> void:
	if idx == _run_touch_index:
		_run_touch_index = -1
		Input.action_release("run")
	if idx == _steer_left_index:
		_steer_left_index = -1
		Input.action_release("move_left")
	if idx == _steer_right_index:
		_steer_right_index = -1
		Input.action_release("move_right")
	if idx == _throttle_index:
		_throttle_index = -1
		Input.action_release("move_forward")
	if idx == _brake_index:
		_brake_index = -1
		Input.action_release("move_back")
	if idx == _look_touch_index:
		_look_touch_index = -1


func _release_all_virtual_actions() -> void:
	if _run_touch_index != -1:
		Input.action_release("run")
	if _steer_left_index != -1:
		Input.action_release("move_left")
	if _steer_right_index != -1:
		Input.action_release("move_right")
	if _throttle_index != -1:
		Input.action_release("move_forward")
	if _brake_index != -1:
		Input.action_release("move_back")

	_run_touch_index = -1
	_steer_left_index = -1
	_steer_right_index = -1
	_throttle_index = -1
	_brake_index = -1
	_look_touch_index = -1


func _try_handle_common_button_tap(pos: Vector2) -> bool:
	if sens_minus_button.get_global_rect().has_point(pos):
		_adjust_sensitivity(-0.2)
		return true
	if sens_plus_button.get_global_rect().has_point(pos):
		_adjust_sensitivity(0.2)
		return true
	if debug_lock_button.visible and debug_lock_button.get_global_rect().has_point(pos):
		debug_lock_toggled.emit()
		return true
	if debug_car_button.visible and debug_car_button.get_global_rect().has_point(pos):
		debug_car_toggled.emit()
		return true
	if debug_flag_button.visible and debug_flag_button.get_global_rect().has_point(pos):
		debug_flag_toggled.emit()
		return true
	if dev_case_button.visible and dev_case_button.get_global_rect().has_point(pos):
		open_dev_case_panel()
		return true
	if notebook_button.visible and notebook_button.get_global_rect().has_point(pos):
		open_notebook()
		return true
	if map_button and map_button.visible and map_button.get_global_rect().has_point(pos):
		open_full_map()
		return true
	if minimap_widget and minimap_widget.visible and minimap_widget.get_global_rect().has_point(pos):
		open_full_map()
		return true
	if settings_button.get_global_rect().has_point(pos):
		open_settings()
		return true
	return false


func open_dialogue(npc: Node, npc_data: Dictionary) -> void:
	dialogue_ui.open_dialogue(npc, npc_data)
	_sync_modal_flag()


func _on_dialogue_ui_closed(npc: Node) -> void:
	_sync_modal_flag()
	dialogue_closed.emit(npc)


func _on_dialogue_open_cctv_requested(camera_id: String) -> void:
	open_cctv_viewer(camera_id)


func open_notebook(initial_tab: int = -1) -> void:
	if CaseState.active_case_id.is_empty():
		show_feedback(tr("NB_NO_ACTIVE_CASE"))
		return
	if notebook_ui.visible and initial_tab == -1:
		notebook_ui.close_notebook()
		if AudioManager:
			AudioManager.play_sfx("notebook_close")
		return
	if AudioManager:
		AudioManager.play_sfx("notebook_open")
	notebook_ui.open_notebook(initial_tab)
	tutorial_banner.maybe_show_tip("notebook", "TUT_NOTEBOOK")
	_sync_modal_flag()


func open_spot_inspection(spot_node: Node, clue_data: Dictionary) -> void:
	evidence_inspection_ui.open_for_spot(spot_node, clue_data)
	tutorial_banner.maybe_show_tip("inspection", "TUT_INSPECTION")
	_sync_modal_flag()


func open_collected_inspection(item_data: Dictionary) -> void:
	evidence_inspection_ui.open_collected_item(item_data)
	_sync_modal_flag()


func open_cctv_viewer(preferred_camera_id: String = "") -> void:
	if CaseState.active_case_id.is_empty():
		show_feedback(tr("NB_NO_ACTIVE_CASE"))
		return
	cctv_viewer_ui.open_viewer(preferred_camera_id)
	tutorial_banner.maybe_show_tip("cctv", "TUT_CCTV")
	_sync_modal_flag()


func open_accusation() -> void:
	if CaseState.active_case_id.is_empty():
		show_feedback(tr("NB_NO_ACTIVE_CASE"))
		return
	if CaseState.case_failed:
		open_case_failed("FAIL_OUT_OF_ACCUSATIONS")
		return
	accusation_ui.open_accusation()
	tutorial_banner.maybe_show_tip("accusation", "TUT_ACCUSATION")
	_sync_modal_flag()


func open_case_registration(case_id: String) -> void:
	case_registration_ui.open_for_case(case_id)
	_sync_modal_flag()


func open_wardrobe(start_mode: String = "wardrobe") -> void:
	wardrobe_ui.open_wardrobe(start_mode)
	if AudioManager and start_mode == "shop":
		AudioManager.set_ambience("shop_interior")
	_sync_modal_flag()


func open_latest_solved_news() -> void:
	if not _pending_news_payload.is_empty():
		news_broadcast_ui.open_news(_pending_news_payload)
	else:
		news_broadcast_ui.open_news({
			"headline_key": "C001_NEWS_HEADLINE",
			"body_key": "C001_NEWS_BODY",
			"arrested_name_key": "C001_SUS_RAJENDRAN",
			"victim_name_key": "C001_VICTIM_NAME",
		})
	_sync_modal_flag()


func play_case_cinematic_once(seq_id: String) -> void:
	if CaseState.active_case_folder.is_empty() or SaveManager.has_seen_cinematic(seq_id):
		return
	_cinematic_folder = CaseState.active_case_folder
	_cinematic_queue = [seq_id]
	_open_solved_after_cinematics = false
	_play_next_queued_cinematic()


func _on_case_registration_confirmed(case_id: String) -> void:
	SaveManager.set_complaint_stage("registered")
	if CaseLoader.load_case(case_id):
		CaseState.set_flag("case_001_registered", true)
		SaveManager.save_game("case_registered")
		show_feedback(tr("OBJ_GO_CRIME_SCENE"), 5.0)
		play_case_cinematic_once("opening_complaint")
	_sync_modal_flag()


func _on_accusation_solved_flow(summary: Dictionary) -> void:
	if AudioManager:
		AudioManager.play_sfx("cinematic_sting")
	_pending_solved_summary = summary
	var sol: Dictionary = summary.get("solution_summary", {})
	var k_id: String = str(sol.get("killer_id", ""))
	var arrested_key: String = k_id
	for s in CaseState.active_case_data.get("suspects", []):
		if typeof(s) == TYPE_DICTIONARY and str(s.get("id", "")) == k_id:
			arrested_key = str(s.get("name_key", k_id))
			break
	var ending: Dictionary = CaseState.active_case_data.get("ending", {})
	var victim: Dictionary = CaseState.active_case_data.get("victim", {})
	_pending_news_payload = {
		"headline_key": str(ending.get("news_headline_key", "C001_NEWS_HEADLINE")),
		"body_key": str(ending.get("news_report_key", "C001_NEWS_BODY")),
		"arrested_name_key": arrested_key,
		"victim_name_key": str(victim.get("name_key", "C001_VICTIM_NAME")),
	}
	var post_flag: String = str(CaseState.active_case_data.get("post_solve_flag", ""))
	if not post_flag.is_empty():
		DialogueManager.set_flag(post_flag, true)

	_cinematic_folder = CaseState.active_case_folder
	_cinematic_queue = ["final_confrontation", "arrest_sequence", "case_conclusion"]
	_open_solved_after_cinematics = true
	_show_news_after_solved = true
	_play_next_queued_cinematic()


func _play_next_queued_cinematic() -> void:
	while not _cinematic_queue.is_empty():
		var next_seq: String = _cinematic_queue.pop_front()
		if cinematic_director.play_sequence(_cinematic_folder, next_seq):
			_sync_modal_flag()
			return
	if _open_solved_after_cinematics:
		_open_solved_after_cinematics = false
		open_case_solved(_pending_solved_summary)
	else:
		_sync_modal_flag()


func _on_cinematic_finished(_seq_id: String) -> void:
	_play_next_queued_cinematic()


func _on_case_solved_closed() -> void:
	if _show_news_after_solved:
		_show_news_after_solved = false
		open_latest_solved_news()
	else:
		_sync_modal_flag()


func open_case_failed(reason_key: String = "FAIL_OUT_OF_ACCUSATIONS") -> void:
	if accusation_ui.visible:
		accusation_ui.close_accusation()
	if notebook_ui.visible:
		notebook_ui.close_notebook()
	case_failed_ui.open_failed(reason_key)
	_sync_modal_flag()


func open_case_solved(summary: Dictionary) -> void:
	case_solved_ui.open_solved(summary)
	_sync_modal_flag()


func open_start_menu() -> void:
	start_menu_ui.open_menu()
	_sync_modal_flag()


func open_settings() -> void:
	credits_scroll.visible = false
	_sync_settings_controls()
	settings_overlay.visible = true
	_sync_modal_flag()


func _close_settings() -> void:
	settings_overlay.visible = false
	_sync_modal_flag()


func close_active_modal() -> void:
	if cinematic_director and cinematic_director.is_playing_cinematic():
		return
	if case_failed_ui and case_failed_ui.visible:
		return # Force player to pick a retry option instead of soft-locking.
	if news_broadcast_ui and news_broadcast_ui.visible:
		news_broadcast_ui.close_news()
	elif wardrobe_ui and wardrobe_ui.visible:
		wardrobe_ui.close_wardrobe()
	elif case_registration_ui and case_registration_ui.visible:
		case_registration_ui.close_registration()
	elif case_solved_ui and case_solved_ui.visible:
		case_solved_ui.close_solved()
	elif accusation_ui and accusation_ui.visible:
		accusation_ui.close_accusation()
	elif start_menu_ui and start_menu_ui.visible:
		start_menu_ui.close_menu()
	elif evidence_inspection_ui and evidence_inspection_ui.visible:
		evidence_inspection_ui.close_inspection()
	elif cctv_viewer_ui and cctv_viewer_ui.visible:
		cctv_viewer_ui.close_viewer()
	elif notebook_ui and notebook_ui.visible:
		notebook_ui.close_notebook()
	elif dev_case_panel and dev_case_panel.visible:
		dev_case_panel.close_panel()
	elif settings_overlay.visible:
		_close_settings()
	elif map_ui and map_ui.visible:
		map_ui.close_map()
	elif dialogue_ui.visible:
		dialogue_ui.close_dialogue()


func open_full_map() -> void:
	if map_ui == null:
		return
	if map_ui.visible:
		map_ui.close_map()
		_sync_modal_flag()
		return
	if AudioManager:
		AudioManager.play_sfx("ui_tap")
	map_ui.open_map()
	_sync_modal_flag()


func open_dev_case_panel() -> void:
	if not OS.is_debug_build() or dev_case_panel == null:
		return
	dev_case_panel.open_panel()
	_sync_modal_flag()


func _on_dev_panel_closed() -> void:
	_sync_modal_flag()


func _sync_modal_flag() -> void:
	var any_open: bool = dialogue_ui.visible \
		or settings_overlay.visible \
		or (notebook_ui != null and notebook_ui.visible) \
		or (cctv_viewer_ui != null and cctv_viewer_ui.visible) \
		or (evidence_inspection_ui != null and evidence_inspection_ui.visible) \
		or (accusation_ui != null and accusation_ui.visible) \
		or (case_failed_ui != null and case_failed_ui.visible) \
		or (case_solved_ui != null and case_solved_ui.visible) \
		or (start_menu_ui != null and start_menu_ui.visible) \
		or (case_registration_ui != null and case_registration_ui.visible) \
		or (wardrobe_ui != null and wardrobe_ui.visible) \
		or (news_broadcast_ui != null and news_broadcast_ui.visible) \
		or (cinematic_director != null and cinematic_director.is_playing_cinematic()) \
		or (dev_case_panel != null and dev_case_panel.visible) \
		or (map_ui != null and map_ui.visible)
	_set_modal_open(any_open)


func _refresh_economy_label() -> void:
	if economy_label == null:
		return
	var diff_cfg: Dictionary = BalanceConfig.get_difficulty_config(SaveManager.difficulty)
	var diff_txt: String = tr(str(diff_cfg.get("label_key", "DIFF_NORMAL")))
	var base_txt: String = tr("HUD_ECONOMY_FMT") % [CoinManager.balance, SaveManager.reputation, diff_txt]
	if not CaseState.active_case_id.is_empty() and CaseState.max_accusations > 0:
		base_txt += " (%d/%d)" % [CaseState.remaining_accusations, CaseState.max_accusations]
	economy_label.text = base_txt


func _refresh_notebook_button_visibility() -> void:
	if notebook_button:
		notebook_button.visible = not CaseState.active_case_id.is_empty()


func _on_contradiction_detected(contra: Dictionary) -> void:
	var title_txt: String = tr(str(contra.get("title_key", "")))
	show_feedback(tr("CONTRADICTION_ALERT_FMT") % title_txt, 4.5)


func _set_modal_open(open: bool) -> void:
	if _is_modal_open == open:
		if TimeManager:
			TimeManager.is_paused_for_modal = open
		return
	_is_modal_open = open
	if TimeManager:
		TimeManager.is_paused_for_modal = open
	if open:
		_release_all_virtual_actions()
	_refresh_touch_visibility()
	modal_state_changed.emit(open)


func _refresh_clock_label() -> void:
	if clock_label == null or TimeManager == null:
		return
	clock_label.text = tr("HUD_CLOCK_FMT") % [TimeManager.day_count, TimeManager.get_formatted_clock()]


func _sync_settings_controls() -> void:
	if privacy_options_btn:
		privacy_options_btn.visible = RewardedAdService.is_privacy_options_available()
	if LocalizationManager:
		var ts: float = LocalizationManager.text_scale
		text_normal_btn.disabled = ts < 1.08
		text_large_btn.disabled = ts >= 1.08 and ts < 1.22
		text_xl_btn.disabled = ts >= 1.22
	if AudioManager == null:
		return
	music_slider.set_value_no_signal(AudioManager.music_volume)
	sfx_slider.set_value_no_signal(AudioManager.sfx_volume)
	voice_slider.set_value_no_signal(AudioManager.voice_volume)
	quality_low_btn.disabled = (AudioManager.graphics_quality == "low")
	quality_med_btn.disabled = (AudioManager.graphics_quality == "medium")


func _init_rewarded_ads() -> void:
	RewardedAdService.initialize_with_consent(self)


func _on_report_problem_pressed() -> void:
	var cfg: Dictionary = RewardedAdService.get_config()
	var email: String = str(cfg.get("support_email", "support@velanurdetective.example"))
	var app_ver: String = str(cfg.get("app_version", "1.0.0"))
	var subject: String = ("THE LAST CLUE Feedback (v%s)" % app_ver).uri_encode()
	var vp: Vector2i = DisplayServer.window_get_size()
	var body_raw: String = "App Version: %s\nOS: %s\nScreen: %dx%d\nLocale: %s\nActive Case: %s\n\nDescribe the issue:\n" % [
		app_ver,
		OS.get_name(),
		vp.x,
		vp.y,
		LocalizationManager.current_locale,
		CaseState.active_case_id if not CaseState.active_case_id.is_empty() else "none",
	]
	OS.shell_open("mailto:%s?subject=%s&body=%s" % [email, subject, body_raw.uri_encode()])
	show_feedback(tr("SETTINGS_REPORT_OPENED"), 3.5)


func _apply_audio_sliders() -> void:
	if AudioManager == null:
		return
	AudioManager.set_volumes(music_slider.value, sfx_slider.value, voice_slider.value)


func _adjust_sensitivity(delta_val: float) -> void:
	_sensitivity_multiplier = clampf(snappedf(_sensitivity_multiplier + delta_val, 0.1), 0.4, 2.4)
	_update_sensitivity_label()
	sensitivity_changed.emit(_sensitivity_multiplier)


func _update_sensitivity_label() -> void:
	sens_label.text = tr("UI_SENS_FMT") % _sensitivity_multiplier


func _on_language_changed(_locale: String) -> void:
	_refresh_localized_texts()


func _refresh_localized_texts() -> void:
	_update_sensitivity_label()
	if not _last_mode_text.is_empty():
		camera_mode_label.text = tr("UI_CAMERA_FMT") % _last_mode_text

	debug_lock_button.get_node("Label").text = tr("UI_LOCK_BTN")
	debug_car_button.get_node("Label").text = tr("UI_CAR_BTN")
	debug_flag_button.get_node("Label").text = tr("UI_FLAG_BTN")
	dev_case_button.get_node("Label").text = tr("UI_DEV_BTN")
	notebook_button.get_node("Label").text = tr("UI_NOTEBOOK_BTN")
	if map_button:
		map_button.get_node("Label").text = tr("UI_MAP_BTN")
	settings_button.get_node("Label").text = tr("UI_LANG_BTN")

	switch_cam_button.get_node("Label").text = tr("UI_CAM")
	run_button.get_node("Label").text = tr("UI_RUN")
	interact_button.get_node("Label").text = tr("UI_INSPECT")

	steer_left_button.get_node("Label").text = tr("UI_LEFT")
	steer_right_button.get_node("Label").text = tr("UI_RIGHT")
	throttle_button.get_node("Label").text = tr("UI_GAS")
	brake_button.get_node("Label").text = tr("UI_BRAKE")
	exit_vehicle_button.get_node("Label").text = tr("UI_EXIT")
	reset_vehicle_button.get_node("Label").text = tr("UI_RESET")

	settings_title_label.text = tr("UI_SETTINGS")
	settings_lang_label.text = tr("UI_LANGUAGE")
	lang_en_btn.text = tr("UI_LANG_EN")
	lang_ta_btn.text = tr("UI_LANG_TA")
	music_label.text = tr("SETTINGS_MUSIC")
	sfx_label.text = tr("SETTINGS_SFX")
	voice_label.text = tr("SETTINGS_VOICE")
	quality_label.text = tr("SETTINGS_QUALITY")
	quality_low_btn.text = tr("SETTINGS_QUALITY_LOW")
	quality_med_btn.text = tr("SETTINGS_QUALITY_MED")
	text_size_label.text = tr("SETTINGS_TEXT_SIZE")
	text_normal_btn.text = tr("SETTINGS_TEXT_NORMAL")
	text_large_btn.text = tr("SETTINGS_TEXT_LARGE")
	text_xl_btn.text = tr("SETTINGS_TEXT_XL")
	credits_btn.text = tr("CREDITS_BTN")
	privacy_options_btn.text = tr("SETTINGS_AD_PRIVACY")
	report_problem_btn.text = tr("SETTINGS_REPORT_PROBLEM")
	credits_text.text = tr("CREDITS_BODY")
	save_now_btn.text = tr("MENU_BTN_SAVE_NOW")
	open_menu_btn.text = tr("MENU_OPEN_CAMPAIGN")
	settings_close_btn.text = tr("UI_CLOSE")
	_refresh_economy_label()
	_refresh_clock_label()


func _apply_safe_area() -> void:
	var safe_area: Rect2i = DisplayServer.get_display_safe_area()
	var win_size: Vector2i = DisplayServer.window_get_size()
	var vp_size: Vector2 = get_viewport().get_visible_rect().size

	var m_left := min_safe_padding_px
	var m_top := min_safe_padding_px
	var m_right := min_safe_padding_px
	var m_bottom := min_safe_padding_px

	if win_size.x > 0 and win_size.y > 0 and safe_area.size != Vector2i.ZERO:
		var scale_x := vp_size.x / float(win_size.x)
		var scale_y := vp_size.y / float(win_size.y)
		m_left = maxi(min_safe_padding_px, int(ceil(float(safe_area.position.x) * scale_x)))
		m_top = maxi(min_safe_padding_px, int(ceil(float(safe_area.position.y) * scale_y)))
		m_right = maxi(min_safe_padding_px, int(ceil(float(win_size.x - (safe_area.position.x + safe_area.size.x)) * scale_x)))
		m_bottom = maxi(min_safe_padding_px, int(ceil(float(win_size.y - (safe_area.position.y + safe_area.size.y)) * scale_y)))

	safe_area_margin.add_theme_constant_override("margin_left", m_left)
	safe_area_margin.add_theme_constant_override("margin_top", m_top)
	safe_area_margin.add_theme_constant_override("margin_right", m_right)
	safe_area_margin.add_theme_constant_override("margin_bottom", m_bottom)

	if dialogue_ui and dialogue_ui.has_method("apply_safe_margins"):
		dialogue_ui.apply_safe_margins(m_left, m_right, m_bottom)

	if prompt_panel:
		var max_half_w: float = minf(260.0, maxf(140.0, (vp_size.x - float(m_left + m_right) - 40.0) * 0.5))
		prompt_panel.offset_left = -max_half_w
		prompt_panel.offset_right = max_half_w
	if minimap_widget:
		var mm_sz: float = clampf(vp_size.y * 0.19, 108.0, 140.0)
		var mm_top: float = 122.0 if OS.is_debug_build() else 66.0
		minimap_widget.offset_top = mm_top
		minimap_widget.offset_right = mm_sz
		minimap_widget.offset_bottom = mm_top + mm_sz


func _apply_text_scale(scale_val: float) -> void:
	if prompt_label:
		prompt_label.add_theme_font_size_override("font_size", int(round(19.0 * scale_val)))
	if feedback_label:
		feedback_label.add_theme_font_size_override("font_size", int(round(19.0 * scale_val)))
	if economy_label:
		economy_label.add_theme_font_size_override("font_size", int(round(17.0 * scale_val)))
	if clock_label:
		clock_label.add_theme_font_size_override("font_size", int(round(17.0 * scale_val)))
	_sync_settings_controls()


func set_driving_mode(driving: bool) -> void:
	_is_driving = driving
	_release_all_virtual_actions()
	_refresh_touch_visibility()


func _refresh_touch_visibility() -> void:
	touch_controls.visible = _has_touch and not _is_driving and not _is_modal_open
	driving_touch_controls.visible = _has_touch and _is_driving and not _is_modal_open
	if minimap_widget:
		minimap_widget.visible = not _is_modal_open


func set_speed_display(speed_kmh: int, show_speed: bool) -> void:
	speed_label.visible = show_speed
	speed_label.text = tr("UI_SPEED_FMT") % speed_kmh


func set_camera_mode_display(mode_text: String, is_locked: bool) -> void:
	_last_mode_text = mode_text
	camera_mode_label.text = tr("UI_CAMERA_FMT") % mode_text
	switch_cam_button.modulate.a = 0.4 if is_locked else 1.0


func show_prompt(text: String) -> void:
	prompt_label.text = text
	prompt_panel.visible = true
	interact_button.visible = true


func hide_prompt() -> void:
	prompt_panel.visible = false
	interact_button.visible = false


func show_feedback(text: String, duration: float = 2.5) -> void:
	feedback_label.text = text
	feedback_label.visible = true
	_feedback_timer = maxf(0.5, duration)
