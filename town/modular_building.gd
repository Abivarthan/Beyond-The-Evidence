@tool
extends StaticBody3D
## Upgraded stylized low-poly Tamil Nadu modular building script.
## Preserves all Phase 2 collisions & PlaceholderSpots while adding shared-material rooftops,
## shop awnings, temple gopuram tiers + stripes, emissive night windows, and bilingual signboards.

static var _shared_materials: Dictionary = {}
static var _shared_window_mat: StandardMaterial3D = null
static var _tamil_font: Font = preload("res://UI/tamil_fallback_font.tres")

@export var building_label: String = "Building":
	set(value):
		building_label = value
		_apply_visuals()

@export var label_translation_key: String = "":
	set(value):
		label_translation_key = value
		_apply_visuals()

@export var building_size: Vector3 = Vector3(8.0, 4.0, 8.0):
	set(value):
		building_size = Vector3(maxf(2.0, value.x), maxf(2.0, value.y), maxf(2.0, value.z))
		_apply_visuals()

@export var building_color: Color = Color(0.82, 0.78, 0.70, 1.0):
	set(value):
		building_color = value
		_apply_visuals()

@export var show_placeholder_spot: bool = true:
	set(value):
		show_placeholder_spot = value
		_apply_visuals()

@export var label_visible_distance: float = 75.0


func _ready() -> void:
	if not Engine.is_editor_hint() and has_node("/root/LocalizationManager"):
		LocalizationManager.language_changed.connect(func(_loc): _apply_visuals())
	_apply_visuals()


func _apply_visuals() -> void:
	if not is_inside_tree():
		return

	var col_shape := get_node_or_null("CollisionShape3D") as CollisionShape3D
	var body_mesh := get_node_or_null("BodyMesh") as MeshInstance3D
	var label_3d := get_node_or_null("Label3D") as Label3D

	if col_shape and col_shape.shape is BoxShape3D:
		var box_shape := col_shape.shape as BoxShape3D
		box_shape.size = building_size
		col_shape.position = Vector3(0.0, building_size.y * 0.5, 0.0)

	if body_mesh and body_mesh.mesh is BoxMesh:
		var box_mesh := body_mesh.mesh as BoxMesh
		box_mesh.size = building_size
		body_mesh.position = Vector3(0.0, building_size.y * 0.5, 0.0)
		body_mesh.set_surface_override_material(0, _get_shared_material(building_color))

	if label_3d:
		label_3d.text = _resolve_sign_text()
		label_3d.font = _tamil_font
		label_3d.position = Vector3(0.0, building_size.y + 1.25, 0.0)
		label_3d.visibility_range_end = label_visible_distance

	var spot := get_node_or_null("PlaceholderSpot") as Node3D
	if spot:
		spot.visible = show_placeholder_spot
		spot.position = Vector3(0.0, 0.8, building_size.z * 0.5 + 0.35)

	_rebuild_lowpoly_accents()


func _resolve_sign_text() -> String:
	if Engine.is_editor_hint():
		return building_label
	match name:
		"GroceryStore":
			return tr("LOC_C001_STORE")
		"TeaShop":
			return tr("LOC_C001_TEA_SHOP")
		"MedicalShop":
			return tr("LOC_C001_MEDICAL")
		"CommercialTextiles":
			return tr("LOC_BOUTIQUE")
	if not label_translation_key.is_empty():
		return tr(label_translation_key)
	return building_label


