extends Node3D
## Manages safe AI traffic vehicles (signal-obedient, braking, distance-keeping, pedestrian detection,
## contextual horns) alongside living Tamil Nadu sidewalk pedestrians, zebra-crossing waiters,
## bazaar clusters, and park playing children.

const VEHICLE_SPECS := [
	{"scene": preload("res://vehicles/auto_rickshaw_prop.tscn"), "horn": "horn_auto", "max_speed": 6.4},
	{"scene": preload("res://assets/models/vehicles/hatchback_car.tscn"), "horn": "horn_car", "max_speed": 7.6},
	{"scene": preload("res://assets/models/vehicles/commuter_bike_black.tscn"), "horn": "horn_bike", "max_speed": 7.4},
	{"scene": preload("res://assets/models/vehicles/scooter_grey.tscn"), "horn": "horn_bike", "max_speed": 6.2},
	{"scene": preload("res://vehicles/auto_rickshaw_prop.tscn"), "horn": "horn_auto", "max_speed": 6.6},
]

var _pedestrians: Array[Dictionary] = []
var _vehicles: Array[Dictionary] = []
var _active_ped_cap: int = 12
var _active_veh_cap: int = 5
var _night_mode: bool = false
var _traffic_system: Node = null
var _park_sfx_timer: float = 4.0
var _tea_sfx_timer: float = 6.0


func _ready() -> void:
	_traffic_system = get_tree().get_first_node_in_group("traffic_system")
	_spawn_pooled_pedestrians()
	_spawn_pooled_vehicles()
	AudioManager.quality_changed.connect(_on_quality_changed)
	TimeManager.day_phase_changed.connect(func(is_n: bool):
		_night_mode = is_n
		_refresh_pool_visibility()
	)
	_on_quality_changed(AudioManager.graphics_quality)


func _physics_process(delta: float) -> void:
	if TimeManager.is_paused_for_modal:
		return
	if _traffic_system == null:
		_traffic_system = get_tree().get_first_node_in_group("traffic_system")

	_update_pedestrians(delta)
	_update_traffic(delta)
	_update_location_audio(delta)


func _update_location_audio(delta: float) -> void:
	if _night_mode or AudioManager == null or not AudioManager.has_method("play_sfx_at"):
		return
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player == null:
		return

	_park_sfx_timer -= delta
	if _park_sfx_timer <= 0.0:
		_park_sfx_timer = randf_range(7.5, 11.5)
		var park_pos := Vector3(-40.0, 1.2, 44.0)
		if player.global_position.distance_squared_to(park_pos) <= 784.0: # <= 28 m
			AudioManager.play_sfx_at("park_kids_play", park_pos, -8.0)

	_tea_sfx_timer -= delta
	if _tea_sfx_timer <= 0.0:
		_tea_sfx_timer = randf_range(10.0, 16.0)
		var tea_pos := Vector3(16.0, 1.4, -14.0)
		if player.global_position.distance_squared_to(tea_pos) <= 256.0: # <= 16 m
			AudioManager.play_sfx_at("tea_shop_murmur", tea_pos, -10.0)


