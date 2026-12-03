class_name ScoringEngine
extends RefCounted
## Pure balance-driven evaluator for per-case performance points, star rating, coins, and reputation.
## Never hardcodes values—reads all weights, multipliers, and deductions from BalanceConfig.


static func evaluate_case_win(
		case_data: Dictionary,
		case_state: Node,
		level_number: int,
		difficulty_id: String,
		is_extra_proof: bool,
		already_completed: bool
) -> Dictionary:
	var sc: Dictionary = BalanceConfig.get_scoring()
	var diff_cfg: Dictionary = BalanceConfig.get_difficulty_config(difficulty_id)
	var rep_cfg: Dictionary = BalanceConfig.get_reputation_cfg()

	var score_mult: float = float(diff_cfg.get("score_multiplier", 1.0))
	var pen_mult: float = float(diff_cfg.get("penalty_multiplier", 1.0))
	var rep_mult: float = float(diff_cfg.get("reputation_multiplier", 1.0))

	# 1. Performance points breakdown (missing optional clues NEVER penalize points).
	var suspect_pts: int = int(sc.get("correct_suspect_points", 400))
	var motive_pts: int = int(sc.get("correct_motive_points", 120))
	var method_pts: int = int(sc.get("correct_method_points", 120))
	var ev_pts: int = int(sc.get("evidence_per_proof_points", 100)) * (2 if is_extra_proof else 1)

	var completeness_pct: float = float(case_state.get_completeness_percent())
	var perfect_inv: bool = completeness_pct >= 99.9
	var inv_pts: int = int(sc.get("required_clues_full_points", 150)) if perfect_inv else int(roundf((completeness_pct / 100.0) * float(sc.get("required_clues_full_points", 150))))

	var timeline_consistent: bool = _is_timeline_well_ordered(case_state)
	var timeline_pts: int = int(sc.get("consistent_timeline_points", 100)) if timeline_consistent else 0

	var wrong_count: int = int(case_state.wrong_accusation_count)
	var no_wrong_acc: bool = (wrong_count == 0)
	var no_wrong_pts: int = int(sc.get("no_wrong_accusations_points", 100)) if no_wrong_acc else 0

	var wrong_penalty_pts: int = int(roundf(float(wrong_count) * float(sc.get("wrong_accusation_point_penalty", 150)) * pen_mult))
	var poor_thresh: float = float(sc.get("poor_investigation_threshold_percent", 50.0))
	var poor_inv_pts: int = int(roundf(float(sc.get("poor_investigation_point_penalty", 80)) * pen_mult)) if completeness_pct < poor_thresh else 0

	var raw_positive: int = suspect_pts + motive_pts + method_pts + ev_pts + inv_pts + timeline_pts + no_wrong_pts
	var scaled_positive: int = int(roundf(float(raw_positive) * score_mult))
	var total_score: int = maxi(0, scaled_positive - wrong_penalty_pts - poor_inv_pts)

	# 2. Star rating (1 to 3 stars saved for future 50-case campaign evaluation).
	var thresholds: Dictionary = sc.get("star_thresholds", {})
	var s3: int = int(thresholds.get("star_3", 980))
	var s2: int = int(thresholds.get("star_2", 750))
	var stars: int = 1
	if total_score >= s3:
		stars = 3
	elif total_score >= s2:
		stars = 2

	# 3. Coin breakdown (first completion only; replaying a solved case pays 0 coins).
	var base_coins: int = BalanceConfig.get_base_coins_for_level(level_number)
	var bonus_lines: Array[Dictionary] = []
	var total_bonus_coins: int = 0

	if perfect_inv:
		var b_inv: int = BalanceConfig.get_bonus("perfect_investigation")
		if b_inv > 0:
			bonus_lines.append({"key": "SCORE_BONUS_PERFECT_INV", "coins": b_inv})
			total_bonus_coins += b_inv

	var b_motive: int = BalanceConfig.get_bonus("correct_motive_and_method")
	if b_motive > 0:
		bonus_lines.append({"key": "SCORE_BONUS_MOTIVE", "coins": b_motive})
		total_bonus_coins += b_motive

	if is_extra_proof:
		var b_ev: int = BalanceConfig.get_bonus("important_evidence")
		if b_ev > 0:
			bonus_lines.append({"key": "SCORE_BONUS_IMPORTANT_EV", "coins": b_ev})
			total_bonus_coins += b_ev

	if timeline_consistent:
		var b_tl: int = BalanceConfig.get_bonus("correct_timeline")
		if b_tl > 0:
			bonus_lines.append({"key": "SCORE_BONUS_TIMELINE", "coins": b_tl})
			total_bonus_coins += b_tl

	if no_wrong_acc:
		var b_clean: int = BalanceConfig.get_bonus("no_wrong_accusations")
		if b_clean > 0:
			bonus_lines.append({"key": "SCORE_BONUS_CLEAN", "coins": b_clean})
			total_bonus_coins += b_clean

	var total_coins: int = 0 if already_completed else (base_coins + total_bonus_coins)

	# 4. Reputation delta.
	var base_rep_gain: int = int(rep_cfg.get("star_1_gain", 4))
	if stars == 3:
		base_rep_gain = int(rep_cfg.get("star_3_gain", 14))
	elif stars == 2:
		base_rep_gain = int(rep_cfg.get("star_2_gain", 8))
	var rep_gain: int = maxi(1, int(roundf(float(base_rep_gain) * rep_mult)))
	if already_completed:
		rep_gain = 0

	return {
		"total_score": total_score,
		"stars": stars,
		"completeness_pct": completeness_pct,
		"timeline_consistent": timeline_consistent,
		"no_wrong_accusations": no_wrong_acc,
		"score_lines": [
			{"key": "SCORE_LINE_SUSPECT", "points": suspect_pts},
			{"key": "SCORE_LINE_MOTIVE_METHOD", "points": motive_pts + method_pts},
			{"key": "SCORE_LINE_EVIDENCE", "points": ev_pts},
			{"key": "SCORE_LINE_INVESTIGATION", "points": inv_pts},
			{"key": "SCORE_LINE_TIMELINE", "points": timeline_pts},
			{"key": "SCORE_LINE_NO_WRONG", "points": no_wrong_pts},
			{"key": "SCORE_LINE_PENALTIES", "points": -(wrong_penalty_pts + poor_inv_pts)},
		],
		"first_clear_eligible": not already_completed,
		"base_coins": 0 if already_completed else base_coins,
		"bonus_lines": [] if already_completed else bonus_lines,
		"total_coins": total_coins,
		"reputation_delta": rep_gain,
	}


