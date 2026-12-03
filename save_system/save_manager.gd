extends Node
## Atomic Campaign & Mid-Case SaveManager autoload.
## Persists to Godot's user:// directory with temp-file atomic replace, 1 backup copy, and SHA-256 tamper/corruption detection.

signal save_notice(message_key: String, is_error: bool)
signal save_state_changed()
signal reputation_changed(new_reputation: int, delta: int)
signal difficulty_changed(new_difficulty: String)
signal complaint_stage_changed(stage: String, case_id: String)
signal outfit_changed(outfit_id: String)

const SAVE_SCHEMA_VERSION := 2
const SAVE_PATH := "user://last_clue_save.json"
const BACKUP_PATH := "user://last_clue_save.bak"
const TEMP_PATH := "user://last_clue_save.tmp"
const HASH_SALT := "THE_LAST_CLUE_VELANUR_V1"

var difficulty: String = "normal"
var current_level: int = 1
var reputation: int = 50
var campaign_started: bool = false

# { case_id: { "stars": int, "best_score": int, "first_cleared": bool, "attempts": int } }
var completed_cases: Dictionary = {}
# { case_id: int }
var case_failure_counts: Dictionary = {}

# Reserved customization fields for Phases 8-9 (never populated/rebuilt later).
var owned_outfits: Array[String] = ["default_uniform"]
var equipped_outfit: String = "default_uniform"

# Phase 8 progression: complaint flow, one-time tutorials, and cinematics seen tracking.
var complaint_stage: String = "none" # "none" | "pending_arrival" | "arrived_at_desk" | "complaint_taken" | "registered"
var pending_complaint_case_id: String = ""
var tutorials_seen: Dictionary = {}
var tutorials_skipped: bool = false
var seen_cinematics: Dictionary = {}

# Cached player position/yaw for smooth mid-case town resume.
var saved_player_pos: Array = []
var saved_player_yaw: float = 0.0


func _ready() -> void:
	var rep_cfg: Dictionary = BalanceConfig.get_reputation_cfg()
	reputation = int(rep_cfg.get("starting_reputation", 50))
	equipped_outfit = "default_uniform"


func _notification(what: int) -> void:
	if not campaign_started:
		return
	if what == NOTIFICATION_WM_CLOSE_REQUEST \
			or what == NOTIFICATION_APPLICATION_PAUSED \
			or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		save_game("lifecycle_autosave")


func save_exists() -> bool:
	return FileAccess.file_exists(SAVE_PATH) or FileAccess.file_exists(BACKUP_PATH)


func get_user_data_dir_human() -> String:
	return OS.get_user_data_dir()


func can_change_difficulty() -> bool:
	return CaseState.active_case_id.is_empty() or CaseState.case_solved


func set_difficulty(new_diff: String, force: bool = false) -> bool:
	if not (new_diff in BalanceConfig.get_difficulty_ids()):
		return false
	if not force and not can_change_difficulty():
		return false
	difficulty = new_diff
	difficulty_changed.emit(difficulty)
	save_state_changed.emit()
	return true


func adjust_reputation(delta: int) -> int:
	var rep_cfg: Dictionary = BalanceConfig.get_reputation_cfg()
	var min_rep: int = int(rep_cfg.get("min_reputation", 0))
	var old_rep: int = reputation
	reputation = maxi(min_rep, reputation + delta)
	var actual_delta: int = reputation - old_rep
	reputation_changed.emit(reputation, actual_delta)
	return actual_delta


func is_case_completed(case_id: String) -> bool:
	if not completed_cases.has(case_id):
		return false
	var rec: Dictionary = completed_cases[case_id]
	return bool(rec.get("first_cleared", false))


func record_case_completion(case_id: String, stars: int, score: int) -> void:
	var prev: Dictionary = completed_cases.get(case_id, {})
	var best_stars: int = maxi(int(prev.get("stars", 0)), stars)
	var best_score: int = maxi(int(prev.get("best_score", 0)), score)
	var attempts: int = int(prev.get("attempts", 0)) + 1
	completed_cases[case_id] = {
		"stars": best_stars,
		"best_score": best_score,
		"first_cleared": true,
		"attempts": attempts,
	}
	save_state_changed.emit()