func _update_pedestrians(delta: float) -> void:
	var player := get_tree().get_first_node_in_group("player") as Node3D
	for i in range(_pedestrians.size()):
		var p: Dictionary = _pedestrians[i]
		var node := p["node"] as Node3D
		if not node.visible:
			continue

		var role: String = str(p.get("role", "walker"))
		var anim: AnimationPlayer = p.get("anim", null) as AnimationPlayer

		if role == "bazaar_talk":
			var look_target: Vector3 = p.get("face", node.global_position + Vector3.FORWARD)
			var fdir: Vector3 = look_target - node.global_position
			fdir.y = 0.0
			if fdir.length_squared() > 0.001:
				node.rotation.y = lerp_angle(node.rotation.y, atan2(-fdir.x, -fdir.z), 4.0 * delta)
			_set_ped_anim(anim, p, "talk")
			continue

		var pts: Array = p["points"]
		var wp_idx: int = int(p["idx"])
		var target: Vector3 = pts[wp_idx]
		var dir: Vector3 = target - node.position
		dir.y = 0.0
		var dist_to_wp: float = dir.length()
		var fwd: Vector3 = dir / maxf(0.001, dist_to_wp)

		# Crossing safety: pause politely at curb before stepping onto MainRoad/CentralAve if signal is RED for peds,
		# or if any vehicle is approaching close!
		var hold_for_safety: bool = false
		if bool(p.get("obey_signals", false)):
			var about_to_cross_ew: bool = (absf(node.position.z) > 6.8 and absf(node.position.z) < 8.4 and absf(target.z) < 6.0)
			var about_to_cross_ns: bool = (absf(node.position.x) > 5.8 and absf(node.position.x) < 7.4 and absf(target.x) < 5.0)
			if about_to_cross_ew and _traffic_system and _traffic_system.has_method("can_pedestrian_cross"):
				if not _traffic_system.can_pedestrian_cross("EW"):
					hold_for_safety = true
			elif about_to_cross_ns and _traffic_system and _traffic_system.has_method("can_pedestrian_cross"):
				if not _traffic_system.can_pedestrian_cross("NS"):
					hold_for_safety = true
			if not hold_for_safety and _is_vehicle_approaching(node.global_position, fwd):
				hold_for_safety = true

		# Soft separation from player so NPCs never clip through Inspector
		if not hold_for_safety and player and player.visible and node.global_position.distance_squared_to(player.global_position) < 1.1:
			hold_for_safety = true

		if hold_for_safety:
			_set_ped_anim(anim, p, "idle")
			if fwd.length_squared() > 0.01:
				node.rotation.y = lerp_angle(node.rotation.y, atan2(-fwd.x, -fwd.z), 6.0 * delta)
			continue

		var move_speed: float = float(p["speed"])
		var crossing_now: bool = absf(node.position.z) < 6.5 and absf(node.position.x) > 6.5
		if role == "park_play":
			_set_ped_anim(anim, p, "run")
		elif crossing_now and bool(p.get("obey_signals", false)):
			move_speed *= 1.18
			_set_ped_anim(anim, p, "crossing")
		else:
			_set_ped_anim(anim, p, "walk")

		node.position = node.position.move_toward(target, move_speed * delta)
		if dir.length_squared() > 0.01:
			node.rotation.y = lerp_angle(node.rotation.y, atan2(-fwd.x, -fwd.z), 8.0 * delta)
		if dist_to_wp < 0.32:
			p["idx"] = (wp_idx + 1) % pts.size()


