extends Node
## Autoload tracking runtime state for the currently active case.
## Emits signals so Notebook, CCTV, and UI phases can react without coupling.
## IMPORTANT: Holds only player-discovered data; never reads solution.json.

signal case_loaded(case_id: String)
signal case_unloaded(case_id: String)
signal clue_found(clue_id: String)
signal flag_set(flag_name: String, value: bool)
signal statement_heard(statement_id: String)
signal location_visited(location_id: String)
signal investigation_progress_changed(percent: float)

signal suspect_met(npc_id: String)
signal cctv_bookmarked(bookmark_id: String)
signal connections_changed()
signal timeline_changed()
signal contradiction_detected(contradiction: Dictionary)
signal text_size_changed(is_large: bool)
signal accusations_changed(remaining: int, max_allowed: int)
signal hints_changed(used: int, max_allowed: int)
signal case_failed_triggered(reason_key: String)
signal case_solved_triggered(result_summary: Dictionary)
signal state_restored()

var active_case_id: String = ""
var active_case_folder: String = ""
var active_case_data: Dictionary = {}

var discovered_clues: Array[String] = []
var heard_statements: Array[String] = []
var flags: Dictionary = {}
var visited_locations: Array[String] = []
var questions_asked: Array[String] = []
var evidence_presented: Dictionary = {} # npc_id -> Array[String]
var accusation_attempts: int = 0
var elapsed_seconds: float = 0.0

# Phase 6 player investigation state
var met_suspects: Array[String] = []
var heard_statement_records: Array[Dictionary] = [] # {id, npc_id, speaker_key, text_key, time_str}
var bookmarked_cctv_entries: Array[Dictionary] = [] # {id, camera_id, camera_name_key, time_str, observation_key, quality, clue_id}
var saved_connections: Array[Dictionary] = [] # {id, item_ids, note_text, status, note_key}
var timeline_entries: Array[Dictionary] = [] # {id, time_str, label_key, custom_text, source}
var alerted_contradictions: Array[String] = []
var notebook_large_text: bool = false

# Phase 7 accusation, difficulty limit, and hint tracking
var wrong_accusation_count: int = 0
var remaining_accusations: int = 3
var max_accusations: int = 3
var hints_used: int = 0
var revealed_hint_keys: Array[String] = []
var case_failed: bool = false
var case_solved: bool = false
var retry_count: int = 0

## Optional Phase 7 extension hook: func(case_data: Dictionary, case_state: Node) -> String
var hint_provider: Callable = Callable()

var _is_tracking_time: bool = false


func _ready() -> void:
	DialogueManager.flag_changed.connect(_on_dialogue_flag_changed)
	DialogueManager.statement_triggered.connect(hear_statement)
	DialogueManager.question_asked_recorded.connect(record_question_asked)
	DialogueManager.evidence_presented_recorded.connect(record_evidence_presented)
	DialogueManager.dialogue_statement_recorded.connect(_on_dialogue_statement_recorded)


func _process(delta: float) -> void:
	if _is_tracking_time and not active_case_id.is_empty():
		elapsed_seconds += delta


func start_case(case_id: String, case_folder: String, case_data: Dictionary) -> void:
	active_case_id = case_id
	active_case_folder = case_folder
	active_case_data = case_data.duplicate(true)

	discovered_clues.clear()
	heard_statements.clear()
	flags.clear()
	visited_locations.clear()
	questions_asked.clear()
	evidence_presented.clear()
	accusation_attempts = 0
	elapsed_seconds = 0.0

	met_suspects.clear()
	heard_statement_records.clear()
	bookmarked_cctv_entries.clear()
	saved_connections.clear()
	timeline_entries.clear()
	alerted_contradictions.clear()

	wrong_accusation_count = 0
	var diff_id: String = _get_active_difficulty_id()
	var diff_cfg: Dictionary = BalanceConfig.get_difficulty_config(diff_id)
	max_accusations = maxi(0, int(diff_cfg.get("max_accusations", 3)))
	remaining_accusations = max_accusations
	hints_used = 0
	revealed_hint_keys.clear()
	case_failed = false
	case_solved = false
	retry_count = 0

	_is_tracking_time = true

	var initial_flags: Array = case_data.get("initial_flags", [])
	for f in initial_flags:
		set_flag(str(f), true)

	_seed_initial_timeline_entries()
	_refresh_unlocked_timeline_entries(false)

	case_loaded.emit(active_case_id)
	investigation_progress_changed.emit(get_completeness_percent())
	accusations_changed.emit(remaining_accusations, max_accusations)
	hints_changed.emit(hints_used, get_hint_limit())
	_check_new_contradictions()


