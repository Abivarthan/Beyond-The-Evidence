@tool
extends StaticBody3D
## Stylized-realistic Tamil Nadu modular building script matching img 5 - img 8.
## Preserves all colliders, PlaceholderSpots, night emissive windows, and translation updates
## while rendering Mangalore clay-tile roofs, Tea Stall brass samovar/jars/bananas/CCTV,
## Public Library arched veranda + Hindu newspaper rack, Annapoorna Hotel steel dining + sink,
## and two alternating Tamil Nadu residential compound house styles.

static var _shared_materials: Dictionary = {}
static var _shared_window_mat: StandardMaterial3D = null
static var _shared_roof_mat: StandardMaterial3D = null
static var _shared_tex_mats: Dictionary = {}
static var _tamil_font: Font = preload("res://UI/tamil_fallback_font.tres")

const BAZAAR_SHOPS: Array[String] = [
	"TeaShop", "GroceryStore", "MedicalShop", "Bakery",
	"CommercialBank", "CommercialHardware", "CommercialTextiles",
	"BusStand", "MarketStall1", "MarketStall2", "MarketStall3",
	"TownPublicLibrary", "AnnapoornaHotel"
]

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

@export var building_color: Color = Color(0.92, 0.86, 0.72, 1.0):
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

	var wall_col: Color = building_color
	if name == "TeaShop" or name == "AnnapoornaHotel":
		wall_col = Color(0.94, 0.87, 0.68, 1.0)
	elif name == "TownPublicLibrary":
		wall_col = Color(0.76, 0.84, 0.68, 1.0)
	elif _is_residential_house():
		wall_col = Color(0.94, 0.88, 0.72, 1.0)

	if body_mesh and body_mesh.mesh is BoxMesh:
		var box_mesh := body_mesh.mesh as BoxMesh
		box_mesh.size = building_size
		body_mesh.position = Vector3(0.0, building_size.y * 0.5, 0.0)
		body_mesh.set_surface_override_material(0, _get_shared_material(wall_col))

	var sign_text: String = _resolve_sign_text()
	if label_3d:
		label_3d.text = sign_text
		label_3d.font = _tamil_font
		label_3d.font_size = 40
		label_3d.outline_size = 10
		label_3d.outline_modulate = Color(0.06, 0.08, 0.12, 1.0)
		label_3d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label_3d.width = 480.0
		var rooftop_y: float = building_size.y + (3.2 if _is_modern_two_story_house() else 1.85)
		label_3d.position = Vector3(0.0, rooftop_y, 0.0)
		label_3d.visibility_range_end = minf(label_visible_distance, 42.0)

	var spot := get_node_or_null("PlaceholderSpot") as Node3D
	if spot:
		spot.visible = show_placeholder_spot
		spot.position = Vector3(0.0, 0.8, building_size.z * 0.5 + 0.35)

	_rebuild_lowpoly_accents(sign_text)


func _is_residential_house() -> bool:
	return name.begins_with("House") or scene_file_path.contains("modular_house")


func _is_modern_two_story_house() -> bool:
	return name in ["House2", "House4", "House6"]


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


