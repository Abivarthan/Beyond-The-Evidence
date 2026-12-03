extends Control
## Shared Velanur Boutique & Police Station Wardrobe UI.
## Supports "shop" mode (browse/buy all 12 cosmetic outfits) and "wardrobe" mode (owned shortcut),
## with a live rotating 256x256 3D character preview (paused when hidden to save GPU/battery)
## and atomic purchase confirmation persisted immediately to SaveManager.

signal wardrobe_closed()
signal wardrobe_feedback(message: String)

@onready var title_label: Label = $CenterBox/Panel/Margin/VBox/HeaderRow/TitleLabel
@onready var coin_label: Label = $CenterBox/Panel/Margin/VBox/HeaderRow/CoinLabel
@onready var shop_tab_btn: Button = $CenterBox/Panel/Margin/VBox/HeaderRow/ShopTabButton
@onready var owned_tab_btn: Button = $CenterBox/Panel/Margin/VBox/HeaderRow/OwnedTabButton
@onready var close_btn: Button = $CenterBox/Panel/Margin/VBox/HeaderRow/CloseButton

@onready var note_label: Label = $CenterBox/Panel/Margin/VBox/NoteLabel
@onready var filter_scroll: ScrollContainer = $CenterBox/Panel/Margin/VBox/CategoryScroll
@onready var filter_box: HBoxContainer = $CenterBox/Panel/Margin/VBox/CategoryScroll/CategoryBox
@onready var list_box: VBoxContainer = $CenterBox/Panel/Margin/VBox/ContentRow/ListScroll/OutfitList

@onready var preview_viewport: SubViewport = $CenterBox/Panel/Margin/VBox/ContentRow/PreviewCard/PreviewVBox/PreviewViewportWrap/PreviewViewport
@onready var preview_rig_root: Node3D = $CenterBox/Panel/Margin/VBox/ContentRow/PreviewCard/PreviewVBox/PreviewViewportWrap/PreviewViewport/PreviewRigRoot
@onready var preview_name_label: Label = $CenterBox/Panel/Margin/VBox/ContentRow/PreviewCard/PreviewVBox/PreviewNameLabel
@onready var preview_meta_label: Label = $CenterBox/Panel/Margin/VBox/ContentRow/PreviewCard/PreviewVBox/PreviewMetaLabel
@onready var preview_desc_label: Label = $CenterBox/Panel/Margin/VBox/ContentRow/PreviewCard/PreviewVBox/PreviewDescLabel
@onready var preview_action_btn: Button = $CenterBox/Panel/Margin/VBox/ContentRow/PreviewCard/PreviewVBox/PreviewActionBtn

@onready var dev_bar: HBoxContainer = $CenterBox/Panel/Margin/VBox/DevBar
@onready var dev_coins_btn: Button = $CenterBox/Panel/Margin/VBox/DevBar/DevCoinsBtn
@onready var dev_grant_btn: Button = $CenterBox/Panel/Margin/VBox/DevBar/DevGrantBtn
@onready var dev_crash_btn: Button = $CenterBox/Panel/Margin/VBox/DevBar/DevCrashBtn

@onready var confirm_popup: Control = $ConfirmOverlay
@onready var confirm_title: Label = $ConfirmOverlay/Center/ConfirmPanel/VBox/ConfirmTitle
@onready var confirm_body: Label = $ConfirmOverlay/Center/ConfirmPanel/VBox/ConfirmBody
@onready var confirm_buy_btn: Button = $ConfirmOverlay/Center/ConfirmPanel/VBox/BtnRow/ConfirmBuyBtn
@onready var confirm_cancel_btn: Button = $ConfirmOverlay/Center/ConfirmPanel/VBox/BtnRow/ConfirmCancelBtn

var _mode: String = "shop" # "shop" or "wardrobe"
var _selected_category: String = "all"
var _selected_outfit_id: String = "default_uniform"
var _pending_buy_id: String = ""
var _preview_pivot: Node3D = null
var _preview_rig: Dictionary = {}
var _sim_crash_next_purchase: bool = false


