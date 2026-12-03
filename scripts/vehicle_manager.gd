extends Node
## Global autoload tracking unlocked vehicles for progression and future save/case systems.

signal vehicle_state_changed(vehicle_id: String, is_unlocked: bool)

var _vehicles: Dictionary = {
	"motorcycle": {"name": "Inspector Motorcycle", "unlocked": true},
	"car": {"name": "Police Patrol Car", "unlocked": false},
}


func is_unlocked(vehicle_id: String) -> bool:
	if not _vehicles.has(vehicle_id):
		push_warning("VehicleManager: Unknown vehicle_id '%s'" % vehicle_id)
		return false
	return _vehicles[vehicle_id]["unlocked"]


func get_vehicle_name(vehicle_id: String) -> String:
	if not _vehicles.has(vehicle_id):
		return vehicle_id.capitalize()
	return _vehicles[vehicle_id]["name"]


func get_all_vehicles() -> Dictionary:
	return _vehicles.duplicate(true)


func set_unlocked(vehicle_id: String, unlocked: bool) -> void:
	if not _vehicles.has(vehicle_id):
		push_warning("VehicleManager: Unknown vehicle_id '%s'" % vehicle_id)
		return
	if _vehicles[vehicle_id]["unlocked"] == unlocked:
		return
	_vehicles[vehicle_id]["unlocked"] = unlocked
	vehicle_state_changed.emit(vehicle_id, unlocked)
	print("[VehicleManager] %s -> %s" % [vehicle_id, "UNLOCKED" if unlocked else "LOCKED"])


func toggle_unlocked(vehicle_id: String) -> bool:
	var next_state := not is_unlocked(vehicle_id)
	set_unlocked(vehicle_id, next_state)
	return next_state


func export_state() -> Dictionary:
	var out: Dictionary = {}
	for id in _vehicles.keys():
		out[id] = _vehicles[id]["unlocked"]
	return out


func import_state(state: Dictionary) -> void:
	for id in state.keys():
		if _vehicles.has(id):
			set_unlocked(str(id), bool(state[id]))