func _rebuild_lowpoly_accents(sign_text: String = "") -> void:
	var old := get_node_or_null("ArchitecturalArt")
	if old:
		old.queue_free()

	var art := Node3D.new()
	art.name = "ArchitecturalArt"
	add_child(art)

	var sx: float = building_size.x
	var sy: float = building_size.y
	var sz: float = building_size.z

	var red_plinth := Color(0.75, 0.24, 0.19, 1.0)
	var cream := Color(0.94, 0.88, 0.72, 1.0)
	var teal := Color(0.16, 0.56, 0.62, 1.0)
	var dark_wood := Color(0.32, 0.19, 0.11, 1.0)
	var steel := Color(0.76, 0.79, 0.84, 1.0)
	var black_metal := Color(0.14, 0.15, 0.17, 1.0)
	var leaf_green := Color(0.32, 0.54, 0.26, 1.0)
	var roof_mat: Material = _get_shared_roof_material()

	# Universal red-terracotta plinth base skirt around building footprint
	art.add_child(_make_box(Vector3(sx + 0.14, 0.66, sz + 0.14), Vector3(0.0, 0.33, 0.0), red_plinth))

	if name == "Temple":
		art.add_child(_make_box(Vector3(sx + 0.4, 0.32, sz + 0.4), Vector3(0.0, sy + 0.16, 0.0), red_plinth))
		for tier in range(3):
			var w: float = sx * (0.68 - float(tier) * 0.18)
			var d: float = sz * (0.55 - float(tier) * 0.14)
			art.add_child(_make_box(
				Vector3(w, 1.1, d),
				Vector3(0.0, sy + 0.85 + float(tier) * 1.1, 0.0),
				Color(0.88, 0.70, 0.26, 1.0) if tier == 2 else red_plinth
			))
		var stripe_count: int = 7
		for i in range(stripe_count):
			var px: float = -sx * 0.42 + (sx * 0.84) * (float(i) / float(stripe_count - 1))
			var col := Color(0.74, 0.18, 0.16, 1.0) if (i % 2 == 0) else Color(0.95, 0.94, 0.90, 1.0)
			art.add_child(_make_box(Vector3(0.45, 1.3, sz + 0.14), Vector3(px, 0.65, 0.0), col))

	elif _is_residential_house():
		if _is_modern_two_story_house():
			# Style B (img 8 right): Modern 2-Story Cream & Teal Compound House
			var upper := _make_box(Vector3(sx * 0.86, 2.75, sz * 0.82), Vector3(-sx * 0.04, sy + 1.35, -sz * 0.05), cream)
			art.add_child(upper)
			# Teal vertical columns & cantilevered veranda slabs + black balcony rail
			art.add_child(_make_box(Vector3(sx + 0.4, 0.22, sz + 1.1), Vector3(0.0, sy + 0.05, 0.45), teal))
			art.add_child(_make_box(Vector3(sx * 0.92, 0.22, sz * 0.88), Vector3(-sx * 0.04, sy + 2.75, -sz * 0.05), teal))
			art.add_child(_make_box(Vector3(sx * 0.56, 0.08, 0.08), Vector3(sx * 0.18, sy + 0.92, sz * 0.5 + 0.48), black_metal))
			art.add_child(_make_box(Vector3(0.08, 0.80, 0.08), Vector3(sx * 0.44, sy + 0.52, sz * 0.5 + 0.48), black_metal))
			art.add_child(_make_box(Vector3(0.08, 0.80, 0.08), Vector3(-sx * 0.08, sy + 0.52, sz * 0.5 + 0.48), black_metal))
			# Rooftop black plastic water tank
			art.add_child(_make_cylinder(0.42, 0.44, 0.88, Vector3(-sx * 0.26, sy + 3.25, -sz * 0.22), black_metal))
			# Compound wall piers + sliding modern gate
			_add_compound_gate(art, sx, sz, cream, teal, black_metal, sign_text)
		else:
			# Style A (img 8 left): Traditional Single-Story Clay-Tiled Veranda House
			var roof := _make_prism(Vector3(sz + 1.2, 1.55, sx + 1.1), Vector3(0.0, sy + 0.77, 0.0), roof_mat)
			roof.rotation.y = deg_to_rad(90.0)
			art.add_child(roof)
			# Veranda porch overhang + 4 wooden pillars + thinnai chair
			var v_roof := _make_box(Vector3(sx + 0.4, 0.16, 2.2), Vector3(0.0, minf(2.75, sy * 0.72), sz * 0.5 + 1.0), roof_mat)
			v_roof.rotation.x = deg_to_rad(14.0)
			art.add_child(v_roof)
			for px in [-sx * 0.42, -sx * 0.16, sx * 0.16, sx * 0.42]:
				art.add_child(_make_box(Vector3(0.28, 0.28, 0.28), Vector3(px, 0.40, sz * 0.5 + 1.85), red_plinth))
				art.add_child(_make_cylinder(0.075, 0.09, 2.05, Vector3(px, 1.52, sz * 0.5 + 1.85), dark_wood))
			art.add_child(_make_box(Vector3(sx + 0.2, 0.30, 2.0), Vector3(0.0, 0.15, sz * 0.5 + 1.0), Color(0.78, 0.73, 0.64, 1.0)))
			art.add_child(_make_box(Vector3(1.2, 2.2, 0.12), Vector3(0.0, 1.42, sz * 0.5 + 0.05), dark_wood))
			_add_compound_gate(art, sx, sz, cream, red_plinth, black_metal, sign_text)

	elif name in BAZAAR_SHOPS:
		# Terracotta pitched clay tile roof across shops & public landmarks (img 6, 7)
		var shop_roof := _make_prism(Vector3(sz + 1.0, 1.35, sx + 0.9), Vector3(0.0, sy + 0.67, 0.0), roof_mat)
		shop_roof.rotation.y = deg_to_rad(90.0)
		art.add_child(shop_roof)
		# Concrete sidewalk patio apron
		art.add_child(_make_box(Vector3(sx + 0.6, 0.10, 2.4), Vector3(0.0, 0.05, sz * 0.5 + 1.15), Color(0.78, 0.74, 0.66, 1.0)))

		if name == "TeaShop":
			_build_namma_tea_kadai(art, sx, sy, sz, sign_text, teal, dark_wood, steel, red_plinth, leaf_green)
		elif name == "TownPublicLibrary":
			_build_public_library(art, sx, sy, sz, sign_text, cream, red_plinth, dark_wood, leaf_green)
		elif name == "AnnapoornaHotel":
			_build_annapoorna_hotel(art, sx, sy, sz, sign_text, Color(0.12, 0.44, 0.84, 1.0), steel, dark_wood, red_plinth)
		else:
			_build_standard_bazaar_shop(art, sx, sy, sz, sign_text)

	# Night emissive grilled windows with wood shutters (preserved across all buildings!)
	var win_mat: StandardMaterial3D = get_shared_window_material()
	var win_y: float = clampf(sy * 0.52, 1.38, sy - 0.85)
	if not (name in ["TeaShop", "AnnapoornaHotel"]):
		for side in [-1.0, 1.0]:
			var wx: float = side * (sx * 0.30)
			var wz: float = sz * 0.5 + 0.04
			art.add_child(_make_box(Vector3(1.22, 1.02, 0.06), Vector3(wx, win_y, wz), dark_wood))
			art.add_child(_make_box(Vector3(1.42, 0.12, 0.40), Vector3(wx, win_y + 0.55, wz + 0.16), red_plinth))
			var win := MeshInstance3D.new()
			var wm := BoxMesh.new()
			wm.size = Vector3(1.02, 0.84, 0.07)
			win.mesh = wm
			win.position = Vector3(wx, win_y, wz + 0.02)
			win.visibility_range_end = 90.0
			win.set_surface_override_material(0, win_mat)
			art.add_child(win)


