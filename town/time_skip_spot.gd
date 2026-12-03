extends Area3D
## Interactive Police Station Time-Skip Spot (waiting bench) so players never wait around at closed hours.

func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)


func get_prompt_text() -> String:
	return tr("PROMPT_TIME_SKIP")


func interact_from_player(player_node: Node3D) -> void:
	TimeManager.skip_hours(2.0)
	AudioManager.play_sfx("ui_tap")
	if player_node and player_node.has_method("show_hud_feedback"):
		player_node.show_hud_feedback(tr("TIME_SKIPPED_FMT") % TimeManager.get_formatted_clock())


func _on_body_entered(body: Node3D) -> void:
	if body.is_in_group("player") and body.has_method("set_nearby_interact_target"):
		body.set_nearby_interact_target(self)


func _on_body_exited(body: Node3D) -> void:
	if body.is_in_group("player") and body.has_method("clear_nearby_interact_target"):
		body.clear_nearby_interact_target(self)
