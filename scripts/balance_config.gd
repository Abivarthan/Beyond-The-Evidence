class_name BalanceConfig
extends RefCounted
## Cached loader for res://cases/balance.json.
## All economy rewards, scoring weights, reputation deltas, and difficulty rules live in data, not code.

const BALANCE_PATH := "res://cases/balance.json"

static var _cached_data: Dictionary = {}
static var _loaded: bool = false


static func get_data() -> Dictionary:
	if not _loaded:
		reload()
	return _cached_data


static func reload() -> Dictionary:
	_loaded = true
	if not FileAccess.file_exists(BALANCE_PATH):
		push_warning("BalanceConfig: Missing %s, using safe minimal defaults." % BALANCE_PATH)
		_cached_data = {}
		return _cached_data

	var text: String = FileAccess.get_file_as_string(BALANCE_PATH)
	var parsed = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		push_warning("BalanceConfig: Invalid JSON in %s" % BALANCE_PATH)
		_cached_data = {}
		return _cached_data

	_cached_data = parsed
	return _cached_data


static func get_base_coins_for_level(level_number: int) -> int:
	var data: Dictionary = get_data()
	var tiers: Array = data.get("base_coins_by_tier", [])
	for t in tiers:
		if typeof(t) != TYPE_DICTIONARY:
			continue
		var min_lv: int = int(t.get("min_level", 1))
		var max_lv: int = int(t.get("max_level", 50))
		if level_number >= min_lv and level_number <= max_lv:
			return int(t.get("coins", 100))
	return 100


static func get_bonus(key: String) -> int:
	var data: Dictionary = get_data()
	var bonuses: Dictionary = data.get("bonus_coins", {})
	return int(bonuses.get(key, 0))


static func get_deduction(key: String) -> int:
	var data: Dictionary = get_data()
	var deds: Dictionary = data.get("deductions", {})
	return int(deds.get(key, 0))


static func get_scoring() -> Dictionary:
	var data: Dictionary = get_data()
	var sc: Dictionary = data.get("scoring", {})
	return sc


static func get_reputation_cfg() -> Dictionary:
	var data: Dictionary = get_data()
	var rep: Dictionary = data.get("reputation", {})
	return rep


static func get_difficulty_config(difficulty_id: String) -> Dictionary:
	var data: Dictionary = get_data()
	var diffs: Dictionary = data.get("difficulties", {})
	if diffs.has(difficulty_id) and typeof(diffs[difficulty_id]) == TYPE_DICTIONARY:
		return diffs[difficulty_id]
	if diffs.has("normal") and typeof(diffs["normal"]) == TYPE_DICTIONARY:
		return diffs["normal"]
	return {
		"label_key": "DIFF_NORMAL",
		"desc_key": "DIFF_NORMAL_DESC",
		"max_accusations": 3,
		"hint_limit": 1,
		"penalty_multiplier": 1.0,
		"score_multiplier": 1.0,
		"reputation_multiplier": 1.0,
		"extra_proof_clues": 0,
		"allow_b_nudge": false,
		"retry_mode": "resume",
		"retry_bonus_accusations": 1,
	}


static func get_difficulty_ids() -> Array[String]:
	return ["easy", "normal", "detective"]
