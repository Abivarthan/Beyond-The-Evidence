class_name InvestigationLogic
extends RefCounted
## Pure rule-based logic for contradictions, evidence links, CCTV unlocks, and investigation progress.
## Never accesses solution.json and never names a killer.


static func get_detectable_contradictions(
		case_data: Dictionary,
		discovered_clues: Array[String],
		heard_statements: Array[String],
		flags: Dictionary
) -> Array[Dictionary]:
	var detected: Array[Dictionary] = []
	var rules: Array = case_data.get("contradictions", [])

	for rule in rules:
		if typeof(rule) != TYPE_DICTIONARY:
			continue

		var ok := true
		for c_id in rule.get("required_clues", []):
			if not discovered_clues.has(str(c_id)):
				ok = false
				break
		if not ok:
			continue

		for s_id in rule.get("required_statements", []):
			if not heard_statements.has(str(s_id)):
				ok = false
				break
		if not ok:
			continue

		for f_name in rule.get("required_flags", []):
			if not bool(flags.get(str(f_name), false)):
				ok = false
				break

		if ok:
			detected.append({
				"id": str(rule.get("id", "")),
				"title_key": str(rule.get("title_key", "")),
				"description_key": str(rule.get("description_key", "")),
				"claim_a_key": str(rule.get("claim_a_key", "")),
				"evidence_b_key": str(rule.get("evidence_b_key", "")),
			})

	return detected


static func check_evidence_connection(case_data: Dictionary, proposed_clue_ids: Array[String]) -> Dictionary:
	var unique_proposed: Array[String] = []
	for cid in proposed_clue_ids:
		var s := str(cid)
		if not s.is_empty() and not unique_proposed.has(s):
			unique_proposed.append(s)

	if unique_proposed.size() < 2:
		return {"status": "invalid", "connection_id": "", "note_key": "LOGIC_LINK_NEED_TWO"}

	var best_partial_id := ""
	var best_partial_note := ""
	var connections: Array = case_data.get("evidence_connections", [])

	for conn in connections:
		if typeof(conn) != TYPE_DICTIONARY:
			continue
		var conn_id := str(conn.get("id", ""))
		var target_clues: Array[String] = []
		for tc in conn.get("clue_ids", []):
			target_clues.append(str(tc))

		var match_count: int = 0
		for p in unique_proposed:
			if target_clues.has(p):
				match_count += 1

		# Exact match on all required clues of this connection (no unrelated extras).
		if match_count == target_clues.size() and unique_proposed.size() == target_clues.size():
			return {
				"status": "valid",
				"connection_id": conn_id,
				"note_key": str(conn.get("note_key", "")),
			}

		# Partial match: shares at least 2 clues with a valid link (or all proposed are subset >=2, or 1+ overlap with extra).
		if match_count >= 1 and (match_count == unique_proposed.size() or match_count >= 2 or (target_clues.size() >= 2 and match_count >= 1 and unique_proposed.size() >= 2)):
			if best_partial_id.is_empty() and (match_count >= 2 or (match_count == 1 and unique_proposed.size() == 2)):
				# Only count as partial if at least 2 overlap OR 1 matches a 2-clue link with 1 mismatch.
				best_partial_id = conn_id
				best_partial_note = "LOGIC_LINK_PARTIAL"

	if not best_partial_id.is_empty():
		return {
			"status": "partial",
			"connection_id": best_partial_id,
			"note_key": best_partial_note,
		}

	return {
		"status": "invalid",
		"connection_id": "",
		"note_key": "LOGIC_LINK_INVALID",
	}


static func get_completeness_percent(case_data: Dictionary, discovered_clues: Array[String]) -> float:
	var required_total: int = 0
	var required_found: int = 0

	for clue in case_data.get("evidence", []):
		if typeof(clue) != TYPE_DICTIONARY:
			continue
		if str(clue.get("relevance", "required")) == "required":
			required_total += 1
			if discovered_clues.has(str(clue.get("id", ""))):
				required_found += 1

	if required_total == 0:
		return 100.0
	return snappedf((float(required_found) / float(required_total)) * 100.0, 0.1)


static func get_unlocked_cctv_entries(case_data: Dictionary, flags: Dictionary) -> Array[Dictionary]:
	var unlocked: Array[Dictionary] = []
	for cam in case_data.get("cctv_cameras", []):
		if typeof(cam) != TYPE_DICTIONARY:
			continue
		var req_flag := str(cam.get("unlock_flag", ""))
		if req_flag.is_empty() or bool(flags.get(req_flag, false)):
			unlocked.append(cam)
	return unlocked


static func _parse_time_to_minutes(time_str: String) -> int:
	var trimmed: String = time_str.strip_edges()
	var parts: PackedStringArray = trimmed.split(":")
	if parts.size() != 2:
		return -1
	if not parts[0].is_valid_int() or not parts[1].is_valid_int():
		return -1
	var hour: int = int(parts[0])
	var minute: int = int(parts[1])
	if hour < 0 or hour > 23 or minute < 0 or minute > 59:
		return -1
	return hour * 60 + minute


static func evaluate_timeline_order(
		case_data: Dictionary,
		timeline_entries: Array[Dictionary],
		discovered_clues: Array[String],
		flags: Dictionary
) -> Array[Dictionary]:
	var results: Array[Dictionary] = []
	var prev_minutes: int = -1
	var prev_time_label: String = ""

	# Also verify against any fixed time-anchor order without ever reading solution.json.
	var known_events_by_id: Dictionary = {}
	for ev in case_data.get("timeline_events", case_data.get("timeline", [])):
		if typeof(ev) == TYPE_DICTIONARY:
			known_events_by_id[str(ev.get("id", ""))] = ev

	for entry in timeline_entries:
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var entry_id: String = str(entry.get("id", ""))
		var time_str: String = str(entry.get("time_str", ""))
		var mins: int = _parse_time_to_minutes(time_str)

		# Check if this entry came from a case timeline event whose required flag/clue unlocks a more exact time.
		if mins < 0 and known_events_by_id.has(entry_id):
			var ev_data: Dictionary = known_events_by_id[entry_id]
			var req_clue: String = str(ev_data.get("required_clue", ""))
			var req_flag: String = str(ev_data.get("required_flag", ""))
			var clue_ok: bool = req_clue.is_empty() or discovered_clues.has(req_clue)
			var flag_ok: bool = req_flag.is_empty() or bool(flags.get(req_flag, false))
			if clue_ok and flag_ok:
				var ev_time: String = str(ev_data.get("time", ""))
				var parsed: int = _parse_time_to_minutes(ev_time)
				if parsed >= 0:
					mins = parsed
					time_str = ev_time

		if mins < 0:
			results.append({
				"id": entry_id,
				"status": "unverified",
				"feedback_key": "NB_TIMELINE_NEEDS_TIME",
				"conflict_time": "",
			})
			continue

		if prev_minutes >= 0 and mins < prev_minutes:
			results.append({
				"id": entry_id,
				"status": "conflict",
				"feedback_key": "NB_TIMELINE_CONFLICT_TIME",
				"conflict_time": prev_time_label,
			})
		else:
			results.append({
				"id": entry_id,
				"status": "consistent",
				"feedback_key": "NB_TIMELINE_CONSISTENT",
				"conflict_time": "",
			})
			prev_minutes = mins
			prev_time_label = time_str

	return results