func clear_case() -> void:
	var old_id: String = active_case_id
	_is_tracking_time = false
	active_case_id = ""
	active_case_folder = ""
	active_case_data = {}

	discovered_clues.clear()
	heard_statements.clear()
	flags.clear()
	visited_locations.clear()
	questions_asked.clear()
	evidence_presented.clear()
	accusation_attempts = 0
	elapsed_seconds = 0.0

	met_suspects.clear()
	heard_statement_records.clear()
	bookmarked_cctv_entries.clear()
	saved_connections.clear()
	timeline_entries.clear()
	alerted_contradictions.clear()
	wrong_accusation_count = 0
	remaining_accusations = 3
	max_accusations = 3
	hints_used = 0
	revealed_hint_keys.clear()
	case_failed = false
	case_solved = false
	retry_count = 0

	if not old_id.is_empty():
		case_unloaded.emit(old_id)


func discover_clue(clue_id: String) -> bool:
	if active_case_id.is_empty() or clue_id.is_empty():
		return false
	if discovered_clues.has(clue_id):
		return false

	discovered_clues.append(clue_id)
	clue_found.emit(clue_id)

	# Automatically set the clue's associated flag if defined in case_data.
	for clue in active_case_data.get("evidence", []):
		if typeof(clue) == TYPE_DICTIONARY and str(clue.get("id", "")) == clue_id:
			var flag_name: String = str(clue.get("sets_flag", ""))
			if not flag_name.is_empty():
				set_flag(flag_name, true)
			break

	_refresh_unlocked_timeline_entries(true)
	investigation_progress_changed.emit(get_completeness_percent())
	_check_new_contradictions()
	return true


func has_clue(clue_id: String) -> bool:
	return discovered_clues.has(clue_id)


func get_clue_data(clue_id: String) -> Dictionary:
	for clue in active_case_data.get("evidence", []):
		if typeof(clue) == TYPE_DICTIONARY and str(clue.get("id", "")) == clue_id:
			return clue
	return {}


func hear_statement(statement_id: String) -> bool:
	if active_case_id.is_empty() or statement_id.is_empty():
		return false
	if heard_statements.has(statement_id):
		return false
	heard_statements.append(statement_id)
	statement_heard.emit(statement_id)
	_check_new_contradictions()
	return true


func has_statement(statement_id: String) -> bool:
	return heard_statements.has(statement_id)


func set_flag(flag_name: String, value: bool) -> void:
	if flag_name.is_empty():
		return
	if bool(flags.get(flag_name, false)) == value:
		return
	flags[flag_name] = value
	DialogueManager.set_flag(flag_name, value)
	flag_set.emit(flag_name, value)
	if value:
		_auto_discover_statement_clues_for_flag(flag_name)
	_refresh_unlocked_timeline_entries(true)
	_check_new_contradictions()


func _auto_discover_statement_clues_for_flag(flag_name: String) -> void:
	for clue in active_case_data.get("evidence", []):
		if typeof(clue) != TYPE_DICTIONARY:
			continue
		var method: String = str(clue.get("discovery_method", ""))
		if method in ["npc_statement", "dialogue_reward"] and str(clue.get("sets_flag", "")) == flag_name:
			discover_clue(str(clue.get("id", "")))


func has_flag(flag_name: String) -> bool:
	if flag_name.is_empty():
		return true
	return bool(flags.get(flag_name, false))


func visit_location(location_id: String) -> void:
	if active_case_id.is_empty() or location_id.is_empty():
		return
	if not visited_locations.has(location_id):
		visited_locations.append(location_id)
		location_visited.emit(location_id)


func record_question_asked(npc_id: String, question_id: String) -> void:
	var key: String = "%s::%s" % [npc_id, question_id]
	if not questions_asked.has(key):
		questions_asked.append(key)


func record_evidence_presented(npc_id: String, evidence_id: String) -> void:
	if not evidence_presented.has(npc_id):
		evidence_presented[npc_id] = []
	var arr: Array = evidence_presented[npc_id]
	if not arr.has(evidence_id):
		arr.append(evidence_id)


func record_accusation_attempt() -> void:
	accusation_attempts += 1


