extends StaticBody3D
## Dynamic 3D clue spot spawned by CaseLoader.
## Supports visible evidence, container-search clues, and flag-gated hidden clues.
## Opens Close-Up Inspection UI before final collection.

@export var clue_id: String = ""
@export var clue_name_key: String = ""
@export var discovery_method: String = "crime_scene_inspect"
@export var required_flag: String = ""
@export var hidden_until_flag: bool = false
@export var require_first_person: bool = true

var clue_data: Dictionary = {}

@onready var col_shape: CollisionShape3D = $CollisionShape3D
@onready var mesh_instance: MeshInstance3D = $MeshInstance3D
@onready var label_3d: Label3D = $Label3D
@onready var proximity_area: Area3D = $ProximityArea

var _collected: bool = false
var _available: bool = true


func _ready() -> void:
	LocalizationManager.language_changed.connect(func(_loc): _refresh_label())
	CaseState.flag_set.connect(func(_fname, _val): _refresh_availability())
	CaseState.clue_found.connect(_on_case_clue_found)
	CaseState.state_restored.connect(func():
		_sync_collected_state()
		_refresh_availability()
	)
	proximity_area.body_entered.connect(_on_proximity_entered)
	proximity_area.body_exited.connect(_on_proximity_exited)

	_apply_visual_tint()
	_refresh_label()
	_sync_collected_state()
	_refresh_availability()


func get_prompt_text() -> String:
	var name_txt: String = _get_display_name()
	if discovery_method == "container_search":
		return tr("UI_PROMPT_SEARCH_FMT") % name_txt
	return tr("UI_PROMPT_CLUE_FMT") % name_txt


func interact() -> String:
	return _open_inspection(null)


func interact_from_player(player_node: Node3D) -> void:
	var msg: String = _open_inspection(player_node)
	if not msg.is_empty() and player_node.has_method("show_hud_feedback"):
		player_node.show_hud_feedback(msg)


func confirm_collect() -> String:
	if _collected or CaseState.has_clue(clue_id):
		_sync_collected_state()
		return ""
	_collected = true
	CaseState.discover_clue(clue_id)
	_hide_spot()

	var player: Node = get_tree().get_first_node_in_group("player")
	if player and player.has_method("clear_nearby_interact_target"):
		player.clear_nearby_interact_target(self)

	return tr("UI_CLUE_FOUND_FMT") % _get_display_name()


func _open_inspection(player_node: Node3D) -> String:
	if not _available:
		return ""
	if _collected or CaseState.has_clue(clue_id):
		_sync_collected_state()
		return tr("UI_CLUE_ALREADY_FOUND")

	var target_player: Node = player_node
	if target_player == null:
		target_player = get_tree().get_first_node_in_group("player")

	var payload: Dictionary = clue_data.duplicate(true)
	if payload.is_empty():
		payload = CaseState.get_clue_data(clue_id)
	if payload.is_empty():
		payload = {
			"id": clue_id,
			"title_key": clue_name_key,
			"category": "document",
			"location_id": "",
			"description_key": clue_name_key,
			"discovery_method": discovery_method,
		}

	if target_player and target_player.has_method("open_clue_inspection"):
		target_player.open_clue_inspection(self, payload)
		return ""

	# Headless fallback if player helper isn't attached.
	return confirm_collect()


func _refresh_availability() -> void:
	if _collected:
		return
	var unlocked: bool = true
	if hidden_until_flag and not required_flag.is_empty():
		unlocked = CaseState.has_flag(required_flag)
	_available = unlocked
	if unlocked:
		visible = true
		col_shape.set_deferred("disabled", false)
		proximity_area.set_deferred("monitoring", true)
	else:
		_hide_spot()


func _sync_collected_state() -> void:
	if CaseState.has_clue(clue_id):
		_collected = true
		_hide_spot()


func _hide_spot() -> void:
	visible = false
	col_shape.set_deferred("disabled", true)
	proximity_area.set_deferred("monitoring", false)


func _on_case_clue_found(found_id: String) -> void:
	if found_id == clue_id:
		_sync_collected_state()


func _get_display_name() -> String:
	var key: String = clue_name_key
	if key.is_empty():
		key = str(clue_data.get("name_key", clue_data.get("title_key", "")))
	if key.is_empty():
		return clue_id
	return tr(key)


func _refresh_label() -> void:
	if label_3d:
		var prefix: String = "[%s] " % tr("UI_BADGE_SEARCH") if discovery_method == "container_search" else ""
		label_3d.text = prefix + _get_display_name()
		label_3d.font_size = 30
		label_3d.outline_size = 10
		label_3d.outline_modulate = Color(0.06, 0.08, 0.12, 1.0)
		label_3d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label_3d.width = 340.0
		label_3d.visibility_range_end = 9.0


func _apply_visual_tint() -> void:
	if not mesh_instance:
		return
	var mat := StandardMaterial3D.new()
	if discovery_method == "container_search":
		mat.albedo_color = Color(0.24, 0.72, 0.85, 1.0)
	elif hidden_until_flag:
		mat.albedo_color = Color(0.86, 0.52, 0.95, 1.0)
	else:
		mat.albedo_color = Color(1.0, 0.78, 0.15, 1.0)
	mesh_instance.set_surface_override_material(0, mat)


func _on_proximity_entered(body: Node3D) -> void:
	if _collected or not _available or require_first_person:
		return
	if body.is_in_group("player") and body.has_method("set_nearby_interact_target"):
		body.set_nearby_interact_target(self)


func _on_proximity_exited(body: Node3D) -> void:
	if body.is_in_group("player") and body.has_method("clear_nearby_interact_target"):
		body.clear_nearby_interact_target(self)