static func get_scaled_wrong_accusation_cost(difficulty_id: String) -> Dictionary:
	var diff_cfg: Dictionary = BalanceConfig.get_difficulty_config(difficulty_id)
	var rep_cfg: Dictionary = BalanceConfig.get_reputation_cfg()
	var pen_mult: float = float(diff_cfg.get("penalty_multiplier", 1.0))
	var coin_cost: int = int(roundf(float(BalanceConfig.get_deduction("wrong_accusation_coins")) * pen_mult))
	var rep_loss: int = int(roundf(float(rep_cfg.get("wrong_accusation_loss", 5)) * pen_mult))
	return {"coins": maxi(0, coin_cost), "reputation_loss": maxi(0, rep_loss)}


static func get_scaled_failure_cost(difficulty_id: String, failure_count: int) -> Dictionary:
	var diff_cfg: Dictionary = BalanceConfig.get_difficulty_config(difficulty_id)
	var rep_cfg: Dictionary = BalanceConfig.get_reputation_cfg()
	var pen_mult: float = float(diff_cfg.get("penalty_multiplier", 1.0))
	var rep_thresh: int = int(BalanceConfig.get_deduction("repeated_failure_threshold"))
	var base_fail_coins: int = BalanceConfig.get_deduction("serious_repeated_failure_coins") if failure_count >= maxi(2, rep_thresh) else BalanceConfig.get_deduction("failed_investigation_coins")
	var coin_cost: int = int(roundf(float(base_fail_coins) * pen_mult))
	var rep_loss: int = int(roundf(float(rep_cfg.get("case_failure_loss", 8)) * pen_mult))
	return {"coins": maxi(0, coin_cost), "reputation_loss": maxi(0, rep_loss), "is_repeated": failure_count >= maxi(2, rep_thresh)}


static func get_scaled_retry_coin_cost(difficulty_id: String) -> int:
	var diff_cfg: Dictionary = BalanceConfig.get_difficulty_config(difficulty_id)
	var pen_mult: float = float(diff_cfg.get("penalty_multiplier", 1.0))
	return maxi(10, int(roundf(float(BalanceConfig.get_deduction("retry_resume_coin_cost")) * pen_mult)))


static func _is_timeline_well_ordered(case_state: Node) -> bool:
	var entries: Array = case_state.timeline_entries
	if entries.size() < 2:
		return false
	var evals: Array = case_state.get_timeline_evaluations()
	var consistent_count: int = 0
	for ev in evals:
		if typeof(ev) != TYPE_DICTIONARY:
			continue
		var st: String = str(ev.get("status", ""))
		if st == "conflict":
			return false
		if st == "consistent":
			consistent_count += 1
	return consistent_count >= 2
