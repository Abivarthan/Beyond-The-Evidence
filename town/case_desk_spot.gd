extends Area3D
## Interactive Case Desk trigger inside Velanur Police Station.
## Opens Case Registration during complaint arrival, Accusation during active case, or Campaign Menu between cases.

func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)


func get_prompt_text() -> String:
	if SaveManager.complaint_stage == "pending_arrival" or SaveManager.complaint_stage == "arrived_at_desk":
		return tr("PROMPT_DESK_TALK_COMPLAINANT")
	if SaveManager.complaint_stage == "complaint_taken":
		return tr("PROMPT_DESK_REGISTER")
	if not CaseState.active_case_id.is_empty():
		return tr("PROMPT_DESK_ACCUSE")
	return tr("PROMPT_DESK_MENU")


func interact_from_player(player_node: Node3D) -> void:
	if not player_node or not player_node.has_node("HUD"):
		return
	var hud: Node = player_node.get_node("HUD")
	if SaveManager.complaint_stage == "pending_arrival" or SaveManager.complaint_stage == "arrived_at_desk":
		if hud.has_method("show_feedback"):
			hud.show_feedback(tr("OBJ_TALK_MUTHU_DESK"), 3.5)
		return
	if SaveManager.complaint_stage == "complaint_taken":
		if hud.has_method("open_case_registration"):
			hud.open_case_registration(SaveManager.pending_complaint_case_id)
		return
	if CaseState.active_case_id.is_empty():
		if hud.has_method("open_start_menu"):
			hud.open_start_menu()
	else:
		if hud.has_method("open_accusation"):
			hud.open_accusation()


func _on_body_entered(body: Node3D) -> void:
	if body.is_in_group("player") and body.has_method("set_nearby_interact_target"):
		body.set_nearby_interact_target(self)


func _on_body_exited(body: Node3D) -> void:
	if body.is_in_group("player") and body.has_method("clear_nearby_interact_target"):
		body.clear_nearby_interact_target(self)
