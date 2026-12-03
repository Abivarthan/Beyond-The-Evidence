extends Area3D
## Interactive storefront trigger outside Velanur Boutique (CommercialTextiles).
## Opens OutfitShopUI in "shop" mode; shares owned inventory with Police Station wardrobe.

func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	if LocalizationManager:
		LocalizationManager.language_changed.connect(func(_loc): _refresh_label())
	_refresh_label()


func get_prompt_text() -> String:
	return tr("PROMPT_BOUTIQUE")


func interact_from_player(player_node: Node3D) -> void:
	if player_node and player_node.has_node("HUD"):
		var hud: Node = player_node.get_node("HUD")
		if hud.has_method("open_wardrobe"):
			hud.open_wardrobe("shop")


func _refresh_label() -> void:
	var lbl := get_node_or_null("BoutiqueLabel") as Label3D
	if lbl:
		lbl.text = tr("LOC_BOUTIQUE")


func _on_body_entered(body: Node3D) -> void:
	if body.is_in_group("player") and body.has_method("set_nearby_interact_target"):
		body.set_nearby_interact_target(self)


func _on_body_exited(body: Node3D) -> void:
	if body.is_in_group("player") and body.has_method("clear_nearby_interact_target"):
		body.clear_nearby_interact_target(self)