func get_case_failure_count(case_id: String) -> int:
	return int(case_failure_counts.get(case_id, 0))


func increment_case_failure(case_id: String) -> int:
	var count: int = get_case_failure_count(case_id) + 1
	case_failure_counts[case_id] = count
	save_state_changed.emit()
	return count


func capture_player_transform() -> void:
	var player: Node = get_tree().get_first_node_in_group("player")
	if player and player is Node3D:
		var p3: Vector3 = (player as Node3D).global_position
		saved_player_pos = [p3.x, p3.y, p3.z]
		saved_player_yaw = (player as Node3D).rotation.y


func restore_player_transform() -> void:
	if saved_player_pos.size() < 3:
		return
	var player: Node = get_tree().get_first_node_in_group("player")
	if player and player is CharacterBody3D:
		(player as CharacterBody3D).global_position = Vector3(
			float(saved_player_pos[0]),
			float(saved_player_pos[1]),
			float(saved_player_pos[2])
		)
		(player as CharacterBody3D).rotation.y = saved_player_yaw


func build_payload() -> Dictionary:
	capture_player_transform()
	return {
		"schema_version": SAVE_SCHEMA_VERSION,
		"campaign_started": campaign_started,
		"difficulty": difficulty,
		"current_level": current_level,
		"reputation": reputation,
		"locale": LocalizationManager.current_locale,
		"completed_cases": completed_cases.duplicate(true),
		"case_failure_counts": case_failure_counts.duplicate(true),
		"economy": CoinManager.serialize(),
		"customization": {
			"owned_outfits": owned_outfits.duplicate(),
			"equipped_outfit": equipped_outfit,
		},
		"phase8_state": {
			"complaint_stage": complaint_stage,
			"pending_complaint_case_id": pending_complaint_case_id,
			"tutorials_seen": tutorials_seen.duplicate(true),
			"tutorials_skipped": tutorials_skipped,
			"seen_cinematics": seen_cinematics.duplicate(true),
		},
		"player_transform": {
			"pos": saved_player_pos.duplicate(),
			"yaw": saved_player_yaw,
		},
		"time_state": TimeManager.serialize() if TimeManager else {},
		"world_and_case": SaveHooks.export_all_state(),
	}


func save_game(_reason: String = "manual", simulate_crash_mid_write: bool = false) -> bool:
	campaign_started = true
	var payload: Dictionary = build_payload()
	var payload_str: String = JSON.stringify(payload)
	var wrapper: Dictionary = {
		"schema_version": SAVE_SCHEMA_VERSION,
		"integrity_hash": _compute_sha256(payload_str),
		"payload": payload,
	}

	var ok: bool = _write_atomic(wrapper, simulate_crash_mid_write)
	if ok:
		save_state_changed.emit()
	return ok


func load_game() -> Dictionary:
	var primary_res: Dictionary = _try_read_verified_file(SAVE_PATH)
	if bool(primary_res.get("ok", false)):
		_apply_payload_safely(primary_res["payload"])
		save_state_changed.emit()
		return {"ok": true, "used_backup": false, "corrupted": false, "message_key": "SAVE_LOADED_OK"}

	var primary_existed: bool = FileAccess.file_exists(SAVE_PATH)
	var backup_res: Dictionary = _try_read_verified_file(BACKUP_PATH)
	if bool(backup_res.get("ok", false)):
		_apply_payload_safely(backup_res["payload"])
		# Heal main save from valid backup.
		save_game("heal_from_backup")
		save_notice.emit("SAVE_RECOVERED_BACKUP", true)
		return {"ok": true, "used_backup": true, "corrupted": primary_existed, "message_key": "SAVE_RECOVERED_BACKUP"}

	if primary_existed or FileAccess.file_exists(BACKUP_PATH):
		save_notice.emit("SAVE_CORRUPTED_ERROR", true)
		return {"ok": false, "used_backup": false, "corrupted": true, "message_key": "SAVE_CORRUPTED_ERROR"}

	return {"ok": false, "used_backup": false, "corrupted": false, "message_key": "SAVE_NONE_FOUND"}