func _build_namma_tea_kadai(art: Node3D, sx: float, sy: float, sz: float, _sign_text: String, teal: Color, dark_wood: Color, steel: Color, red_plinth: Color, leaf_green: Color) -> void:
	# Textured signboard ("NAMMA TEA KADAI") + teal scalloped awning (img 6)
	var board_y: float = minf(3.52, sy * 0.88)
	var sign_mat := _get_textured_mat("res://assets/textures/sign_namma_tea_kadai.png")
	art.add_child(_make_box(Vector3(sx * 0.86, 0.72, 0.14), Vector3(0.0, board_y, sz * 0.5 + 0.12), sign_mat))

	var awning := _make_box(Vector3(sx * 0.96, 0.12, 2.25), Vector3(0.0, 2.75, sz * 0.5 + 1.05), teal)
	awning.rotation.x = deg_to_rad(16.0)
	art.add_child(awning)

	# Dark open shop interior recess + timber front serving counter
	art.add_child(_make_box(Vector3(sx * 0.72, 2.2, 0.10), Vector3(0.0, 1.25, sz * 0.5 + 0.03), Color(0.14, 0.11, 0.09, 1.0)))
	art.add_child(_make_box(Vector3(3.6, 0.96, 0.75), Vector3(-0.35, 0.48, sz * 0.5 + 0.45), dark_wood))

	# Brass samovar boiler, stacked steel tumblers, 4 glass snack jars (img 6)
	art.add_child(_make_cylinder(0.22, 0.24, 0.62, Vector3(-1.65, 1.27, sz * 0.5 + 0.46), Color(0.86, 0.65, 0.20, 1.0)))
	for tx in [-1.15, -0.95, -0.75]:
		art.add_child(_make_cylinder(0.055, 0.06, 0.16, Vector3(tx, 1.04, sz * 0.5 + 0.46), steel))
	for j in range(4):
		var j_col := Color(0.86, 0.54, 0.22, 1.0) if (j % 2 == 0) else Color(0.92, 0.74, 0.28, 1.0)
		art.add_child(_make_cylinder(0.11, 0.11, 0.28, Vector3(0.05 + float(j) * 0.34, 1.10, sz * 0.5 + 0.45), j_col))

	# Hanging banana bunches
	art.add_child(_make_cylinder(0.16, 0.08, 0.46, Vector3(1.45, 2.05, sz * 0.5 + 0.55), Color(0.94, 0.78, 0.18, 1.0)))

	# Two customer wooden benches + A-frame chalkboard menu
	art.add_child(_make_box(Vector3(1.75, 0.44, 0.52), Vector3(-1.45, 0.22, sz * 0.5 + 1.55), dark_wood))
	art.add_child(_make_box(Vector3(1.75, 0.44, 0.52), Vector3(0.95, 0.22, sz * 0.5 + 1.55), dark_wood))
	var menu_mat := _get_textured_mat("res://assets/textures/tea_menu_chalkboard.png")
	var menu := _make_box(Vector3(0.75, 1.05, 0.08), Vector3(2.45, 0.55, sz * 0.5 + 1.35), menu_mat)
	menu.rotation.y = deg_to_rad(-24.0)
	art.add_child(menu)

	# Wall CCTV camera prop + blue wastebin + potted shrub
	_add_cctv_camera(art, Vector3(sx * 0.46, 2.65, sz * 0.5 + 0.22))
	art.add_child(_make_box(Vector3(0.45, 0.72, 0.45), Vector3(-sx * 0.46, 0.36, sz * 0.5 + 1.45), Color(0.16, 0.48, 0.84, 1.0)))
	art.add_child(_make_cylinder(0.20, 0.15, 0.28, Vector3(sx * 0.48, 0.14, sz * 0.5 + 1.15), red_plinth))
	art.add_child(_make_cylinder(0.28, 0.22, 0.35, Vector3(sx * 0.48, 0.42, sz * 0.5 + 1.15), leaf_green))


