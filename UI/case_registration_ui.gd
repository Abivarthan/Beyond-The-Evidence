extends Control
## Spoiler-free Case File Registration Modal shown at the Police Station Case Desk.
## Displays initial victim, location, time window, and complainant facts only.

signal registration_confirmed(case_id: String)
signal registration_closed()

@onready var title_label: Label = $CenterBox/Panel/Margin/VBox/TitleLabel
@onready var details_label: Label = $CenterBox/Panel/Margin/VBox/DetailsLabel
@onready var cancel_btn: Button = $CenterBox/Panel/Margin/VBox/BtnRow/CancelBtn
@onready var confirm_btn: Button = $CenterBox/Panel/Margin/VBox/BtnRow/RegisterBtn

var _pending_case_id: String = ""


func _ready() -> void:
	visible = false
	cancel_btn.pressed.connect(close_registration)
	confirm_btn.pressed.connect(_on_register_pressed)
	LocalizationManager.language_changed.connect(func(_l):
		if visible:
			_refresh_texts()
	)


func open_for_case(case_id: String) -> void:
	_pending_case_id = case_id
	visible = true
	_refresh_texts()


func close_registration() -> void:
	if not visible:
		return
	visible = false
	registration_closed.emit()


func _refresh_texts() -> void:
	title_label.text = tr("REG_FILE_TITLE")
	cancel_btn.text = tr("UI_CLOSE")
	confirm_btn.text = tr("REG_BTN_REGISTER")

	var lines: Array[String] = [
		"%s: %s" % [tr("REG_CASE_LABEL"), tr("CASE_001_TITLE")],
		"%s: %s (%s: 58)" % [tr("NB_VICTIM_LABEL"), tr("C001_VICTIM_NAME"), tr("REG_AGE_WORD")],
		"%s: %s" % [tr("REG_OCC_LABEL"), tr("C001_VICTIM_OCC")],
		"%s: %s" % [tr("NB_LOCATION_LABEL"), tr("REG_C001_CRIME_LOC")],
		"%s: 20:50 - 21:30 (%s)" % [tr("NB_EST_TOD_LABEL"), tr("REG_WEDNESDAY")],
		"%s: %s (06:15 AM)" % [tr("REG_COMPLAINANT_LABEL"), tr("C001_WIT_MUTHU")],
		"",
		tr("CASE_001_INITIAL_DESC"),
	]
	details_label.text = "\n".join(lines)


func _on_register_pressed() -> void:
	visible = false
	var target: String = _pending_case_id if not _pending_case_id.is_empty() else "case_001"
	registration_confirmed.emit(target)
