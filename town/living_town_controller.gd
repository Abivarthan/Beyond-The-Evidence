extends Node3D
## Pooled lightweight pedestrians & background vehicles (including Auto-Rickshaws) on simple loops.
## Enforces Low / Medium mobile caps and hides non-essential crowds at late night.

const AUTO_PREFAB := preload("res://vehicles/auto_rickshaw_prop.tscn")

var _pedestrians: Array[Dictionary] = []
var _vehicles: Array[Dictionary] = []
var _active_ped_cap: int = 6
var _active_veh_cap: int = 3
var _night_mode: bool = false


func _ready() -> void:
	_spawn_pooled_pedestrians()
	_spawn_pooled_vehicles()
	AudioManager.quality_changed.connect(_on_quality_changed)
	TimeManager.day_phase_changed.connect(func(is_n: bool):
		_night_mode = is_n
		_refresh_pool_visibility()
	)
	_on_quality_changed(AudioManager.graphics_quality)


func _process(delta: float) -> void:
	if TimeManager.is_paused_for_modal:
		return

	# Move active pooled pedestrians along straight loop tracks (cheap Node3D waypoints).
	for i in range(_pedestrians.size()):
		var p: Dictionary = _pedestrians[i]
		var node := p["node"] as Node3D
		if not node.visible:
			continue
		var pts: Array = p["points"]
		var wp_idx: int = int(p["idx"])
		var target: Vector3 = pts[wp_idx]
		node.position = node.position.move_toward(target, float(p["speed"]) * delta)
		var dir: Vector3 = target - node.position
		dir.y = 0.0
		if dir.length_squared() > 0.01:
			node.rotation.y = atan2(-dir.x, -dir.z)
		if node.position.distance_to(target) < 0.3:
			p["idx"] = (wp_idx + 1) % pts.size()

	# Move pooled background vehicles along MainRoadEW loop.
	for i in range(_vehicles.size()):
		var v: Dictionary = _vehicles[i]
		var vnode := v["node"] as Node3D
		if not vnode.visible:
			continue
		var pts: Array = v["points"]
		var wp_idx: int = int(v["idx"])
		var target: Vector3 = pts[wp_idx]
		vnode.position = vnode.position.move_toward(target, float(v["speed"]) * delta)
		var dir: Vector3 = target - vnode.position
		dir.y = 0.0
		if dir.length_squared() > 0.01:
			vnode.rotation.y = atan2(-dir.x, -dir.z)
		if vnode.position.distance_to(target) < 0.6:
			v["idx"] = (wp_idx + 1) % pts.size()


func _spawn_pooled_pedestrians() -> void:
	var tracks: Array = [
		[Vector3(-42, 0, 5.2), Vector3(48, 0, 5.2), Vector3(48, 0, -5.2), Vector3(-42, 0, -5.2)],
		[Vector3(5.2, 0, -45), Vector3(5.2, 0, 55), Vector3(-5.2, 0, 55), Vector3(-5.2, 0, -45)],
		[Vector3(-56, 0, -33), Vector3(-16, 0, -33), Vector3(-16, 0, -39), Vector3(-56, 0, -39)],
	]
	var shirt_colors: Array[Color] = [
		Color(0.82, 0.45, 0.32), Color(0.32, 0.62, 0.78), Color(0.65, 0.72, 0.35),
		Color(0.75, 0.35, 0.62), Color(0.9, 0.85, 0.65), Color(0.35, 0.55, 0.45),
	]
	for i in range(6):
		var root := Node3D.new()
		root.name = "TownPedestrian_%d" % i
		var vb := MeshInstance3D.new()
		vb.name = "VisualBody"
		vb.position = Vector3(0.0, 0.88, 0.0)
		root.add_child(vb)
		var rig: Dictionary = CharacterRigHelper.attach_humanoid_rig(vb, shirt_colors[i % shirt_colors.size()], false)
		var anim: AnimationPlayer = rig.get("anim", null) as AnimationPlayer
		if anim and anim.has_animation("walk"):
			anim.play("walk")

		var trk: Array = tracks[i % tracks.size()]
		var start_idx: int = i % trk.size()
		root.position = trk[start_idx]
		add_child(root)
		_pedestrians.append({
			"node": root,
			"anim": anim,
			"points": trk,
			"idx": (start_idx + 1) % trk.size(),
			"speed": 1.65 + float(i % 2) * 0.25,
		})


func _spawn_pooled_vehicles() -> void:
	var loop_pts: Array = [
		Vector3(-75, 0, 2.6), Vector3(72, 0, 2.6),
		Vector3(72, 0, -2.6), Vector3(-75, 0, -2.6),
	]
	for i in range(3):
		var auto_node := AUTO_PREFAB.instantiate()
		auto_node.name = "TrafficAuto_%d" % i
		var start_idx: int = i % loop_pts.size()
		auto_node.position = loop_pts[start_idx]
		add_child(auto_node)
		_vehicles.append({
			"node": auto_node,
			"points": loop_pts,
			"idx": (start_idx + 1) % loop_pts.size(),
			"speed": 6.5 if i != 1 else 7.8,
		})


func _on_quality_changed(preset: String) -> void:
	if preset == "low":
		_active_ped_cap = 3
		_active_veh_cap = 2
	else:
		_active_ped_cap = 6
		_active_veh_cap = 3
	_refresh_pool_visibility()


func _refresh_pool_visibility() -> void:
	var ped_cap: int = maxi(1, _active_ped_cap / 2) if _night_mode else _active_ped_cap
	var veh_cap: int = maxi(1, _active_veh_cap - 1) if _night_mode else _active_veh_cap

	for i in range(_pedestrians.size()):
		var p: Dictionary = _pedestrians[i]
		var vis: bool = i < ped_cap
		(p["node"] as Node3D).visible = vis
		var anim: AnimationPlayer = p.get("anim", null) as AnimationPlayer
		if anim:
			anim.active = vis

	for i in range(_vehicles.size()):
		(_vehicles[i]["node"] as Node3D).visible = (i < veh_cap)
