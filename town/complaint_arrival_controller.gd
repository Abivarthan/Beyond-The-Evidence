extends Node3D
## Manages the Police Station Complaint Arrival flow for Case 1 and the Crime Scene objective beacon.
## Handles mid-conversation exit and mid-complaint save/reload cleanly.

const NPC_PREFAB := preload("res://characters/npc.tscn")

@export var station_door_pos: Vector3 = Vector3(-20.0, 0.0, -13.0)
@export var front_desk_pos: Vector3 = Vector3(-19.5, 0.0, -19.5)
@export var crime_scene_pos: Vector3 = Vector3(31.0, 0.0, -21.5)

var _complainant_actor: Node3D = null
var _objective_beacon: Node3D = null
var _walk_tween: Tween = null


func _ready() -> void:
	SaveManager.complaint_stage_changed.connect(_on_complaint_stage_changed)
	DialogueManager.flag_changed.connect(_on_dialogue_flag_changed)
	CaseState.clue_found.connect(func(cid: String):
		if cid == "c101":
			_hide_beacon()
	)
	CaseState.case_unloaded.connect(func(_id: String): _hide_beacon())
	call_deferred("_sync_to_current_stage")


func _sync_to_current_stage() -> void:
	_on_complaint_stage_changed(SaveManager.complaint_stage, SaveManager.pending_complaint_case_id)


func _on_complaint_stage_changed(stage: String, case_id: String) -> void:
	if stage == "pending_arrival" and case_id == "case_001":
		_spawn_complainant_and_walk()
	elif stage == "arrived_at_desk" or stage == "complaint_taken":
		_spawn_complainant_at_desk()
	else:
		_cleanup_complainant()

	if stage == "registered" and CaseState.active_case_id == "case_001" and not CaseState.has_clue("c101"):
		_show_crime_scene_beacon()
	else:
		_hide_beacon()


func _spawn_complainant_and_walk() -> void:
	_spawn_complainant_at_desk()
	if _complainant_actor == null:
		return
	_complainant_actor.position = station_door_pos
	if _walk_tween and _walk_tween.is_valid():
		_walk_tween.kill()
	_walk_tween = create_tween()
	_walk_tween.tween_property(_complainant_actor, "position", front_desk_pos, 2.2).set_trans(Tween.TRANS_SINE)
	_walk_tween.tween_callback(func():
		if SaveManager.complaint_stage == "pending_arrival":
			SaveManager.set_complaint_stage("arrived_at_desk", "case_001")
			var hud: Node = _get_hud()
			if hud and hud.has_method("show_feedback"):
				hud.show_feedback(tr("OBJ_TALK_MUTHU_DESK"), 4.5)
	)


func _spawn_complainant_at_desk() -> void:
	if is_instance_valid(_complainant_actor):
		return
	var npc := NPC_PREFAB.instantiate()
	npc.npc_id = "muthu_complaint"
	npc.npc_name_key = "C001_WIT_MUTHU"
	npc.npc_role = "Shopkeeper"
	npc.location_label_key = "LOC_POLICE_STATION"
	npc.dialogue_file = "res://cases/case_001/dialogue/npc_c001_complaint.json"
	npc.shirt_color = Color(0.78, 0.56, 0.25, 1.0)
	npc.position = front_desk_pos
	npc.rotation.y = deg_to_rad(180.0)
	add_child(npc)
	_complainant_actor = npc


func _cleanup_complainant() -> void:
	if _walk_tween and _walk_tween.is_valid():
		_walk_tween.kill()
		_walk_tween = null
	if is_instance_valid(_complainant_actor):
		_complainant_actor.queue_free()
		_complainant_actor = null


func _on_dialogue_flag_changed(flag_name: String, value: bool) -> void:
	if flag_name == "c001_complaint_heard" and value:
		if SaveManager.complaint_stage == "pending_arrival" or SaveManager.complaint_stage == "arrived_at_desk":
			SaveManager.set_complaint_stage("complaint_taken", "case_001")
			SaveManager.save_game("complaint_taken")
			var hud: Node = _get_hud()
			if hud and hud.has_method("show_feedback"):
				hud.show_feedback(tr("OBJ_GO_CASE_DESK"), 4.5)


func _show_crime_scene_beacon() -> void:
	if is_instance_valid(_objective_beacon):
		_objective_beacon.visible = true
		return
	var root := Node3D.new()
	root.position = crime_scene_pos + Vector3(0.0, 3.2, 0.0)

	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.45, 0.9, 0.45)
	mesh.mesh = box
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.82, 0.2, 1.0)
	mesh.set_surface_override_material(0, mat)
	root.add_child(mesh)

	var lbl := Label3D.new()
	lbl.position = Vector3(0.0, 1.0, 0.0)
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.modulate = Color(1.0, 0.92, 0.45, 1.0)
	lbl.font_size = 34
	lbl.outline_size = 8
	lbl.visibility_range_end = 150.0
	lbl.text = tr("OBJ_MARKER_STORE")
	root.add_child(lbl)

	add_child(root)
	_objective_beacon = root


func _hide_beacon() -> void:
	if is_instance_valid(_objective_beacon):
		_objective_beacon.queue_free()
		_objective_beacon = null


func _get_hud() -> Node:
	var player: Node = get_tree().get_first_node_in_group("player")
	if player and player.has_node("HUD"):
		return player.get_node("HUD")
	return null
