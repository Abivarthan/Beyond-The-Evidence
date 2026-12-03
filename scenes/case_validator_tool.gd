extends Control
## Standalone developer scene (run with F6) to validate case folders or test planted-error detection.

@onready var path_edit: LineEdit = $Margin/VBox/TopRow/PathEdit
@onready var validate_btn: Button = $Margin/VBox/TopRow/ValidateButton
@onready var self_test_btn: Button = $Margin/VBox/TopRow/SelfTestButton
@onready var report_label: RichTextLabel = $Margin/VBox/ReportBox


func _ready() -> void:
	validate_btn.pressed.connect(_on_validate_pressed)
	self_test_btn.pressed.connect(_on_self_test_pressed)
	_on_validate_pressed()


func _on_validate_pressed() -> void:
	var folder := path_edit.text.strip_edges()
	var res := CaseValidator.validate_case(folder)
	report_label.text = CaseValidator.format_report(folder, res)


func _on_self_test_pressed() -> void:
	var folder := path_edit.text.strip_edges()
	var data_path := folder.path_join("case_data.json")
	if not FileAccess.file_exists(data_path):
		report_label.text = "Cannot run self-test: missing %s" % data_path
		return

	var broken: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(data_path))
	# Plant 3 deliberate errors in memory (without touching files on disk):
	# 1. Broken clue ID in contradiction
	var contras: Array = broken.get("contradictions", [])
	if not contras.is_empty():
		contras[0]["required_clues"].append("clue_nonexistent_id")
	# 2. Missing translation key
	broken["title_key"] = "KEY_DOES_NOT_EXIST_IN_CSV"
	# 3. Unreachable clue
	var evs: Array = broken.get("evidence", [])
	evs.append({
		"id": "clue_unreachable_planted",
		"name_key": "CASE_000_TITLE",
		"discovery_method": "impossible_method",
		"relevance": "optional",
	})

	var translations := CaseValidator._load_combined_translations(folder.path_join("translations.csv"))
	var dummy_errs: Array[String] = []
	var dialogues := CaseValidator._load_case_dialogues(folder, broken, dummy_errs)
	var res := CaseValidator.validate_case_data(folder, broken, translations, dialogues, false, dummy_errs)
	report_label.text = CaseValidator.format_report("PLANTED-ERROR SELF-TEST", res)
