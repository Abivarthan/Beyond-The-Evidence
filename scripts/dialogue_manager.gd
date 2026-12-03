extends Node
## Global autoload managing conversation data loading, flags, asked-once rules, and placeholder evidence.
## IMPORTANT: Holds only player-visible dialogue state; never stores killer/solution data.

signal flag_changed(flag_name: String, value: bool)
signal statement_triggered(statement_id: String)
signal question_asked_recorded(npc_id: String, question_id: String)
signal evidence_presented_recorded(npc_id: String, evidence_id: String)
signal dialogue_statement_recorded(npc_id: String, speaker_key: String, text_key: String)
signal evidence_reaction_triggered(npc_id: String, evidence_id: String, reaction: Dictionary)

const PLACEHOLDER_EVIDENCE: Array[Dictionary] = [
	{"id": "ev_muddy_boot", "label_key": "EV_MUDDY_BOOT"},
	{"id": "ev_torn_receipt", "label_key": "EV_TORN_RECEIPT"},
	{"id": "ev_broken_watch", "label_key": "EV_BROKEN_WATCH"},
]

## Set by future Phase 5 CaseManager when a case becomes active.
var active_case_id: String = ""

var _flags: Dictionary = {
	"found_evidence_test": false,
}
var _asked_once: Dictionary = {} # key: "<case_scope>::<npc_id>::<question_id>" -> true
var _case_dialogue_overrides: Dictionary = {} # key: "<case_id>::<npc_id>" -> "res://..."


func has_flag(flag_name: String) -> bool:
	if flag_name.is_empty():
		return true
	return bool(_flags.get(flag_name, false))


func set_flag(flag_name: String, value: bool) -> void:
	if flag_name.is_empty():
		return
	if bool(_flags.get(flag_name, false)) == value:
		return
	_flags[flag_name] = value
	flag_changed.emit(flag_name, value)
	print("[DialogueManager] Flag '%s' = %s" % [flag_name, str(value)])


func toggle_flag(flag_name: String) -> bool:
	var next_val := not has_flag(flag_name)
	set_flag(flag_name, next_val)
	return next_val


func register_case_dialogue_override(case_id: String, npc_id: String, file_path: String) -> void:
	_case_dialogue_overrides["%s::%s" % [case_id, npc_id]] = file_path


func clear_case_dialogue_overrides() -> void:
	_case_dialogue_overrides.clear()


func resolve_dialogue_for_npc(npc_id: String, default_path: String) -> String:
	if not active_case_id.is_empty() and not npc_id.is_empty():
		var key := "%s::%s" % [active_case_id, npc_id]
		if _case_dialogue_overrides.has(key):
			return str(_case_dialogue_overrides[key])
	return default_path


func load_dialogue_file(file_path: String) -> Dictionary:
	if file_path.is_empty() or not FileAccess.file_exists(file_path):
		push_warning("DialogueManager: Dialogue file not found: %s" % file_path)
		return {}
	var text := FileAccess.get_file_as_string(file_path)
	var parsed = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		push_warning("DialogueManager: Invalid JSON dictionary in %s" % file_path)
		return {}
	return parsed


func _make_asked_key(npc_id: String, q_id: String) -> String:
	var scope := active_case_id if not active_case_id.is_empty() else "free_roam"
	return "%s::%s::%s" % [scope, npc_id, q_id]


func get_available_questions(npc_data: Dictionary) -> Array[Dictionary]:
	var npc_id: String = str(npc_data.get("npc_id", "unknown"))
	var result: Array[Dictionary] = []
	var questions: Array = npc_data.get("questions", [])

	for q in questions:
		if typeof(q) != TYPE_DICTIONARY:
			continue
		var q_id: String = str(q.get("id", ""))
		var req_flag: String = str(q.get("required_flag", ""))
		var repeatable: bool = bool(q.get("repeatable", true))

		if not req_flag.is_empty() and not has_flag(req_flag):
			continue
		if not repeatable and _asked_once.has(_make_asked_key(npc_id, q_id)):
			continue
		result.append(q)

	return result


func evaluate_question(npc_data: Dictionary, question: Dictionary) -> Dictionary:
	var npc_id: String = str(npc_data.get("npc_id", "unknown"))
	var q_id: String = str(question.get("id", ""))
	if not bool(question.get("repeatable", true)):
		_asked_once[_make_asked_key(npc_id, q_id)] = true
	question_asked_recorded.emit(npc_id, q_id)

	var responses: Array = question.get("responses", [])
	for resp in responses:
		if typeof(resp) != TYPE_DICTIONARY:
			continue
		var cond_flag: String = str(resp.get("condition_flag", ""))
		if cond_flag.is_empty() or has_flag(cond_flag):
			var set_flag_name: String = str(resp.get("set_flag", ""))
			if not set_flag_name.is_empty():
				set_flag(set_flag_name, true)
			var stmt_id: String = str(resp.get("grant_statement", ""))
			if not stmt_id.is_empty():
				statement_triggered.emit(stmt_id)
			if bool(resp.get("record_statement", true)):
				var ans_key: String = str(resp.get("answer_key", ""))
				if not ans_key.is_empty():
					dialogue_statement_recorded.emit(npc_id, str(npc_data.get("name_key", npc_id)), ans_key)
			return resp

	return {
		"answer_key": "UI_NO_QUESTIONS",
		"answer_type": "incomplete",
	}


func get_evidence_reaction(npc_data: Dictionary, evidence_id: String) -> Dictionary:
	var npc_id: String = str(npc_data.get("npc_id", "unknown"))
	evidence_presented_recorded.emit(npc_id, evidence_id)
	var reactions: Dictionary = npc_data.get("evidence_reactions", {})
	var chosen: Dictionary = {}
	var matched_specific: bool = false

	if reactions.has(evidence_id) and typeof(reactions[evidence_id]) == TYPE_DICTIONARY:
		chosen = reactions[evidence_id]
		matched_specific = true
	elif reactions.has("default") and typeof(reactions["default"]) == TYPE_DICTIONARY:
		chosen = reactions["default"]
	else:
		chosen = {
			"answer_key": "DLG_GENERIC_EV_UNKNOWN",
			"answer_type": "truthful",
		}

	var set_flag_name: String = str(chosen.get("set_flag", ""))
	if not set_flag_name.is_empty():
		set_flag(set_flag_name, true)
	var stmt_id: String = str(chosen.get("grant_statement", ""))
	if not stmt_id.is_empty():
		statement_triggered.emit(stmt_id)
	if bool(chosen.get("record_statement", matched_specific)):
		var ans_key: String = str(chosen.get("answer_key", ""))
		if not ans_key.is_empty():
			dialogue_statement_recorded.emit(npc_id, str(npc_data.get("name_key", npc_id)), ans_key)

	evidence_reaction_triggered.emit(npc_id, evidence_id, chosen)
	return chosen


func get_placeholder_evidence_list() -> Array[Dictionary]:
	return PLACEHOLDER_EVIDENCE


func export_state() -> Dictionary:
	return {
		"active_case_id": active_case_id,
		"flags": _flags.duplicate(true),
		"asked_once": _asked_once.duplicate(true),
	}


func import_state(state: Dictionary) -> void:
	active_case_id = str(state.get("active_case_id", ""))
	if state.has("flags") and typeof(state["flags"]) == TYPE_DICTIONARY:
		_flags = (state["flags"] as Dictionary).duplicate(true)
	if state.has("asked_once") and typeof(state["asked_once"]) == TYPE_DICTIONARY:
		_asked_once = (state["asked_once"] as Dictionary).duplicate(true)