func _build_public_library(art: Node3D, sx: float, sy: float, sz: float, _sign_text: String, cream: Color, red_plinth: Color, dark_wood: Color, leaf_green: Color) -> void:
	# TOWN PUBLIC LIBRARY (img 7 left): signboard + arched pillared veranda + newspaper rack + bench
	var sign_mat := _get_textured_mat("res://assets/textures/sign_public_library.png")
	art.add_child(_make_box(Vector3(sx * 0.82, 0.78, 0.16), Vector3(0.0, minf(3.75, sy * 0.88), sz * 0.5 + 0.28), sign_mat))
	art.add_child(_make_box(Vector3(sx * 0.96, 0.24, 1.9), Vector3(0.0, 3.05, sz * 0.5 + 0.95), cream))
	for px in [-sx * 0.44, -sx * 0.16, sx * 0.16, sx * 0.44]:
		art.add_child(_make_box(Vector3(0.46, 0.65, 0.46), Vector3(px, 0.33, sz * 0.5 + 1.75), red_plinth))
		art.add_child(_make_box(Vector3(0.36, 2.45, 0.36), Vector3(px, 1.85, sz * 0.5 + 1.75), cream))
	# Wood double door + newspaper rack + bench
	art.add_child(_make_box(Vector3(1.5, 2.3, 0.10), Vector3(0.0, 1.25, sz * 0.5 + 0.04), dark_wood))
	var rack := _make_box(Vector3(1.55, 1.25, 0.55), Vector3(-sx * 0.28, 0.65, sz * 0.5 + 1.85), dark_wood)
	rack.rotation.x = deg_to_rad(-16.0)
	art.add_child(rack)
	art.add_child(_make_box(Vector3(1.42, 0.92, 0.08), Vector3(-sx * 0.28, 0.72, sz * 0.5 + 2.08), Color(0.95, 0.94, 0.90, 1.0)))
	art.add_child(_make_box(Vector3(1.7, 0.48, 0.55), Vector3(sx * 0.28, 0.24, sz * 0.5 + 1.85), dark_wood))
	art.add_child(_make_cylinder(0.22, 0.16, 0.30, Vector3(sx * 0.48, 0.15, sz * 0.5 + 1.9), red_plinth))
	art.add_child(_make_cylinder(0.28, 0.22, 0.38, Vector3(sx * 0.48, 0.45, sz * 0.5 + 1.9), leaf_green))


