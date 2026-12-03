extends Node
## Autoload that loads a case by ID, sets up town crime scenes/NPCs/clues/locations, and cleanly unloads afterward.

signal case_load_failed(case_id: String, reason: String)

const SUPPORTED_SCHEMA_VERSION := 1
const CRIME_SCENE_PREFAB := preload("res://crime_scenes/crime_scene_area.tscn")
const NPC_PREFAB := preload("res://characters/npc.tscn")
const CLUE_SPOT_PREFAB := preload("res://investigation/case_clue_spot.tscn")

var _saved_location_states: Dictionary = {}
var _active_location_rules: Array = []
var _runtime_container: Node3D = null


func _ready() -> void:
	CaseState.flag_set.connect(_on_case_flag_set)
	CaseState.state_restored.connect(_reapply_location_unlock_flags)


func load_case(case_id: String) -> bool:
	var slot := CaseRegistry.get_slot_by_id(case_id)
	var folder := ""
	if not slot.is_empty():
		folder = str(slot.get("folder", ""))
	elif case_id == "case_000_sample" and OS.is_debug_build():
		folder = "res://cases/case_000_sample"
	else:
		var msg := "CaseLoader: Case ID '%s' not found in CaseRegistry." % case_id
		push_error(msg)
		case_load_failed.emit(case_id, msg)
		return false
	if folder.is_empty():
		var msg := "CaseLoader: Case '%s' has no folder path assigned yet." % case_id
		push_error(msg)
		case_load_failed.emit(case_id, msg)
		return false

	var data_path := folder.path_join("case_data.json")
	if not FileAccess.file_exists(data_path):
		var msg := "CaseLoader: Missing case data file at %s" % data_path
		push_error(msg)
		case_load_failed.emit(case_id, msg)
		return false

	var raw_text := FileAccess.get_file_as_string(data_path)
	var parsed = JSON.parse_string(raw_text)
	if typeof(parsed) != TYPE_DICTIONARY:
		var msg := "CaseLoader: Invalid JSON in %s" % data_path
		push_error(msg)
		case_load_failed.emit(case_id, msg)
		return false

	var case_data: Dictionary = parsed
	if int(case_data.get("schema_version", 0)) != SUPPORTED_SCHEMA_VERSION:
		var msg := "CaseLoader: Unsupported schema_version in %s" % data_path
		push_error(msg)
		case_load_failed.emit(case_id, msg)
		return false

	# Cleanly unload any previously active case first.
	if not CaseState.active_case_id.is_empty():
		unload_case()

	# 1. Load case localization CSV.
	var csv_path := folder.path_join("translations.csv")
	if FileAccess.file_exists(csv_path):
		LocalizationManager.load_case_translations(csv_path)

	# 2. Backup town location states & apply case initial location locks.
	_saved_location_states = LocationManager.export_state()
	_active_location_rules = case_data.get("location_unlocks", [])
	for rule in _active_location_rules:
		if typeof(rule) == TYPE_DICTIONARY:
			var loc_id := str(rule.get("location_id", ""))
			if not loc_id.is_empty():
				LocationManager.set_unlocked(loc_id, bool(rule.get("initial_unlocked", true)))

	# 3. Configure DialogueManager per-case overrides before initializing CaseState.
	DialogueManager.active_case_id = case_id
	DialogueManager.clear_case_dialogue_overrides()
	_register_npc_dialogues(case_id, folder, case_data)

	# 4. Initialize runtime state tracker.
	CaseState.start_case(case_id, folder, case_data)
	CaseRegistry.mark_active(case_id)

	# 5. Populate runtime nodes in VelanurTown if currently in the town scene.
	_spawn_case_world_elements(folder, case_data)

	return true


func unload_case() -> void:
	if is_instance_valid(_runtime_container):
		_runtime_container.queue_free()
		_runtime_container = null

	DialogueManager.clear_case_dialogue_overrides()
	DialogueManager.active_case_id = ""
	LocalizationManager.unload_case_translations()

	if not _saved_location_states.is_empty():
		LocationManager.import_state(_saved_location_states)
		_saved_location_states.clear()

	_active_location_rules = []
	CaseState.clear_case()


func _register_npc_dialogues(case_id: String, folder: String, case_data: Dictionary) -> void:
	var all_npcs: Array = []
	all_npcs.append_array(case_data.get("suspects", []))
	all_npcs.append_array(case_data.get("witnesses", []))
	all_npcs.append_array(case_data.get("other_npcs", []))

	var complaint: Dictionary = case_data.get("complaint", {})
	if not complaint.is_empty() and complaint.has("complainant_npc_id"):
		var comp_dlg := str(complaint.get("dialogue_file", ""))
		if not comp_dlg.is_empty():
			DialogueManager.register_case_dialogue_override(
				case_id,
				str(complaint.get("complainant_npc_id", "")),
				folder.path_join(comp_dlg)
			)

	for npc_entry in all_npcs:
		if typeof(npc_entry) != TYPE_DICTIONARY:
			continue
		var n_id := str(npc_entry.get("id", ""))
		var rel_dlg := str(npc_entry.get("dialogue_file", ""))
		if not n_id.is_empty() and not rel_dlg.is_empty():
			DialogueManager.register_case_dialogue_override(case_id, n_id, folder.path_join(rel_dlg))


