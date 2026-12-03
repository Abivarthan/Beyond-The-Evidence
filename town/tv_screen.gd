extends StaticBody3D
## Cheap 3D Town TV prop with Label3D screen display (no SubViewport overhead).
## Shows standby loop between/before cases, or Breaking News once Case 1 is solved.

@onready var screen_mesh: MeshInstance3D = $ScreenFace
@onready var screen_label: Label3D = $ScreenLabel
@onready var interact_area: Area3D = $InteractArea

static var _mat_standby: StandardMaterial3D = null
static var _mat_breaking: StandardMaterial3D = null


func _ready() -> void:
	interact_area.body_entered.connect(_on_body_entered)
	interact_area.body_exited.connect(_on_body_exited)
	SaveManager.save_state_changed.connect(_refresh_display)
	CaseState.case_solved_triggered.connect(func(_s): _refresh_display())
	LocalizationManager.language_changed.connect(func(_l): _refresh_display())
	_refresh_display()


func get_prompt_text() -> String:
	if SaveManager.is_case_completed("case_001"):
		return tr("PROMPT_WATCH_NEWS")
	return tr("PROMPT_TV_STANDBY")


func interact_from_player(player_node: Node3D) -> void:
	if not player_node or not player_node.has_node("HUD"):
		return
	var hud: Node = player_node.get_node("HUD")
	if SaveManager.is_case_completed("case_001"):
		if hud.has_method("open_latest_solved_news"):
			hud.open_latest_solved_news()
	else:
		if hud.has_method("show_feedback"):
			hud.show_feedback(tr("TV_STANDBY_MSG"), 3.0)


func _refresh_display() -> void:
	var solved: bool = SaveManager.is_case_completed("case_001")
	if _mat_standby == null:
		_mat_standby = StandardMaterial3D.new()
		_mat_standby.albedo_color = Color(0.14, 0.24, 0.36, 1.0)
	if _mat_breaking == null:
		_mat_breaking = StandardMaterial3D.new()
		_mat_breaking.albedo_color = Color(0.45, 0.1, 0.12, 1.0)

	if screen_mesh:
		screen_mesh.set_surface_override_material(0, _mat_breaking if solved else _mat_standby)
	if screen_label:
		if solved:
			screen_label.modulate = Color(1.0, 0.9, 0.48, 1.0)
			screen_label.text = "%s\n%s" % [tr("NEWS_TICKER_BANNER"), tr("C001_NEWS_TV_SHORT")]
		else:
			screen_label.modulate = Color(0.7, 0.88, 1.0, 1.0)
			screen_label.text = tr("TV_SCREEN_STANDBY")


func _on_body_entered(body: Node3D) -> void:
	if body.is_in_group("player") and body.has_method("set_nearby_interact_target"):
		body.set_nearby_interact_target(self)


func _on_body_exited(body: Node3D) -> void:
	if body.is_in_group("player") and body.has_method("clear_nearby_interact_target"):
		body.clear_nearby_interact_target(self)
