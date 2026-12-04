extends CharacterBody3D
## Lightweight arcade vehicle controller (CharacterBody3D) for Phase 3.
## Chosen over VehicleBody3D for stability on Jolt + mobile (no flipping or curb snagging).

@export var vehicle_id: String = "motorcycle"
@export var vehicle_name: String = "Motorcycle"
@export var vehicle_name_key: String = "VEH_MOTORCYCLE_NAME"

@export_group("Handling Tuning")
## Top forward speed in meters/second (14.5 m/s ≈ 52 km/h, 19.0 m/s ≈ 68 km/h).
@export var max_forward_speed: float = 14.5
## Top reverse speed in meters/second.
@export var max_reverse_speed: float = 4.5
## How quickly the vehicle reaches top speed (m/s^2).
@export var acceleration: float = 14.0
## Braking / reversing force when opposing current direction (m/s^2).
@export var brake_power: float = 24.0
## Natural slowdown when no gas/brake is pressed (m/s^2).
@export var coast_deceleration: float = 8.0
## Maximum turning rate in degrees/second at full steer.
@export var turn_speed_deg: float = 120.0
## Minimum speed needed before steering turns the vehicle (prevents spinning in place).
@export var min_speed_to_steer: float = 0.6
## Visual body roll/lean angle in degrees during turns (great for motorcycles).
@export var lean_angle_deg: float = 14.0

@export_group("Camera & Exit")
@export var camera_distance: float = 5.2
@export var exit_side_offset: float = 1.6
@export var exit_back_offset: float = 2.4

@export_group("Audio Placeholder")
@export var enable_engine_sound: bool = true
@export var engine_volume_db: float = -20.0

@onready var visual_root: Node3D = $VisualRoot
@onready var enter_zone: Area3D = $EnterZone
@onready var status_label: Label3D = $StatusLabel

var is_occupied: bool = false
var _forward_speed: float = 0.0
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var _spawn_transform: Transform3D
var _wheels: Array[MeshInstance3D] = []

# Simple procedural engine hum (zero external audio files needed).
var _audio_player: AudioStreamPlayer = null
var _audio_playback: AudioStreamGeneratorPlayback = null
var _audio_phase: float = 0.0
var _horn_cooldown: float = 0.0


func _ready() -> void:
	_spawn_transform = global_transform
	add_to_group("vehicle")

	# Cache wheel meshes for simple spin animation.
	for child in visual_root.get_children():
		if child is MeshInstance3D and child.name.begins_with("Wheel"):
			_wheels.append(child)

	enter_zone.body_entered.connect(_on_enter_zone_body_entered)
	enter_zone.body_exited.connect(_on_enter_zone_body_exited)
	VehicleManager.vehicle_state_changed.connect(_on_vehicle_state_changed)
	LocalizationManager.language_changed.connect(func(_loc): _refresh_status_label())

	if enable_engine_sound:
		_setup_engine_audio()

	_refresh_status_label()


func _physics_process(delta: float) -> void:
	_horn_cooldown = maxf(0.0, _horn_cooldown - delta)
	# Gravity keeps vehicle grounded over slopes and curbs.
	if not is_on_floor():
		velocity.y -= _gravity * delta
	else:
		velocity.y = 0.0

	var throttle_input: float = 0.0
	var steer_input: float = 0.0

	if is_occupied:
		throttle_input = Input.get_axis("move_back", "move_forward")
		steer_input = Input.get_axis("move_right", "move_left")
		if Input.is_action_just_pressed("vehicle_horn"):
			trigger_horn()

	_update_speed(throttle_input, delta)
	_update_steering(steer_input, delta)

	# Forward in Godot 3D is -Z of the vehicle's basis.
	var forward_dir: Vector3 = -global_transform.basis.z
	forward_dir.y = 0.0
	forward_dir = forward_dir.normalized()

	_apply_pedestrian_safety_guard(forward_dir)

	velocity.x = forward_dir.x * _forward_speed
	velocity.z = forward_dir.z * _forward_speed

	move_and_slide()

	# Damp speed if we hit a wall head-on so we don't keep pushing infinitely.
	if is_on_wall():
		_forward_speed *= 0.75

	_update_visuals(steer_input, delta)
	_update_engine_audio()


