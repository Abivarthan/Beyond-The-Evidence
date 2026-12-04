extends CharacterBody3D
## Reusable Phase 4 NPC (Shopkeeper or Doorbell Resident).
## Keeps per-frame logic lightweight and loads all dialogue from JSON + translation keys.

enum DoorbellState { INSIDE, WAITING_TO_EXIT, WALKING_OUT, AT_DOOR, TALKING, WALKING_IN }

@export var npc_id: String = ""
@export var npc_name_key: String = "NPC_MURUGAN_NAME"
@export_enum("Shopkeeper", "Resident") var npc_role: String = "Shopkeeper"
@export var location_label_key: String = "LOC_TEA_SHOP"
@export_file("*.json") var dialogue_file: String = ""
@export var shirt_color: Color = Color(0.28, 0.56, 0.72, 1.0)

@export_group("Resident Doorbell Settings")
@export var is_at_home: bool = true
@export var home_anchor_path: NodePath
@export var door_anchor_path: NodePath
@export var walk_speed: float = 2.6
@export var walk_away_cancel_distance: float = 7.5

@onready var body_collider: CollisionShape3D = $CollisionShape3D
@onready var visual_body: MeshInstance3D = $VisualBody
@onready var name_label: Label3D = $NameLabel
@onready var interact_zone: Area3D = $InteractZone

var _dialogue_data: Dictionary = {}
var _loaded_dialogue_path: String = ""
var _state: DoorbellState = DoorbellState.AT_DOOR
var _state_timer: float = 0.0
var _bob_time: float = 0.0
var _base_body_y: float = 0.875
var _pending_player: Node3D = null
var _home_anchor: Marker3D = null
var _door_anchor: Marker3D = null
var _rig_data: Dictionary = {}
var _anim_player: AnimationPlayer = null
var _current_anim: String = ""
var _cull_timer: float = 0.0
var _cached_cull_dist: float = 48.0


func _ready() -> void:
	add_to_group("npc")
	_base_body_y = visual_body.position.y
	var preset: String = CharacterRigHelper.resolve_preset_for_npc(npc_id, npc_role)
	_rig_data = CharacterRigHelper.attach_humanoid_rig(visual_body, shirt_color, false, preset)
	_anim_player = _rig_data.get("anim", null) as AnimationPlayer
	AudioManager.quality_changed.connect(func(q: String): _cached_cull_dist = 32.0 if q == "low" else 50.0)
	_cached_cull_dist = 32.0 if AudioManager.graphics_quality == "low" else 50.0

	if not dialogue_file.is_empty():
		_dialogue_data = DialogueManager.load_dialogue_file(dialogue_file)

	if not home_anchor_path.is_empty():
		_home_anchor = get_node_or_null(home_anchor_path) as Marker3D
	if not door_anchor_path.is_empty():
		_door_anchor = get_node_or_null(door_anchor_path) as Marker3D

	interact_zone.body_entered.connect(_on_interact_zone_entered)
	interact_zone.body_exited.connect(_on_interact_zone_exited)
	LocalizationManager.language_changed.connect(_on_language_changed)
	_refresh_name_label()

	if npc_role == "Resident":
		_enter_inside_state()
	else:
		_state = DoorbellState.AT_DOOR


func _process(delta: float) -> void:
	# Distance-based animation & name-tag culling (only show NPC tags when close/talking).
	_cull_timer -= delta
	if _cull_timer <= 0.0:
		_cull_timer = 0.25
		var p: Node3D = get_tree().get_first_node_in_group("player") as Node3D
		var d2: float = global_position.distance_squared_to(p.global_position) if p != null else 0.0
		if _anim_player:
			_anim_player.active = visible and (p == null or d2 <= (_cached_cull_dist * _cached_cull_dist))
		if name_label:
			var show_tag: bool = visible and (_state == DoorbellState.TALKING or p == null or d2 <= 81.0) # 9.0m
			name_label.visible = show_tag

	if visible:
		if (_state == DoorbellState.TALKING or _state == DoorbellState.AT_DOOR) and _pending_player != null:
			_face_position(_pending_player.global_position, delta)

	if _anim_player and _anim_player.active:
		var walking: bool = (_state == DoorbellState.WALKING_OUT or _state == DoorbellState.WALKING_IN)
		var target_anim: String = "walk" if walking else ("talk" if _state == DoorbellState.TALKING else "idle")
		if _current_anim != target_anim and _anim_player.has_animation(target_anim):
			_current_anim = target_anim
			_anim_player.play(target_anim, 0.15)

	if npc_role != "Resident":
		return

	match _state:
		DoorbellState.WAITING_TO_EXIT:
			_state_timer -= delta
			if _state_timer <= 0.0:
				_finish_waiting_to_exit()

		DoorbellState.WALKING_OUT:
			if _door_anchor == null:
				_arrive_at_door()
				return
			_move_toward_point(_door_anchor.global_position, delta)
			if global_position.distance_to(_door_anchor.global_position) <= 0.12:
				_arrive_at_door()

		DoorbellState.AT_DOOR:
			_state_timer -= delta
			if _state_timer <= 0.0:
				_walk_back_inside()

		DoorbellState.WALKING_IN:
			if _home_anchor == null:
				_enter_inside_state()
				return
			_move_toward_point(_home_anchor.global_position, delta)
			if global_position.distance_to(_home_anchor.global_position) <= 0.12:
				_enter_inside_state()


