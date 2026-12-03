extends Control
## Police Station Wardrobe Menu (Phase 8 plumbing: view owned outfits & equip; no shop yet).
## Includes a dev-only test grant button hidden in release builds.

signal wardrobe_closed()
signal wardrobe_feedback(message: String)

@onready var title_label: Label = $CenterBox/Panel/Margin/VBox/HeaderRow/TitleLabel
@onready var close_btn: Button = $CenterBox/Panel/Margin/VBox/HeaderRow/CloseButton
@onready var note_label: Label = $CenterBox/Panel/Margin/VBox/NoteLabel
@onready var list_box: VBoxContainer = $CenterBox/Panel/Margin/VBox/Scroll/OutfitList
@onready var dev_grant_btn: Button = $CenterBox/Panel/Margin/VBox/DevGrantBtn


func _ready() -> void:
	visible = false
	dev_grant_btn.visible = OS.is_debug_build()
	close_btn.pressed.connect(close_wardrobe)
	dev_grant_btn.pressed.connect(_on_dev_grant_pressed)
	SaveManager.outfit_changed.connect(func(_id):
		if visible:
			_refresh()
	)
	LocalizationManager.language_changed.connect(func(_l):
		if visible:
			_refresh()
	)


func open_wardrobe() -> void:
	visible = true
	_refresh()


func close_wardrobe() -> void:
	if not visible:
		return
	visible = false
	wardrobe_closed.emit()


func _refresh() -> void:
	title_label.text = tr("WARDROBE_TITLE")
	close_btn.text = tr("UI_CLOSE")
	note_label.text = tr("WARDROBE_COSMETIC_NOTE")
	dev_grant_btn.text = tr("WARDROBE_DEV_GRANT")

	for child in list_box.get_children():
		child.queue_free()

	var catalog: Array[Dictionary] = OutfitManager.get_catalog()
	for o in catalog:
		var oid: String = str(o.get("id", ""))
		var is_owned: bool = bool(o.get("always_owned", false)) or SaveManager.owned_outfits.has(oid)
		var is_equipped: bool = (SaveManager.equipped_outfit == oid)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)

		var col_swatch := ColorRect.new()
		col_swatch.custom_minimum_size = Vector2(36, 44)
		var c_arr: Array = o.get("body_color", [0.7, 0.7, 0.7])
		if c_arr.size() >= 3:
			col_swatch.color = Color(float(c_arr[0]), float(c_arr[1]), float(c_arr[2]), 1.0)
		row.add_child(col_swatch)

		var info := Label.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var cat_lbl: String = str(o.get("category", ""))
		var status_txt: String = tr("WARDROBE_LOCKED_STATUS")
		if is_equipped:
			status_txt = tr("WARDROBE_EQUIPPED_STATUS")
		elif is_owned:
			status_txt = tr("WARDROBE_OWNED_STATUS")
		info.text = "%s (%s)\n%s — %s" % [tr(str(o.get("name_key", oid))), status_txt, cat_lbl, tr(str(o.get("desc_key", "")))]
		row.add_child(info)

		var btn := Button.new()
		btn.custom_minimum_size = Vector2(120, 44)
		if is_equipped:
			btn.text = tr("WARDROBE_BTN_EQUIPPED")
			btn.disabled = true
		elif is_owned:
			btn.text = tr("WARDROBE_BTN_EQUIP")
			btn.pressed.connect(func():
				SaveManager.equip_outfit(oid)
				SaveManager.save_game("equip_outfit")
				wardrobe_feedback.emit(tr("WARDROBE_EQUIPPED_MSG") % tr(str(o.get("name_key", oid))))
			)
		else:
			btn.text = tr("WARDROBE_BTN_LOCKED")
			btn.disabled = true
		row.add_child(btn)

		list_box.add_child(row)


func _on_dev_grant_pressed() -> void:
	if not OS.is_debug_build():
		return
	var added: int = 0
	for o in OutfitManager.get_catalog():
		if SaveManager.grant_outfit(str(o.get("id", ""))):
			added += 1
	SaveManager.save_game("dev_grant_outfits")
	_refresh()
	wardrobe_feedback.emit("Dev: Unlocked %d test outfits." % added)