func meet_suspect(npc_id: String) -> void:
	if active_case_id.is_empty() or npc_id.is_empty():
		return
	# Record only characters defined in the active case's suspects or witnesses list.
	var known_in_case: bool = false
	for s in active_case_data.get("suspects", []):
		if typeof(s) == TYPE_DICTIONARY and str(s.get("id", "")) == npc_id:
			known_in_case = true
			break
	if not known_in_case:
		for w in active_case_data.get("witnesses", []):
			if typeof(w) == TYPE_DICTIONARY and str(w.get("id", "")) == npc_id:
				known_in_case = true
				break
	if not known_in_case:
		return
	if not met_suspects.has(npc_id):
		met_suspects.append(npc_id)
		suspect_met.emit(npc_id)


func get_met_suspect_profiles() -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	for s in active_case_data.get("suspects", []):
		if typeof(s) == TYPE_DICTIONARY and met_suspects.has(str(s.get("id", ""))):
			var copy_s: Dictionary = s.duplicate(true)
			copy_s["profile_role"] = "suspect"
			list.append(copy_s)
	for w in active_case_data.get("witnesses", []):
		if typeof(w) == TYPE_DICTIONARY and met_suspects.has(str(w.get("id", ""))):
			var copy_w: Dictionary = w.duplicate(true)
			copy_w["profile_role"] = "witness"
			list.append(copy_w)
	return list


func is_cctv_entry_bookmarked(entry_id: String) -> bool:
	for b in bookmarked_cctv_entries:
		if str(b.get("id", "")) == entry_id:
			return true
	return false


func bookmark_cctv_entry(cam_data: Dictionary, entry_data: Dictionary) -> String:
	if active_case_id.is_empty():
		return ""
	var entry_id: String = str(entry_data.get("id", ""))
	if entry_id.is_empty():
		return ""
	var clue_id: String = str(entry_data.get("bookmark_clue_id", ""))
	if not is_cctv_entry_bookmarked(entry_id):
		bookmarked_cctv_entries.append({
			"id": entry_id,
			"camera_id": str(cam_data.get("id", "")),
			"camera_name_key": str(cam_data.get("name_key", "")),
			"time_str": str(entry_data.get("time", "")),
			"observation_key": str(entry_data.get("observation_key", "")),
			"quality": str(entry_data.get("quality", cam_data.get("quality", "useful"))),
			"clue_id": clue_id,
		})
		cctv_bookmarked.emit(entry_id)

	var opt_flag: String = str(entry_data.get("sets_flag", ""))
	if not opt_flag.is_empty():
		set_flag(opt_flag, true)

	if not clue_id.is_empty():
		discover_clue(clue_id)
		return clue_id
	return entry_id


func get_collected_evidence_items() -> Array[Dictionary]:
	var items: Array[Dictionary] = []
	var added_ids: Array[String] = []

	for cid in discovered_clues:
		var clue: Dictionary = get_clue_data(cid)
		if clue.is_empty():
			continue
		var ev_title_key: String = str(clue.get("name_key", clue.get("title_key", cid)))
		var ev_type: String = str(clue.get("type", clue.get("category", "document")))
		var ev_loc: String = str(clue.get("discovery_location_id", clue.get("location_id", "")))
		items.append({
			"id": cid,
			"title_key": ev_title_key,
			"category": ev_type,
			"location_key": ev_loc,
			"description_key": str(clue.get("description_key", ev_title_key)),
			"is_cctv": ev_type == "cctv",
			"discovery_method": str(clue.get("discovery_method", "crime_scene_inspect")),
			"raw": clue,
		})
		added_ids.append(cid)

	for bm in bookmarked_cctv_entries:
		var linked_cid: String = str(bm.get("clue_id", ""))
		if not linked_cid.is_empty() and added_ids.has(linked_cid):
			continue
		var bm_id: String = "cctv_%s" % str(bm.get("id", ""))
		if added_ids.has(bm_id):
			continue
		items.append({
			"id": bm_id,
			"title_key": str(bm.get("camera_name_key", "CCTV_BOOKMARK_DEFAULT")),
			"category": "cctv",
			"location_key": str(bm.get("camera_name_key", "")),
			"description_key": str(bm.get("observation_key", "")),
			"is_cctv": true,
			"cctv_time": str(bm.get("time_str", "")),
			"cctv_quality": str(bm.get("quality", "useful")),
			"raw": bm,
		})
		added_ids.append(bm_id)

	return items


