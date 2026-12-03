extends Area3D
## Interactive Wardrobe trigger inside the Police Station.
## Opens the shared Outfit / Wardrobe UI directly on the owned wardrobe tab.

func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)


func get_prompt_text() -> String:
	return tr("PROMPT_WARDROBE")


func interact_from_player(player_node: Node3D) -> void:
	if player_node and player_node.has_node("HUD"):
		var hud: Node = player_node.get_node("HUD")
		if hud.has_method("open_wardrobe"):
			hud.open_wardrobe("wardrobe")


func _on_body_entered(body: Node3D) -> void:
	if body.is_in_group("player") and body.has_method("set_nearby_interact_target"):
		body.set_nearby_interact_target(self)


func _on_body_exited(body: Node3D) -> void:
	if body.is_in_group("player") and body.has_method("clear_nearby_interact_target"):
		body.clear_nearby_interact_target(self)
