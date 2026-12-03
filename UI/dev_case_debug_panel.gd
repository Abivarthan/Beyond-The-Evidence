extends Control
## Developer-only Phase 5 debug & test panel (automatically disabled in release builds).

signal closed

@onready var status_label: Label = $Margin/Panel/VBox/Header/StatusLabel
@onready var close_btn: Button = $Margin/Panel/VBox/Header/CloseButton
@onready var output_box: RichTextLabel = $Margin/Panel/VBox/OutputBox

@onready var load_btn: Button = $Margin/Panel/VBox/BtnRow1/LoadCaseBtn
@onready var unload_btn: Button = $Margin/Panel/VBox/BtnRow1/UnloadCaseBtn
@onready var clues_btn: Button = $Margin/Panel/VBox/BtnRow1/AddCluesBtn
@onready var stmts_btn: Button = $Margin/Panel/VBox/BtnRow1/AddStmtsBtn

@onready var logic_btn: Button = $Margin/Panel/VBox/BtnRow2/LogicBtn
@onready var links_btn: Button = $Margin/Panel/VBox/BtnRow2/LinksBtn
@onready var accuse_btn: Button = $Margin/Panel/VBox/BtnRow2/AccuseBtn
@onready var save_btn: Button = $Margin/Panel/VBox/BtnRow2/SaveTestBtn
@onready var validate_btn: Button = $Margin/Panel/VBox/BtnRow2/ValidateBtn


func _ready() -> void:
	visible = false
	if not OS.is_debug_build():
		queue_free()
		return

	close_btn.pressed.connect(close_panel)
	load_btn.pressed.connect(_on_load_case)
	unload_btn.pressed.connect(_on_unload_case)
	clues_btn.pressed.connect(_on_add_clues)
	stmts_btn.pressed.connect(_on_add_statements)
	logic_btn.pressed.connect(_on_test_logic)
	links_btn.pressed.connect(_on_test_links)
	accuse_btn.pressed.connect(_on_test_accusations)
	save_btn.pressed.connect(_on_test_save_restore)
	validate_btn.pressed.connect(_on_run_validator)

	CaseState.case_loaded.connect(func(_id): _refresh_status())
	CaseState.case_unloaded.connect(func(_id): _refresh_status())
	CaseState.investigation_progress_changed.connect(func(_p): _refresh_status())


func open_panel() -> void:
	if not OS.is_debug_build():
		return
	visible = true
	_refresh_status()


func close_panel() -> void:
	if not visible:
		return
	visible = false
	closed.emit()


func _refresh_status() -> void:
	if CaseState.active_case_id.is_empty():
		status_label.text = "Dev Case Panel (No active case)"
	else:
		status_label.text = "Active: %s | Clues: %d | Completeness: %.0f%%" % [
			CaseState.active_case_id,
			CaseState.discovered_clues.size(),
			CaseState.get_completeness_percent(),
		]


func _on_load_case() -> void:
	var ok := CaseLoader.load_case("case_000_sample")
	_refresh_status()
	if ok:
		output_box.text = "Loaded case_000_sample (%s).\nMarket CrimeSceneArea, clues, and NPCs spawned." % tr(CaseState.active_case_data.get("title_key", ""))
	else:
		output_box.text = "Failed to load case_000_sample. Check Godot Output."


func _on_unload_case() -> void:
	CaseLoader.unload_case()
	_refresh_status()
	output_box.text = "Unloaded active case and restored Velanur to neutral state."


func _on_add_clues() -> void:
	if CaseState.active_case_id.is_empty():
		output_box.text = "Load case_000_sample first."
		return
	for cid in ["clue_weight", "clue_ledger", "clue_spectacles", "clue_receipt", "clue_cctv_bus", "clue_anbu_stmt"]:
		CaseState.discover_clue(cid)
	_refresh_status()
	output_box.text = "Added 6 required clues. Mortuary unlocked=%s, Completeness=%.0f%%" % [
		str(LocationManager.is_unlocked("mortuary")),
		CaseState.get_completeness_percent(),
	]