func _ready() -> void:
	visible = false
	confirm_popup.visible = false
	preview_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED

	dev_bar.visible = OS.is_debug_build()
	close_btn.pressed.connect(close_wardrobe)
	shop_tab_btn.pressed.connect(func(): _switch_mode("shop"))
	owned_tab_btn.pressed.connect(func(): _switch_mode("wardrobe"))
	preview_action_btn.pressed.connect(_on_preview_action_pressed)
	confirm_buy_btn.pressed.connect(_confirm_purchase)
	confirm_cancel_btn.pressed.connect(func(): confirm_popup.visible = false)

	dev_coins_btn.pressed.connect(_on_dev_add_coins)
	dev_grant_btn.pressed.connect(_on_dev_grant_pressed)
	dev_crash_btn.pressed.connect(_on_dev_crash_toggle)

	_setup_preview_stage()

	if SaveManager:
		SaveManager.outfit_changed.connect(func(_id):
			if visible:
				_refresh()
		)
	if CoinManager:
		CoinManager.balance_changed.connect(func(_new_b, _d):
			if visible:
				_update_header()
		)
	if LocalizationManager:
		LocalizationManager.language_changed.connect(func(_l):
			if visible:
				_refresh()
		)


func _process(delta: float) -> void:
	if not visible or _preview_pivot == null:
		return
	_preview_pivot.rotate_y(delta * 0.75)


func open_wardrobe(start_mode: String = "wardrobe") -> void:
	_mode = "shop" if start_mode == "shop" else "wardrobe"
	_selected_category = "all"
	_selected_outfit_id = SaveManager.equipped_outfit if SaveManager else "default_uniform"
	confirm_popup.visible = false
	visible = true
	preview_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_refresh()


func close_wardrobe() -> void:
	if not visible:
		return
	confirm_popup.visible = false
	visible = false
	preview_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	wardrobe_closed.emit()


func _switch_mode(new_mode: String) -> void:
	if AudioManager:
		AudioManager.play_sfx("ui_tap")
	_mode = new_mode
	_refresh()


func _setup_preview_stage() -> void:
	if preview_rig_root == null:
		return
	_preview_pivot = Node3D.new()
	_preview_pivot.name = "PreviewPivot"
	preview_rig_root.add_child(_preview_pivot)

	var body_holder := MeshInstance3D.new()
	body_holder.name = "VisualBody"
	body_holder.position = Vector3(0.0, 0.9, 0.0)
	_preview_pivot.add_child(body_holder)

	_preview_rig = CharacterRigHelper.attach_humanoid_rig(body_holder, Color(0.76, 0.68, 0.48), true)
	var anim: AnimationPlayer = _preview_rig.get("anim") as AnimationPlayer
	if anim and anim.has_animation("idle"):
		anim.play("idle")


func _update_header() -> void:
	title_label.text = tr("LOC_BOUTIQUE") if _mode == "shop" else tr("WARDROBE_TITLE")
	var bal: int = CoinManager.coins if CoinManager else 0
	coin_label.text = "%s: %d" % [tr("SHOP_COINS_LABEL"), bal]
	shop_tab_btn.text = tr("SHOP_TAB_SHOP")
	owned_tab_btn.text = tr("SHOP_TAB_OWNED")
	shop_tab_btn.disabled = (_mode == "shop")
	owned_tab_btn.disabled = (_mode == "wardrobe")
	close_btn.text = tr("UI_CLOSE")
	note_label.text = tr("WARDROBE_COSMETIC_NOTE")
	if dev_bar.visible:
		dev_coins_btn.text = "+1000 Coins"
		dev_grant_btn.text = tr("WARDROBE_DEV_GRANT")
		dev_crash_btn.text = "SimCrash: ON" if _sim_crash_next_purchase else "SimCrash: OFF"


func _refresh() -> void:
	_update_header()
	_rebuild_category_filters()
	_rebuild_outfit_list()
	_refresh_preview_card()


func _rebuild_category_filters() -> void:
	for ch in filter_box.get_children():
		ch.queue_free()

	var cats: Array[String] = ["all"]
	for c in OutfitManager.get_categories():
		cats.append(c)

	for c in cats:
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(96, 36)
		btn.text = tr("SHOP_CAT_ALL") if c == "all" else _localize_category(c)
		btn.disabled = (_selected_category == c)
		var cat_id: String = c
		btn.pressed.connect(func():
			if AudioManager:
				AudioManager.play_sfx("ui_tap")
			_selected_category = cat_id
			_rebuild_category_filters()
			_rebuild_outfit_list()
		)
		filter_box.add_child(btn)


