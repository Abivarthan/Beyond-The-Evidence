class_name AccusationChecker
extends RefCounted
## THE ONLY script permitted to read a case's hidden solution.json file.
## Returns only result categories ("correct", "correct_insufficient_evidence", "wrong")
## during investigation, and exposes the post-win summary ONLY after a verified win.

## Developer-only toggle. Must remain false for normal builds; release exports also fail OS.is_debug_build().
const DEV_ALLOW_SOLUTION_PEEK: bool = false


static func check_accusation(
		case_folder: String,
		suspect_id: String,
		motive_id: String,
		evidence_list: Array[String],
		method_id: String,
		extra_required_proof: int = 0
) -> Dictionary:
	var solution := _read_solution_file(case_folder)
	if solution.is_empty():
		return {"result": "wrong"}

	var true_killer := str(solution.get("killer_id", ""))
	var true_motive := str(solution.get("true_motive_id", ""))
	var true_method := str(solution.get("true_method_id", ""))

	# Verify suspect, motive, and method without leaking any mismatch details.
	if suspect_id != true_killer or motive_id != true_motive or method_id != true_method:
		return {"result": "wrong"}

	var required_proof: Array = solution.get("proof_evidence_ids", [])
	var base_min: int = int(solution.get("minimum_evidence_count", required_proof.size()))
	var effective_min: int = clampi(base_min + maxi(0, extra_required_proof), 1, maxi(1, required_proof.size()))

	var unique_submitted: Dictionary = {}
	for ev in evidence_list:
		unique_submitted[str(ev)] = true

	var matching_proof_count: int = 0
	for proof_id in required_proof:
		if unique_submitted.has(str(proof_id)):
			matching_proof_count += 1

	var groups_ok: bool = _check_required_proof_groups(solution.get("required_proof_groups", []), unique_submitted)

	# If required_proof_groups exist (e.g. Case 1 flexible presence + motive rule), accept total unique proof >= effective_min once all groups pass.
	var total_ok: bool = (matching_proof_count >= effective_min)
	if not (solution.get("required_proof_groups", []) as Array).is_empty():
		total_ok = groups_ok and (unique_submitted.size() >= effective_min)

	if total_ok:
		return {
			"result": "correct",
			"extra_proof": matching_proof_count > effective_min or unique_submitted.size() >= maxi(effective_min + 1, required_proof.size()),
		}
	return {"result": "correct_insufficient_evidence"}


static func _check_required_proof_groups(groups: Array, submitted: Dictionary) -> bool:
	for grp in groups:
		if typeof(grp) != TYPE_ARRAY:
			continue
		var grp_satisfied: bool = false
		for alt in grp:
			if typeof(alt) == TYPE_STRING:
				if submitted.has(str(alt)):
					grp_satisfied = true
					break
			elif typeof(alt) == TYPE_ARRAY:
				var all_in_bundle: bool = true
				for cid in alt:
					if not submitted.has(str(cid)):
						all_in_bundle = false
						break
				if all_in_bundle and not (alt as Array).is_empty():
					grp_satisfied = true
					break
		if not grp_satisfied:
			return false
	return true


## Strictly gated: returns the hidden post-win solution details ONLY after verified_win == true.
static func get_solved_summary_only_after_win(case_folder: String, verified_win: bool) -> Dictionary:
	if not verified_win:
		return {}
	var solution := _read_solution_file(case_folder)
	if solution.is_empty():
		return {}
	var timeline_list: Array[String] = []
	for item in solution.get("true_timeline", []):
		timeline_list.append(str(item))
	return {
		"killer_id": str(solution.get("killer_id", "")),
		"true_motive_id": str(solution.get("true_motive_id", "")),
		"true_method_id": str(solution.get("true_method_id", "")),
		"true_timeline": timeline_list,
	}


## Used strictly by the offline CaseValidator solvability check without exposing the killer in reports.
static func validate_solution_reachability(case_folder: String, reachable_clues: Array[String], valid_suspect_ids: Array[String], valid_motive_ids: Array[String], valid_method_ids: Array[String]) -> Dictionary:
	var solution := _read_solution_file(case_folder)
	if solution.is_empty():
		return {"ok": false, "reason": "Missing or invalid solution.json"}

	var k_id := str(solution.get("killer_id", ""))
	var m_id := str(solution.get("true_motive_id", ""))
	var meth_id := str(solution.get("true_method_id", ""))
	var proof_ids: Array = solution.get("proof_evidence_ids", [])
	var min_count: int = int(solution.get("minimum_evidence_count", 1))

	if not (k_id in valid_suspect_ids):
		return {"ok": false, "reason": "Hidden solution references a suspect ID missing from case_data.json."}
	if not (m_id in valid_motive_ids):
		return {"ok": false, "reason": "Hidden solution references a motive ID missing from case_data.json."}
	if not (meth_id in valid_method_ids):
		return {"ok": false, "reason": "Hidden solution references a method ID missing from case_data.json."}
	if proof_ids.is_empty() or min_count <= 0 or min_count > proof_ids.size():
		return {"ok": false, "reason": "Hidden solution proof_evidence_ids or minimum_evidence_count is invalid."}

	for p_id in proof_ids:
		if not (str(p_id) in reachable_clues):
			return {"ok": false, "reason": "At least one proof clue in solution.json is not reachable."}

	var groups: Array = solution.get("required_proof_groups", [])
	for grp in groups:
		if typeof(grp) != TYPE_ARRAY:
			return {"ok": false, "reason": "Invalid required_proof_groups entry in solution.json."}
		for alt in grp:
			if typeof(alt) == TYPE_STRING:
				if not (str(alt) in reachable_clues):
					return {"ok": false, "reason": "Proof group references unreachable clue '%s'." % str(alt)}
			elif typeof(alt) == TYPE_ARRAY:
				for cid in alt:
					if not (str(cid) in reachable_clues):
						return {"ok": false, "reason": "Proof bundle references unreachable clue '%s'." % str(cid)}

	var proof_typed: Array[String] = []
	for p_id in proof_ids:
		proof_typed.append(str(p_id))
	var sim := check_accusation(case_folder, k_id, m_id, proof_typed, meth_id)
	if str(sim.get("result", "")) != "correct":
		return {"ok": false, "reason": "Solvability simulation failed accusation check."}

	return {"ok": true, "proof_count": proof_ids.size(), "min_count": min_count}


static func dev_peek_solution_for_tests(case_folder: String) -> Dictionary:
	if not OS.is_debug_build() or not DEV_ALLOW_SOLUTION_PEEK:
		return {}
	return _read_solution_file(case_folder)


static func _read_solution_file(case_folder: String) -> Dictionary:
	var path := case_folder.path_join("solution.json")
	if not FileAccess.file_exists(path):
		push_error("AccusationChecker: Missing solution file at %s" % path)
		return {}
	var text := FileAccess.get_file_as_string(path)
	var parsed = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("AccusationChecker: Invalid JSON in solution file %s" % path)
		return {}
	return parsed