func _rebuild_lowpoly_accents() -> void:
	var old := get_node_or_null("ArchitecturalArt")
	if old:
		old.queue_free()

	var art := Node3D.new()
	art.name = "ArchitecturalArt"
	add_child(art)

	var sx: float = building_size.x
	var sy: float = building_size.y
	var sz: float = building_size.z

	# 1. Terracotta/ochre parapet roof trim
	var rim := _make_box(
		Vector3(sx + 0.4, 0.32, sz + 0.4),
		Vector3(0.0, sy + 0.16, 0.0),
		Color(0.68, 0.34, 0.22, 1.0)
	)
	art.add_child(rim)

	# 2. Style-specific Tamil Nadu details (zero collision overhead)
	if name == "Temple":
		# Stepped Gopuram tiers + iconic red/white vertical stripes
		for tier in range(3):
			var w: float = sx * (0.68 - float(tier) * 0.18)
			var d: float = sz * (0.55 - float(tier) * 0.14)
			var tier_mesh := _make_box(
				Vector3(w, 1.1, d),
				Vector3(0.0, sy + 0.85 + float(tier) * 1.1, 0.0),
				Color(0.86, 0.72, 0.35, 1.0) if tier == 2 else Color(0.76, 0.32, 0.24, 1.0)
			)
			art.add_child(tier_mesh)
		# Lower temple plinth stripes along front (+Z) and back (-Z)
		var stripe_count: int = 7
		for i in range(stripe_count):
			var px: float = -sx * 0.42 + (sx * 0.84) * (float(i) / float(stripe_count - 1))
			var col := Color(0.74, 0.18, 0.16, 1.0) if (i % 2 == 0) else Color(0.95, 0.94, 0.90, 1.0)
			art.add_child(_make_box(Vector3(0.45, 1.3, sz + 0.14), Vector3(px, 0.65, 0.0), col))
	elif name in ["TeaShop", "GroceryStore", "MedicalShop", "Bakery", "CommercialBank", "CommercialHardware", "CommercialTextiles", "BusStand", "MarketStall1", "MarketStall2", "MarketStall3"]:
		# Sloped bazaar awning + pillars along front (+Z face)
		var awning_col := Color(0.18, 0.44, 0.72, 1.0)
		match name:
			"GroceryStore":
				awning_col = Color(0.18, 0.52, 0.32, 1.0)
			"MedicalShop":
				awning_col = Color(0.16, 0.62, 0.46, 1.0)
			"CommercialTextiles":
				awning_col = Color(0.68, 0.24, 0.48, 1.0)
			"BusStand":
				awning_col = Color(0.74, 0.42, 0.18, 1.0)

		var awning := _make_box(
			Vector3(sx * 0.96, 0.14, 2.2),
			Vector3(0.0, minf(2.9, sy * 0.72), sz * 0.5 + 1.0),
			awning_col
		)
		awning.rotation.x = deg_to_rad(14.0)
		art.add_child(awning)

		# Two slender support posts
		for side in [-1.0, 1.0]:
			art.add_child(_make_box(
				Vector3(0.14, minf(2.7, sy * 0.68), 0.14),
				Vector3(side * (sx * 0.44), minf(1.35, sy * 0.34), sz * 0.5 + 1.85),
				Color(0.28, 0.28, 0.32, 1.0)
			))

		# Front fascia board plaque
		art.add_child(_make_box(
			Vector3(sx * 0.75, 0.68, 0.14),
			Vector3(0.0, minf(3.35, sy * 0.85), sz * 0.5 + 0.09),
			Color(0.14, 0.16, 0.22, 1.0)
		))

	# 3. Shared emissive windows (light up gently at night via get_shared_window_material)
	var win_mat: StandardMaterial3D = get_shared_window_material()
	var win_y: float = clampf(sy * 0.52, 1.3, sy - 0.8)
	for side in [-1.0, 1.0]:
		var win := MeshInstance3D.new()
		var wm := BoxMesh.new()
		wm.size = Vector3(1.1, 0.9, 0.08)
		win.mesh = wm
		win.position = Vector3(side * (sx * 0.26), win_y, sz * 0.5 + 0.04)
		win.visibility_range_end = 90.0
		win.set_surface_override_material(0, win_mat)
		art.add_child(win)


func _make_box(size: Vector3, pos: Vector3, color: Color) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	m.mesh = bm
	m.position = pos
	m.visibility_range_end = 140.0
	m.set_surface_override_material(0, _get_shared_material(color))
	return m


static func _get_shared_material(color: Color) -> StandardMaterial3D:
	var key := color.to_html(false)
	if not _shared_materials.has(key):
		var mat := StandardMaterial3D.new()
		mat.albedo_color = color
		mat.roughness = 0.9
		_shared_materials[key] = mat
	return _shared_materials[key]


static func get_shared_window_material() -> StandardMaterial3D:
	if _shared_window_mat == null:
		_shared_window_mat = StandardMaterial3D.new()
		_shared_window_mat.albedo_color = Color(0.24, 0.34, 0.45, 1.0)
		_shared_window_mat.emission_enabled = true
		_shared_window_mat.emission = Color(1.0, 0.82, 0.42, 1.0)
		_shared_window_mat.emission_energy_multiplier = 0.0
	return _shared_window_mat