func _update_traffic(delta: float) -> void:
	var hazard_people: Array[Vector3] = _collect_people_positions()
	var player := get_tree().get_first_node_in_group("player")
	var player_veh: Node3D = null
	if player and player.get("_current_vehicle") != null:
		player_veh = player.get("_current_vehicle") as Node3D

	for i in range(_vehicles.size()):
		var v: Dictionary = _vehicles[i]
		var vnode := v["node"] as Node3D
		if not vnode.visible:
			continue
		v["horn_cd"] = maxf(0.0, float(v["horn_cd"]) - delta)

		var pts: Array = v["points"]
		var wp_idx: int = int(v["idx"])
		var target: Vector3 = pts[wp_idx]
		var delta_vec: Vector3 = target - vnode.position
		delta_vec.y = 0.0
		var dist_wp: float = delta_vec.length()
		if dist_wp < 0.75:
			v["idx"] = (wp_idx + 1) % pts.size()
			wp_idx = int(v["idx"])
			target = pts[wp_idx]
			delta_vec = target - vnode.position
			delta_vec.y = 0.0
			dist_wp = delta_vec.length()

		var fwd: Vector3 = delta_vec / maxf(0.001, dist_wp)
		var axis: String = "EW" if absf(fwd.x) > absf(fwd.z) else "NS"
		var desired_speed: float = float(v["max_speed"])

		# 1. Traffic signal obedience at intersection stop lines
		if _traffic_system and _traffic_system.has_method("get_signal_for_axis"):
			var sig: String = str(_traffic_system.get_signal_for_axis(axis))
			if sig == "RED" or sig == "YELLOW":
				for jpos in _traffic_system.get_junction_centers():
					var to_j: Vector3 = (jpos as Vector3) - vnode.position
					to_j.y = 0.0
					var fwd_j: float = to_j.dot(fwd)
					var lat_j: float = absf(to_j.cross(Vector3.UP).dot(fwd))
					if lat_j > 7.5:
						continue
					var stop_offset: float = 10.6 if is_zero_approx(jpos.x) else 9.8
					var dist_to_line: float = fwd_j - stop_offset
					if dist_to_line >= -0.25 and dist_to_line < 11.0:
						if sig == "RED" or dist_to_line > 2.4:
							var stop_cap: float = 0.0 if dist_to_line < 1.1 else clampf((dist_to_line - 0.8) * 1.15, 0.0, desired_speed)
							desired_speed = minf(desired_speed, stop_cap)

		# 2. Vehicle-to-vehicle safe distance keeping
		for j in range(_vehicles.size()):
			if i == j:
				continue
			var other := _vehicles[j]["node"] as Node3D
			if not other.visible:
				continue
			desired_speed = minf(desired_speed, _compute_lead_vehicle_cap(vnode.global_position, fwd, other.global_position, desired_speed))

		if player_veh and is_instance_valid(player_veh):
			desired_speed = minf(desired_speed, _compute_lead_vehicle_cap(vnode.global_position, fwd, player_veh.global_position, desired_speed))

		# 3. Pedestrian & Player crossing detection + contextual horn
		var urgent_ped: bool = false
		var warn_ped: bool = false
		for ppos in hazard_people:
			var rel: Vector3 = ppos - vnode.global_position
			rel.y = 0.0
			var fwd_d: float = rel.dot(fwd)
			var lat_d: float = absf(rel.cross(Vector3.UP).dot(fwd))
			if fwd_d > -0.5 and fwd_d < 10.8 and lat_d < 2.55:
				if fwd_d < 4.9:
					desired_speed = 0.0
					urgent_ped = true
					break
				else:
					desired_speed = minf(desired_speed, clampf((fwd_d - 4.2) * 0.9, 0.0, 2.4))
					if lat_d < 2.0:
						warn_ped = true

		if (urgent_ped or warn_ped) and float(v["horn_cd"]) <= 0.0:
			_trigger_ai_horn(v, vnode.global_position)

		var cur_spd: float = float(v["speed"])
		var accel: float = 19.0 if desired_speed < cur_spd else 5.0
		cur_spd = move_toward(cur_spd, desired_speed, accel * delta)
		v["speed"] = cur_spd

		if cur_spd > 0.02:
			vnode.position += fwd * minf(cur_spd * delta, dist_wp)
			vnode.rotation.y = lerp_angle(vnode.rotation.y, atan2(-fwd.x, -fwd.z), 8.0 * delta)
			var wheel_spin: float = -cur_spd * delta / 0.28
			for w in (v["wheels"] as Array):
				(w as MeshInstance3D).rotate_object_local(Vector3.UP, wheel_spin)


func _compute_lead_vehicle_cap(my_pos: Vector3, fwd: Vector3, other_pos: Vector3, fallback_max: float) -> float:
	var rel: Vector3 = other_pos - my_pos
	rel.y = 0.0
	var fwd_d: float = rel.dot(fwd)
	var lat_d: float = absf(rel.cross(Vector3.UP).dot(fwd))
	if fwd_d > 0.4 and fwd_d < 12.0 and lat_d < 2.2:
		if fwd_d < 5.6:
			return 0.0
		return clampf((fwd_d - 5.2) * 1.25, 0.0, fallback_max)
	return fallback_max


func _is_vehicle_approaching(ped_pos: Vector3, cross_dir: Vector3) -> bool:
	for v in _vehicles:
		var vn := v["node"] as Node3D
		if not vn.visible:
			continue
		if vn.global_position.distance_squared_to(ped_pos) < 81.0:
			var vspd: float = float(v["speed"])
			if vspd > 1.2:
				var rel: Vector3 = ped_pos - vn.global_position
				var vfwd: Vector3 = -vn.global_transform.basis.z
				if rel.dot(vfwd) > 0.0 and rel.dot(vfwd) < 9.0:
					return true
	var player := get_tree().get_first_node_in_group("player")
	if player and player.get("_current_vehicle") != null:
		var pveh := player.get("_current_vehicle") as Node3D
		if pveh and pveh.global_position.distance_squared_to(ped_pos) < 64.0 and absf(cross_dir.length_squared()) > 0.0:
			return true
	return false


func _collect_people_positions() -> Array[Vector3]:
	var pts: Array[Vector3] = []
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player and player.visible and player.get("_current_vehicle") == null:
		pts.append(player.global_position)
	for npc in get_tree().get_nodes_in_group("npc"):
		if npc is Node3D and (npc as Node3D).visible:
			pts.append((npc as Node3D).global_position)
	for p in _pedestrians:
		var pn := p["node"] as Node3D
		if pn.visible:
			pts.append(pn.global_position)
	return pts