func _on_add_statements() -> void:
	if CaseState.active_case_id.is_empty():
		output_box.text = "Load case_000_sample first."
		return
	CaseState.hear_statement("stmt_raghavan_alibi")
	CaseState.hear_statement("stmt_selvi_alibi")
	output_box.text = "Recorded statements: stmt_raghavan_alibi, stmt_selvi_alibi."


func _on_test_logic() -> void:
	if CaseState.active_case_id.is_empty():
		output_box.text = "Load case_000_sample first."
		return
	var contras := InvestigationLogic.get_detectable_contradictions(
		CaseState.active_case_data, CaseState.discovered_clues, CaseState.heard_statements, CaseState.flags
	)
	var cctvs := InvestigationLogic.get_unlocked_cctv_entries(CaseState.active_case_data, CaseState.flags)
	var lines: Array[String] = []
	lines.append("Completeness (required clues only): %.1f%%" % CaseState.get_completeness_percent())
	lines.append("Unlocked CCTV entries: %d" % cctvs.size())
	for cam in cctvs:
		lines.append(" - CCTV %s (%s): %s" % [str(cam["id"]), str(cam["quality"]), tr(str(cam["observation_key"]))])
	lines.append("Detectable contradictions: %d" % contras.size())
	for c in contras:
		lines.append(" - %s: %s" % [tr(str(c["title_key"])), tr(str(c["description_key"]))])
	output_box.text = "\n".join(lines)


func _on_test_links() -> void:
	if CaseState.active_case_id.is_empty():
		output_box.text = "Load case_000_sample first."
		return
	var r_valid := InvestigationLogic.check_evidence_connection(CaseState.active_case_data, ["clue_ledger", "clue_spectacles"])
	var r_partial := InvestigationLogic.check_evidence_connection(CaseState.active_case_data, ["clue_ledger", "clue_receipt"])
	var r_invalid := InvestigationLogic.check_evidence_connection(CaseState.active_case_data, ["clue_weight", "clue_receipt"])
	output_box.text = "Valid Link Test: %s (%s)\nPartial Link Test: %s (%s)\nInvalid Link Test: %s (%s)" % [
		str(r_valid["status"]), tr(str(r_valid["note_key"])),
		str(r_partial["status"]), tr(str(r_partial["note_key"])),
		str(r_invalid["status"]), tr(str(r_invalid["note_key"])),
	]


func _on_test_accusations() -> void:
	if CaseState.active_case_folder.is_empty():
		output_box.text = "Load case_000_sample first."
		return
	# Results return ONLY category strings; never prints killer identity.
	var wrong := AccusationChecker.check_accusation(
		CaseState.active_case_folder, "selvi", "motive_embezzlement_cover", ["clue_receipt", "clue_ledger", "clue_weight"], "method_blunt_weight"
	)
	var insuff := AccusationChecker.check_accusation(
		CaseState.active_case_folder, "raghavan", "motive_debt_silence", ["clue_weight"], "method_blunt_weight"
	)
	var correct := AccusationChecker.check_accusation(
		CaseState.active_case_folder, "raghavan", "motive_debt_silence", ["clue_weight", "clue_ledger", "clue_spectacles"], "method_blunt_weight"
	)
	output_box.text = "Accusation Checker Results (No Solution Leaks):\n1. Wrong suspect -> %s\n2. Insufficient evidence -> %s\n3. Valid proof -> %s" % [
		str(wrong["result"]), str(insuff["result"]), str(correct["result"])
	]


func _on_test_save_restore() -> void:
	if CaseState.active_case_id.is_empty():
		output_box.text = "Load case_000_sample first."
		return
	var saved := SaveHooks.export_all_state()
	var clue_before := CaseState.discovered_clues.size()
	var flag_before := CaseState.flags.size()

	CaseState.discovered_clues.clear()
	CaseState.flags.clear()
	SaveHooks.import_all_state(saved)
	_refresh_status()

	output_box.text = "Save/Restore Roundtrip:\nClues before=%d, after=%d\nFlags before=%d, after=%d" % [
		clue_before, CaseState.discovered_clues.size(),
		flag_before, CaseState.flags.size(),
	]


func _on_run_validator() -> void:
	var res := CaseValidator.validate_case("res://cases/case_000_sample")
	output_box.text = CaseValidator.format_report("case_000_sample", res)
