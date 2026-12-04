class_name OutfitManager
extends RefCounted
## Cached outfit catalog loader and cosmetic material applicator.
## Outfits are purely cosmetic and never affect gameplay, skills, clues, or difficulty.

const CATALOG_PATH := "res://wardrobe/outfits.json"

static var _catalog: Dictionary = {}
static var _loaded: bool = false


static func get_catalog() -> Array[Dictionary]:
	if not _loaded:
		_reload()
	var list: Array[Dictionary] = []
	for item in _catalog.get("outfits", []):
		if typeof(item) == TYPE_DICTIONARY:
			list.append(item)
	return list


static func get_categories() -> Array[String]:
	if not _loaded:
		_reload()
	var list: Array[String] = []
	for cat in _catalog.get("categories", []):
		list.append(str(cat))
	return list


static func get_outfit_by_id(outfit_id: String) -> Dictionary:
	for o in get_catalog():
		if str(o.get("id", "")) == outfit_id:
			return o
	var all: Array[Dictionary] = get_catalog()
	return all[0] if not all.is_empty() else {}


static func apply_to_player(player_node: Node, rig_data: Dictionary = {}) -> void:
	if player_node == null or not is_instance_valid(player_node):
		return
	var outfit_id: String = SaveManager.equipped_outfit if SaveManager else "default_uniform"

	if not rig_data.is_empty():
		apply_to_rig(rig_data, outfit_id)
		return

	var visual_body := player_node.get_node_or_null("VisualBody") as MeshInstance3D
	if visual_body == null:
		return

	var outfit: Dictionary = get_outfit_by_id(outfit_id)
	var col_arr: Array = outfit.get("body_color", [0.76, 0.68, 0.48])
	var mat := StandardMaterial3D.new()
	if col_arr.size() >= 3:
		mat.albedo_color = Color(float(col_arr[0]), float(col_arr[1]), float(col_arr[2]), 1.0)
	if visual_body.mesh and visual_body.mesh.get_surface_count() > 0:
		visual_body.set_surface_override_material(0, mat)

	var nose := visual_body.get_node_or_null("FacingNose") as MeshInstance3D
	if nose and nose.mesh and nose.mesh.get_surface_count() > 0:
		var n_arr: Array = outfit.get("nose_color", [0.22, 0.25, 0.34])
		var n_mat := StandardMaterial3D.new()
		if n_arr.size() >= 3:
			n_mat.albedo_color = Color(float(n_arr[0]), float(n_arr[1]), float(n_arr[2]), 1.0)
		nose.set_surface_override_material(0, n_mat)


static func apply_to_rig(rig_data: Dictionary, outfit_id: String) -> void:
	if rig_data.is_empty():
		return
	var outfit: Dictionary = get_outfit_by_id(outfit_id)
	var mats: Dictionary = rig_data.get("mats", {})
	var meshes: Dictionary = rig_data.get("meshes", {})

	var shirt_mat: StandardMaterial3D = mats.get("shirt") as StandardMaterial3D
	if shirt_mat:
		shirt_mat.albedo_color = _arr_to_color(outfit.get("body_color", [0.76, 0.68, 0.48]))

	var trouser_mat: StandardMaterial3D = mats.get("trousers") as StandardMaterial3D
	if trouser_mat:
		trouser_mat.albedo_color = _arr_to_color(outfit.get("trouser_color", [0.46, 0.39, 0.25]))

	var trim_mat: StandardMaterial3D = mats.get("trim") as StandardMaterial3D
	if trim_mat:
		trim_mat.albedo_color = _arr_to_color(outfit.get("nose_color", [0.18, 0.23, 0.36]))

	var cap_mesh: MeshInstance3D = meshes.get("cap") as MeshInstance3D
	if cap_mesh:
		cap_mesh.visible = bool(outfit.get("has_cap", true))


static func _arr_to_color(arr: Variant) -> Color:
	if typeof(arr) != TYPE_ARRAY:
		return Color(0.76, 0.68, 0.48, 1.0)
	var a: Array = arr
	if a.size() < 3:
		return Color(0.76, 0.68, 0.48, 1.0)
	return Color(float(a[0]), float(a[1]), float(a[2]), 1.0)


static func _reload() -> void:
	_loaded = true
	if not FileAccess.file_exists(CATALOG_PATH):
		_catalog = {}
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(CATALOG_PATH))
	_catalog = parsed if typeof(parsed) == TYPE_DICTIONARY else {}