func _update_speed(throttle: float, delta: float) -> void:
	if throttle > 0.05:
		if _forward_speed < 0.0:
			_forward_speed = move_toward(_forward_speed, 0.0, brake_power * delta)
		else:
			_forward_speed = move_toward(_forward_speed, max_forward_speed * throttle, acceleration * delta)
	elif throttle < -0.05:
		if _forward_speed > 0.0:
			_forward_speed = move_toward(_forward_speed, 0.0, brake_power * delta)
		else:
			_forward_speed = move_toward(_forward_speed, -max_reverse_speed * absf(throttle), acceleration * 0.85 * delta)
	else:
		_forward_speed = move_toward(_forward_speed, 0.0, coast_deceleration * delta)


func _update_steering(steer: float, delta: float) -> void:
	var abs_speed := absf(_forward_speed)
	if abs_speed < min_speed_to_steer or absf(steer) < 0.05:
		return

	# Reverse steering feels natural when backing up.
	var reverse_sign := 1.0 if _forward_speed >= 0.0 else -1.0
	var speed_factor := clampf(abs_speed / (max_forward_speed * 0.45), 0.35, 1.0)
	var yaw_delta := deg_to_rad(turn_speed_deg) * steer * reverse_sign * speed_factor * delta
	rotate_y(yaw_delta)


func _update_visuals(steer: float, delta: float) -> void:
	# Lean into turns (noticeable on motorcycle, subtle on car).
	var target_lean := 0.0
	if absf(_forward_speed) > min_speed_to_steer:
		target_lean = deg_to_rad(-lean_angle_deg) * steer * clampf(_forward_speed / max_forward_speed, -1.0, 1.0)
	visual_root.rotation.z = lerp(visual_root.rotation.z, target_lean, 8.0 * delta)

	# Spin wheel cylinders proportionally to travel distance.
	if absf(_forward_speed) > 0.05:
		var spin_angle := -_forward_speed * delta / 0.35
		for wheel in _wheels:
			wheel.rotate_object_local(Vector3.UP, spin_angle)


func is_unlocked() -> bool:
	return VehicleManager.is_unlocked(vehicle_id)


func set_occupied(occupied: bool) -> void:
	is_occupied = occupied
	status_label.visible = not occupied
	if not occupied:
		# Stop gently if player hops out while rolling slowly.
		_forward_speed = 0.0
		if _audio_player and _audio_player.playing:
			_audio_player.stop()


func trigger_horn() -> void:
	if _horn_cooldown > 0.0:
		return
	_horn_cooldown = 0.75
	var horn_key: String = "horn_bike" if vehicle_id == "motorcycle" else "horn_car"
	if AudioManager:
		if AudioManager.has_method("play_sfx_at"):
			AudioManager.play_sfx_at(horn_key, global_position)
		else:
			AudioManager.play_sfx(horn_key)


func _apply_pedestrian_safety_guard(forward_dir: Vector3) -> void:
	if absf(_forward_speed) < 0.8 or _forward_speed < 0.0:
		return
	for npc in get_tree().get_nodes_in_group("npc"):
		if not (npc is Node3D) or not (npc as Node3D).visible:
			continue
		var rel: Vector3 = (npc as Node3D).global_position - global_position
		rel.y = 0.0
		var fwd_d: float = rel.dot(forward_dir)
		var lat_d: float = absf(rel.cross(Vector3.UP).dot(forward_dir))
		if fwd_d > 0.4 and fwd_d < 3.6 and lat_d < 1.55:
			_forward_speed = minf(_forward_speed, 2.0 if fwd_d > 2.1 else 0.0)
			if _horn_cooldown <= 0.0:
				trigger_horn()
			return


func get_speed_kmh() -> int:
	return int(round(absf(_forward_speed) * 3.6))


func get_display_name() -> String:
	if not vehicle_name_key.is_empty():
		return tr(vehicle_name_key)
	return vehicle_name


func get_prompt_text() -> String:
	if is_unlocked():
		return tr("UI_PROMPT_VEHICLE_ENTER") % get_display_name()
	return tr("UI_PROMPT_VEHICLE_LOCKED") % get_display_name()


func reset_to_safe_parking() -> void:
	var target_xf := _spawn_transform
	var best_dist := INF
	for spot in get_tree().get_nodes_in_group("parking_spot"):
		if spot is Node3D:
			var d := global_position.distance_to(spot.global_position)
			if d < best_dist:
				best_dist = d
				target_xf = spot.global_transform

	global_transform = target_xf
	global_position.y += 0.15
	velocity = Vector3.ZERO
	_forward_speed = 0.0