func _rebuild_outfit_list() -> void:
	for child in list_box.get_children():
		child.queue_free()

	var catalog: Array[Dictionary] = OutfitManager.get_catalog()
	var shown_count: int = 0
	for o in catalog:
		var oid: String = str(o.get("id", ""))
		var cat: String = str(o.get("category", ""))
		var is_owned: bool = bool(o.get("always_owned", false)) or SaveManager.owned_outfits.has(oid)
		var is_equipped: bool = (SaveManager.equipped_outfit == oid)
		var price: int = int(o.get("price_coins", 0))

		if _mode == "wardrobe" and not is_owned:
			continue
		if _selected_category != "all" and cat != _selected_category:
			continue

		shown_count += 1
		var row := PanelContainer.new()
		var hbox := HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 10)
		row.add_child(hbox)

		var col_swatch := ColorRect.new()
		col_swatch.custom_minimum_size = Vector2(36, 52)
		var c_arr: Array = o.get("body_color", [0.7, 0.7, 0.7])
		if c_arr.size() >= 3:
			col_swatch.color = Color(float(c_arr[0]), float(c_arr[1]), float(c_arr[2]), 1.0)
		hbox.add_child(col_swatch)

		var info_btn := Button.new()
		info_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		info_btn.flat = (_selected_outfit_id != oid)
		var status_txt: String = "%d %s" % [price, tr("SHOP_COINS_SHORT")]
		if is_equipped:
			status_txt = tr("WARDROBE_EQUIPPED_STATUS")
		elif is_owned:
			status_txt = tr("WARDROBE_OWNED_STATUS")
		info_btn.text = "%s [%s]\n%s" % [tr(str(o.get("name_key", oid))), status_txt, _localize_category(cat)]
		var target_id: String = oid
		info_btn.pressed.connect(func():
			if AudioManager:
				AudioManager.play_sfx("ui_tap")
			_selected_outfit_id = target_id
			_rebuild_outfit_list()
			_refresh_preview_card()
		)
		hbox.add_child(info_btn)

		var btn := Button.new()
		btn.custom_minimum_size = Vector2(124, 48)
		if is_equipped:
			btn.text = tr("WARDROBE_BTN_EQUIPPED")
			btn.disabled = true
		elif is_owned:
			btn.text = tr("WARDROBE_BTN_EQUIP")
			btn.pressed.connect(func():
				_selected_outfit_id = target_id
				_equip_outfit_now(target_id)
			)
		else:
			btn.text = tr("SHOP_BTN_BUY_SHORT") % price
			btn.pressed.connect(func():
				_selected_outfit_id = target_id
				_refresh_preview_card()
				_prompt_purchase(target_id)
			)
		hbox.add_child(btn)
		list_box.add_child(row)

	if shown_count == 0:
		var empty_lbl := Label.new()
		empty_lbl.text = tr("SHOP_NO_MATCHING_OUTFITS")
		empty_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		list_box.add_child(empty_lbl)


func _refresh_preview_card() -> void:
	var outfit: Dictionary = OutfitManager.get_outfit_by_id(_selected_outfit_id)
	var oid: String = str(outfit.get("id", "default_uniform"))
	OutfitManager.apply_to_rig(_preview_rig, oid)

	var is_owned: bool = bool(outfit.get("always_owned", false)) or SaveManager.owned_outfits.has(oid)
	var is_equipped: bool = (SaveManager.equipped_outfit == oid)
	var price: int = int(outfit.get("price_coins", 0))
	var rarity_key: String = "SHOP_RARITY_%s" % str(outfit.get("rarity", "common")).to_upper()

	preview_name_label.text = tr(str(outfit.get("name_key", oid)))
	preview_meta_label.text = "%s  |  %s" % [_localize_category(str(outfit.get("category", ""))), tr(rarity_key)]
	preview_desc_label.text = tr(str(outfit.get("desc_key", "")))

	if is_equipped:
		preview_action_btn.text = tr("WARDROBE_BTN_EQUIPPED")
		preview_action_btn.disabled = true
	elif is_owned:
		preview_action_btn.text = tr("WARDROBE_BTN_EQUIP")
		preview_action_btn.disabled = false
	else:
		preview_action_btn.text = tr("SHOP_BTN_BUY_PRICE") % price
		preview_action_btn.disabled = false