func start_new_game(chosen_difficulty: String, reset_currency: bool = true) -> bool:
	CaseLoader.unload_case()
	difficulty = chosen_difficulty if (chosen_difficulty in BalanceConfig.get_difficulty_ids()) else "normal"
	current_level = 1
	var rep_cfg: Dictionary = BalanceConfig.get_reputation_cfg()
	reputation = int(rep_cfg.get("starting_reputation", 50))
	completed_cases.clear()
	case_failure_counts.clear()
	owned_outfits = ["default_uniform"]
	equipped_outfit = "default_uniform"
	saved_player_pos.clear()
	saved_player_yaw = 0.0
	campaign_started = true

	if reset_currency:
		CoinManager.reset_economy()

	CaseRegistry.load_registry()
	LocationManager.import_state({})
	VehicleManager.set_unlocked("motorcycle", true)
	VehicleManager.set_unlocked("car", false)
	DialogueManager.import_state({"active_case_id": "", "flags": {}, "asked_once": {}})
	if TimeManager:
		TimeManager.day_count = 1
		TimeManager.reset_to_case_morning()

	var first_slot: Dictionary = CaseRegistry.get_slot_by_level(1)
	var first_case_id: String = str(first_slot.get("case_id", ""))
	if first_case_id == "case_001":
		pending_complaint_case_id = "case_001"
		complaint_stage = "pending_arrival"
		complaint_stage_changed.emit(complaint_stage, pending_complaint_case_id)
	elif not first_case_id.is_empty():
		complaint_stage = "registered"
		pending_complaint_case_id = ""
		CaseLoader.load_case(first_case_id)

	outfit_changed.emit(equipped_outfit)
	difficulty_changed.emit(difficulty)
	reputation_changed.emit(reputation, 0)
	outfit_changed.emit(equipped_outfit)
	complaint_stage_changed.emit(complaint_stage, pending_complaint_case_id)
	save_game("new_game")
	return true


func set_complaint_stage(new_stage: String, case_id: String = "") -> void:
	complaint_stage = new_stage
	if not case_id.is_empty():
		pending_complaint_case_id = case_id
	elif new_stage == "none" or new_stage == "registered":
		pending_complaint_case_id = ""
	complaint_stage_changed.emit(complaint_stage, pending_complaint_case_id)
	save_state_changed.emit()


func mark_tutorial_seen(tut_id: String) -> void:
	if not tut_id.is_empty():
		tutorials_seen[tut_id] = true


func has_seen_tutorial(tut_id: String) -> bool:
	return tutorials_skipped or bool(tutorials_seen.get(tut_id, false))


func mark_cinematic_seen(seq_id: String) -> void:
	if not seq_id.is_empty():
		seen_cinematics[seq_id] = true


func has_seen_cinematic(seq_id: String) -> bool:
	return bool(seen_cinematics.get(seq_id, false))


func grant_outfit(outfit_id: String) -> bool:
	if outfit_id.is_empty():
		return false
	if not owned_outfits.has(outfit_id):
		owned_outfits.append(outfit_id)
		save_state_changed.emit()
		return true
	return false


func equip_outfit(outfit_id: String) -> bool:
	if not owned_outfits.has(outfit_id):
		return false
	equipped_outfit = outfit_id
	outfit_changed.emit(equipped_outfit)
	save_state_changed.emit()
	return true


func delete_save_files() -> void:
	for path in [SAVE_PATH, BACKUP_PATH, TEMP_PATH]:
		if FileAccess.file_exists(path):
			var abs_p: String = ProjectSettings.globalize_path(path)
			DirAccess.remove_absolute(abs_p)
	campaign_started = false
	completed_cases.clear()
	case_failure_counts.clear()
	CoinManager.reset_economy()
	CaseLoader.unload_case()
	CaseRegistry.load_registry()
	save_state_changed.emit()


