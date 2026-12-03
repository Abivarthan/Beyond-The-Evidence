extends Node
## Owns camera mode (Third-Person / First-Person), smooth transitions, crime-scene locking, and vehicle follow.

enum CameraMode { THIRD_PERSON, FIRST_PERSON }

signal mode_changed(mode_text: String, is_locked: bool)

@export var transition_duration: float = 0.5
@export var mouse_sensitivity: float = 0.0025
@export var touch_sensitivity: float = 0.0045
@export var sensitivity_multiplier: float = 1.0
@export var vehicle_follow_speed: float = 4.5

@export_group("Pitch Limits (Degrees)")
@export var third_person_min_pitch_deg: float = -55.0
@export var third_person_max_pitch_deg: float = 25.0
@export var first_person_min_pitch_deg: float = -80.0
@export var first_person_max_pitch_deg: float = 80.0

@onready var player: CharacterBody3D = get_parent()
@onready var visual_body: MeshInstance3D = $"../VisualBody"
@onready var third_person_pivot: Node3D = $"../ThirdPersonPivot"
@onready var spring_arm: SpringArm3D = $"../ThirdPersonPivot/SpringArm3D"
@onready var third_person_target: Marker3D = $"../ThirdPersonPivot/SpringArm3D/ThirdPersonTarget"
@onready var first_person_pivot: Node3D = $"../FirstPersonPivot"
@onready var first_person_target: Marker3D = $"../FirstPersonPivot/FirstPersonTarget"
@onready var active_camera: Camera3D = $"../ActiveCamera"
@onready var interaction_ray: RayCast3D = $"../FirstPersonPivot/InteractionRay"

var current_mode: CameraMode = CameraMode.THIRD_PERSON
var _crime_scene_count: int = 0
var _driving_vehicle: Node3D = null
var _input_locked: bool = false
var _on_foot_spring_length: float = 4.0
var _look_around_cooldown: float = 0.0

var _is_transitioning: bool = false
var _transition_elapsed: float = 0.0
var _from_mode: CameraMode = CameraMode.THIRD_PERSON

var _yaw: float = 0.0
var _pitch: float = deg_to_rad(-15.0)


func _ready() -> void:
	_on_foot_spring_length = spring_arm.spring_length
	spring_arm.add_excluded_object(player.get_rid())
	active_camera.current = true
	interaction_ray.enabled = false
	visual_body.visible = true
	_apply_pivot_rotations()
	_snap_to_current_target()
	LocalizationManager.language_changed.connect(func(_loc): mode_changed.emit(get_mode_label(), is_switch_locked()))
	mode_changed.emit(get_mode_label(), is_switch_locked())


func _process(delta: float) -> void:
	if _driving_vehicle != null:
		visual_body.visible = false
		if _look_around_cooldown > 0.0:
			_look_around_cooldown -= delta
		else:
			# Smoothly follow behind the vehicle unless the player is looking around.
			_yaw = lerp_angle(_yaw, _driving_vehicle.global_rotation.y, vehicle_follow_speed * delta)
			_apply_pivot_rotations()

	if _is_transitioning:
		_transition_elapsed += delta
		var raw_t: float = clampf(_transition_elapsed / transition_duration, 0.0, 1.0)
		var eased_t: float = smoothstep(0.0, 1.0, raw_t)

		var from_xf: Transform3D = _get_target_transform(_from_mode)
		var to_xf: Transform3D = _get_target_transform(current_mode)
		active_camera.global_transform = from_xf.interpolate_with(to_xf, eased_t)

		if current_mode == CameraMode.FIRST_PERSON and eased_t >= 0.75:
			visual_body.visible = false

		if raw_t >= 1.0:
			_is_transitioning = false
			_snap_to_current_target()
	else:
		_snap_to_current_target()


func _unhandled_input(event: InputEvent) -> void:
	if _input_locked:
		return
	if event is InputEventMouseMotion and event.device != InputEvent.DEVICE_ID_EMULATION:
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED or Input.is_action_pressed("look"):
			apply_look_delta(event.relative, mouse_sensitivity)
	elif event.is_action_pressed("switch_camera"):
		request_manual_switch()


func set_input_locked(locked: bool) -> void:
	_input_locked = locked


func apply_touch_look(relative: Vector2) -> void:
	if _input_locked:
		return
	apply_look_delta(relative, touch_sensitivity)


func apply_look_delta(relative: Vector2, sensitivity: float) -> void:
	_yaw -= relative.x * sensitivity * sensitivity_multiplier
	_pitch -= relative.y * sensitivity * sensitivity_multiplier
	if _driving_vehicle != null and relative.length_squared() > 0.5:
		_look_around_cooldown = 1.4
	_clamp_pitch()
	_apply_pivot_rotations()


