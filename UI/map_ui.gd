extends Control
## Full-screen interactive Velanur map with touch pinch/drag zoom, scroll wheel, +/- buttons,
## north compass, color-coded legend, spoiler-free labels with overlap decluttering, and tap-to-pin beacons.

signal map_closed

const MAP_TEXTURE_PATH := "res://assets/map/velanur_map.png"
const MAP_PIXEL_SIZE := 1024.0

@onready var title_label: Label = $MainMargin/MapFrame/FrameVBox/TopBar/TitleLabel
@onready var zoom_out_btn: Button = $MainMargin/MapFrame/FrameVBox/TopBar/ZoomOutButton
@onready var zoom_in_btn: Button = $MainMargin/MapFrame/FrameVBox/TopBar/ZoomInButton
@onready var center_btn: Button = $MainMargin/MapFrame/FrameVBox/TopBar/CenterButton
@onready var orient_btn: Button = $MainMargin/MapFrame/FrameVBox/TopBar/OrientButton
@onready var clear_pin_btn: Button = $MainMargin/MapFrame/FrameVBox/TopBar/ClearPinButton
@onready var close_btn: Button = $MainMargin/MapFrame/FrameVBox/TopBar/CloseButton
@onready var map_canvas: Control = $MainMargin/MapFrame/FrameVBox/MapCanvas
@onready var hint_label: Label = $MainMargin/MapFrame/FrameVBox/BottomBar/BottomVBox/HintLabel
@onready var legend_label: Label = $MainMargin/MapFrame/FrameVBox/BottomBar/BottomVBox/LegendLabel

var _map_tex: Texture2D = null
var _font: Font = preload("res://UI/tamil_fallback_font.tres")
var _zoom: float = 0.85
var _pan_px: Vector2 = Vector2(512.0, 512.0) # Map pixel coordinate at canvas center

var _touches: Dictionary = {}
var _mouse_dragging: bool = false
var _mouse_moved_dist: float = 0.0
var _touch_moved_dist: float = 0.0
var _pinch_start_dist: float = 0.0
var _pinch_start_zoom: float = 1.0


func _ready() -> void:
	visible = false
	if ResourceLoader.exists(MAP_TEXTURE_PATH):
		_map_tex = ResourceLoader.load(MAP_TEXTURE_PATH) as Texture2D

	zoom_out_btn.pressed.connect(func(): _adjust_zoom(0.8))
	zoom_in_btn.pressed.connect(func(): _adjust_zoom(1.25))
	center_btn.pressed.connect(_center_on_player)
	orient_btn.pressed.connect(_toggle_orientation)
	clear_pin_btn.pressed.connect(func():
		if LocationManager:
			LocationManager.clear_destination_pin()
			_refresh_texts()
			map_canvas.queue_redraw()
	)
	close_btn.pressed.connect(close_map)

	map_canvas.gui_input.connect(_on_canvas_gui_input)
	map_canvas.draw.connect(_on_canvas_draw)
	LocalizationManager.language_changed.connect(func(_l): _refresh_texts())
	LocalizationManager.text_scale_changed.connect(func(_s): _refresh_texts())
	_refresh_texts()


func open_map() -> void:
	visible = true
	_touches.clear()
	_mouse_dragging = false
	_center_on_player()
	_refresh_texts()
	map_canvas.queue_redraw()


func close_map() -> void:
	if not visible:
		return
	visible = false
	_touches.clear()
	_mouse_dragging = false
	map_closed.emit()


func _center_on_player() -> void:
	var p := get_tree().get_first_node_in_group("player") as Node3D
	if p and LocationManager:
		var uv: Vector2 = LocationManager.world_to_map_uv(Vector2(p.global_position.x, p.global_position.z))
		_pan_px = uv * MAP_PIXEL_SIZE
	else:
		_pan_px = Vector2(512.0, 512.0)
	_clamp_pan()
	map_canvas.queue_redraw()


func _toggle_orientation() -> void:
	if LocationManager:
		LocationManager.set_minimap_north_up(not LocationManager.minimap_north_up)
	_refresh_texts()


func _adjust_zoom(factor: float) -> void:
	_zoom = clampf(_zoom * factor, 0.55, 3.6)
	_clamp_pan()
	map_canvas.queue_redraw()


