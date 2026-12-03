extends Area3D
## Reusable trigger zone that switches the player into first-person investigation mode.

## Emitted when the player enters this zone (later phases hook evidence/cinematics here).
signal scene_entered(area_name: String, player: Node3D)
## Emitted when the player exits this zone.
signal scene_exited(area_name: String, player: Node3D)

@export var area_name: String = "Crime Scene"


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)


func _on_body_entered(body: Node3D) -> void:
	if not body.is_in_group("player"):
		return
	var cam_manager := body.get_node_or_null("CameraManager")
	if cam_manager and cam_manager.has_method("enter_crime_scene"):
		cam_manager.enter_crime_scene()
	if AudioManager:
		AudioManager.set_music("tense_scene")
		AudioManager.set_ambience("crime_scene")
	scene_entered.emit(area_name, body)


func _on_body_exited(body: Node3D) -> void:
	if not body.is_in_group("player"):
		return
	var cam_manager := body.get_node_or_null("CameraManager")
	if cam_manager and cam_manager.has_method("exit_crime_scene"):
		cam_manager.exit_crime_scene()
	if AudioManager:
		AudioManager.set_music("calm_town" if CaseState.active_case_id.is_empty() else "investigation")
		if TimeManager:
			AudioManager.set_ambience("town_night" if TimeManager.is_night_time() else "town_day")
	scene_exited.emit(area_name, body)