func set_sensitivity_multiplier(multiplier: float) -> void:
	sensitivity_multiplier = clampf(multiplier, 0.4, 2.5)


func get_sensitivity_multiplier() -> float:
	return sensitivity_multiplier


func set_vehicle_mode(vehicle: Node3D) -> void:
	_driving_vehicle = vehicle
	spring_arm.add_excluded_object(vehicle.get_rid())
	spring_arm.spring_length = vehicle.camera_distance
	_yaw = vehicle.global_rotation.y
	_pitch = deg_to_rad(-18.0)
	_look_around_cooldown = 0.0
	_apply_pivot_rotations()

	if current_mode != CameraMode.THIRD_PERSON:
		_switch_to(CameraMode.THIRD_PERSON)
	visual_body.visible = false
	interaction_ray.enabled = false
	mode_changed.emit(get_mode_label(), is_switch_locked())


func clear_vehicle_mode() -> void:
	if _driving_vehicle != null:
		spring_arm.remove_excluded_object(_driving_vehicle.get_rid())
		_driving_vehicle = null
	spring_arm.spring_length = _on_foot_spring_length
	visual_body.visible = (current_mode == CameraMode.THIRD_PERSON)
	mode_changed.emit(get_mode_label(), is_switch_locked())


func request_manual_switch() -> void:
	if is_switch_locked() or _is_transitioning:
		return
	if current_mode == CameraMode.THIRD_PERSON:
		_switch_to(CameraMode.FIRST_PERSON)
	else:
		_switch_to(CameraMode.THIRD_PERSON)


func enter_crime_scene() -> void:
	if _driving_vehicle != null:
		return
	_crime_scene_count += 1
	if current_mode != CameraMode.FIRST_PERSON:
		_switch_to(CameraMode.FIRST_PERSON)
	else:
		mode_changed.emit(get_mode_label(), is_switch_locked())


func exit_crime_scene() -> void:
	_crime_scene_count = maxi(0, _crime_scene_count - 1)
	if _driving_vehicle != null:
		return
	if _crime_scene_count == 0 and current_mode != CameraMode.THIRD_PERSON:
		_switch_to(CameraMode.THIRD_PERSON)
	else:
		mode_changed.emit(get_mode_label(), is_switch_locked())


func is_first_person() -> bool:
	return current_mode == CameraMode.FIRST_PERSON


func is_switch_locked() -> bool:
	return _crime_scene_count > 0 or _driving_vehicle != null


func get_yaw() -> float:
	return _yaw


func get_mode_label() -> String:
	if _driving_vehicle != null:
		var veh_label: String = _driving_vehicle.get_display_name() if _driving_vehicle.has_method("get_display_name") else _driving_vehicle.vehicle_name
		return tr("CAM_DRIVING_FMT") % veh_label
	if current_mode == CameraMode.THIRD_PERSON:
		return tr("CAM_THIRD_PERSON")
	if _crime_scene_count > 0:
		return tr("CAM_FIRST_PERSON_LOCKED")
	return tr("CAM_FIRST_PERSON")


func _switch_to(target_mode: CameraMode) -> void:
	if current_mode == target_mode:
		return
	_from_mode = current_mode
	current_mode = target_mode
	_clamp_pitch()
	_apply_pivot_rotations()

	_is_transitioning = true
	_transition_elapsed = 0.0

	if current_mode == CameraMode.THIRD_PERSON and _driving_vehicle == null:
		visual_body.visible = true

	interaction_ray.enabled = (current_mode == CameraMode.FIRST_PERSON and _driving_vehicle == null)
	mode_changed.emit(get_mode_label(), is_switch_locked())


func _clamp_pitch() -> void:
	if current_mode == CameraMode.FIRST_PERSON:
		_pitch = clampf(_pitch, deg_to_rad(first_person_min_pitch_deg), deg_to_rad(first_person_max_pitch_deg))
	else:
		_pitch = clampf(_pitch, deg_to_rad(third_person_min_pitch_deg), deg_to_rad(third_person_max_pitch_deg))


func _apply_pivot_rotations() -> void:
	third_person_pivot.rotation = Vector3(_pitch, _yaw, 0.0)
	first_person_pivot.rotation = Vector3(_pitch, _yaw, 0.0)


func _get_target_transform(mode: CameraMode) -> Transform3D:
	if mode == CameraMode.FIRST_PERSON:
		return first_person_target.global_transform
	return third_person_target.global_transform


func _snap_to_current_target() -> void:
	active_camera.global_transform = _get_target_transform(current_mode)
