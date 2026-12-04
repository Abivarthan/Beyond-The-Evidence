extends CharacterBody3D
## Single reusable player controller supporting third-person, first-person, vehicles, and NPC dialogue.

@export var walk_speed: float = 4.0
@export var run_speed: float = 7.0
@export var turn_speed: float = 10.0

@onready var player_collider: CollisionShape3D = $CollisionShape3D
@onready var visual_body: MeshInstance3D = $VisualBody
@onready var camera_manager: Node = $CameraManager
@onready var interaction_ray: RayCast3D = $FirstPersonPivot/InteractionRay
@onready var hud: CanvasLayer = $HUD

var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var _current_interactable: Node = null
var _nearby_vehicle: Node = null
var _nearby_interact_targets: Array[Node] = []
var _current_vehicle: Node = null
var _in_modal: bool = false
var _rig_data: Dictionary = {}
var _anim_player: AnimationPlayer = null
var _current_anim: String = ""
var _step_timer: float = 0.0


func _ready() -> void:
	if not DisplayServer.is_touchscreen_available():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

	camera_manager.mode_changed.connect(hud.set_camera_mode_display)
	hud.camera_switch_requested.connect(camera_manager.request_manual_switch)
	hud.interact_requested.connect(_try_interact)
	hud.look_dragged.connect(camera_manager.apply_touch_look)
	hud.sensitivity_changed.connect(camera_manager.set_sensitivity_multiplier)
	hud.reset_vehicle_requested.connect(_try_reset_vehicle)
	hud.dialogue_closed.connect(_on_dialogue_closed)
	hud.modal_state_changed.connect(_on_modal_state_changed)
	LocalizationManager.language_changed.connect(func(_loc): _refresh_prompt_fallback())
	SaveManager.outfit_changed.connect(func(_id): OutfitManager.apply_to_player(self, _rig_data))

	_rig_data = CharacterRigHelper.attach_humanoid_rig(visual_body, Color(0.76, 0.68, 0.48, 1.0), true)
	_anim_player = _rig_data.get("anim", null) as AnimationPlayer
	OutfitManager.apply_to_player(self, _rig_data)
	hud.set_camera_mode_display(camera_manager.get_mode_label(), camera_manager.is_switch_locked())


func _unhandled_input(event: InputEvent) -> void:
	if _in_modal:
		if event.is_action_pressed("ui_cancel"):
			hud.close_active_modal()
			get_viewport().set_input_as_handled()
		elif event.is_action_pressed("open_notebook"):
			if hud.notebook_ui and hud.notebook_ui.visible and not hud.evidence_inspection_ui.visible:
				hud.notebook_ui.close_notebook()
				get_viewport().set_input_as_handled()
		elif event.is_action_pressed("open_map"):
			if hud.map_ui and hud.map_ui.visible:
				hud.map_ui.close_map()
				get_viewport().set_input_as_handled()
		return

	if event.is_action_pressed("ui_cancel") and not DisplayServer.is_touchscreen_available():
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		else:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

	elif event is InputEventMouseButton \
			and event.device != InputEvent.DEVICE_ID_EMULATION \
			and event.pressed \
			and event.button_index == MOUSE_BUTTON_LEFT \
			and not DisplayServer.is_touchscreen_available() \
			and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

	elif event.is_action_pressed("interact"):
		_try_interact()
	elif event.is_action_pressed("reset_vehicle"):
		_try_reset_vehicle()
	elif event.is_action_pressed("open_notebook"):
		hud.open_notebook()
	elif event.is_action_pressed("open_map"):
		hud.open_full_map()
	elif event.is_action_pressed("dev_case_panel"):
		hud.open_dev_case_panel()