## Developer crash-recovery simulation test (debug builds only).
## 1. Ensures valid primary save & backup exist.
## 2. Attempts an interrupted write that leaves .tmp unfinished and corrupts primary, then verifies load_game() recovers from .bak.
func dev_run_crash_recovery_test() -> Dictionary:
	if not OS.is_debug_build():
		return {"ok": false, "detail": "Debug builds only."}

	var balance_before: int = CoinManager.balance
	var ok_first: bool = save_game("pre_crash_backup_seed")
	# Write a second valid save so BACKUP_PATH gets the previous valid snapshot.
	var ok_second: bool = save_game("pre_crash_primary")
	if not ok_first or not ok_second:
		return {"ok": false, "detail": "Failed to create baseline save and backup."}

	# Step A: simulate crash while writing TEMP_PATH (interrupted before atomic replace).
	save_game("simulated_crash", true)
	# Step B: simulate corrupt primary save_data.json while .bak remains intact.
	var corrupt_file: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if corrupt_file:
		corrupt_file.store_string("{CORRUPTED_SAVE_SIMULATION")
		corrupt_file.flush()
		corrupt_file.close()

	var recovery: Dictionary = load_game()
	var recovered_ok: bool = bool(recovery.get("ok", false)) and bool(recovery.get("used_backup", false))
	return {
		"ok": recovered_ok,
		"used_backup": bool(recovery.get("used_backup", false)),
		"balance_preserved": CoinManager.balance == balance_before,
		"message_key": str(recovery.get("message_key", "")),
	}


func _write_atomic(wrapper: Dictionary, simulate_crash_after_temp: bool) -> bool:
	var text: String = JSON.stringify(wrapper, "  ")
	var f: FileAccess = FileAccess.open(TEMP_PATH, FileAccess.WRITE)
	if f == null:
		push_error("SaveManager: Could not open temp save path %s" % TEMP_PATH)
		return false
	f.store_string(text)
	f.flush()
	f.close()

	if not FileAccess.file_exists(TEMP_PATH):
		return false

	# Developer crash-test hook: stop right after writing .tmp before touching real or backup save.
	if simulate_crash_after_temp:
		return false

	var abs_save: String = ProjectSettings.globalize_path(SAVE_PATH)
	var abs_bak: String = ProjectSettings.globalize_path(BACKUP_PATH)
	var abs_tmp: String = ProjectSettings.globalize_path(TEMP_PATH)

	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.copy_absolute(abs_save, abs_bak)

	var err: int = DirAccess.rename_absolute(abs_tmp, abs_save)
	if err != OK:
		# Windows fallback if target exists on strict FS: copy then remove tmp.
		err = DirAccess.copy_absolute(abs_tmp, abs_save)
		DirAccess.remove_absolute(abs_tmp)
		if err != OK:
			push_error("SaveManager: Atomic replace failed with code %d" % err)
			return false
	return true