func add_or_update_connection(conn_id: String, item_ids: Array[String], note_text: String) -> Dictionary:
	var evaluation: Dictionary = InvestigationLogic.check_evidence_connection(active_case_data, item_ids)
	var final_id: String = conn_id
	if final_id.is_empty():
		final_id = "player_conn_%d_%d" % [Time.get_ticks_msec(), saved_connections.size() + 1]

	var record: Dictionary = {
		"id": final_id,
		"item_ids": item_ids.duplicate(),
		"note_text": note_text.strip_edges(),
		"status": str(evaluation.get("status", "invalid")),
		"note_key": str(evaluation.get("note_key", "LOGIC_LINK_INVALID")),
	}

	var replaced: bool = false
	for i in range(saved_connections.size()):
		if str(saved_connections[i].get("id", "")) == final_id:
			saved_connections[i] = record
			replaced = true
			break
	if not replaced:
		saved_connections.append(record)

	connections_changed.emit()
	return record


func remove_connection(conn_id: String) -> void:
	for i in range(saved_connections.size() - 1, -1, -1):
		if str(saved_connections[i].get("id", "")) == conn_id:
			saved_connections.remove_at(i)
			connections_changed.emit()
			return


func add_timeline_fact(label_key: String, custom_text: String, time_str: String) -> void:
	if active_case_id.is_empty():
		return
	var entry_id: String = "custom_tl_%d_%d" % [Time.get_ticks_msec(), timeline_entries.size() + 1]
	timeline_entries.append({
		"id": entry_id,
		"time_str": time_str.strip_edges(),
		"label_key": label_key,
		"custom_text": custom_text.strip_edges(),
		"source": "player",
	})
	timeline_changed.emit()


func move_timeline_entry(index: int, delta: int) -> void:
	var target: int = index + delta
	if index < 0 or index >= timeline_entries.size():
		return
	if target < 0 or target >= timeline_entries.size():
		return
	var item: Dictionary = timeline_entries[index]
	timeline_entries.remove_at(index)
	timeline_entries.insert(target, item)
	timeline_changed.emit()


func get_timeline_evaluations() -> Array[Dictionary]:
	return InvestigationLogic.evaluate_timeline_order(active_case_data, timeline_entries, discovered_clues, flags)


func get_detectable_contradictions() -> Array[Dictionary]:
	if active_case_data.is_empty():
		return []
	return InvestigationLogic.get_detectable_contradictions(active_case_data, discovered_clues, heard_statements, flags)


func set_notebook_large_text(is_large: bool) -> void:
	if notebook_large_text == is_large:
		return
	notebook_large_text = is_large
	text_size_changed.emit(notebook_large_text)


func get_phase7_hint_hook() -> String:
	if hint_provider.is_valid():
		return str(hint_provider.call(active_case_data, self))
	if revealed_hint_keys.is_empty():
		return ""
	var lines: Array[String] = []
	for i in range(revealed_hint_keys.size()):
		lines.append("%d. %s" % [i + 1, tr(revealed_hint_keys[i])])
	return "\n".join(lines)


func _get_active_difficulty_id() -> String:
	var sm: Node = get_node_or_null("/root/SaveManager")
	if sm:
		return str(sm.get("difficulty"))
	return "normal"


func get_hint_limit() -> int:
	var diff_cfg: Dictionary = BalanceConfig.get_difficulty_config(_get_active_difficulty_id())
	return maxi(0, int(diff_cfg.get("hint_limit", 1)))


func get_hints_remaining() -> int:
	return maxi(0, get_hint_limit() - hints_used)


func request_next_hint() -> Dictionary:
	if active_case_id.is_empty():
		return {"ok": false, "reason": "no_case", "message_key": "NB_NO_ACTIVE_CASE"}
	var limit: int = get_hint_limit()
	if limit <= 0:
		return {"ok": false, "reason": "disabled", "message_key": "HINT_DISABLED_DIFFICULTY"}
	if hints_used >= limit:
		return {"ok": false, "reason": "limit_reached", "message_key": "HINT_NONE_LEFT"}

	var case_hints: Array = active_case_data.get("hints", [])
	var next_key: String = ""
	for raw_k in case_hints:
		var k_str: String = str(raw_k)
		if not k_str.is_empty() and not revealed_hint_keys.has(k_str):
			next_key = k_str
			break

	if next_key.is_empty():
		return {"ok": false, "reason": "exhausted", "message_key": "HINT_ALL_SHOWN"}

	revealed_hint_keys.append(next_key)
	hints_used += 1
	hints_changed.emit(hints_used, limit)
	return {"ok": true, "hint_key": next_key, "remaining": limit - hints_used}


