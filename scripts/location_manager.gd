extends Node
## Global autoload storing Velanur location states, map coordinates, discovery tracking,
## active destination beacon, and spoiler-free public map markers for Minimap & Full Map.
## Preserves full SaveManager v2 backward compatibility.

signal location_state_changed(location_id: String, is_unlocked: bool)
signal location_discovered(location_id: String)
signal destination_pin_changed()
signal minimap_orientation_changed(north_up: bool)

const MAP_META_PATH := "res://assets/map/velanur_map.json"
const SETTINGS_PATH := "user://settings.cfg"

var map_world_min: Vector2 = Vector2(-130.0, -115.0)
var map_world_max: Vector2 = Vector2(130.0, 115.0)

var minimap_north_up: bool = false
var has_destination_pin: bool = false
var destination_pin_world: Vector2 = Vector2.ZERO
var destination_pin_name_key: String = "UI_MAP_CUSTOM_PIN"
var discovered_locations: Dictionary = {}

var _locations: Dictionary = {
	"police_station": {"name": "Velanur Police Station", "name_key": "LOC_POLICE_STATION", "unlocked": true, "pos": Vector2(-20.0, -20.0), "kind": "police", "priority": 100, "secret_until_unlocked": false},
	"market_street": {"name": "Market & Shops", "name_key": "LOC_MARKET_DISTRICT", "unlocked": true, "pos": Vector2(22.0, 48.0), "kind": "shop", "priority": 90, "secret_until_unlocked": false},
	"residential_district": {"name": "Residential Streets", "name_key": "LOC_RESIDENTIAL_DIST", "unlocked": true, "pos": Vector2(-34.0, -40.0), "kind": "district", "priority": 65, "secret_until_unlocked": false},
	"hospital": {"name": "Velanur Government Hospital", "name_key": "LOC_HOSPITAL", "unlocked": true, "pos": Vector2(90.0, -18.0), "kind": "service", "priority": 92, "secret_until_unlocked": false},
	"mortuary": {"name": "Hospital Mortuary", "name_key": "LOC_MORTUARY", "unlocked": false, "pos": Vector2(90.0, -48.0), "kind": "service", "priority": 82, "secret_until_unlocked": false},
	"bus_stand": {"name": "Velanur Bus Stand", "name_key": "LOC_BUS_STAND", "unlocked": true, "pos": Vector2(-72.0, 18.0), "kind": "landmark", "priority": 92, "secret_until_unlocked": false},
	"railway_station": {"name": "Velanur Railway Station", "name_key": "LOC_RAILWAY_STATION", "unlocked": true, "pos": Vector2(0.0, -92.0), "kind": "landmark", "priority": 94, "secret_until_unlocked": false},
	"school": {"name": "Velanur High School", "name_key": "LOC_SCHOOL", "unlocked": true, "pos": Vector2(-78.0, -48.0), "kind": "landmark", "priority": 80, "secret_until_unlocked": false},
	"temple": {"name": "Velanur Temple", "name_key": "LOC_TEMPLE", "unlocked": true, "pos": Vector2(0.0, 76.0), "kind": "landmark", "priority": 90, "secret_until_unlocked": false},
	"park": {"name": "Town Park", "name_key": "LOC_PARK", "unlocked": true, "pos": Vector2(-40.0, 44.0), "kind": "landmark", "priority": 84, "secret_until_unlocked": false},
	"wedding_hall": {"name": "Sri Vinayaga Kalyana Mandapam", "name_key": "LOC_WEDDING_HALL", "unlocked": true, "pos": Vector2(64.0, 48.0), "kind": "landmark", "priority": 60, "secret_until_unlocked": false},
	"tuition_centre": {"name": "Sri Vidya Tuition Centre", "name_key": "LOC_TUITION_CENTRE", "unlocked": true, "pos": Vector2(-50.0, -68.0), "kind": "landmark", "priority": 55, "secret_until_unlocked": false},
	"post_office_house": {"name": "Post Office Street House", "name_key": "LOC_POST_OFFICE_HOUSE", "unlocked": true, "pos": Vector2(-78.0, -4.0), "kind": "district", "priority": 52, "secret_until_unlocked": false},
	"cinema_hall": {"name": "Annamalai Theatre", "name_key": "LOC_CINEMA_HALL", "unlocked": true, "pos": Vector2(-60.0, 62.0), "kind": "landmark", "priority": 78, "secret_until_unlocked": false},
	"sub_registrar_office": {"name": "Sub-Registrar & Temple Office", "name_key": "LOC_SUB_REGISTRAR", "unlocked": true, "pos": Vector2(-24.0, 74.0), "kind": "service", "priority": 56, "secret_until_unlocked": false},
	"river_bridge": {"name": "Maruthaiyaru Bridge & Brick Kiln", "name_key": "LOC_RIVER_BRIDGE", "unlocked": true, "pos": Vector2(-104.0, 86.0), "kind": "landmark", "priority": 58, "secret_until_unlocked": false},
	"kannan_nagar": {"name": "Kannan Nagar Apartments", "name_key": "LOC_KANNAN_NAGAR", "unlocked": true, "pos": Vector2(72.0, -76.0), "kind": "district", "priority": 58, "secret_until_unlocked": false},
	"crime_scene_warehouse": {"name": "Abandoned Warehouse", "name_key": "LOC_WAREHOUSE", "unlocked": false, "pos": Vector2(100.0, 76.0), "kind": "crime", "priority": 98, "secret_until_unlocked": true},
	"crime_scene_farmhouse": {"name": "Outskirts Farmhouse", "name_key": "LOC_FARMHOUSE", "unlocked": true, "pos": Vector2(-102.0, -78.0), "kind": "crime", "priority": 88, "secret_until_unlocked": true},
}