func _try_read_verified_file(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {"ok": false}
	var raw: String = FileAccess.get_file_as_string(path)
	var parsed = JSON.parse_string(raw)
	if typeof(parsed) != TYPE_DICTIONARY:
		return {"ok": false}

	var wrapper: Dictionary = parsed
	if not wrapper.has("payload") or typeof(wrapper["payload"]) != TYPE_DICTIONARY:
		return {"ok": false}

	var payload: Dictionary = wrapper["payload"]
	var expected_hash: String = _compute_sha256(JSON.stringify(payload))
	var stored_hash: String = str(wrapper.get("integrity_hash", ""))
	if stored_hash.is_empty() or stored_hash != expected_hash:
		push_warning("SaveManager: Integrity check failed for %s" % path)
		return {"ok": false}

	return {"ok": true, "payload": payload}


func _apply_payload_safely(payload: Dictionary) -> void:
	campaign_started = bool(payload.get("campaign_started", true))
	var saved_diff: String = str(payload.get("difficulty", "normal"))
	difficulty = saved_diff if (saved_diff in BalanceConfig.get_difficulty_ids()) else "normal"
	current_level = maxi(1, int(payload.get("current_level", 1)))

	var rep_cfg: Dictionary = BalanceConfig.get_reputation_cfg()
	reputation = maxi(int(rep_cfg.get("min_reputation", 0)), int(payload.get("reputation", rep_cfg.get("starting_reputation", 50))))

	var saved_locale: String = str(payload.get("locale", "en"))
	if saved_locale in LocalizationManager.SUPPORTED_LOCALES:
		LocalizationManager.apply_language(saved_locale, true)

	completed_cases = (payload.get("completed_cases", {}) as Dictionary).duplicate(true) if typeof(payload.get("completed_cases", {})) == TYPE_DICTIONARY else {}
	case_failure_counts = (payload.get("case_failure_counts", {}) as Dictionary).duplicate(true) if typeof(payload.get("case_failure_counts", {})) == TYPE_DICTIONARY else {}

	if payload.has("economy") and typeof(payload["economy"]) == TYPE_DICTIONARY:
		CoinManager.restore(payload["economy"])

	var custom: Dictionary = payload.get("customization", {}) if typeof(payload.get("customization", {})) == TYPE_DICTIONARY else {}
	owned_outfits.clear()
	for o in custom.get("owned_outfits", ["default_uniform"]):
		owned_outfits.append(str(o))
	if owned_outfits.is_empty():
		owned_outfits.append("default_uniform")
	equipped_outfit = str(custom.get("equipped_outfit", "default_uniform"))
	if not owned_outfits.has(equipped_outfit):
		equipped_outfit = "default_uniform"

	var p8: Dictionary = payload.get("phase8_state", {}) if typeof(payload.get("phase8_state", {})) == TYPE_DICTIONARY else {}
	complaint_stage = str(p8.get("complaint_stage", "none"))
	pending_complaint_case_id = str(p8.get("pending_complaint_case_id", ""))
	tutorials_seen = (p8.get("tutorials_seen", {}) as Dictionary).duplicate(true) if typeof(p8.get("tutorials_seen", {})) == TYPE_DICTIONARY else {}
	tutorials_skipped = bool(p8.get("tutorials_skipped", false))
	seen_cinematics = (p8.get("seen_cinematics", {}) as Dictionary).duplicate(true) if typeof(p8.get("seen_cinematics", {})) == TYPE_DICTIONARY else {}

	var p_trans: Dictionary = payload.get("player_transform", {}) if typeof(payload.get("player_transform", {})) == TYPE_DICTIONARY else {}
	saved_player_pos = (p_trans.get("pos", []) as Array).duplicate() if typeof(p_trans.get("pos", [])) == TYPE_ARRAY else []
	saved_player_yaw = float(p_trans.get("yaw", 0.0))

	var wac: Dictionary = payload.get("world_and_case", {}) if typeof(payload.get("world_and_case", {})) == TYPE_DICTIONARY else {}
	var cs_block: Dictionary = wac.get("case_state", {}) if typeof(wac.get("case_state", {})) == TYPE_DICTIONARY else {}
	var saved_case_id: String = str(cs_block.get("active_case_id", ""))

	# Restore registry statuses first so CaseLoader recognizes the saved slot cleanly.
	if wac.has("case_registry") and typeof(wac["case_registry"]) == TYPE_DICTIONARY:
		CaseRegistry.restore(wac["case_registry"])

	if not saved_case_id.is_empty():
		CaseLoader.load_case(saved_case_id)
	else:
		CaseLoader.unload_case()

	SaveHooks.import_all_state(wac)
	restore_player_transform()
	if TimeManager and payload.has("time_state") and typeof(payload["time_state"]) == TYPE_DICTIONARY:
		TimeManager.restore(payload["time_state"])
	elif TimeManager:
		# Safely migrate v1 saves without resetting anything else.
		TimeManager.day_count = 1
		TimeManager.reset_to_case_morning()

	difficulty_changed.emit(difficulty)
	reputation_changed.emit(reputation, 0)
	outfit_changed.emit(equipped_outfit)
	complaint_stage_changed.emit(complaint_stage, pending_complaint_case_id)


func _compute_sha256(payload_json: String) -> String:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update((HASH_SALT + "::" + payload_json).to_utf8_buffer())
	return ctx.finish().hex_encode()
