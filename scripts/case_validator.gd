class_name CaseValidator
extends RefCounted
## Developer tool validating case data integrity, reachability, translations, solvability, fairness, and leak safety.

const FORBIDDEN_LEAK_KEYS := ["killer_id", "true_motive", "true_motive_id", "true_method", "true_method_id", "proof_evidence_ids", "is_killer", "is_guilty"]


static func validate_case(case_folder: String) -> Dictionary:
	var errors: Array[String] = []
	var warnings: Array[String] = []

	var data_path := case_folder.path_join("case_data.json")
	if not FileAccess.file_exists(data_path):
		errors.append("Missing case_data.json at %s" % data_path)
		return _build_result(false, errors, warnings)

	var raw := FileAccess.get_file_as_string(data_path)
	var parsed = JSON.parse_string(raw)
	if typeof(parsed) != TYPE_DICTIONARY:
		errors.append("case_data.json is not a valid JSON dictionary.")
		return _build_result(false, errors, warnings)

	var case_data: Dictionary = parsed
	var translations := _load_combined_translations(case_folder.path_join("translations.csv"))
	var dialogues := _load_case_dialogues(case_folder, case_data, errors)

	return validate_case_data(case_folder, case_data, translations, dialogues, true, errors, warnings)


static func validate_case_data(
		case_folder: String,
		case_data: Dictionary,
		translations: Dictionary,
		dialogues: Dictionary,
		check_solution_file: bool = true,
		pre_errors: Array[String] = [],
		pre_warnings: Array[String] = []
) -> Dictionary:
	var errors: Array[String] = pre_errors.duplicate()
	var warnings: Array[String] = pre_warnings.duplicate()

	if int(case_data.get("schema_version", 0)) <= 0:
		errors.append("Missing or invalid schema_version.")
	if str(case_data.get("case_id", "")).is_empty():
		errors.append("Missing case_id.")

	# 1. Collect & verify unique IDs across suspects, witnesses, evidence, motives, methods, etc.
	var suspect_ids := _collect_unique_ids(case_data.get("suspects", []), "Suspect", errors)
	var witness_ids := _collect_unique_ids(case_data.get("witnesses", []), "Witness", errors)
	var other_npc_ids := _collect_unique_ids(case_data.get("other_npcs", []), "OtherNPC", errors)
	var clue_ids := _collect_unique_ids(case_data.get("evidence", []), "Evidence", errors)
	var motive_ids := _collect_unique_ids(case_data.get("motives", []), "Motive", errors)
	var method_ids := _collect_unique_ids(case_data.get("accusation_methods", []), "Method", errors)
	var _cctv_ids := _collect_unique_ids(case_data.get("cctv_cameras", []), "CCTV", errors)
	var _timeline_ids := _collect_unique_ids(case_data.get("timeline", []), "Timeline", errors)
	var _contra_ids := _collect_unique_ids(case_data.get("contradictions", []), "Contradiction", errors)
	var _conn_ids := _collect_unique_ids(case_data.get("evidence_connections", []), "Connection", errors)

	var npc_ids: Array[String] = []
	npc_ids.append_array(suspect_ids)
	npc_ids.append_array(witness_ids)
	npc_ids.append_array(other_npc_ids)
	var comp: Dictionary = case_data.get("complaint", {})
	var comp_id := str(comp.get("complainant_npc_id", ""))
	if not comp_id.is_empty() and not npc_ids.has(comp_id):
		npc_ids.append(comp_id)

	# 2. Check LocationManager references.
	var known_locations := LocationManager.get_all_locations()
	var crime_loc := str(case_data.get("crime_location_id", ""))
	if crime_loc.is_empty() or not known_locations.has(crime_loc):
		errors.append("crime_location_id '%s' does not exist in LocationManager." % crime_loc)

	for loc_rule in case_data.get("location_unlocks", []):
		if typeof(loc_rule) == TYPE_DICTIONARY:
			var lid := str(loc_rule.get("location_id", ""))
			if not known_locations.has(lid):
				errors.append("location_unlocks references unknown location_id '%s'." % lid)

	# 3. Check Clue references in timeline, contradictions, and connections.
	for ev_item in case_data.get("evidence", []):
		if typeof(ev_item) != TYPE_DICTIONARY:
			continue
		for ls in ev_item.get("linked_suspects", []):
			if not suspect_ids.has(str(ls)):
				errors.append("Evidence '%s' references unknown suspect '%s'." % [str(ev_item.get("id", "")), str(ls)])

	for contra in case_data.get("contradictions", []):
		if typeof(contra) != TYPE_DICTIONARY:
			continue
		var cid := str(contra.get("id", ""))
		for req_c in contra.get("required_clues", []):
			if not clue_ids.has(str(req_c)):
				errors.append("Contradiction '%s' references unknown clue '%s'." % [cid, str(req_c)])

	for conn in case_data.get("evidence_connections", []):
		if typeof(conn) != TYPE_DICTIONARY:
			continue
		var conn_id := str(conn.get("id", ""))
		for cl in conn.get("clue_ids", []):
			if not clue_ids.has(str(cl)):
				errors.append("Evidence connection '%s' references unknown clue '%s'." % [conn_id, str(cl)])

	# 4. Simulate reachable flags and clues (iterative fixed-point pass).
	var settable_flags: Dictionary = {}
	for f in case_data.get("initial_flags", []):
		settable_flags[str(f)] = true

	var reachable_clues: Array[String] = []
	var changed := true
	while changed:
		changed = false
		for ev_item in case_data.get("evidence", []):
			if typeof(ev_item) != TYPE_DICTIONARY:
				continue
			var eid := str(ev_item.get("id", ""))
			var method := str(ev_item.get("discovery_method", ""))
			var req_flag := str(ev_item.get("required_flag", ""))
			var can_discover := method in ["crime_scene_inspect", "container_search", "town_inspect", "cctv_review", "dialogue_reward", "npc_statement"]
			if can_discover and (req_flag.is_empty() or settable_flags.has(req_flag)):
				if not reachable_clues.has(eid):
					reachable_clues.append(eid)
					changed = true
				var sf := str(ev_item.get("sets_flag", ""))
				if not sf.is_empty() and not settable_flags.has(sf):
					settable_flags[sf] = true
					changed = true

		for dlg_key in dialogues.keys():
			var dlg: Dictionary = dialogues[dlg_key]
			for q in dlg.get("questions", []):
				if typeof(q) != TYPE_DICTIONARY:
					continue
				var q_req := str(q.get("required_flag", ""))
				if not q_req.is_empty() and not settable_flags.has(q_req):
					continue
				for r in q.get("responses", []):
					if typeof(r) != TYPE_DICTIONARY:
						continue
					var r_cond := str(r.get("condition_flag", ""))
					if not r_cond.is_empty() and not settable_flags.has(r_cond):
						continue
					var r_set := str(r.get("set_flag", ""))
					if not r_set.is_empty() and not settable_flags.has(r_set):
						settable_flags[r_set] = true
						changed = true
			var reacts: Dictionary = dlg.get("evidence_reactions", {})
			for ev_r in reacts.values():
				if typeof(ev_r) != TYPE_DICTIONARY:
					continue
				var ev_set := str((ev_r as Dictionary).get("set_flag", ""))
				if not ev_set.is_empty() and not settable_flags.has(ev_set):
					settable_flags[ev_set] = true
					changed = true

	for eid in clue_ids:
		if not reachable_clues.has(eid):
			errors.append("Clue '%s' is unreachable by any valid discovery path." % eid)

	# 5. Check for required flags that can never be set.
	var required_flags_used: Array[String] = []
	for cam in case_data.get("cctv_cameras", []):
		if typeof(cam) == TYPE_DICTIONARY and not str(cam.get("unlock_flag", "")).is_empty():
			required_flags_used.append(str(cam.get("unlock_flag", "")))
	for loc_r in case_data.get("location_unlocks", []):
		if typeof(loc_r) == TYPE_DICTIONARY and not str(loc_r.get("unlock_flag", "")).is_empty():
			required_flags_used.append(str(loc_r.get("unlock_flag", "")))
	for dlg_key in dialogues.keys():
		var dlg: Dictionary = dialogues[dlg_key]
		for q in dlg.get("questions", []):
			if typeof(q) != TYPE_DICTIONARY:
				continue
			if not str(q.get("required_flag", "")).is_empty():
				required_flags_used.append(str(q.get("required_flag", "")))
			for r in q.get("responses", []):
				if typeof(r) == TYPE_DICTIONARY and not str(r.get("condition_flag", "")).is_empty():
					required_flags_used.append(str(r.get("condition_flag", "")))

	for rf in required_flags_used:
		if not settable_flags.has(rf):
			errors.append("Flag '%s' is required by dialogue/CCTV/location, but nothing ever sets it." % rf)

	# 6. Check missing English or Tamil translations for referenced keys.
	var referenced_keys: Array[String] = []
	_gather_translation_keys(case_data, referenced_keys)
	for dlg_key in dialogues.keys():
		_gather_translation_keys(dialogues[dlg_key], referenced_keys)

	for tk in referenced_keys:
		if not translations.has(tk):
			errors.append("Missing translation key '%s' in English & Tamil CSVs." % tk)
		else:
			var pair: Dictionary = translations[tk]
			if str(pair.get("en", "")).strip_edges().is_empty():
				errors.append("Translation key '%s' has empty English (en) text." % tk)
			if str(pair.get("ta", "")).strip_edges().is_empty():
				errors.append("Translation key '%s' has empty Tamil (ta) text." % tk)

	# 7. Solvability check (never logs or leaks killer identity!).
	if check_solution_file:
		var solv := AccusationChecker.validate_solution_reachability(
			case_folder, reachable_clues, suspect_ids, motive_ids, method_ids
		)
		if not bool(solv.get("ok", false)):
			errors.append("Solvability check failed: %s" % str(solv.get("reason", "Unknown")))

	# 8. Fairness checks.
	var motive_suspects: Dictionary = {}
	for m in case_data.get("motives", []):
		if typeof(m) == TYPE_DICTIONARY and not str(m.get("suspect_id", "")).is_empty():
			motive_suspects[str(m.get("suspect_id", ""))] = true
	if motive_suspects.size() < 2:
		warnings.append("Fairness warning: Fewer than 2 suspects have an apparent motive.")

	var acc_req: Dictionary = case_data.get("accusation_requirements", {})
	if int(acc_req.get("minimum_evidence_count", 0)) <= 1:
		warnings.append("Fairness warning: Accusation depends on only 1 clue; consider requiring 2+ clues.")

	# 9. Leak check in player-facing JSONs.
	_scan_dict_for_leaks(case_data, "case_data.json", errors)
	for dlg_key in dialogues.keys():
		_scan_dict_for_leaks(dialogues[dlg_key], dlg_key, errors)

	return _build_result(errors.is_empty(), errors, warnings)