# Public bazaar shops visible by default (not spoilers) for crisp close-zoom street labels
const PUBLIC_BAZAAR_PINS: Array[Dictionary] = [
	{"id": "bazaar_tea", "name_key": "LOC_C001_TEA_SHOP", "pos": Vector2(16.0, -14.0), "kind": "shop", "priority": 74},
	{"id": "bazaar_store", "name_key": "LOC_C001_STORE", "pos": Vector2(31.0, -14.0), "kind": "shop", "priority": 72},
	{"id": "bazaar_medical", "name_key": "LOC_C001_MEDICAL", "pos": Vector2(47.0, -14.0), "kind": "shop", "priority": 70},
	{"id": "bazaar_petrol", "name_key": "LOC_C001_PETROL", "pos": Vector2(-60.0, -14.0), "kind": "service", "priority": 76},
	{"id": "bazaar_bakery", "name_key": "LOC_BAKERY", "pos": Vector2(-22.0, 14.0), "kind": "shop", "priority": 64},
	{"id": "bazaar_boutique", "name_key": "LOC_BOUTIQUE", "pos": Vector2(33.0, 14.0), "kind": "shop", "priority": 62},
	{"id": "bazaar_library", "name_key": "Town Public Library", "pos": Vector2(-34.0, -14.0), "kind": "landmark", "priority": 60},
	{"id": "bazaar_annapoorna", "name_key": "Annapoorna Hotel", "pos": Vector2(26.0, -14.0), "kind": "shop", "priority": 60},
	{"id": "bazaar_park", "name_key": "LOC_PARK", "pos": Vector2(-40.0, 44.0), "kind": "landmark", "priority": 58},
]


func _ready() -> void:
	_load_map_meta()
	_load_map_prefs()
	_seed_default_discovered()


func _load_map_meta() -> void:
	if not FileAccess.file_exists(MAP_META_PATH):
		return
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(MAP_META_PATH))
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	var d: Dictionary = parsed
	var wmin: Array = d.get("world_min", [-130.0, -115.0])
	var wmax: Array = d.get("world_max", [130.0, 115.0])
	if wmin.size() >= 2 and wmax.size() >= 2:
		map_world_min = Vector2(float(wmin[0]), float(wmin[1]))
		map_world_max = Vector2(float(wmax[0]), float(wmax[1]))


