@tool
extends StaticBody3D
## Reusable barrier that blocks entry while a location is locked in LocationManager.

@export var location_id: String = "mortuary"
@export var barrier_size: Vector3 = Vector3(6.0, 3.0, 0.5):
	set(value):
		barrier_size = Vector3(maxf(1.0, value.x), maxf(1.0, value.y), maxf(0.2, value.z))
		_apply_dimensions()


func _ready() -> void:
	_apply_dimensions()
	if Engine.is_editor_hint():
		return

	LocationManager.location_state_changed.connect(_on_location_state_changed)
	LocalizationManager.language_changed.connect(func(_loc): _refresh_state())
	_refresh_state()


func _apply_dimensions() -> void:
	if not is_inside_tree():
		return
	var col_shape := get_node_or_null("CollisionShape3D") as CollisionShape3D
	var mesh := get_node_or_null("BarrierMesh") as MeshInstance3D
	var label := get_node_or_null("Label3D") as Label3D

	if col_shape and col_shape.shape is BoxShape3D:
		(col_shape.shape as BoxShape3D).size = barrier_size
		col_shape.position = Vector3(0.0, barrier_size.y * 0.5, 0.0)

	if mesh and mesh.mesh is BoxMesh:
		(mesh.mesh as BoxMesh).size = barrier_size
		mesh.position = Vector3(0.0, barrier_size.y * 0.5, 0.0)

	if label:
		label.position = Vector3(0.0, barrier_size.y + 0.7, 0.0)


func _on_location_state_changed(changed_id: String, _is_unlocked: bool) -> void:
	if changed_id == location_id:
		_refresh_state()


func _refresh_state() -> void:
	var unlocked := LocationManager.is_unlocked(location_id)
	visible = not unlocked

	var col_shape := get_node_or_null("CollisionShape3D") as CollisionShape3D
	if col_shape:
		col_shape.set_deferred("disabled", unlocked)

	var label := get_node_or_null("Label3D") as Label3D
	if label:
		label.text = tr("UI_BARRIER_LOCKED_FMT") % LocationManager.get_location_name(location_id)