static func _collect_unique_ids(items: Array, label: String, errors: Array[String]) -> Array[String]:
	var ids: Array[String] = []
	for item in items:
		if typeof(item) != TYPE_DICTIONARY:
			continue
		var id := str(item.get("id", ""))
		if id.is_empty():
			errors.append("%s entry has an empty 'id'." % label)
		elif ids.has(id):
			errors.append("Duplicate %s ID found: '%s'." % [label, id])
		else:
			ids.append(id)
	return ids


static func _load_case_dialogues(case_folder: String, case_data: Dictionary, errors: Array[String]) -> Dictionary:
	var out: Dictionary = {}
	var npcs: Array = []
	npcs.append_array(case_data.get("suspects", []))
	npcs.append_array(case_data.get("witnesses", []))
	npcs.append_array(case_data.get("other_npcs", []))

	var comp: Dictionary = case_data.get("complaint", {})
	if not comp.is_empty() and not str(comp.get("dialogue_file", "")).is_empty():
		npcs.append({"id": str(comp.get("complainant_npc_id", "complainant")), "dialogue_file": str(comp.get("dialogue_file", ""))})

	for n in npcs:
		if typeof(n) != TYPE_DICTIONARY:
			continue
		var rel := str(n.get("dialogue_file", ""))
		if rel.is_empty():
			continue
		var full := case_folder.path_join(rel)
		if not FileAccess.file_exists(full):
			errors.append("Missing dialogue file '%s' for NPC '%s'." % [rel, str(n.get("id", ""))])
			continue
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(full))
		if typeof(parsed) != TYPE_DICTIONARY:
			errors.append("Invalid JSON in dialogue file '%s'." % rel)
			continue
		out[rel] = parsed
	return out