func find_safe_exit_position(player_rid: RID) -> Vector3:
	var space_state := get_world_3d().direct_space_state
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.38
	capsule.height = 1.75

	var shape_query := PhysicsShapeQueryParameters3D.new()
	shape_query.shape = capsule
	shape_query.collision_mask = 1 # World layer (buildings, barriers, ground, vehicles)
	shape_query.exclude = [player_rid]

	var local_candidates: Array[Vector3] = [
		Vector3(-exit_side_offset, 0.4, 0.0),
		Vector3(exit_side_offset, 0.4, 0.0),
		Vector3(0.0, 0.4, exit_back_offset),
		Vector3(0.0, 0.4, -exit_back_offset),
		Vector3(-exit_side_offset * 1.4, 0.4, exit_back_offset * 0.5),
		Vector3(exit_side_offset * 1.4, 0.4, exit_back_offset * 0.5),
	]

	for local_offset in local_candidates:
		var candidate_world := to_global(local_offset)
		var ground_ray := PhysicsRayQueryParameters3D.create(
			candidate_world + Vector3(0.0, 1.5, 0.0),
			candidate_world + Vector3(0.0, -3.5, 0.0),
			1,
			[get_rid(), player_rid]
		)
		var ground_hit := space_state.intersect_ray(ground_ray)
		if ground_hit.is_empty():
			continue

		var exit_pos: Vector3 = ground_hit["position"] + Vector3(0.0, 0.05, 0.0)
		shape_query.transform = Transform3D(Basis.IDENTITY, exit_pos + Vector3(0.0, 0.95, 0.0))
		var hits := space_state.intersect_shape(shape_query, 1)
		if hits.is_empty():
			return exit_pos

	# Final fallback safely above the vehicle if boxed in on every side.
	return global_position + Vector3(0.0, 2.2, 0.0)


func _on_enter_zone_body_entered(body: Node3D) -> void:
	if body.is_in_group("player") and body.has_method("set_nearby_vehicle"):
		body.set_nearby_vehicle(self)


func _on_enter_zone_body_exited(body: Node3D) -> void:
	if body.is_in_group("player") and body.has_method("clear_nearby_vehicle"):
		body.clear_nearby_vehicle(self)


func _on_vehicle_state_changed(changed_id: String, _unlocked: bool) -> void:
	if changed_id == vehicle_id:
		_refresh_status_label()


func _refresh_status_label() -> void:
	if not status_label:
		return
	var display_name := get_display_name()
	if is_unlocked():
		status_label.text = display_name
		status_label.modulate = Color(0.65, 1.0, 0.72, 1.0)
	else:
		status_label.text = tr("VEH_STATUS_LOCKED") % display_name
		status_label.modulate = Color(1.0, 0.5, 0.4, 1.0)


func _setup_engine_audio() -> void:
	_audio_player = AudioStreamPlayer.new()
	var generator := AudioStreamGenerator.new()
	generator.mix_rate = 22050.0
	generator.buffer_length = 0.08
	_audio_player.stream = generator
	_audio_player.bus = &"SFX"
	_audio_player.volume_db = -24.0
	add_child(_audio_player)


func _update_engine_audio() -> void:
	if not enable_engine_sound or _audio_player == null:
		return
	var moving: bool = is_occupied and absf(_forward_speed) > 0.45
	if not moving:
		if _audio_player.playing:
			_audio_player.stop()
		return
	if not _audio_player.playing:
		_audio_player.play()
		_audio_playback = _audio_player.get_stream_playback() as AudioStreamGeneratorPlayback
	var speed_ratio := clampf(absf(_forward_speed) / maxf(1.0, max_forward_speed), 0.0, 1.0)
	_audio_player.volume_db = lerpf(-24.0, engine_volume_db - 4.0, speed_ratio)
	_fill_engine_audio()


func _fill_engine_audio() -> void:
	if _audio_playback == null:
		return
	var frames_available := _audio_playback.get_frames_available()
	if frames_available <= 0:
		return

	var speed_ratio := clampf(absf(_forward_speed) / maxf(1.0, max_forward_speed), 0.0, 1.0)
	var base_freq := 52.0 if vehicle_id == "car" else 68.0
	var freq := lerpf(base_freq, base_freq * 2.1, speed_ratio)
	var increment := freq / 22050.0

	for i in frames_available:
		var sample := sin(_audio_phase * TAU) * 0.28 + sin(_audio_phase * TAU * 2.0) * 0.10
		_audio_playback.push_frame(Vector2(sample, sample))
		_audio_phase = fmod(_audio_phase + increment, 1.0)
