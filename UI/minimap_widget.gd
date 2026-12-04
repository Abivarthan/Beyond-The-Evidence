extends Control
## Live compact corner minimap widget rendered cleanly in 2D from the pre-baked PNG map.
## Zero extra 3D render passes; supports Heading-Up or North-Up rotation, objective arrows, and tap-to-expand.

signal minimap_tapped

const MAP_TEXTURE_PATH := "res://assets/map/velanur_map.png"
const MAP_PIXEL_SIZE := 1024.0

var _map_tex: Texture2D = null
var _font: Font = preload("res://UI/tamil_fallback_font.tres")
var _redraw_timer: float = 0.0
var _prox_timer: float = 0.0
var _player_pos := Vector3.ZERO
var _cam_yaw: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	if ResourceLoader.exists(MAP_TEXTURE_PATH):
		_map_tex = ResourceLoader.load(MAP_TEXTURE_PATH) as Texture2D
	if LocationManager:
		LocationManager.destination_pin_changed.connect(queue_redraw)
		LocationManager.location_state_changed.connect(func(_id, _u): queue_redraw())
		LocationManager.minimap_orientation_changed.connect(func(_n): queue_redraw())
	LocalizationManager.language_changed.connect(func(_l): queue_redraw())


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		minimap_tapped.emit()
		accept_event()
	elif event is InputEventScreenTouch and event.pressed:
		minimap_tapped.emit()
		accept_event()


func _process(delta: float) -> void:
	var p := get_tree().get_first_node_in_group("player") as Node3D
	if p == null:
		return
	var new_pos: Vector3 = p.global_position
	var cam := p.get_node_or_null("CameraManager")
	var new_yaw: float = 0.0
	if cam and cam.has_method("get_yaw"):
		new_yaw = float(cam.get_yaw())

	_prox_timer += delta
	if _prox_timer >= 0.85:
		_prox_timer = 0.0
		if LocationManager:
			LocationManager.update_player_proximity(new_pos)

	_redraw_timer += delta
	if _redraw_timer >= 0.05 and (new_pos.distance_squared_to(_player_pos) > 0.02 or absf(new_yaw - _cam_yaw) > 0.015):
		_redraw_timer = 0.0
		_player_pos = new_pos
		_cam_yaw = new_yaw
		queue_redraw()


func _draw() -> void:
	var sz: Vector2 = size
	if sz.x <= 8.0 or sz.y <= 8.0:
		return
	var center: Vector2 = sz * 0.5
	draw_rect(Rect2(Vector2.ZERO, sz), Color(0.11, 0.14, 0.18, 0.94))

	if LocationManager == null:
		return

	var north_up: bool = LocationManager.minimap_north_up
	# Rotation applied so forward (-Z rotated by yaw) points UP on minimap in Heading-Up mode.
	var map_rot: float = 0.0 if north_up else _cam_yaw
	var uv: Vector2 = LocationManager.world_to_map_uv(Vector2(_player_pos.x, _player_pos.z))
	var px_pos: Vector2 = uv * MAP_PIXEL_SIZE
	var map_scale: float = 0.88 # ~3.4px per meter zoomed comfortably around surrounding blocks

	# Draw rotated & centered pre-baked Velanur map
	draw_set_transform(center, map_rot, Vector2(map_scale, map_scale))
	if _map_tex:
		draw_texture(_map_tex, -px_pos)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# Draw nearby markers, active case beacon, & custom pin in minimap coordinates
	var markers: Array[Dictionary] = LocationManager.get_visible_map_markers()
	var span: Vector2 = LocationManager.map_world_max - LocationManager.map_world_min
	var px_per_meter := Vector2((MAP_PIXEL_SIZE / maxf(1.0, span.x)) * map_scale, (MAP_PIXEL_SIZE / maxf(1.0, span.y)) * map_scale)
	var min_radius: float = minf(center.x, center.y) - 10.0

	for m in markers:
		var m_world: Vector2 = m.get("pos", Vector2.ZERO)
		var delta_m := m_world - Vector2(_player_pos.x, _player_pos.z)
		var local_px := Vector2(delta_m.x * px_per_meter.x, delta_m.y * px_per_meter.y).rotated(map_rot)
		var draw_p := center + local_px
		var is_case: bool = bool(m.get("is_case", false))
		var locked: bool = bool(m.get("locked", false))

		# Edge-clamp only critical active case objective onto minimap rim
		if local_px.length() > min_radius:
			if not is_case:
				continue
			draw_p = center + local_px.normalized() * min_radius

		var dot_col := Color(0.95, 0.36, 0.24, 1.0) if is_case else (Color(0.55, 0.58, 0.64, 0.9) if locked else Color(0.28, 0.76, 0.84, 0.95))
		if is_case:
			var pts := PackedVector2Array([
				draw_p + Vector2(0, -6), draw_p + Vector2(6, 0),
				draw_p + Vector2(0, 6), draw_p + Vector2(-6, 0)
			])
			draw_colored_polygon(pts, dot_col)
		else:
			draw_circle(draw_p, 4.0, Color(0.05, 0.07, 0.10, 0.9))
			draw_circle(draw_p, 2.8, dot_col)

		# Tiny readable name for nearby major landmarks inside core minimap view
		if _font and local_px.length() < (min_radius * 0.78) and int(m.get("priority", 0)) >= 72:
			var lbl: String = str(m.get("label", ""))
			if lbl.length() > 16:
				lbl = lbl.substr(0, 15) + "…"
			draw_string(_font, draw_p + Vector2(6, 3), lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.98, 0.96, 0.88, 0.95))

	# Custom destination beacon (dashed guide + cyan pin, clamped to rim if offscreen)
	if LocationManager.has_destination_pin:
		var d_world := LocationManager.destination_pin_world - Vector2(_player_pos.x, _player_pos.z)
		var d_local := Vector2(d_world.x * px_per_meter.x, d_world.y * px_per_meter.y).rotated(map_rot)
		var pin_p := center + (d_local.normalized() * min_radius if d_local.length() > min_radius else d_local)
		draw_line(center, pin_p, Color(0.32, 0.92, 0.98, 0.45), 1.5)
		draw_circle(pin_p, 5.0, Color(0.06, 0.14, 0.18, 0.95))
		draw_circle(pin_p, 3.6, Color(0.25, 0.92, 0.98, 1.0))

	# Player center directional arrow (pointing up in Heading-Up, or rotated by -_cam_yaw in North-Up)
	var arrow_rot: float = -_cam_yaw if north_up else 0.0
	var arrow_pts := PackedVector2Array([
		center + Vector2(0, -8).rotated(arrow_rot),
		center + Vector2(6, 7).rotated(arrow_rot),
		center + Vector2(0, 3.5).rotated(arrow_rot),
		center + Vector2(-6, 7).rotated(arrow_rot),
	])
	draw_colored_polygon(arrow_pts, Color(1.0, 0.86, 0.24, 1.0))

	# Rotating North badge on rim
	var n_pos := center + Vector2(0, -min_radius + 2.0).rotated(map_rot)
	draw_circle(n_pos, 7.5, Color(0.10, 0.13, 0.18, 0.92))
	if _font:
		draw_string(_font, n_pos + Vector2(-4.5, 4.0), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.98, 0.48, 0.36, 1.0))

	# Outer crisp frame
	draw_rect(Rect2(Vector2.ZERO, sz), Color(0.92, 0.78, 0.36, 0.85), false, 2.0)
