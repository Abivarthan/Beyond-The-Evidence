extends PanelContainer
## Non-intrusive first-time tool tip bar. Appears once per tool and persists in SaveManager.

@onready var tip_label: Label = $Margin/HBox/TipLabel
@onready var got_it_btn: Button = $Margin/HBox/GotItBtn
@onready var skip_all_btn: Button = $Margin/HBox/SkipAllBtn

var _current_id: String = ""
var _current_key: String = ""


func _ready() -> void:
	visible = false
	got_it_btn.pressed.connect(_on_got_it)
	skip_all_btn.pressed.connect(_on_skip_all)
	LocalizationManager.language_changed.connect(func(_l):
		if visible:
			_refresh()
	)


func maybe_show_tip(tut_id: String, message_key: String) -> void:
	if SaveManager.has_seen_tutorial(tut_id):
		return
	_current_id = tut_id
	_current_key = message_key
	SaveManager.mark_tutorial_seen(tut_id)
	visible = true
	_refresh()


func _refresh() -> void:
	tip_label.text = tr(_current_key)
	got_it_btn.text = tr("TUT_BTN_OK")
	skip_all_btn.text = tr("TUT_BTN_SKIP_ALL")


func _on_got_it() -> void:
	visible = false
	SaveManager.save_game("tutorial_seen")


func _on_skip_all() -> void:
	SaveManager.tutorials_skipped = true
	visible = false
	SaveManager.save_game("tutorials_skipped")