func _physics_process(delta: float) -> void:
	if _in_modal:
		velocity = Vector3.ZERO
		return

	if _current_vehicle != null:
		global_position = _current_vehicle.global_position + Vector3(0.0, 0.4, 0.0)
		hud.set_speed_display(_current_vehicle.get_speed_kmh(), true)
		return

	if not is_on_floor():
		velocity.y -= _gravity * delta

	var input_dir: Vector2 = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var cam_basis := Basis(Vector3.UP, camera_manager.get_yaw())
	var direction: Vector3 = cam_basis * Vector3(input_dir.x, 0.0, input_dir.y)
	if direction.length() > 1.0:
		direction = direction.normalized()

	var speed: float = run_speed if Input.is_action_pressed("run") else walk_speed
	velocity.x = direction.x * speed
	velocity.z = direction.z * speed

	move_and_slide()

	if camera_manager.is_first_person():
		visual_body.rotation.y = camera_manager.get_yaw()
	elif direction.length_squared() > 0.001:
		var target_angle: float = atan2(-direction.x, -direction.z)
		visual_body.rotation.y = lerp_angle(visual_body.rotation.y, target_angle, turn_speed * delta)

	# Drive articulated humanoid locomotion + cheap surface-aware footsteps
	var moving: bool = direction.length_squared() > 0.02
	var is_running: bool = moving and Input.is_action_pressed("run")
	if is_running:
		_play_anim("run")
	elif moving:
		_play_anim("walk")
	else:
		_play_anim("idle")

	if moving and is_on_floor():
		_step_timer -= delta
		if _step_timer <= 0.0:
			_step_timer = 0.30 if is_running else 0.44
			var on_road: bool = absf(global_position.z) < 5.5 or absf(global_position.x) < 5.5
			AudioManager.play_sfx("footstep_road" if on_road else "footstep_dirt", -6.0)
	else:
		_step_timer = 0.05

	_update_interaction_ray()


func _play_anim(anim_name: String) -> void:
	if _anim_player and _current_anim != anim_name and _anim_player.has_animation(anim_name):
		_current_anim = anim_name
		_anim_player.play(anim_name, 0.14)


func set_nearby_vehicle(vehicle: Node) -> void:
	if _current_vehicle != null:
		return
	_nearby_vehicle = vehicle
	hud.show_prompt(vehicle.get_prompt_text())


func clear_nearby_vehicle(vehicle: Node) -> void:
	if _nearby_vehicle == vehicle:
		_nearby_vehicle = null
		_refresh_prompt_fallback()


func set_nearby_interact_target(target: Node) -> void:
	if _current_vehicle != null:
		return
	if not _nearby_interact_targets.has(target):
		_nearby_interact_targets.append(target)
	_refresh_prompt_fallback()


func clear_nearby_interact_target(target: Node) -> void:
	_nearby_interact_targets.erase(target)
	_refresh_prompt_fallback()


func _get_active_interact_target() -> Node:
	# Clean invalid references and prefer an NPC ready to talk over a background doorbell.
	var valid_targets: Array[Node] = []
	for t in _nearby_interact_targets:
		if is_instance_valid(t):
			valid_targets.append(t)
	_nearby_interact_targets = valid_targets

	for i in range(_nearby_interact_targets.size() - 1, -1, -1):
		var t := _nearby_interact_targets[i]
		if t.has_method("can_talk_now"):
			if t.can_talk_now():
				return t
		else:
			return t
	return null


func _refresh_prompt_fallback() -> void:
	if _current_vehicle != null or _in_modal:
		return
	if _nearby_vehicle != null:
		hud.show_prompt(_nearby_vehicle.get_prompt_text())
		return
	var active_target := _get_active_interact_target()
	if active_target != null and active_target.has_method("get_prompt_text"):
		hud.show_prompt(active_target.get_prompt_text())
		return
	if _current_interactable != null:
		var prompt: String = _current_interactable.get("prompt_text") if _current_interactable.get("prompt_text") else tr("UI_PROMPT_INSPECT")
		hud.show_prompt(prompt)
		return
	hud.hide_prompt()