static func _load_combined_translations(case_csv_path: String) -> Dictionary:
	var map: Dictionary = {}
	_read_csv_into_map("res://localization/translations.csv", map)
	if FileAccess.file_exists(case_csv_path):
		_read_csv_into_map(case_csv_path, map)
	return map


static func _read_csv_into_map(path: String, map: Dictionary) -> void:
	if not FileAccess.file_exists(path):
		return
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return
	var _header := f.get_csv_line()
	while not f.eof_reached():
		var row := f.get_csv_line()
		if row.size() < 2:
			continue
		var key := row[0].strip_edges()
		if key.is_empty():
			continue
		map[key] = {
			"en": row[1] if row.size() > 1 else "",
			"ta": row[2] if row.size() > 2 else "",
		}


static func _gather_translation_keys(node: Variant, out: Array[String]) -> void:
	if typeof(node) == TYPE_DICTIONARY:
		for k in (node as Dictionary).keys():
			var ks := str(k)
			var val = node[k]
			if ks.ends_with("_key") and typeof(val) == TYPE_STRING and not str(val).is_empty():
				if not out.has(str(val)):
					out.append(str(val))
			elif ks == "hints" and typeof(val) == TYPE_ARRAY:
				for h in (val as Array):
					if typeof(h) == TYPE_STRING and not str(h).is_empty() and not out.has(str(h)):
						out.append(str(h))
			else:
				_gather_translation_keys(val, out)
	elif typeof(node) == TYPE_ARRAY:
		for item in (node as Array):
			_gather_translation_keys(item, out)