func consume_wrong_accusation() -> bool:
	wrong_accusation_count += 1
	if max_accusations > 0:
		remaining_accusations = maxi(0, remaining_accusations - 1)
	accusations_changed.emit(remaining_accusations, max_accusations)
	if max_accusations > 0 and remaining_accusations <= 0:
		case_failed = true
		case_failed_triggered.emit("FAIL_OUT_OF_ACCUSATIONS")
		return true
	return false


func grant_retry_accusations(bonus_count: int) -> void:
	retry_count += 1
	case_failed = false
	if max_accusations > 0:
		remaining_accusations = maxi(1, remaining_accusations + bonus_count)
	accusations_changed.emit(remaining_accusations, max_accusations)


func mark_case_solved(summary: Dictionary) -> void:
	case_solved = true
	_is_tracking_time = false
	case_solved_triggered.emit(summary)


func get_completeness_percent() -> float:
	if active_case_data.is_empty():
		return 0.0
	return InvestigationLogic.get_completeness_percent(active_case_data, discovered_clues)


func _seed_initial_timeline_entries() -> void:
	var victim: Dictionary = active_case_data.get("victim", {})
	var tod: String = str(victim.get("estimated_time_of_death", ""))
	if not tod.is_empty():
		timeline_entries.append({
			"id": "victim_tod",
			"time_str": tod,
			"label_key": "NB_TIMELINE_EST_TOD",
			"custom_text": "",
			"source": "case",
		})


func _refresh_unlocked_timeline_entries(emit_change: bool) -> void:
	var changed: bool = false
	var tl_list: Array = active_case_data.get("timeline_events", active_case_data.get("timeline", []))
	for ev in tl_list:
		if typeof(ev) != TYPE_DICTIONARY:
			continue
		var ev_id: String = str(ev.get("id", ""))
		if ev_id.is_empty():
			continue
		var already: bool = false
		for existing in timeline_entries:
			if str(existing.get("id", "")) == ev_id:
				already = true
				break
		if already:
			continue
		var req_clue: String = str(ev.get("required_clue", ""))
		var req_flag: String = str(ev.get("required_flag", ""))
		var supp_list: Array = ev.get("supporting_evidence", [])
		var clue_ok: bool = req_clue.is_empty() or discovered_clues.has(req_clue)
		if not supp_list.is_empty():
			clue_ok = false
			for sc in supp_list:
				if discovered_clues.has(str(sc)):
					clue_ok = true
					break
		var flag_ok: bool = req_flag.is_empty() or has_flag(req_flag)
		if clue_ok and flag_ok:
			timeline_entries.append({
				"id": ev_id,
				"time_str": str(ev.get("time", "")),
				"label_key": str(ev.get("label_key", ev.get("description_key", ev_id))),
				"custom_text": "",
				"source": "case",
			})
			changed = true
	if changed and emit_change:
		timeline_changed.emit()


func _check_new_contradictions() -> void:
	if active_case_data.is_empty():
		return
	var detected: Array[Dictionary] = get_detectable_contradictions()
	for contra in detected:
		var cid: String = str(contra.get("id", ""))
		if not cid.is_empty() and not alerted_contradictions.has(cid):
			alerted_contradictions.append(cid)
			contradiction_detected.emit(contra)


func _format_elapsed_clock() -> String:
	var total_sec: int = int(elapsed_seconds)
	var mins: int = total_sec / 60
	var secs: int = total_sec % 60
	return "%02d:%02d" % [mins, secs]


func _on_dialogue_flag_changed(flag_name: String, value: bool) -> void:
	if active_case_id.is_empty():
		return
	if bool(flags.get(flag_name, false)) != value:
		flags[flag_name] = value
		flag_set.emit(flag_name, value)
		if value:
			_auto_discover_statement_clues_for_flag(flag_name)
		_refresh_unlocked_timeline_entries(true)
		_check_new_contradictions()


func _on_dialogue_statement_recorded(npc_id: String, speaker_key: String, text_key: String) -> void:
	if active_case_id.is_empty() or text_key.is_empty():
		return
	for rec in heard_statement_records:
		if str(rec.get("npc_id", "")) == npc_id and str(rec.get("text_key", "")) == text_key:
			return
	var rec_id: String = "%s::%s" % [npc_id, text_key]
	heard_statement_records.append({
		"id": rec_id,
		"npc_id": npc_id,
		"speaker_key": speaker_key,
		"text_key": text_key,
		"time_str": _format_elapsed_clock(),
	})