func _update_interaction_ray() -> void:
	if _nearby_vehicle != null:
		hud.show_prompt(_nearby_vehicle.get_prompt_text())
		return

	var active_target := _get_active_interact_target()
	if active_target != null:
		hud.show_prompt(active_target.get_prompt_text())
		return

	if not camera_manager.is_first_person() or not interaction_ray.enabled:
		_clear_interactable()
		return

	if interaction_ray.is_colliding():
		var collider := interaction_ray.get_collider()
		if collider != null and collider.has_method("interact"):
			if _current_interactable != collider:
				_current_interactable = collider
				var prompt: String = str(collider.get_prompt_text()) if collider.has_method("get_prompt_text") else (str(collider.get("prompt_text")) if collider.get("prompt_text") else tr("UI_PROMPT_INSPECT"))
				hud.show_prompt(prompt)
			return

	_clear_interactable()


func _clear_interactable() -> void:
	if _current_interactable != null:
		_current_interactable = null
		_refresh_prompt_fallback()


func _try_interact() -> void:
	if _in_modal:
		return

	if _current_vehicle != null:
		_exit_vehicle()
		return

	if _nearby_vehicle != null:
		_enter_vehicle(_nearby_vehicle)
		return

	var active_target := _get_active_interact_target()
	if active_target != null and active_target.has_method("interact_from_player"):
		_play_anim("interact")
		active_target.interact_from_player(self)
		return

	if not camera_manager.is_first_person() or _current_interactable == null:
		return

	var result = _current_interactable.interact()
	if result is String and not result.is_empty():
		hud.show_feedback(result)


func open_clue_inspection(spot_node: Node, clue_data: Dictionary) -> void:
	hud.hide_prompt()
	hud.open_spot_inspection(spot_node, clue_data)


func start_npc_dialogue(npc: Node, npc_data: Dictionary) -> void:
	hud.hide_prompt()
	hud.open_dialogue(npc, npc_data)


func _on_dialogue_closed(npc: Node) -> void:
	if npc and npc.has_method("on_dialogue_ended"):
		npc.on_dialogue_ended()
	_refresh_prompt_fallback()


func _on_modal_state_changed(is_open: bool) -> void:
	_in_modal = is_open
	camera_manager.set_input_locked(is_open)
	if not DisplayServer.is_touchscreen_available():
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if is_open else Input.MOUSE_MODE_CAPTURED
	if not is_open:
		_refresh_prompt_fallback()


func show_hud_feedback(text: String) -> void:
	hud.show_feedback(text)


func _enter_vehicle(vehicle: Node) -> void:
	if not vehicle.is_unlocked():
		hud.show_feedback(tr("UI_VEHICLE_LOCKED_FEEDBACK") % vehicle.get_display_name())
		return

	_current_vehicle = vehicle
	_nearby_vehicle = null
	_nearby_interact_targets.clear()
	_current_interactable = null
	hud.hide_prompt()

	player_collider.set_deferred("disabled", true)
	visual_body.visible = false
	velocity = Vector3.ZERO

	vehicle.set_occupied(true)
	camera_manager.set_vehicle_mode(vehicle)
	hud.set_driving_mode(true)
	hud.set_speed_display(0, true)


func _exit_vehicle() -> void:
	if _current_vehicle == null:
		return

	var exit_pos: Vector3 = _current_vehicle.find_safe_exit_position(get_rid())
	var exit_yaw: float = _current_vehicle.global_rotation.y
	_current_vehicle.set_occupied(false)
	_current_vehicle = null

	global_position = exit_pos
	velocity = Vector3.ZERO
	visual_body.rotation.y = exit_yaw

	camera_manager.clear_vehicle_mode()
	hud.set_driving_mode(false)
	hud.set_speed_display(0, false)

	player_collider.set_deferred("disabled", false)
	visual_body.visible = not camera_manager.is_first_person()


func _try_reset_vehicle() -> void:
	var target := _current_vehicle if _current_vehicle != null else _nearby_vehicle
	if target != null and target.has_method("reset_to_safe_parking"):
		target.reset_to_safe_parking()
		hud.show_feedback(tr("UI_VEHICLE_RESET"))