func _load_map_prefs() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) == OK:
		minimap_north_up = bool(cfg.get_value("map", "north_up", false))


func set_minimap_north_up(north_up: bool) -> void:
	if minimap_north_up == north_up:
		return
	minimap_north_up = north_up
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS_PATH)
	cfg.set_value("map", "north_up", minimap_north_up)
	cfg.save(SETTINGS_PATH)
	minimap_orientation_changed.emit(minimap_north_up)


func _seed_default_discovered() -> void:
	discovered_locations["police_station"] = true
	for id in _locations.keys():
		var info: Dictionary = _locations[id]
		if bool(info.get("unlocked", false)) and not bool(info.get("secret_until_unlocked", false)):
			discovered_locations[id] = true


func update_player_proximity(world_pos: Vector3) -> void:
	var p2 := Vector2(world_pos.x, world_pos.z)
	for id in _locations.keys():
		if bool(discovered_locations.get(id, false)):
			continue
		var info: Dictionary = _locations[id]
		if bool(info.get("secret_until_unlocked", false)) and not bool(info.get("unlocked", false)):
			continue
		var lp: Vector2 = info.get("pos", Vector2.ZERO)
		if p2.distance_squared_to(lp) <= 576.0: # 24m discovery radius
			discovered_locations[id] = true
			location_discovered.emit(id)


func set_destination_pin(world_xz: Vector2, label_key: String = "UI_MAP_CUSTOM_PIN") -> void:
	has_destination_pin = true
	destination_pin_world = world_xz
	destination_pin_name_key = label_key
	destination_pin_changed.emit()


func clear_destination_pin() -> void:
	if not has_destination_pin:
		return
	has_destination_pin = false
	destination_pin_world = Vector2.ZERO
	destination_pin_name_key = "UI_MAP_CUSTOM_PIN"
	destination_pin_changed.emit()


func world_to_map_uv(world_xz: Vector2) -> Vector2:
	var span := map_world_max - map_world_min
	if absf(span.x) < 1.0 or absf(span.y) < 1.0:
		return Vector2(0.5, 0.5)
	return Vector2(
		(world_xz.x - map_world_min.x) / span.x,
		(world_xz.y - map_world_min.y) / span.y
	)


func map_uv_to_world(uv: Vector2) -> Vector2:
	var span := map_world_max - map_world_min
	return Vector2(
		map_world_min.x + uv.x * span.x,
		map_world_min.y + uv.y * span.y
	)