func _on_preview_action_pressed() -> void:
	var outfit: Dictionary = OutfitManager.get_outfit_by_id(_selected_outfit_id)
	var oid: String = str(outfit.get("id", "default_uniform"))
	var is_owned: bool = bool(outfit.get("always_owned", false)) or SaveManager.owned_outfits.has(oid)
	if SaveManager.equipped_outfit == oid:
		return
	if is_owned:
		_equip_outfit_now(oid)
	else:
		_prompt_purchase(oid)


func _equip_outfit_now(oid: String) -> void:
	var outfit: Dictionary = OutfitManager.get_outfit_by_id(oid)
	SaveManager.equip_outfit(oid)
	SaveManager.save_game("equip_outfit")
	if AudioManager:
		AudioManager.play_sfx("ui_tap")
	wardrobe_feedback.emit(tr("WARDROBE_EQUIPPED_MSG") % tr(str(outfit.get("name_key", oid))))
	_refresh()


func _prompt_purchase(oid: String) -> void:
	if SaveManager.owned_outfits.has(oid):
		_equip_outfit_now(oid)
		return
	var outfit: Dictionary = OutfitManager.get_outfit_by_id(oid)
	var price: int = int(outfit.get("price_coins", 0))
	var bal: int = CoinManager.coins if CoinManager else 0
	if bal < price:
		if AudioManager:
			AudioManager.play_sfx("coin_loss")
		wardrobe_feedback.emit(tr("SHOP_NOT_ENOUGH_COINS") % [price, bal])
		return

	_pending_buy_id = oid
	confirm_title.text = tr("SHOP_CONFIRM_TITLE")
	confirm_body.text = tr("SHOP_CONFIRM_BODY") % [tr(str(outfit.get("name_key", oid))), price, bal, bal - price]
	confirm_buy_btn.text = tr("SHOP_CONFIRM_BTN")
	confirm_cancel_btn.text = tr("UI_CANCEL")
	confirm_popup.visible = true


func _confirm_purchase() -> void:
	confirm_popup.visible = false
	if _pending_buy_id == "":
		return
	var oid: String = _pending_buy_id
	_pending_buy_id = ""
	if SaveManager.owned_outfits.has(oid):
		return

	var outfit: Dictionary = OutfitManager.get_outfit_by_id(oid)
	var price: int = int(outfit.get("price_coins", 0))
	if CoinManager == null or CoinManager.coins < price:
		wardrobe_feedback.emit(tr("SHOP_NOT_ENOUGH_COINS") % [price, CoinManager.coins if CoinManager else 0])
		return

	var txn_key: String = "shop::buy::%s" % oid
	if not CoinManager.apply_transaction(txn_key, -price, "TXN_BUY_OUTFIT", "future_shop", ""):
		wardrobe_feedback.emit(tr("SHOP_ALREADY_OWNED"))
		return

	SaveManager.grant_outfit(oid)
	SaveManager.equip_outfit(oid)
	SaveManager.save_game("outfit_purchase")
	if _sim_crash_next_purchase and OS.is_debug_build():
		_sim_crash_next_purchase = false
		SaveManager.load_game()
		wardrobe_feedback.emit("Dev: Simulated restart after purchase — state reloaded safely!")
	else:
		if AudioManager:
			AudioManager.play_sfx("purchase_confirm")
		wardrobe_feedback.emit(tr("SHOP_PURCHASED_MSG") % tr(str(outfit.get("name_key", oid))))
	_refresh()


func _localize_category(cat: String) -> String:
	return tr("SHOP_CAT_%s" % cat.to_upper())


func _on_dev_add_coins() -> void:
	if not OS.is_debug_build() or CoinManager == null:
		return
	CoinManager.apply_transaction("dev::shop_test::%d" % Time.get_ticks_msec(), 1000, "TXN_DEV_GRANT", "dev", "")
	SaveManager.save_game("dev_shop_coins")
	_refresh()
	wardrobe_feedback.emit("Dev: Added +1,000 test coins.")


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


func _on_dev_crash_toggle() -> void:
	if not OS.is_debug_build():
		return
	_sim_crash_next_purchase = not _sim_crash_next_purchase
	_update_header()