func _build_annapoorna_hotel(art: Node3D, sx: float, sy: float, sz: float, _sign_text: String, blue_awning: Color, steel: Color, _dark_wood: Color, _red_plinth: Color) -> void:
	# ANNAPOORNA HOTEL (img 7 right): signboard + blue awning + stainless steel counter & tables + CCTV + sink + bin
	var sign_mat := _get_textured_mat("res://assets/textures/sign_annapoorna_hotel.png")
	art.add_child(_make_box(Vector3(sx * 0.86, 0.74, 0.14), Vector3(0.0, minf(3.65, sy * 0.88), sz * 0.5 + 0.12), sign_mat))
	var awning := _make_box(Vector3(sx * 0.96, 0.12, 2.15), Vector3(0.0, 2.85, sz * 0.5 + 1.02), blue_awning)
	awning.rotation.x = deg_to_rad(15.0)
	art.add_child(awning)
	art.add_child(_make_box(Vector3(sx * 0.72, 2.3, 0.10), Vector3(0.0, 1.28, sz * 0.5 + 0.03), Color(0.15, 0.14, 0.12, 1.0)))
	# Stainless steel front glass-display counter + dining table
	art.add_child(_make_box(Vector3(1.65, 1.15, 0.78), Vector3(-1.35, 0.58, sz * 0.5 + 0.55), steel))
	art.add_child(_make_box(Vector3(1.35, 0.76, 0.95), Vector3(1.15, 0.76, sz * 0.5 + 0.85), steel))
	art.add_child(_make_cylinder(0.18, 0.18, 0.45, Vector3(0.85, 0.23, sz * 0.5 + 1.35), steel))
	art.add_child(_make_cylinder(0.18, 0.18, 0.45, Vector3(1.45, 0.23, sz * 0.5 + 1.35), steel))
	_add_cctv_camera(art, Vector3(sx * 0.46, 2.75, sz * 0.5 + 0.25))
	# Side wash basin + blue wastebin
	art.add_child(_make_box(Vector3(0.32, 0.22, 0.42), Vector3(sx * 0.52, 0.82, sz * 0.3), steel))
	art.add_child(_make_box(Vector3(0.45, 0.72, 0.45), Vector3(sx * 0.56, 0.36, -sz * 0.15), blue_awning))


func _build_standard_bazaar_shop(art: Node3D, sx: float, sy: float, sz: float, sign_text: String) -> void:
	var awning_col := Color(0.18, 0.46, 0.72, 1.0)
	match name:
		"GroceryStore":
			awning_col = Color(0.18, 0.52, 0.34, 1.0)
		"MedicalShop":
			awning_col = Color(0.16, 0.62, 0.50, 1.0)
		"CommercialTextiles":
			awning_col = Color(0.68, 0.24, 0.48, 1.0)
		"BusStand":
			awning_col = Color(0.74, 0.42, 0.18, 1.0)
	var awning := _make_box(Vector3(sx * 0.96, 0.14, 2.2), Vector3(0.0, minf(2.9, sy * 0.72), sz * 0.5 + 1.0), awning_col)
	awning.rotation.x = deg_to_rad(14.0)
	art.add_child(awning)
	for side in [-1.0, 1.0]:
		art.add_child(_make_box(Vector3(0.16, minf(2.7, sy * 0.68), 0.16), Vector3(side * (sx * 0.44), minf(1.35, sy * 0.34), sz * 0.5 + 1.85), Color(0.28, 0.28, 0.32, 1.0)))
	var board_y: float = minf(3.40, sy * 0.86)
	var board_w: float = sx * 0.80
	art.add_child(_make_box(Vector3(board_w + 0.14, 0.78, 0.12), Vector3(0.0, board_y, sz * 0.5 + 0.08), Color(0.32, 0.22, 0.14, 1.0)))
	art.add_child(_make_box(Vector3(board_w, 0.66, 0.14), Vector3(0.0, board_y, sz * 0.5 + 0.10), Color(0.11, 0.15, 0.22, 1.0)))
	art.add_child(_make_fascia_label(sign_text, board_w - 0.25, Vector3(0.0, board_y, sz * 0.5 + 0.19)))


