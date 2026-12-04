@tool
extends Marker3D
## Visual placeholder marker for future Phase 4 doorbells and shop counters.

static var _shared_spot_materials: Dictionary = {}

@export_enum("Doorbell", "Counter", "Desk", "Wardrobe") var spot_type: String = "Doorbell":
	set(value):
		spot_type = value
		_update_visual()

@export var spot_note: String = "":
	set(value):
		spot_note = value
		_update_visual()

@export var spot_note_key: String = "":
	set(value):
		spot_note_key = value
		_update_visual()


func _ready() -> void:
	if not Engine.is_editor_hint() and has_node("/root/LocalizationManager"):
		LocalizationManager.language_changed.connect(func(_loc): _update_visual())
	_update_visual()
	set_process(not Engine.is_editor_hint())


func _process(_delta: float) -> void:
	var label := get_node_or_null("Label3D") as Label3D
	if label == null:
		return
	var p := get_tree().get_first_node_in_group("player") as Node3D
	if p == null:
		label.visible = true
		return
	var dist_sq: float = global_position.distance_squared_to(p.global_position)
	# Only display interactive bench/desk spot labels up close so they never clip at screen edges.
	label.visible = dist_sq <= 42.25 # 6.5m radius


func _update_visual() -> void:
	if not is_inside_tree():
		return
	var label := get_node_or_null("Label3D") as Label3D
	var marker_mesh := get_node_or_null("MarkerMesh") as MeshInstance3D

	if label:
		var type_label := spot_type
		if not Engine.is_editor_hint():
			match spot_type:
				"Doorbell":
					type_label = tr("SPOT_DOORBELL")
				"Counter":
					type_label = tr("SPOT_COUNTER")
				"Desk":
					type_label = tr("SPOT_DESK")
				"Wardrobe":
					type_label = tr("SPOT_WARDROBE")

		var note_text := spot_note
		if not Engine.is_editor_hint() and not spot_note_key.is_empty():
			note_text = tr(spot_note_key)
		var suffix := (" - " + note_text) if not note_text.is_empty() else ""
		label.text = "[%s]%s" % [type_label, suffix]
		label.font_size = 30
		label.outline_size = 10
		label.outline_modulate = Color(0.06, 0.08, 0.12, 1.0)
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.width = 320.0
		label.visibility_range_end = 7.5

	if marker_mesh:
		marker_mesh.set_surface_override_material(0, _get_spot_material(spot_type))


static func _get_spot_material(type_name: String) -> StandardMaterial3D:
	if not _shared_spot_materials.has(type_name):
		var mat := StandardMaterial3D.new()
		match type_name:
			"Doorbell":
				mat.albedo_color = Color(0.25, 0.85, 1.0, 1.0)
			"Counter":
				mat.albedo_color = Color(1.0, 0.72, 0.20, 1.0)
			"Desk":
				mat.albedo_color = Color(0.35, 0.95, 0.45, 1.0)
			"Wardrobe":
				mat.albedo_color = Color(0.85, 0.45, 1.0, 1.0)
		_shared_spot_materials[type_name] = mat
	return _shared_spot_materials[type_name]
