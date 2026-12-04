extends Node
## Lightweight Day/Night Cycle & Case Clock Autoload.
## Scale: 36 real minutes = 24 in-game hours (~0.67 in-game min/sec, 1h = 1.5 real min), starting cases at 07:00 AM.
## Automatically pauses during modals, dialogues, inspection, notebook, CCTV, accusation, and cinematics.
## Uses sun rotation, sky/ambient tinting, and shared emissive lamp/window materials (no real-time shadows).

signal time_changed(hour: int, minute: int, formatted_str: String, is_night: bool)
signal day_phase_changed(is_night: bool)

const SCHEDULES_PATH := "res://cases/shop_schedules.json"

var time_minutes: float = 420.0 # 07:00 AM default
var day_count: int = 1
var is_paused_for_modal: bool = false
var _minutes_per_real_sec: float = 0.6667 # 1440 / 2160s = 0.6667 (1 game hour = 1.5 real min)
var _last_emitted_minute: int = -1
var _last_is_night: bool = false
var _schedules_data: Dictionary = {}

var _sun_light: DirectionalLight3D = null
var _world_env: WorldEnvironment = null


func _ready() -> void:
	_load_schedules()
	CaseState.case_loaded.connect(func(_id: String): reset_to_case_morning())


func _process(delta: float) -> void:
	if is_paused_for_modal:
		return
	var prev_total: float = time_minutes
	time_minutes += delta * _minutes_per_real_sec
	if time_minutes >= 1440.0:
		time_minutes -= 1440.0
		day_count += 1

	var cur_min: int = int(time_minutes)
	if cur_min != _last_emitted_minute or absf(time_minutes - prev_total) > 10.0:
		_last_emitted_minute = cur_min
		_apply_world_lighting()
		var night_now: bool = is_night_time()
		if night_now != _last_is_night:
			_last_is_night = night_now
			day_phase_changed.emit(night_now)
			if AudioManager:
				AudioManager.set_ambience("town_night" if night_now else "town_day")
		time_changed.emit(get_hour(), get_minute(), get_formatted_clock(), night_now)


func register_scene_lighting(sun: DirectionalLight3D, env: WorldEnvironment) -> void:
	_sun_light = sun
	_world_env = env
	if _sun_light:
		_sun_light.shadow_enabled = false # Confirmed mobile optimization: zero real-time shadow cost.
	_apply_world_lighting()


func reset_to_case_morning() -> void:
	var start_hr: int = int(_schedules_data.get("case_start_hour", 7))
	var start_mn: int = int(_schedules_data.get("case_start_minute", 0))
	time_minutes = float(start_hr * 60 + start_mn)
	_last_emitted_minute = -1
	_apply_world_lighting()
	time_changed.emit(get_hour(), get_minute(), get_formatted_clock(), is_night_time())


func skip_hours(hours: float) -> void:
	time_minutes += hours * 60.0
	while time_minutes >= 1440.0:
		time_minutes -= 1440.0
		day_count += 1
	_last_emitted_minute = -1
	_apply_world_lighting()
	time_changed.emit(get_hour(), get_minute(), get_formatted_clock(), is_night_time())


func skip_to_morning() -> void:
	if time_minutes >= 420.0:
		day_count += 1
	time_minutes = 420.0
	_last_emitted_minute = -1
	_apply_world_lighting()
	time_changed.emit(get_hour(), get_minute(), get_formatted_clock(), is_night_time())


func get_hour() -> int:
	return (int(time_minutes) / 60) % 24


func get_minute() -> int:
	return int(time_minutes) % 60


func get_formatted_clock() -> String:
	var hr: int = get_hour()
	var mn: int = get_minute()
	var ampm: String = "AM" if hr < 12 else "PM"
	var hr12: int = hr % 12
	if hr12 == 0:
		hr12 = 12
	return "%02d:%02d %s" % [hr12, mn, ampm]


func is_night_time() -> bool:
	var h: int = get_hour()
	return h >= 19 or h < 6


func is_shop_open(shop_id: String) -> bool:
	var shops: Array = _schedules_data.get("shops", [])
	var h: int = get_hour()
	for s in shops:
		if typeof(s) == TYPE_DICTIONARY and str(s.get("id", "")) == shop_id:
			var o_hr: int = int(s.get("open_hour", 6))
			var c_hr: int = int(s.get("close_hour", 22))
			return h >= o_hr and h < c_hr
	return true