func serialize() -> Dictionary:
	return {
		"active_case_id": active_case_id,
		"active_case_folder": active_case_folder,
		"discovered_clues": discovered_clues.duplicate(),
		"heard_statements": heard_statements.duplicate(),
		"flags": flags.duplicate(true),
		"visited_locations": visited_locations.duplicate(),
		"questions_asked": questions_asked.duplicate(),
		"evidence_presented": evidence_presented.duplicate(true),
		"accusation_attempts": accusation_attempts,
		"elapsed_seconds": elapsed_seconds,
		"met_suspects": met_suspects.duplicate(),
		"heard_statement_records": heard_statement_records.duplicate(true),
		"bookmarked_cctv_entries": bookmarked_cctv_entries.duplicate(true),
		"saved_connections": saved_connections.duplicate(true),
		"timeline_entries": timeline_entries.duplicate(true),
		"alerted_contradictions": alerted_contradictions.duplicate(),
		"notebook_large_text": notebook_large_text,
		"wrong_accusation_count": wrong_accusation_count,
		"remaining_accusations": remaining_accusations,
		"max_accusations": max_accusations,
		"hints_used": hints_used,
		"revealed_hint_keys": revealed_hint_keys.duplicate(),
		"case_failed": case_failed,
		"case_solved": case_solved,
		"retry_count": retry_count,
	}


func restore(data: Dictionary) -> void:
	active_case_id = str(data.get("active_case_id", ""))
	active_case_folder = str(data.get("active_case_folder", ""))

	discovered_clues.clear()
	for c in data.get("discovered_clues", []):
		discovered_clues.append(str(c))

	heard_statements.clear()
	for s in data.get("heard_statements", []):
		heard_statements.append(str(s))

	flags = (data.get("flags", {}) as Dictionary).duplicate(true)
	for f_key in flags.keys():
		DialogueManager.set_flag(str(f_key), bool(flags[f_key]))

	visited_locations.clear()
	for v in data.get("visited_locations", []):
		visited_locations.append(str(v))

	questions_asked.clear()
	for q in data.get("questions_asked", []):
		questions_asked.append(str(q))

	evidence_presented = (data.get("evidence_presented", {}) as Dictionary).duplicate(true)
	accusation_attempts = int(data.get("accusation_attempts", 0))
	elapsed_seconds = float(data.get("elapsed_seconds", 0.0))

	met_suspects.clear()
	for m in data.get("met_suspects", []):
		met_suspects.append(str(m))

	heard_statement_records.clear()
	for rec in data.get("heard_statement_records", []):
		if typeof(rec) == TYPE_DICTIONARY:
			heard_statement_records.append((rec as Dictionary).duplicate(true))

	bookmarked_cctv_entries.clear()
	for bm in data.get("bookmarked_cctv_entries", []):
		if typeof(bm) == TYPE_DICTIONARY:
			bookmarked_cctv_entries.append((bm as Dictionary).duplicate(true))

	saved_connections.clear()
	for sc in data.get("saved_connections", []):
		if typeof(sc) == TYPE_DICTIONARY:
			saved_connections.append((sc as Dictionary).duplicate(true))

	timeline_entries.clear()
	for tl in data.get("timeline_entries", []):
		if typeof(tl) == TYPE_DICTIONARY:
			timeline_entries.append((tl as Dictionary).duplicate(true))

	alerted_contradictions.clear()
	for ac in data.get("alerted_contradictions", []):
		alerted_contradictions.append(str(ac))

	notebook_large_text = bool(data.get("notebook_large_text", false))
	wrong_accusation_count = int(data.get("wrong_accusation_count", 0))
	var diff_cfg: Dictionary = BalanceConfig.get_difficulty_config(_get_active_difficulty_id())
	max_accusations = int(data.get("max_accusations", int(diff_cfg.get("max_accusations", 3))))
	remaining_accusations = int(data.get("remaining_accusations", max_accusations))
	hints_used = int(data.get("hints_used", 0))
	revealed_hint_keys.clear()
	for hk in data.get("revealed_hint_keys", []):
		revealed_hint_keys.append(str(hk))
	case_failed = bool(data.get("case_failed", false))
	case_solved = bool(data.get("case_solved", false))
	retry_count = int(data.get("retry_count", 0))
	_is_tracking_time = not active_case_id.is_empty() and not case_solved

	investigation_progress_changed.emit(get_completeness_percent())
	text_size_changed.emit(notebook_large_text)
	accusations_changed.emit(remaining_accusations, max_accusations)
	hints_changed.emit(hints_used, get_hint_limit())
	connections_changed.emit()
	timeline_changed.emit()
	state_restored.emit()