func _trigger_ai_horn(v: Dictionary, pos: Vector3) -> void:
	v["horn_cd"] = 6.0
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player and player.global_position.distance_squared_to(pos) > 2500.0:
		return
	var hkey: String = str(v.get("horn", "horn_auto"))
	if AudioManager:
		if AudioManager.has_method("play_sfx_at"):
			AudioManager.play_sfx_at(hkey, pos)
		else:
			AudioManager.play_sfx(hkey)


func _set_ped_anim(anim: AnimationPlayer, p: Dictionary, target_anim: String) -> void:
	if anim == null:
		return
	var cur: String = str(p.get("cur_anim", ""))
	if cur != target_anim and anim.has_animation(target_anim):
		p["cur_anim"] = target_anim
		anim.play(target_anim, 0.16)


func _spawn_pooled_pedestrians() -> void:
	var specs: Array = [
		# Sidewalk & signal-obeying zebra crosswalk walkers
		{"role": "walker", "obey": true, "preset": "veshti_man", "pts": [Vector3(-42, 0, 8.2), Vector3(44, 0, 8.2), Vector3(44, 0, -8.2), Vector3(-42, 0, -8.2)], "spd": 1.65},
		{"role": "walker", "obey": true, "preset": "saree_silk", "pts": [Vector3(8.0, 0, -45), Vector3(8.0, 0, 50), Vector3(-8.0, 0, 50), Vector3(-8.0, 0, -45)], "spd": 1.55},
		{"role": "walker", "obey": true, "preset": "polo_man", "pts": [Vector3(-56, 0, -33), Vector3(-16, 0, -33), Vector3(-16, 0, -39), Vector3(-56, 0, -39)], "spd": 1.80},
		{"role": "walker", "obey": true, "preset": "kurti_modern", "pts": [Vector3(-9.0, 0, -8.2), Vector3(9.0, 0, -8.2), Vector3(9.0, 0, 8.2), Vector3(-9.0, 0, 8.2)], "spd": 1.60},
		{"role": "walker", "obey": false, "preset": "lungi_man", "pts": [Vector3(14, 0, -8.6), Vector3(52, 0, -8.6), Vector3(52, 0, -11.5), Vector3(14, 0, -11.5)], "spd": 1.70},
		{"role": "walker", "obey": false, "preset": "saree_elder", "pts": [Vector3(-48, 0, 9.0), Vector3(-12, 0, 9.0), Vector3(-12, 0, 12.0), Vector3(-48, 0, 12.0)], "spd": 1.35},
		{"role": "walker", "obey": false, "preset": "saree_blue", "pts": [Vector3(12, 0, 9.2), Vector3(46, 0, 9.2), Vector3(46, 0, 12.5), Vector3(12, 0, 12.5)], "spd": 1.55},
		# Bazaar talking cluster near Tea Shop & Market
		{"role": "bazaar_talk", "obey": false, "preset": "plaid_man", "pos": Vector3(12.2, 0, -10.8), "face": Vector3(13.6, 0, -10.6)},
		{"role": "bazaar_talk", "obey": false, "preset": "businessman", "pos": Vector3(13.6, 0, -10.6), "face": Vector3(12.2, 0, -10.8)},
		# Children playing playfully inside ParkArea (-40, 0, 44)
		{"role": "park_play", "obey": false, "preset": "polo_man", "scale": 0.72, "pts": [Vector3(-44, 0, 40), Vector3(-36, 0, 41), Vector3(-37, 0, 48), Vector3(-45, 0, 46)], "spd": 2.35},
		{"role": "park_play", "obey": false, "preset": "kurti_modern", "scale": 0.70, "pts": [Vector3(-36, 0, 47), Vector3(-44, 0, 47), Vector3(-43, 0, 39), Vector3(-35, 0, 40)], "spd": 2.25},
		# Patrolling station beat guard on sidewalk near PoliceStation
		{"role": "walker", "obey": false, "preset": "constable", "pts": [Vector3(-30, 0, -10.2), Vector3(-11, 0, -10.2)], "spd": 1.35},
	]

	for i in range(specs.size()):
		var sp: Dictionary = specs[i]
		var root := Node3D.new()
		root.name = "TownPedestrian_%d" % i
		var vb := MeshInstance3D.new()
		vb.name = "VisualBody"
		vb.position = Vector3(0.0, 0.88, 0.0)
		root.add_child(vb)
		var rig: Dictionary = CharacterRigHelper.attach_humanoid_rig(vb, Color(0.7, 0.6, 0.5), false, str(sp["preset"]))
		var sc: float = float(sp.get("scale", 1.0))
		if sc != 1.0:
			root.scale = Vector3(sc, sc, sc)
		var anim: AnimationPlayer = rig.get("anim", null) as AnimationPlayer

		var role: String = str(sp["role"])
		var entry: Dictionary = {
			"node": root,
			"anim": anim,
			"role": role,
			"obey_signals": bool(sp.get("obey", false)),
			"cur_anim": "",
		}
		if role == "bazaar_talk":
			root.position = sp["pos"] as Vector3
			entry["face"] = sp["face"] as Vector3
		else:
			var pts: Array = sp["pts"]
			root.position = pts[0] as Vector3
			entry["points"] = pts
			entry["idx"] = 1 % pts.size()
			entry["speed"] = float(sp.get("spd", 1.6))

		add_child(root)
		_pedestrians.append(entry)


