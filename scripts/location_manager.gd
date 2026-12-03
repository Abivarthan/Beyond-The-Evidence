extends Node
## Global autoload storing Velanur location states (locked/unlocked) for barriers, Phase 5 cases, and saves.

signal location_state_changed(location_id: String, is_unlocked: bool)

var _locations: Dictionary = {
	"police_station": {"name": "Velanur Police Station", "unlocked": true},
	"residential_district": {"name": "Residential Streets", "unlocked": true},
	"market_street": {"name": "Market & Shops", "unlocked": true},
	"hospital": {"name": "Velanur Government Hospital", "unlocked": true},
	"mortuary": {"name": "Hospital Mortuary", "unlocked": false},
	"bus_stand": {"name": "Velanur Bus Stand", "unlocked": true},
	"railway_station": {"name": "Velanur Railway Station", "unlocked": true},
	"school": {"name": "Velanur High School", "unlocked": true},
	"temple": {"name": "Velanur Temple", "unlocked": true},
	"park": {"name": "Town Park", "unlocked": true},
	"wedding_hall": {"name": "Sri Vinayaga Kalyana Mandapam", "unlocked": true},
	"tuition_centre": {"name": "Sri Vidya Tuition Centre", "unlocked": true},
	"post_office_house": {"name": "Post Office Street House", "unlocked": true},
	"cinema_hall": {"name": "Annamalai Theatre", "unlocked": true},
	"sub_registrar_office": {"name": "Sub-Registrar & Temple Office", "unlocked": true},
	"river_bridge": {"name": "Maruthaiyaru Bridge & Brick Kiln", "unlocked": true},
	"kannan_nagar": {"name": "Kannan Nagar Apartments", "unlocked": true},
	"crime_scene_warehouse": {"name": "Abandoned Warehouse (Crime Scene 1)", "unlocked": false},
	"crime_scene_farmhouse": {"name": "Outskirts Farmhouse (Crime Scene 2)", "unlocked": true},
}


func is_unlocked(location_id: String) -> bool:
	if not _locations.has(location_id):
		push_warning("LocationManager: Unknown location_id '%s'" % location_id)
		return true
	return _locations[location_id]["unlocked"]


func get_location_name(location_id: String) -> String:
	if not _locations.has(location_id):
		return location_id.capitalize()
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
	return out


func import_state(state: Dictionary) -> void:
	for id in state.keys():
		if _locations.has(id):
			set_unlocked(str(id), bool(state[id]))