func _clamp_pan() -> void:
	_pan_px.x = clampf(_pan_px.x, 40.0, MAP_PIXEL_SIZE - 40.0)
	_pan_px.y = clampf(_pan_px.y, 40.0, MAP_PIXEL_SIZE - 40.0)


func _on_canvas_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			_adjust_zoom(1.16)
			accept_event()
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			_adjust_zoom(0.86)
			accept_event()
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_mouse_dragging = true
				_mouse_moved_dist = 0.0
			else:
				if _mouse_dragging and _mouse_moved_dist < 10.0:
					_handle_tap_at_canvas(mb.position)
				_mouse_dragging = false
			accept_event()

	elif event is InputEventMouseMotion and _mouse_dragging:
		var mm := event as InputEventMouseMotion
		_mouse_moved_dist += mm.relative.length()
		_pan_px -= mm.relative / _zoom
		_clamp_pan()
		map_canvas.queue_redraw()
		accept_event()

	elif event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed:
			_touches[st.index] = st.position
			_touch_moved_dist = 0.0
			if _touches.size() == 2:
				var keys: Array = _touches.keys()
				_pinch_start_dist = maxf(10.0, (_touches[keys[0]] as Vector2).distance_to(_touches[keys[1]] as Vector2))
				_pinch_start_zoom = _zoom
		else:
			if _touches.size() == 1 and _touch_moved_dist < 14.0:
				_handle_tap_at_canvas(st.position)
			_touches.erase(st.index)
		accept_event()

	elif event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		_touches[sd.index] = sd.position
		_touch_moved_dist += sd.relative.length()
		if _touches.size() == 1:
			_pan_px -= sd.relative / _zoom
			_clamp_pan()
			map_canvas.queue_redraw()
		elif _touches.size() >= 2:
			var keys: Array = _touches.keys()
			var d_now: float = (_touches[keys[0]] as Vector2).distance_to(_touches[keys[1]] as Vector2)
			if _pinch_start_dist > 10.0:
				_zoom = clampf(_pinch_start_zoom * (d_now / _pinch_start_dist), 0.55, 3.6)
				_clamp_pan()
				map_canvas.queue_redraw()
		accept_event()


func _handle_tap_at_canvas(canvas_pos: Vector2) -> void:
	if LocationManager == null:
		return
	var canvas_center := map_canvas.size * 0.5
	var tapped_map_px := _pan_px + (canvas_pos - canvas_center) / _zoom
	var uv := tapped_map_px / MAP_PIXEL_SIZE
	if uv.x < 0.0 or uv.x > 1.0 or uv.y < 0.0 or uv.y > 1.0:
		return

	var tapped_world: Vector2 = LocationManager.map_uv_to_world(uv)
	var markers: Array[Dictionary] = LocationManager.get_visible_map_markers()
	var best_label_key: String = "UI_MAP_CUSTOM_PIN"
	var best_pos: Vector2 = tapped_world
	var best_dist: float = 28.0 / _zoom # Snap cleanly if tapping near a landmark marker

	for m in markers:
		var m_uv: Vector2 = LocationManager.world_to_map_uv(m.get("pos", Vector2.ZERO))
		var m_screen: Vector2 = canvas_center + (m_uv * MAP_PIXEL_SIZE - _pan_px) * _zoom
		var d: float = canvas_pos.distance_to(m_screen)
		if d < best_dist:
			best_dist = d
			best_pos = m.get("pos", Vector2.ZERO)
			var nk: String = str(m.get("name_key", ""))
			best_label_key = nk if not nk.is_empty() else "UI_MAP_CUSTOM_PIN"

	LocationManager.set_destination_pin(best_pos, best_label_key)
	_refresh_texts()
	map_canvas.queue_redraw()


