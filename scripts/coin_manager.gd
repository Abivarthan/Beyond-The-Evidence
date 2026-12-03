extends Node
## Single persistent Coin Economy autoload with an idempotent transaction ledger.
## Every coin reward, penalty, retry payment, or future purchase flows through apply_transaction().
## Duplicate transaction IDs are rejected so crashes, reloads, or double-taps cannot exploit coins.

signal balance_changed(new_balance: int, last_delta: int, reason_key: String)
signal transaction_recorded(txn: Dictionary)

var balance: int = 0
var ledger: Array[Dictionary] = []
var _ledger_index: Dictionary = {} # txn_id -> true


func reset_economy() -> void:
	balance = 0
	ledger.clear()
	_ledger_index.clear()
	balance_changed.emit(balance, 0, "")


func has_transaction(txn_id: String) -> bool:
	return not txn_id.is_empty() and _ledger_index.has(txn_id)


func can_afford(cost: int) -> bool:
	return cost >= 0 and balance >= cost


## Applies a coin reward (+delta) or deduction (-delta) exactly once per unique txn_id.
## source_type values include: "case_reward", "case_penalty", "retry_cost", "future_shop", "future_pack_placeholder", "dev_debug".
func apply_transaction(
		txn_id: String,
		delta: int,
		reason_key: String,
		source_type: String = "case_reward",
		case_id: String = ""
) -> Dictionary:
	if txn_id.is_empty():
		push_warning("CoinManager: Empty txn_id rejected.")
		return {"applied": false, "reason": "empty_id", "actual_delta": 0, "balance": balance}

	if _ledger_index.has(txn_id):
		return {"applied": false, "reason": "duplicate", "actual_delta": 0, "balance": balance}

	# Never let balance drop below 0; deduct only what player actually has.
	var actual_delta: int = delta
	if delta < 0:
		actual_delta = maxi(-balance, delta)

	balance += actual_delta
	var txn: Dictionary = {
		"txn_id": txn_id,
		"requested_delta": delta,
		"actual_delta": actual_delta,
		"balance_after": balance,
		"reason_key": reason_key,
		"source_type": source_type,
		"case_id": case_id,
		"unix_time": int(Time.get_unix_time_from_system()),
	}
	_ledger_index[txn_id] = true
	ledger.append(txn)

	transaction_recorded.emit(txn)
	balance_changed.emit(balance, actual_delta, reason_key)
	return {"applied": true, "reason": "ok", "actual_delta": actual_delta, "balance": balance, "txn": txn}


func dev_grant_coins(amount: int) -> Dictionary:
	if not OS.is_debug_build():
		return {"applied": false, "reason": "release_blocked", "actual_delta": 0, "balance": balance}
	var txn_id: String = "dev_grant_%d_%d" % [Time.get_ticks_msec(), ledger.size() + 1]
	return apply_transaction(txn_id, maxi(0, amount), "TXN_DEV_GRANT", "dev_debug", "")


func dev_reset_coins() -> void:
	if not OS.is_debug_build():
		return
	reset_economy()


func serialize() -> Dictionary:
	return {
		"balance": balance,
		"ledger": ledger.duplicate(true),
	}


func restore(data: Dictionary) -> void:
	balance = maxi(0, int(data.get("balance", 0)))
	ledger.clear()
	_ledger_index.clear()
	var raw_ledger: Array = data.get("ledger", [])
	for entry in raw_ledger:
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var d_entry: Dictionary = (entry as Dictionary).duplicate(true)
		var tid: String = str(d_entry.get("txn_id", ""))
		if not tid.is_empty() and not _ledger_index.has(tid):
			_ledger_index[tid] = true
			ledger.append(d_entry)
	balance_changed.emit(balance, 0, "")