func get_visible_map_markers() -> Array[Dictionary]:
	## Returns public, spoiler-free markers (unlocked locations, known locked buildings,
	## public bazaar landmarks, and public crime_scene marker ONLY after case registration).
	var out: Array[Dictionary] = []
	var active_case_id: String = ""
	var active_crime_loc_id: String = ""
	var active_crime_pos := Vector2.ZERO
	var has_active_crime_pos: bool = false

	if has_node("/root/CaseState"):
		var cs := get_node("/root/CaseState")
		active_case_id = str(cs.get("active_case_id"))
		if not active_case_id.is_empty():
			var cdata: Variant = cs.get("active_case_data")
			if typeof(cdata) == TYPE_DICTIONARY:
				var cdict: Dictionary = cdata
				active_crime_loc_id = str(cdict.get("crime_location_id", ""))
				var cs_block: Variant = cdict.get("crime_scene", cdict.get("crime_scene_area", {}))
				if typeof(cs_block) == TYPE_DICTIONARY:
					var pos_arr: Variant = (cs_block as Dictionary).get("position", [])
					if typeof(pos_arr) == TYPE_ARRAY and (pos_arr as Array).size() >= 3:
						var arr: Array = pos_arr
						active_crime_pos = Vector2(float(arr[0]), float(arr[2]))
						has_active_crime_pos = true

	for id in _locations.keys():
		var info: Dictionary = _locations[id]
		var unlocked: bool = bool(info.get("unlocked", false))
		var secret: bool = bool(info.get("secret_until_unlocked", false))
		var is_active_target: bool = (not active_case_id.is_empty() and id == active_crime_loc_id)
		# Anti-spoiler gate: never display secret locations until unlocked or publicly registered in active case.
		if secret and not unlocked and not is_active_target:
			continue
		var name_key: String = str(info.get("name_key", ""))
		var display_name: String = tr(name_key) if not name_key.is_empty() else str(info.get("name", id))
		out.append({
			"id": id,
			"label": display_name,
			"name_key": name_key,
			"pos": info.get("pos", Vector2.ZERO),
			"kind": str(info.get("kind", "landmark")),
			"locked": not unlocked,
			"is_case": is_active_target,
			"priority": 100 if is_active_target else int(info.get("priority", 60)),
		})

	for bp in PUBLIC_BAZAAR_PINS:
		var bkey: String = str(bp.get("name_key", ""))
		out.append({
			"id": str(bp.get("id", "")),
			"label": tr(bkey) if not bkey.is_empty() else "",
			"name_key": bkey,
			"pos": bp.get("pos", Vector2.ZERO),
			"kind": str(bp.get("kind", "shop")),
			"locked": false,
			"is_case": false,
			"priority": int(bp.get("priority", 65)),
		})

	if has_active_crime_pos:
		var crime_label: String = tr("UI_MAP_LEGEND_CASE")
		if not active_crime_loc_id.is_empty() and _locations.has(active_crime_loc_id):
			var lk: String = str(_locations[active_crime_loc_id].get("name_key", ""))
			if not lk.is_empty():
				crime_label = "%s (%s)" % [tr("UI_MAP_LEGEND_CASE"), tr(lk)]
		out.append({
			"id": "_active_case_scene",
			"label": crime_label,
			"name_key": "UI_MAP_LEGEND_CASE",
			"pos": active_crime_pos,
			"kind": "active_case",
			"locked": false,
			"is_case": true,
			"priority": 120,
		})

	return out


func is_unlocked(location_id: String) -> bool:
	if not _locations.has(location_id):
		push_warning("LocationManager: Unknown location_id '%s'" % location_id)
		return true
	return _locations[location_id]["unlocked"]


func get_location_name(location_id: String) -> String:
	if not _locations.has(location_id):
		return location_id.capitalize()
	var nk: String = str(_locations[location_id].get("name_key", ""))
	if not nk.is_empty():
		return tr(nk)
	return _locations[location_id]["name"]


func get_all_locations() -> Dictionary:
	return _locations.duplicate(true)


func set_unlocked(location_id: String, unlocked: bool) -> void:
	if not _locations.has(location_id):
		push_warning("LocationManager: Unknown location_id '%s'" % location_id)
		return
	if _locations[location_id]["unlocked"] == unlocked:
		return
	_locations[location_id]["unlocked"] = unlocked
	if unlocked:
		discovered_locations[location_id] = true
	location_state_changed.emit(location_id, unlocked)
	print("[LocationManager] %s -> %s" % [location_id, "UNLOCKED" if unlocked else "LOCKED"])


func toggle_unlocked(location_id: String) -> bool:
	var next_state := not is_unlocked(location_id)
	set_unlocked(location_id, next_state)
	return next_state


func export_state() -> Dictionary:
	var out: Dictionary = {}
	for id in _locations.keys():
		out[id] = _locations[id]["unlocked"]
	out["_discovered"] = discovered_locations.duplicate(true)
	return out


func import_state(state: Dictionary) -> void:
	discovered_locations.clear()
	for id in state.keys():
		if str(id) == "_discovered":
			if typeof(state[id]) == TYPE_DICTIONARY:
				discovered_locations = (state[id] as Dictionary).duplicate(true)
		elif _locations.has(id):
			set_unlocked(str(id), bool(state[id]))
	_seed_default_discovered()