func _on_canvas_draw() -> void:
	var csz: Vector2 = map_canvas.size
	if csz.x <= 10.0 or csz.y <= 10.0:
		return
	var center: Vector2 = csz * 0.5
	map_canvas.draw_rect(Rect2(Vector2.ZERO, csz), Color(0.08, 0.11, 0.15, 1.0))

	if _map_tex:
		map_canvas.draw_set_transform(center, 0.0, Vector2(_zoom, _zoom))
		map_canvas.draw_texture(_map_tex, -_pan_px)
		map_canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	if LocationManager == null:
		return

	var markers: Array[Dictionary] = LocationManager.get_visible_map_markers()
	# Sort markers highest priority first for clean overlap decluttering
	markers.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a.get("priority", 0)) > int(b.get("priority", 0))
	)

	var placed_rects: Array[Rect2] = []
	var ts: float = LocalizationManager.text_scale if LocalizationManager else 1.0
	var font_px: int = int(round(13.0 * ts))

	# Reserve player indicator rect first so labels never obscure the player arrow
	var p := get_tree().get_first_node_in_group("player") as Node3D
	var p_screen := center
	var p_yaw: float = 0.0
	if p:
		var p_uv: Vector2 = LocationManager.world_to_map_uv(Vector2(p.global_position.x, p.global_position.z))
		p_screen = center + (p_uv * MAP_PIXEL_SIZE - _pan_px) * _zoom
		var cam := p.get_node_or_null("CameraManager")
		if cam and cam.has_method("get_yaw"):
			p_yaw = float(cam.get_yaw())
	placed_rects.append(Rect2(p_screen - Vector2(20, 20), Vector2(40, 40)))

	for m in markers:
		var m_uv: Vector2 = LocationManager.world_to_map_uv(m.get("pos", Vector2.ZERO))
		var sp: Vector2 = center + (m_uv * MAP_PIXEL_SIZE - _pan_px) * _zoom
		if sp.x < -30.0 or sp.x > csz.x + 30.0 or sp.y < -30.0 or sp.y > csz.y + 30.0:
			continue

		var locked: bool = bool(m.get("locked", false))
		var is_case: bool = bool(m.get("is_case", false))
		var prio: int = int(m.get("priority", 60))

		# Progressive reveal: denser shop labels show clearly when zoomed in
		if not is_case and prio < 75 and _zoom < 1.05:
			continue

		var marker_col := Color(0.96, 0.36, 0.22, 1.0) if is_case else (Color(0.55, 0.58, 0.64, 0.92) if locked else Color(0.28, 0.78, 0.86, 1.0))
		if is_case:
			var dpts := PackedVector2Array([sp + Vector2(0, -10), sp + Vector2(10, 0), sp + Vector2(0, 10), sp + Vector2(-10, 0)])
			map_canvas.draw_colored_polygon(dpts, marker_col)
		else:
			map_canvas.draw_circle(sp, 7.0, Color(0.06, 0.08, 0.12, 0.95))
			map_canvas.draw_circle(sp, 5.0, marker_col)

		if _font == null:
			continue
		var label_txt: String = str(m.get("label", ""))
		if locked:
			label_txt = tr("UI_MAP_LOCKED_STATUS") % label_txt
		var text_w: float = minf(210.0, _font.get_string_size(label_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, font_px).x + 12.0)
		var pill_pos := Vector2(clampf(sp.x - text_w * 0.5, 8.0, csz.x - text_w - 8.0), clampf(sp.y - 28.0, 8.0, csz.y - 28.0))
		var pill_rect := Rect2(pill_pos, Vector2(text_w, float(font_px) + 10.0))

		var overlaps := false
		for r in placed_rects:
			if r.grow(4.0).intersects(pill_rect):
				overlaps = true
				break
		if not overlaps:
			placed_rects.append(pill_rect)
			var bg_col := Color(0.18, 0.10, 0.10, 0.88) if is_case else (Color(0.16, 0.17, 0.20, 0.82) if locked else Color(0.08, 0.11, 0.16, 0.86))
			var fg_col := Color(1.0, 0.88, 0.65, 1.0) if is_case else (Color(0.75, 0.78, 0.82, 0.92) if locked else Color(0.98, 0.96, 0.90, 1.0))
			map_canvas.draw_rect(pill_rect, bg_col)
			map_canvas.draw_rect(pill_rect, marker_col, false, 1.2)
			map_canvas.draw_string(_font, pill_pos + Vector2(6.0, float(font_px) + 2.0), label_txt, HORIZONTAL_ALIGNMENT_LEFT, text_w - 10.0, font_px, fg_col)

	# Draw custom destination beacon + guide line
	if LocationManager.has_destination_pin:
		var d_uv: Vector2 = LocationManager.world_to_map_uv(LocationManager.destination_pin_world)
		var dp: Vector2 = center + (d_uv * MAP_PIXEL_SIZE - _pan_px) * _zoom
		map_canvas.draw_line(p_screen, dp, Color(0.28, 0.92, 0.98, 0.45), 2.0)
		map_canvas.draw_circle(dp, 9.0, Color(0.05, 0.15, 0.20, 0.95))
		map_canvas.draw_circle(dp, 6.0, Color(0.28, 0.92, 0.98, 1.0))
		if _font:
			var ptxt: String = tr(LocationManager.destination_pin_name_key)
			map_canvas.draw_string(_font, Vector2(clampf(dp.x + 12.0, 8.0, csz.x - 160.0), clampf(dp.y + 4.0, 20.0, csz.y - 12.0)), ptxt, HORIZONTAL_ALIGNMENT_LEFT, 180.0, font_px, Color(0.42, 0.96, 1.0, 1.0))

	# Draw "You are here" golden arrow
	if p_screen.x >= -20.0 and p_screen.x <= csz.x + 20.0 and p_screen.y >= -20.0 and p_screen.y <= csz.y + 20.0:
		var ypts := PackedVector2Array([
			p_screen + Vector2(0, -12).rotated(-p_yaw),
			p_screen + Vector2(9, 10).rotated(-p_yaw),
			p_screen + Vector2(0, 5).rotated(-p_yaw),
			p_screen + Vector2(-9, 10).rotated(-p_yaw),
		])
		map_canvas.draw_colored_polygon(ypts, Color(1.0, 0.86, 0.24, 1.0))

	# Crisp Compass Rose in Top-Right corner of map canvas
	var rose := Vector2(csz.x - 42.0, 42.0)
	map_canvas.draw_circle(rose, 26.0, Color(0.08, 0.11, 0.16, 0.86))
	map_canvas.draw_circle(rose, 26.0, Color(0.92, 0.78, 0.36, 0.8), false, 1.6)
	if _font:
		map_canvas.draw_string(_font, rose + Vector2(-5.0, -10.0), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.98, 0.48, 0.36, 1.0))
		map_canvas.draw_string(_font, rose + Vector2(-4.0, 21.0), "S", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.86, 0.86, 0.86, 0.9))
		map_canvas.draw_string(_font, rose + Vector2(-21.0, 4.0), "W", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.86, 0.86, 0.86, 0.9))
		map_canvas.draw_string(_font, rose + Vector2(12.0, 4.0), "E", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.86, 0.86, 0.86, 0.9))


