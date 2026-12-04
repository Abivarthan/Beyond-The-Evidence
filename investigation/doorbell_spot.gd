extends Area3D
## House doorbell spot: triggers a resident NPC to walk out and talk when interacted with.

@export var resident_npc_path: NodePath

@onready var bell_label: Label3D = $Label3D

var _resident: Node = null


func _ready() -> void:
	if not resident_npc_path.is_empty():
		_resident = get_node_or_null(resident_npc_path)

	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	LocalizationManager.language_changed.connect(_on_language_changed)
	_refresh_label()


func get_prompt_text() -> String:
	return tr("UI_PROMPT_BELL")


func interact_from_player(player_node: Node3D) -> void:
	if AudioManager:
		AudioManager.play_sfx("doorbell")
	if _resident == null and not resident_npc_path.is_empty():
		_resident = get_node_or_null(resident_npc_path)
	if _resident and _resident.has_method("ring_doorbell"):
		_resident.ring_doorbell(player_node)


func _on_language_changed(_locale: String) -> void:
	_refresh_label()


func _refresh_label() -> void:
	if bell_label:
		bell_label.text = tr("UI_RING_BELL")
		bell_label.font_size = 30
		bell_label.outline_size = 10
		bell_label.outline_modulate = Color(0.06, 0.08, 0.12, 1.0)
		bell_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		bell_label.width = 320.0
		bell_label.visibility_range_end = 8.5


func _on_body_entered(body: Node3D) -> void:
	if body.is_in_group("player") and body.has_method("set_nearby_interact_target"):
		body.set_nearby_interact_target(self)


func _on_body_exited(body: Node3D) -> void:
	if body.is_in_group("player") and body.has_method("clear_nearby_interact_target"):
		body.clear_nearby_interact_target(self)
