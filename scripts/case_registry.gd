extends Node
## Autoload managing the 50-level campaign registry (strictly levels 1..50, no level 51).

signal registry_updated

const REGISTRY_PATH := "res://cases/case_registry.json"
const MAX_LEVELS := 50
const VALID_STATUSES := ["locked", "available", "active", "completed", "coming_soon"]

var _slots: Array[Dictionary] = []


func _ready() -> void:
	load_registry()


func load_registry() -> void:
	_slots.clear()
	if not FileAccess.file_exists(REGISTRY_PATH):
		push_warning("CaseRegistry: Missing %s, generating default 50 slots." % REGISTRY_PATH)
		_build_default_slots()
		return

	var text := FileAccess.get_file_as_string(REGISTRY_PATH)
	var parsed = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		push_warning("CaseRegistry: Invalid JSON in %s" % REGISTRY_PATH)
		_build_default_slots()
		return

	var raw_slots: Array = parsed.get("cases", [])
	for item in raw_slots:
		if typeof(item) == TYPE_DICTIONARY and _slots.size() < MAX_LEVELS:
			_slots.append(item)

	# Ensure strict 1..50 cap with no level 51.
	while _slots.size() < MAX_LEVELS:
		var num := _slots.size() + 1
		_slots.append({
			"level_number": num,
			"case_id": "case_%03d" % num,
			"title_key": "",
			"folder": "",
			"status": "locked",
		})
	registry_updated.emit()


func _build_default_slots() -> void:
	for num in range(1, MAX_LEVELS + 1):
		_slots.append({
			"level_number": num,
			"case_id": "case_%03d" % num,
			"title_key": "",
			"folder": "",
			"status": "available" if num == 1 else "locked",
		})


func get_all_slots() -> Array[Dictionary]:
	return _slots.duplicate(true)


func get_slot_by_id(case_id: String) -> Dictionary:
	for slot in _slots:
		if str(slot.get("case_id", "")) == case_id:
			return slot
	return {}


func get_slot_by_level(level_number: int) -> Dictionary:
	if level_number < 1 or level_number > MAX_LEVELS:
		return {}
	return _slots[level_number - 1]


func set_status(case_id: String, new_status: String) -> void:
	if not (new_status in VALID_STATUSES):
		push_warning("CaseRegistry: Invalid status '%s'" % new_status)
		return
	for slot in _slots:
		if str(slot.get("case_id", "")) == case_id:
			slot["status"] = new_status
			registry_updated.emit()
			return


func mark_active(case_id: String) -> void:
	for slot in _slots:
		if str(slot.get("status", "")) == "active" and str(slot.get("case_id", "")) != case_id:
			slot["status"] = "available"
	set_status(case_id, "active")


func complete_case(case_id: String) -> void:
	var completed_level := -1
	for slot in _slots:
		if str(slot.get("case_id", "")) == case_id:
			slot["status"] = "completed"
			completed_level = int(slot.get("level_number", -1))
			break

	# Unlock next level strictly up to level 50 (no level 51), never unlocking "coming_soon" slots.
	if completed_level >= 1 and completed_level < MAX_LEVELS:
		var next_slot := _slots[completed_level]
		if str(next_slot.get("status", "")) == "locked" and not str(next_slot.get("folder", "")).is_empty():
			next_slot["status"] = "available"

	registry_updated.emit()


func serialize() -> Dictionary:
	var statuses: Dictionary = {}
	for slot in _slots:
		statuses[str(slot.get("case_id", ""))] = str(slot.get("status", "locked"))
	return {"statuses": statuses}


func restore(data: Dictionary) -> void:
	var statuses: Dictionary = data.get("statuses", {})
	for slot in _slots:
		var cid := str(slot.get("case_id", ""))
		if statuses.has(cid):
			var st := str(statuses[cid])
			if st in VALID_STATUSES:
				slot["status"] = st
	registry_updated.emit()