func _spawn_pooled_vehicles() -> void:
	var ew_loop: Array = [
		Vector3(-76, 0, 3.2), Vector3(72, 0, 3.2),
		Vector3(72, 0, -3.2), Vector3(-76, 0, -3.2),
	]
	var ns_loop: Array = [
		Vector3(2.8, 0, -56), Vector3(2.8, 0, 56),
		Vector3(-2.8, 0, 56), Vector3(-2.8, 0, -56),
	]
	var ew_starts := [
		Vector3(-68, 0, 3.2),
		Vector3(-24, 0, 3.2),
		Vector3(38, 0, -3.2),
	]
	var ns_starts := [
		Vector3(2.8, 0, -36),
		Vector3(-2.8, 0, 34),
	]

	for i in range(5):
		var spec: Dictionary = VEHICLE_SPECS[i % VEHICLE_SPECS.size()]
		var vnode := (spec["scene"] as PackedScene).instantiate() as Node3D
		vnode.name = "TrafficVehicle_%d" % i
		var is_ns: bool = (i >= 3)
		var pts: Array = ns_loop if is_ns else ew_loop
		if is_ns:
			var s_idx := i - 3
			vnode.position = ns_starts[s_idx % ns_starts.size()]
			vnode.rotation.y = deg_to_rad(180.0) if s_idx == 0 else 0.0
			_vehicles.append({
				"node": vnode,
				"points": pts,
				"idx": 1 if s_idx == 0 else 3,
				"speed": 0.0,
				"max_speed": float(spec["max_speed"]),
				"horn": str(spec["horn"]),
				"horn_cd": float(i) * 0.5,
				"wheels": _collect_wheels(vnode),
			})
		else:
			vnode.position = ew_starts[i]
			vnode.rotation.y = deg_to_rad(-90.0) if i < 2 else deg_to_rad(90.0)
			_vehicles.append({
				"node": vnode,
				"points": pts,
				"idx": 1 if i < 2 else 3,
				"speed": 0.0,
				"max_speed": float(spec["max_speed"]),
				"horn": str(spec["horn"]),
				"horn_cd": float(i) * 0.5,
				"wheels": _collect_wheels(vnode),
			})
		add_child(vnode)


func _collect_wheels(root: Node) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	for ch in root.get_children():
		if ch is MeshInstance3D and ch.name.begins_with("Wheel"):
			out.append(ch as MeshInstance3D)
	return out


func _on_quality_changed(preset: String) -> void:
	if preset == "low":
		_active_ped_cap = 7
		_active_veh_cap = 3
	else:
		_active_ped_cap = _pedestrians.size()
		_active_veh_cap = _vehicles.size()
	_refresh_pool_visibility()


func _refresh_pool_visibility() -> void:
	var ped_cap: int = maxi(4, _active_ped_cap / 2) if _night_mode else _active_ped_cap
	var veh_cap: int = maxi(2, _active_veh_cap - 1) if _night_mode else _active_veh_cap

	for i in range(_pedestrians.size()):
		var p: Dictionary = _pedestrians[i]
		var role: String = str(p.get("role", "walker"))
		var vis: bool = i < ped_cap and not (_night_mode and role == "park_play")
		(p["node"] as Node3D).visible = vis
		var anim: AnimationPlayer = p.get("anim", null) as AnimationPlayer
		if anim:
			anim.active = vis

	for i in range(_vehicles.size()):
		var v: Dictionary = _vehicles[i]
		(v["node"] as Node3D).visible = (i < veh_cap)
