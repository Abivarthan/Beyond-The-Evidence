extends Node3D
## Manages visible 3-color traffic signals, white stop lines, and zebra crosswalks
## at Velanur's 3 major intersections, and exposes live signal phases to AI vehicles and pedestrians.

enum SignalPhase { EW_GREEN, EW_YELLOW, ALL_RED_1, NS_GREEN, NS_YELLOW, ALL_RED_2 }

const PHASE_DURATIONS := {
	SignalPhase.EW_GREEN: 14.0,
	SignalPhase.EW_YELLOW: 3.0,
	SignalPhase.ALL_RED_1: 1.5,
	SignalPhase.NS_GREEN: 14.0,
	SignalPhase.NS_YELLOW: 3.0,
	SignalPhase.ALL_RED_2: 1.5,
}

const JUNCTIONS := [
	{"name": "CentralJunction", "pos": Vector3(0.0, 0.0, 0.0), "ew_width": 14.0, "ns_width": 12.0},
	{"name": "ResidentialJunction", "pos": Vector3(-56.0, 0.0, 0.0), "ew_width": 14.0, "ns_width": 10.0},
	{"name": "MarketJunction", "pos": Vector3(48.0, 0.0, 0.0), "ew_width": 14.0, "ns_width": 10.0},
]

var current_phase: int = SignalPhase.EW_GREEN
var _phase_timer: float = 0.0
var _ew_poles: Array[TrafficSignalPost] = []
var _ns_poles: Array[TrafficSignalPost] = []


func _ready() -> void:
	add_to_group("traffic_system")
	_build_intersections()
	_phase_timer = PHASE_DURATIONS[current_phase]
	_apply_phase_visuals()


func _process(delta: float) -> void:
	if TimeManager.is_paused_for_modal:
		return
	_phase_timer -= delta
	if _phase_timer <= 0.0:
		current_phase = (current_phase + 1) % 6
		_phase_timer = PHASE_DURATIONS[current_phase]
		_apply_phase_visuals()


func get_signal_for_axis(axis: String) -> String:
	if axis == "EW":
		match current_phase:
			SignalPhase.EW_GREEN:
				return "GREEN"
			SignalPhase.EW_YELLOW:
				return "YELLOW"
			_:
				return "RED"
	else:
		match current_phase:
			SignalPhase.NS_GREEN:
				return "GREEN"
			SignalPhase.NS_YELLOW:
				return "YELLOW"
			_:
				return "RED"


func can_pedestrian_cross(crossing_road_axis: String) -> bool:
	# Pedestrians cross safely when vehicular traffic on the road they are crossing is RED.
	if crossing_road_axis == "EW":
		return get_signal_for_axis("EW") == "RED"
	return get_signal_for_axis("NS") == "RED"


func get_junction_centers() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for j in JUNCTIONS:
		out.append(j["pos"] as Vector3)
	return out


func get_phase_summary() -> Dictionary:
	return {
		"ew": get_signal_for_axis("EW"),
		"ns": get_signal_for_axis("NS"),
		"time_left": snapped(_phase_timer, 0.1),
	}


func _apply_phase_visuals() -> void:
	var ew_state: String = get_signal_for_axis("EW")
	var ns_state: String = get_signal_for_axis("NS")
	var ped_across_ns: bool = (ew_state == "GREEN")
	var ped_across_ew: bool = (ns_state == "GREEN")
	for p in _ew_poles:
		if is_instance_valid(p):
			p.set_aspect(ew_state, ped_across_ns)
	for p in _ns_poles:
		if is_instance_valid(p):
			p.set_aspect(ns_state, ped_across_ew)


func _build_intersections() -> void:
	var stripe_mat := StandardMaterial3D.new()
	stripe_mat.albedo_color = Color(0.95, 0.95, 0.93, 1.0)
	stripe_mat.roughness = 0.85

	for j in JUNCTIONS:
		var c: Vector3 = j["pos"] as Vector3
		var ew_w: float = float(j["ew_width"])
		var ns_w: float = float(j["ns_width"])
		var hx: float = ns_w * 0.5
		var hz: float = ew_w * 0.5

		# 4 traffic signal posts at corners
		# East-West approach corners (stop incoming EW traffic cleanly)
		var ew_east := _spawn_pole(c + Vector3(hx + 1.8, 0.0, -(hz + 0.9)), deg_to_rad(90.0))
		var ew_west := _spawn_pole(c + Vector3(-(hx + 1.8), 0.0, hz + 0.9), deg_to_rad(-90.0))
		_ew_poles.append(ew_east)
		_ew_poles.append(ew_west)

		# North-South approach corners
		var ns_north := _spawn_pole(c + Vector3(-(hx + 0.9), 0.0, -(hz + 1.8)), deg_to_rad(180.0))
		var ns_south := _spawn_pole(c + Vector3(hx + 0.9, 0.0, hz + 1.8), 0.0)
		_ns_poles.append(ns_north)
		_ns_poles.append(ns_south)

		# Zebra Crossings (across EW road on West & East sides)
		_build_zebra(c + Vector3(-(hx + 2.0), 0.036, 0.0), ew_w - 1.6, true, stripe_mat)
		_build_zebra(c + Vector3(hx + 2.0, 0.036, 0.0), ew_w - 1.6, true, stripe_mat)
		# Zebra Crossings (across NS road on North & South sides)
		_build_zebra(c + Vector3(0.0, 0.036, -(hz + 2.0)), ns_w - 1.4, false, stripe_mat)
		_build_zebra(c + Vector3(0.0, 0.036, hz + 2.0), ns_w - 1.4, false, stripe_mat)

		# White Stop Lines right behind each crosswalk
		_build_stop_line(c + Vector3(-(hx + 4.1), 0.037, hz * 0.5), Vector3(0.42, 0.015, hz - 0.8), stripe_mat)
		_build_stop_line(c + Vector3(hx + 4.1, 0.037, -hz * 0.5), Vector3(0.42, 0.015, hz - 0.8), stripe_mat)
		_build_stop_line(c + Vector3(hx * 0.5, 0.037, hz + 4.1), Vector3(hx - 0.8, 0.015, 0.42), stripe_mat)
		_build_stop_line(c + Vector3(-hx * 0.5, 0.037, -(hz + 4.1)), Vector3(hx - 0.8, 0.015, 0.42), stripe_mat)


func _spawn_pole(pos: Vector3, yaw_rad: float) -> TrafficSignalPost:
	var pole := TrafficSignalPost.new()
	pole.position = pos
	pole.rotation.y = yaw_rad
	pole.build_geometry(2.5)
	add_child(pole)
	return pole


func _build_zebra(center: Vector3, road_span: float, along_z: bool, mat: Material) -> void:
	var count: int = int(floor(road_span / 1.5))
	var start: float = -float(count - 1) * 0.75
	for i in range(count):
		var offset: float = start + float(i) * 1.5
		var bar := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(2.4, 0.014, 0.58) if along_z else Vector3(0.58, 0.014, 2.4)
		bar.mesh = bm
		bar.position = center + (Vector3(0.0, 0.0, offset) if along_z else Vector3(offset, 0.0, 0.0))
		bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bar.visibility_range_end = 135.0
		bar.set_surface_override_material(0, mat)
		add_child(bar)


func _build_stop_line(pos: Vector3, sz: Vector3, mat: Material) -> void:
	var line := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	line.mesh = bm
	line.position = pos
	line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	line.visibility_range_end = 135.0
	line.set_surface_override_material(0, mat)
	add_child(line)