func _refresh_texts() -> void:
	var ts: float = LocalizationManager.text_scale if LocalizationManager else 1.0
	if title_label:
		title_label.text = tr("UI_MAP_TITLE")
		title_label.add_theme_font_size_override("font_size", int(round(20.0 * ts)))
	if orient_btn and LocationManager:
		orient_btn.text = tr("UI_MAP_NORTH_UP") if LocationManager.minimap_north_up else tr("UI_MAP_FACING_UP")
	if center_btn:
		center_btn.text = tr("UI_MAP_CENTER")
	if clear_pin_btn:
		clear_pin_btn.text = tr("UI_MAP_CLEAR_PIN")
		clear_pin_btn.disabled = LocationManager == null or not LocationManager.has_destination_pin
	if close_btn:
		close_btn.text = tr("UI_CLOSE")
	if hint_label:
		hint_label.text = tr("UI_MAP_TAP_HINT")
		hint_label.add_theme_font_size_override("font_size", int(round(13.0 * ts)))
	if legend_label:
		legend_label.text = "▲ %s  |  ◆ %s  |  ● %s  |  ■ %s" % [
			tr("UI_MAP_LEGEND_YOU"),
			tr("UI_MAP_LEGEND_CASE"),
			tr("UI_MAP_LEGEND_PIN"),
			tr("UI_MAP_LEGEND_LOCKED"),
		]
		legend_label.add_theme_font_size_override("font_size", int(round(14.0 * ts)))