func ring_doorbell(player_node: Node3D) -> void:
	if npc_role != "Resident":
		return

	if _state != DoorbellState.INSIDE:
		if _state == DoorbellState.AT_DOOR:
			interact_from_player(player_node)
		elif player_node.has_method("show_hud_feedback"):
			player_node.show_hud_feedback(tr("UI_BELL_ALREADY"))
		return

	_pending_player = player_node
	_state = DoorbellState.WAITING_TO_EXIT
	_state_timer = 1.0
	set_process(true)
	if player_node.has_method("show_hud_feedback"):
		player_node.show_hud_feedback(tr("UI_BELL_WAIT"))


func _finish_waiting_to_exit() -> void:
	if not is_at_home:
		if _pending_player and _pending_player.has_method("show_hud_feedback"):
			_pending_player.show_hud_feedback(tr("UI_NOT_HOME"))
		_enter_inside_state()
		return

	if _pending_player and global_position.distance_to(_pending_player.global_position) > walk_away_cancel_distance:
		if _pending_player.has_method("show_hud_feedback"):
			_pending_player.show_hud_feedback(tr("UI_LEFT_DOOR"))
		_enter_inside_state()
		return

	if _home_anchor:
		global_position = _home_anchor.global_position
	visible = true
	body_collider.set_deferred("disabled", false)
	_state = DoorbellState.WALKING_OUT


func _arrive_at_door() -> void:
	if _pending_player == null or global_position.distance_to(_pending_player.global_position) > walk_away_cancel_distance:
		_state = DoorbellState.AT_DOOR
		_state_timer = 2.5
		return
	interact_from_player(_pending_player)


func _walk_back_inside() -> void:
	_pending_player = null
	_state = DoorbellState.WALKING_IN


func _enter_inside_state() -> void:
	_state = DoorbellState.INSIDE
	_pending_player = null
	if _home_anchor:
		global_position = _home_anchor.global_position
	visible = false
	body_collider.set_deferred("disabled", true)
	set_process(false)


func can_talk_now() -> bool:
	if npc_role == "Shopkeeper" or npc_role == "Police Constable":
		return _state != DoorbellState.TALKING
	return _state == DoorbellState.AT_DOOR or _state == DoorbellState.WALKING_OUT


func get_prompt_text() -> String:
	return tr("UI_PROMPT_TALK") % tr(npc_name_key)


func interact_from_player(player_node: Node3D) -> void:
	if not can_talk_now():
		return
	var effective_id: String = npc_id if not npc_id.is_empty() else npc_name_key.to_lower()
	if npc_role != "Police Constable":
		CaseState.meet_suspect(effective_id)
	var resolved_path: String = DialogueManager.resolve_dialogue_for_npc(effective_id, dialogue_file)
	if (_dialogue_data.is_empty() or _loaded_dialogue_path != resolved_path) and not resolved_path.is_empty():
		_dialogue_data = DialogueManager.load_dialogue_file(resolved_path)
		_loaded_dialogue_path = resolved_path

	_pending_player = player_node
	_state = DoorbellState.TALKING
	if player_node.has_method("start_npc_dialogue"):
		player_node.start_npc_dialogue(self, _dialogue_data)


func on_dialogue_ended() -> void:
	if npc_role == "Resident":
		_walk_back_inside()
	else:
		_state = DoorbellState.AT_DOOR
		_pending_player = null


func get_display_name() -> String:
	return tr(npc_name_key)


func get_location_display() -> String:
	if location_label_key.is_empty():
		return ""
	return tr(location_label_key)


func _move_toward_point(target_pos: Vector3, delta: float) -> void:
	var flat_target := Vector3(target_pos.x, global_position.y, target_pos.z)
	global_position = global_position.move_toward(flat_target, walk_speed * delta)
	_face_position(flat_target, delta)


func _face_position(target_pos: Vector3, delta: float) -> void:
	var dir := target_pos - global_position
	dir.y = 0.0
	if dir.length_squared() > 0.001:
		var target_angle := atan2(-dir.x, -dir.z)
		rotation.y = lerp_angle(rotation.y, target_angle, 8.0 * delta)


func _apply_shirt_color() -> void:
	var mats: Dictionary = _rig_data.get("mats", {})
	var sm: StandardMaterial3D = mats.get("shirt", null) as StandardMaterial3D
	if sm:
		sm.albedo_color = shirt_color


func _on_language_changed(_locale: String) -> void:
	_refresh_name_label()


func _refresh_name_label() -> void:
	if name_label:
		name_label.text = tr(npc_name_key)
		name_label.font_size = 38
		name_label.outline_size = 10
		name_label.outline_modulate = Color(0.06, 0.08, 0.12, 1.0)
		name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		name_label.width = 360.0
		name_label.visibility_range_end = 10.5


func _on_interact_zone_entered(body: Node3D) -> void:
	if body.is_in_group("player") and can_talk_now() and body.has_method("set_nearby_interact_target"):
		body.set_nearby_interact_target(self)


func _on_interact_zone_exited(body: Node3D) -> void:
	if body.is_in_group("player") and body.has_method("clear_nearby_interact_target"):
		body.clear_nearby_interact_target(self)