func _add_compound_gate(art: Node3D, sx: float, sz: float, wall_col: Color, accent_col: Color, metal_col: Color, sign_text: String) -> void:
	# Low front compound piers flanking entrance opening (zero collider interference with DoorbellSpot!)
	var gz: float = sz * 0.5 + 2.35
	for side in [-1.0, 1.0]:
		art.add_child(_make_box(Vector3(sx * 0.28, 1.15, 0.26), Vector3(side * (sx * 0.36), 0.58, gz), wall_col))
		art.add_child(_make_box(Vector3(0.46, 1.38, 0.46), Vector3(side * (sx * 0.18), 0.69, gz), accent_col))
	# Gate leaves slightly open cleanly around DoorAnchor
	art.add_child(_make_box(Vector3(1.1, 0.96, 0.08), Vector3(-1.1, 0.55, gz), metal_col))
	art.add_child(_make_box(Vector3(1.1, 0.96, 0.08), Vector3(1.1, 0.55, gz), metal_col))
	# Crisp house number / nameplate on left pier
	art.add_child(_make_box(Vector3(1.6, 0.42, 0.08), Vector3(-sx * 0.32, 0.88, gz + 0.16), Color(0.14, 0.16, 0.20, 1.0)))
	art.add_child(_make_fascia_label(sign_text, 1.45, Vector3(-sx * 0.32, 0.88, gz + 0.22), 26))


func _add_cctv_camera(art: Node3D, pos: Vector3) -> void:
	var arm := _make_box(Vector3(0.10, 0.10, 0.36), pos, Color(0.32, 0.34, 0.38, 1.0))
	art.add_child(arm)
	var body := _make_box(Vector3(0.16, 0.15, 0.34), pos + Vector3(0.0, -0.05, 0.22), Color(0.88, 0.88, 0.86, 1.0))
	body.rotation.x = deg_to_rad(25.0)
	art.add_child(body)


func _make_box(size: Vector3, pos: Vector3, color_or_mat: Variant) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	m.mesh = bm
	m.position = pos
	m.visibility_range_end = 140.0
	if color_or_mat is Material:
		m.set_surface_override_material(0, color_or_mat)
	else:
		m.set_surface_override_material(0, _get_shared_material(color_or_mat))
	return m


func _make_cylinder(top_r: float, bot_r: float, height: float, pos: Vector3, color_or_mat: Variant) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = top_r
	cm.bottom_radius = bot_r
	cm.height = height
	cm.radial_segments = 8
	m.mesh = cm
	m.position = pos
	m.visibility_range_end = 110.0
	if color_or_mat is Material:
		m.set_surface_override_material(0, color_or_mat)
	else:
		m.set_surface_override_material(0, _get_shared_material(color_or_mat))
	return m


func _make_prism(size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var pm := PrismMesh.new()
	pm.left_to_right = 0.5
	pm.size = size
	m.mesh = pm
	m.position = pos
	m.visibility_range_end = 150.0
	m.set_surface_override_material(0, mat)
	return m


func _make_fascia_label(txt: String, max_w: float, pos: Vector3, size_px: int = 34) -> Label3D:
	var l := Label3D.new()
	l.name = "FasciaSignText"
	l.text = txt
	l.font = _tamil_font
	l.font_size = size_px
	l.outline_size = 7
	l.modulate = Color(0.98, 0.96, 0.88, 1.0)
	l.outline_modulate = Color(0.06, 0.08, 0.12, 1.0)
	l.pixel_size = 0.0085
	l.width = maxf(180.0, max_w / 0.0085)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.position = pos
	l.visibility_range_end = 68.0
	return l


static func _get_shared_roof_material() -> StandardMaterial3D:
	if _shared_roof_mat == null:
		_shared_roof_mat = StandardMaterial3D.new()
		_shared_roof_mat.albedo_color = Color(0.84, 0.42, 0.25, 1.0)
		_shared_roof_mat.roughness = 0.85
		if ResourceLoader.exists("res://assets/textures/tile_mangalore_roof.png"):
			_shared_roof_mat.albedo_color = Color(1.0, 1.0, 1.0, 1.0)
			_shared_roof_mat.albedo_texture = ResourceLoader.load("res://assets/textures/tile_mangalore_roof.png") as Texture2D
			_shared_roof_mat.uv1_scale = Vector3(5.0, 3.0, 1.0)
	return _shared_roof_mat


static func _get_textured_mat(tex_path: String) -> StandardMaterial3D:
	if not _shared_tex_mats.has(tex_path):
		var m := StandardMaterial3D.new()
		m.roughness = 0.65
		if ResourceLoader.exists(tex_path):
			m.albedo_texture = ResourceLoader.load(tex_path) as Texture2D
		_shared_tex_mats[tex_path] = m
	return _shared_tex_mats[tex_path]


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
