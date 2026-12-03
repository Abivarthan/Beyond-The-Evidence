class_name SaveHooks
extends RefCounted
## Phase 5/7 serialize/restore bridge used by SaveManager.


static func export_all_state() -> Dictionary:
	return {
		"version": 2,
		"locations": LocationManager.export_state(),
		"vehicles": VehicleManager.export_state(),
		"dialogue": DialogueManager.export_state(),
		"case_registry": CaseRegistry.serialize(),
		"case_state": CaseState.serialize(),
	}


static func import_all_state(data: Dictionary) -> void:
	if data.has("locations") and typeof(data["locations"]) == TYPE_DICTIONARY:
		LocationManager.import_state(data["locations"])
	if data.has("vehicles") and typeof(data["vehicles"]) == TYPE_DICTIONARY:
		VehicleManager.import_state(data["vehicles"])
	if data.has("dialogue") and typeof(data["dialogue"]) == TYPE_DICTIONARY:
		DialogueManager.import_state(data["dialogue"])
	if data.has("case_registry") and typeof(data["case_registry"]) == TYPE_DICTIONARY:
		CaseRegistry.restore(data["case_registry"])
	if data.has("case_state") and typeof(data["case_state"]) == TYPE_DICTIONARY:
		CaseState.restore(data["case_state"])