static func _scan_dict_for_leaks(node: Variant, source_name: String, errors: Array[String]) -> void:
	if typeof(node) == TYPE_DICTIONARY:
		for k in (node as Dictionary).keys():
			var ks := str(k)
			if ks in FORBIDDEN_LEAK_KEYS:
				errors.append("DATA LEAK DETECTED: Forbidden key '%s' found in player-facing file '%s'." % [ks, source_name])
			_scan_dict_for_leaks(node[k], source_name, errors)
	elif typeof(node) == TYPE_ARRAY:
		for item in (node as Array):
			_scan_dict_for_leaks(item, source_name, errors)


static func _build_result(passed: bool, errors: Array[String], warnings: Array[String]) -> Dictionary:
	return {
		"passed": passed,
		"errors": errors,
		"warnings": warnings,
	}


static func format_report(case_label: String, result: Dictionary) -> String:
	var lines: Array[String] = []
	var status := "PASS" if bool(result.get("passed", false)) else "FAIL"
	lines.append("=== CASE VALIDATOR REPORT (%s): %s ===" % [case_label, status])

	var errs: Array = result.get("errors", [])
	var warns: Array = result.get("warnings", [])
	lines.append("Errors: %d | Warnings: %d" % [errs.size(), warns.size()])

	if not errs.is_empty():
		lines.append("\n[ERRORS]")
		for e in errs:
			lines.append(" - " + str(e))

	if not warns.is_empty():
		lines.append("\n[WARNINGS]")
		for w in warns:
			lines.append(" - " + str(w))

	if errs.is_empty():
		lines.append("\nAll structural, reachability, translation, solvability, and leak checks passed!")

	return "\n".join(lines)
