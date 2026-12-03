extends Node3D
## Phase 2-4 Velanur controller: spawns player, localizes landmark labels, and handles debug toggles.

@onready var player: CharacterBody3D = $Player
@onready var player_spawn: Marker3D = $PoliceStation/PlayerSpawn
@onready var hud: CanvasLayer = $Player/HUD
@onready var station_label: Label3D = $PoliceStation/StationLabel
@onready var park_label: Label3D = $Landmarks/ParkArea/ParkLabel
@onready var market_label: Label3D = $Landmarks/MarketArea/MarketLabel
@onready var sun_light: DirectionalLight3D = $DirectionalLight3D
@onready var world_env: WorldEnvironment = $WorldEnvironment


func _ready() -> void:
	if player and player_spawn:
		player.global_position = player_spawn.global_position

	if TimeManager:
		TimeManager.register_scene_lighting(sun_light, world_env)

	if hud and hud.has_signal("debug_lock_toggled"):
		hud.debug_lock_toggled.connect(_on_debug_lock_toggled)
	if hud and hud.has_signal("debug_car_toggled"):
		hud.debug_car_toggled.connect(_on_debug_car_toggled)
	if hud and hud.has_signal("debug_flag_toggled"):
		hud.debug_flag_toggled.connect(_on_debug_flag_toggled)

	LocalizationManager.language_changed.connect(func(_loc): _refresh_town_labels())
	_refresh_town_labels()
	if hud and hud.has_method("open_start_menu"):
		hud.call_deferred("open_start_menu")


func _unhandled_input(event: InputEvent) -> void:
	if not OS.is_debug_build():
		return
	if event.is_action_pressed("debug_toggle_lock"):
		_on_debug_lock_toggled()
	elif event.is_action_pressed("debug_toggle_car"):
		_on_debug_car_toggled()
	elif event.is_action_pressed("debug_toggle_flag"):
		_on_debug_flag_toggled()


func _refresh_town_labels() -> void:
	if station_label:
		station_label.text = tr("LOC_POLICE_STATION")
	if park_label:
		park_label.text = tr("LOC_PARK")
	if market_label:
		market_label.text = tr("LOC_MARKET")

	for spot in get_tree().get_nodes_in_group("parking_spot"):
		var lbl := spot.get_node_or_null("Label3D") as Label3D
		if lbl:
			lbl.text = tr("LOC_PARKING")


func _on_debug_lock_toggled() -> void:
	var mortuary_open := LocationManager.toggle_unlocked("mortuary")
	LocationManager.set_unlocked("crime_scene_warehouse", mortuary_open)
	if hud and hud.has_method("show_feedback"):
		var status := tr("UI_STATUS_UNLOCKED") if mortuary_open else tr("UI_STATUS_LOCKED")
		hud.show_feedback(tr("UI_DBG_LOCK_FMT") % status)


func _on_debug_car_toggled() -> void:
	var car_open := VehicleManager.toggle_unlocked("car")
	if hud and hud.has_method("show_feedback"):
		var status := tr("UI_STATUS_UNLOCKED") if car_open else tr("UI_STATUS_LOCKED")
		hud.show_feedback(tr("UI_DBG_CAR_FMT") % status)


func _on_debug_flag_toggled() -> void:
	var flag_on := DialogueManager.toggle_flag("found_evidence_test")
	if hud and hud.has_method("show_feedback"):
		var status := tr("UI_STATUS_ON") if flag_on else tr("UI_STATUS_OFF")
		hud.show_feedback(tr("UI_DBG_FLAG_FMT") % status)