func get_shop_hours_text(shop_id: String) -> String:
	for s in _schedules_data.get("shops", []):
		if typeof(s) == TYPE_DICTIONARY and str(s.get("id", "")) == shop_id:
			return "%02d:00 - %02d:00" % [int(s.get("open_hour", 6)), int(s.get("close_hour", 22))]
	return "06:00 - 22:00"


func _apply_world_lighting() -> void:
	var hr_frac: float = time_minutes / 60.0 # 0.0 .. 24.0
	# Map sun altitude cleanly: 06:00 -> sunrise (0 deg), 12:00 -> zenith (-75 deg), 18:00 -> sunset (-170 deg)
	var sun_t: float = clampf((hr_frac - 6.0) / 12.0, 0.0, 1.0)
	var is_day: bool = hr_frac >= 6.0 and hr_frac <= 18.5

	if _sun_light and is_instance_valid(_sun_light):
		if is_day:
			_sun_light.rotation_degrees.x = lerpf(-14.0, -166.0, sun_t)
			var noon_factor: float = sin(sun_t * PI)
			_sun_light.light_energy = lerpf(0.45, 1.18, noon_factor)
			var dawn_col := Color(1.0, 0.78, 0.52, 1.0)
			var noon_col := Color(1.0, 0.95, 0.84, 1.0)
			_sun_light.light_color = dawn_col.lerp(noon_col, noon_factor)
		else:
			_sun_light.rotation_degrees.x = -35.0
			_sun_light.light_energy = 0.28
			_sun_light.light_color = Color(0.50, 0.62, 0.88, 1.0)

	if _world_env and is_instance_valid(_world_env) and _world_env.environment:
		var env: Environment = _world_env.environment
		if is_day:
			var noon_factor: float = sin(sun_t * PI)
			env.ambient_light_energy = lerpf(0.52, 0.72, noon_factor)
			env.ambient_light_color = Color(0.92, 0.80, 0.68, 1.0).lerp(Color(0.86, 0.82, 0.74, 1.0), noon_factor)
		else:
			env.ambient_light_energy = 0.36
			env.ambient_light_color = Color(0.28, 0.35, 0.52, 1.0)

	# Shared emissive lights & dusk ground pools turn on cleanly at dusk/night
	var is_dusk_or_night: bool = (hr_frac >= 17.75 or hr_frac < 6.0)
	var is_full_night: bool = (hr_frac >= 18.5 or hr_frac < 5.75)
	var lamp_energy: float = 1.75 if is_full_night else (1.05 if is_dusk_or_night else 0.0)
	var pool_alpha: float = 0.44 if is_full_night else (0.26 if is_dusk_or_night else 0.0)
	var bulb_mat: StandardMaterial3D = null
	var pool_mat: StandardMaterial3D = null
	if ResourceLoader.exists("res://town/town_dressing.gd"):
		var td: Variant = load("res://town/town_dressing.gd")
		if td and td.has_method("get_shared_lamp_bulb_material"):
			bulb_mat = td.get_shared_lamp_bulb_material()
		if td and td.has_method("get_shared_lamp_pool_material"):
			pool_mat = td.get_shared_lamp_pool_material()
	if bulb_mat:
		bulb_mat.emission_energy_multiplier = lamp_energy
	if pool_mat:
		pool_mat.albedo_color = Color(1.0, 0.86, 0.58, pool_alpha)
	var win_mat: StandardMaterial3D = null
	if ResourceLoader.exists("res://town/modular_building.gd"):
		var mb = load("res://town/modular_building.gd")
		if mb and mb.has_method("get_shared_window_material"):
			win_mat = mb.get_shared_window_material()
	if win_mat:
		win_mat.emission_energy_multiplier = lamp_energy * 0.75


func _load_schedules() -> void:
	if not FileAccess.file_exists(SCHEDULES_PATH):
		return
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(SCHEDULES_PATH))
	if typeof(parsed) == TYPE_DICTIONARY:
		_schedules_data = parsed
		var mins_per_day: float = float(_schedules_data.get("real_minutes_per_full_day", 36.0))
		if mins_per_day > 1.0:
			_minutes_per_real_sec = 1440.0 / (mins_per_day * 60.0)


func serialize() -> Dictionary:
	return {
		"time_minutes": time_minutes,
		"day_count": day_count,
	}


func restore(data: Dictionary) -> void:
	time_minutes = float(data.get("time_minutes", 420.0))
	day_count = maxi(1, int(data.get("day_count", 1)))
	_last_emitted_minute = -1
	_apply_world_lighting()
	time_changed.emit(get_hour(), get_minute(), get_formatted_clock(), is_night_time())