func _spawn_case_world_elements(folder: String, case_data: Dictionary) -> void:
	var current_scene := get_tree().current_scene
	if current_scene == null:
		return

	_runtime_container = Node3D.new()
	_runtime_container.name = "CaseRuntime"
	current_scene.add_child(_runtime_container)

	# Spawn dynamic crime-scene trigger area if defined.
	var cs_area_info: Dictionary = case_data.get("crime_scene_area", {})
	if not cs_area_info.is_empty():
		var csa := CRIME_SCENE_PREFAB.instantiate()
		var pos_arr: Array = cs_area_info.get("position", [22.0, 0.0, 48.0])
		if pos_arr.size() >= 3:
			csa.position = Vector3(float(pos_arr[0]), float(pos_arr[1]), float(pos_arr[2]))
		csa.area_name = str(case_data.get("crime_location_id", "Case Crime Scene"))
		var loc_id := str(case_data.get("crime_location_id", ""))
		csa.scene_entered.connect(func(_aname, p):
			CaseState.visit_location(loc_id)
			if p and p.has_node("HUD"):
				var h: Node = p.get_node("HUD")
				if h.has_method("play_case_cinematic_once"):
					h.play_case_cinematic_once("crime_scene_discovery")
		)
		_runtime_container.add_child(csa)

	# Spawn dynamic suspects, witnesses, and supporting town NPCs marked spawn_mode == "spawn".
	var all_npcs: Array = []
	all_npcs.append_array(case_data.get("suspects", []))
	all_npcs.append_array(case_data.get("witnesses", []))
	all_npcs.append_array(case_data.get("other_npcs", []))

	for npc_entry in all_npcs:
		if typeof(npc_entry) != TYPE_DICTIONARY:
			continue
		if str(npc_entry.get("spawn_mode", "spawn")) != "spawn":
			continue

		var npc := NPC_PREFAB.instantiate()
		npc.npc_id = str(npc_entry.get("id", ""))
		npc.npc_name_key = str(npc_entry.get("name_key", ""))
		npc.npc_role = "Shopkeeper" # Standing & directly talkable at their case location.
		npc.location_label_key = str(npc_entry.get("location_id", ""))
		npc.dialogue_file = folder.path_join(str(npc_entry.get("dialogue_file", "")))

		var col_arr: Array = npc_entry.get("shirt_color", [0.45, 0.55, 0.78])
		if col_arr.size() >= 3:
			npc.shirt_color = Color(float(col_arr[0]), float(col_arr[1]), float(col_arr[2]), 1.0)

		var pos_arr: Array = npc_entry.get("spawn_position", [0.0, 0.0, 0.0])
		if pos_arr.size() >= 3:
			npc.position = Vector3(float(pos_arr[0]), float(pos_arr[1]), float(pos_arr[2]))
		npc.rotation.y = deg_to_rad(float(npc_entry.get("spawn_yaw_deg", 0.0)))

		_runtime_container.add_child(npc)

	# Spawn physical clue spots for clues with a world position.
	for clue in case_data.get("evidence", []):
		if typeof(clue) != TYPE_DICTIONARY:
			continue
		if not clue.has("world_position"):
			continue
		var pos_arr: Array = clue.get("world_position", [])
		if pos_arr.size() < 3:
			continue

		var spot := CLUE_SPOT_PREFAB.instantiate()
		spot.clue_id = str(clue.get("id", ""))
		spot.clue_name_key = str(clue.get("title_key", clue.get("name_key", "")))
		spot.clue_data = clue.duplicate(true)
		spot.discovery_method = str(clue.get("discovery_method", "crime_scene_inspect"))
		spot.required_flag = str(clue.get("required_flag", ""))
		spot.hidden_until_flag = bool(clue.get("hidden_until_flag", false))
		spot.require_first_person = (spot.discovery_method == "crime_scene_inspect")
		spot.position = Vector3(float(pos_arr[0]), float(pos_arr[1]), float(pos_arr[2]))
		_runtime_container.add_child(spot)


func _reapply_location_unlock_flags() -> void:
	for rule in _active_location_rules:
		if typeof(rule) != TYPE_DICTIONARY:
			continue
		var loc_id := str(rule.get("location_id", ""))
		var u_flag := str(rule.get("unlock_flag", ""))
		if loc_id.is_empty():
			continue
		if not u_flag.is_empty() and CaseState.has_flag(u_flag):
			LocationManager.set_unlocked(loc_id, true)


func _on_case_flag_set(flag_name: String, value: bool) -> void:
	if not value:
		return
	for rule in _active_location_rules:
		if typeof(rule) == TYPE_DICTIONARY and str(rule.get("unlock_flag", "")) == flag_name:
			var loc_id := str(rule.get("location_id", ""))
			if not loc_id.is_empty():
				LocationManager.set_unlocked(loc_id, true)
