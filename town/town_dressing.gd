extends Node3D
## Populates Velanur streets with optimized MultiMesh props matching img 5 - img 8:
## curved-arm streetlamps + dusk/night ground light pools, black/white alternating stone curbs,
## dashed road lane lines, layered olive-green neem shade trees, EB concrete poles, and benches.

static var _shared_lamp_bulb_mat: StandardMaterial3D = null
static var _shared_lamp_pool_mat: StandardMaterial3D = null

var _lamps_pole_mm: MultiMeshInstance3D = null
var _lamps_arm_mm: MultiMeshInstance3D = null
var _lamps_bulb_mm: MultiMeshInstance3D = null
var _lamps_pool_mm: MultiMeshInstance3D = null
var _trees_trunk_mm: MultiMeshInstance3D = null
var _trees_crown_mm: MultiMeshInstance3D = null
var _trees_crown_accent_mm: MultiMeshInstance3D = null
var _curbs_mm: MultiMeshInstance3D = null
var _markings_mm: MultiMeshInstance3D = null
var _benches_mm: MultiMeshInstance3D = null


static func get_shared_lamp_bulb_material() -> StandardMaterial3D:
	if _shared_lamp_bulb_mat == null:
		_shared_lamp_bulb_mat = StandardMaterial3D.new()
		_shared_lamp_bulb_mat.albedo_color = Color(0.95, 0.92, 0.78, 1.0)
		_shared_lamp_bulb_mat.emission_enabled = true
		_shared_lamp_bulb_mat.emission = Color(1.0, 0.88, 0.56, 1.0)
		_shared_lamp_bulb_mat.emission_energy_multiplier = 0.0
	return _shared_lamp_bulb_mat


static func get_shared_lamp_pool_material() -> StandardMaterial3D:
	if _shared_lamp_pool_mat == null:
		if ResourceLoader.exists("res://assets/materials/lamp_pool_mat.tres"):
			_shared_lamp_pool_mat = load("res://assets/materials/lamp_pool_mat.tres") as StandardMaterial3D
		if _shared_lamp_pool_mat == null:
			_shared_lamp_pool_mat = StandardMaterial3D.new()
			_shared_lamp_pool_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			_shared_lamp_pool_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			_shared_lamp_pool_mat.albedo_color = Color(1.0, 0.86, 0.58, 0.0)
	return _shared_lamp_pool_mat


func _ready() -> void:
	_build_town_props()
	AudioManager.quality_changed.connect(_apply_quality)
	_apply_quality(AudioManager.graphics_quality)


func _build_town_props() -> void:
	# 1. Streetlamps with bracket arms & ground light pools
	var lamp_positions: Array[Vector3] = [
		Vector3(-55, 0, -6.5), Vector3(-35, 0, -6.5), Vector3(-12, 0, -6.5),
		Vector3(10, 0, -6.5), Vector3(26, 0, -6.5), Vector3(44, 0, -6.5), Vector3(62, 0, -6.5),
		Vector3(-55, 0, 6.5), Vector3(-35, 0, 6.5), Vector3(-12, 0, 6.5),
		Vector3(10, 0, 6.5), Vector3(26, 0, 6.5), Vector3(44, 0, 6.5), Vector3(62, 0, 6.5),
		Vector3(6.5, 0, -52), Vector3(6.5, 0, -28), Vector3(6.5, 0, 26), Vector3(6.5, 0, 52),
		Vector3(-24, 0, -35), Vector3(-48, 0, -35), Vector3(-66, 0, 8),
	]

	var pole_mesh := CylinderMesh.new()
	pole_mesh.top_radius = 0.08
	pole_mesh.bottom_radius = 0.13
	pole_mesh.height = 4.6
	pole_mesh.radial_segments = 6
	var pole_mat := StandardMaterial3D.new()
	pole_mat.albedo_color = Color(0.56, 0.54, 0.50, 1.0) # Concrete EB/streetlamp grey
	pole_mesh.material = pole_mat

	_lamps_pole_mm = _create_multimesh("StreetLampPoles", pole_mesh, lamp_positions.size(), 110.0)
	for i in range(lamp_positions.size()):
		_lamps_pole_mm.multimesh.set_instance_transform(i, Transform3D(Basis(), lamp_positions[i] + Vector3(0.0, 2.3, 0.0)))

	var arm_mesh := BoxMesh.new()
	arm_mesh.size = Vector3(0.12, 0.12, 0.95)
	arm_mesh.material = pole_mat
	_lamps_arm_mm = _create_multimesh("StreetLampArms", arm_mesh, lamp_positions.size(), 110.0)

	var bulb_mesh := BoxMesh.new()
	bulb_mesh.size = Vector3(0.38, 0.18, 0.44)
	bulb_mesh.material = get_shared_lamp_bulb_material()
	_lamps_bulb_mm = _create_multimesh("StreetLampBulbs", bulb_mesh, lamp_positions.size(), 110.0)

	var pool_mesh := PlaneMesh.new()
	pool_mesh.size = Vector2(4.2, 4.2)
	pool_mesh.material = get_shared_lamp_pool_material()
	_lamps_pool_mm = _create_multimesh("StreetLampPools", pool_mesh, lamp_positions.size(), 95.0)
	_lamps_pool_mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	for i in range(lamp_positions.size()):
		var lp: Vector3 = lamp_positions[i]
		var arm_dir: Vector3 = Vector3(0, 0, 1) if lp.z < -2.0 else (Vector3(0, 0, -1) if lp.z > 2.0 else Vector3(-1, 0, 0))
		var arm_basis := Basis().looking_at(arm_dir, Vector3.UP)
		_lamps_arm_mm.multimesh.set_instance_transform(i, Transform3D(arm_basis, lp + Vector3(0.0, 4.55, 0.0) + arm_dir * 0.42))
		_lamps_bulb_mm.multimesh.set_instance_transform(i, Transform3D(arm_basis, lp + Vector3(0.0, 4.50, 0.0) + arm_dir * 0.85))
		_lamps_pool_mm.multimesh.set_instance_transform(i, Transform3D(Basis(), lp + Vector3(0.0, 0.03, 0.0) + arm_dir * 0.85))

	# 2. Tamil Nadu Neem Trees (two-tone natural olive canopies)
	var tree_positions: Array[Vector3] = [
		Vector3(-35, 0, -18), Vector3(-48, 0, -16), Vector3(58, 0, -18), Vector3(72, 0, 12),
		Vector3(-50, 0, 24), Vector3(-64, 0, 32), Vector3(-28, 0, 24), Vector3(-10, 0, 24),
		Vector3(36, 0, -30), Vector3(54, 0, -28), Vector3(12, 0, 62), Vector3(-12, 0, 62),
		Vector3(-12, 0, -64), Vector3(12, 0, -64), Vector3(-64, 0, -56), Vector3(60, 0, 48),
		Vector3(46, 0, 60), Vector3(-42, 0, 56), Vector3(75, 0, -40), Vector3(-84, 0, -18),
	]

	var trunk_mesh := CylinderMesh.new()
	trunk_mesh.top_radius = 0.22
	trunk_mesh.bottom_radius = 0.36
	trunk_mesh.height = 3.1
	trunk_mesh.radial_segments = 7
	var trunk_mat := StandardMaterial3D.new()
	trunk_mat.albedo_color = Color(0.42, 0.28, 0.16, 1.0)
	trunk_mesh.material = trunk_mat

	_trees_trunk_mm = _create_multimesh("TreeTrunks", trunk_mesh, tree_positions.size(), 120.0)
	for i in range(tree_positions.size()):
		_trees_trunk_mm.multimesh.set_instance_transform(i, Transform3D(Basis(), tree_positions[i] + Vector3(0.0, 1.55, 0.0)))

	var crown_mesh := SphereMesh.new()
	crown_mesh.radius = 2.05
	crown_mesh.height = 2.95
	crown_mesh.radial_segments = 8
	crown_mesh.rings = 4
	var crown_mat := StandardMaterial3D.new()
	crown_mat.albedo_color = Color(0.28, 0.48, 0.25, 1.0)
	crown_mesh.material = crown_mat

	_trees_crown_mm = _create_multimesh("TreeCrowns", crown_mesh, tree_positions.size(), 120.0)
	for i in range(tree_positions.size()):
		_trees_crown_mm.multimesh.set_instance_transform(i, Transform3D(Basis(), tree_positions[i] + Vector3(0.0, 3.85, 0.0)))

	var crown_accent_mesh := SphereMesh.new()
	crown_accent_mesh.radius = 1.45
	crown_accent_mesh.height = 2.1
	crown_accent_mesh.radial_segments = 7
	crown_accent_mesh.rings = 3
	var crown_accent_mat := StandardMaterial3D.new()
	crown_accent_mat.albedo_color = Color(0.46, 0.64, 0.34, 1.0)
	crown_accent_mesh.material = crown_accent_mat

	_trees_crown_accent_mm = _create_multimesh("TreeCrownsAccent", crown_accent_mesh, tree_positions.size() * 2, 120.0)
	for i in range(tree_positions.size()):
		var p: Vector3 = tree_positions[i]
		var side_sign: float = -1.0 if (i % 2 == 0) else 1.0
		_trees_crown_accent_mm.multimesh.set_instance_transform(i * 2, Transform3D(Basis(), p + Vector3(0.85 * side_sign, 4.75, 0.45)))
		_trees_crown_accent_mm.multimesh.set_instance_transform(i * 2 + 1, Transform3D(Basis(), p + Vector3(-0.75 * side_sign, 3.55, -0.65)))

	# 3. Black-and-white Painted Curb Stones along MainRoadEW
	var curb_transforms: Array[Transform3D] = []
	for x_seg in [-62.0, -44.0, -24.0, 22.0, 42.0, 62.0, 82.0]:
		for z_edge in [-6.85, 6.85]:
			curb_transforms.append(Transform3D(Basis(), Vector3(x_seg, 0.09, z_edge)))
	var curb_mesh := BoxMesh.new()
	curb_mesh.size = Vector3(14.5, 0.18, 0.36)
	var curb_mat := StandardMaterial3D.new()
	if ResourceLoader.exists("res://assets/textures/road_curb_alternating.png"):
		curb_mat.albedo_texture = ResourceLoader.load("res://assets/textures/road_curb_alternating.png") as Texture2D
		curb_mat.uv1_scale = Vector3(6.0, 1.0, 1.0)
	else:
		curb_mat.albedo_color = Color(0.75, 0.72, 0.66, 1.0)
	curb_mesh.material = curb_mat
	_curbs_mm = _create_multimesh("RoadCurbs", curb_mesh, curb_transforms.size(), 110.0)
	for i in range(curb_transforms.size()):
		_curbs_mm.multimesh.set_instance_transform(i, curb_transforms[i])

	# 4. Dashed Lane Divider Lines
	var dash_transforms: Array[Transform3D] = []
	for dx in range(-72, 84, 6):
		if absf(float(dx)) > 8.5:
			dash_transforms.append(Transform3D(Basis(), Vector3(float(dx), 0.025, 0.0)))
	var rot_z := Basis(Vector3.UP, deg_to_rad(90.0))
	for dz in range(-56, 60, 6):
		if absf(float(dz)) > 8.5:
			dash_transforms.append(Transform3D(rot_z, Vector3(0.0, 0.025, float(dz))))
	var dash_mesh := BoxMesh.new()
	dash_mesh.size = Vector3(2.4, 0.016, 0.18)
	var dash_mat := StandardMaterial3D.new()
	dash_mat.albedo_color = Color(0.92, 0.90, 0.85, 1.0)
	dash_mesh.material = dash_mat
	_markings_mm = _create_multimesh("RoadMarkings", dash_mesh, dash_transforms.size(), 100.0)
	_markings_mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in range(dash_transforms.size()):
		_markings_mm.multimesh.set_instance_transform(i, dash_transforms[i])

	# 5. Bazaar & Bus Stand Benches
	var bench_positions: Array[Vector3] = [
		Vector3(31.0, 0, -10.5),
		Vector3(-68.0, 0, 10.5), Vector3(-8.0, 0, 58.0), Vector3(-24.0, 0, -10.5),
	]
	var bench_mesh := BoxMesh.new()
	bench_mesh.size = Vector3(1.8, 0.5, 0.55)
	var bench_mat := StandardMaterial3D.new()
	bench_mat.albedo_color = Color(0.55, 0.36, 0.2, 1.0)
	bench_mesh.material = bench_mat

	_benches_mm = _create_multimesh("Benches", bench_mesh, bench_positions.size(), 80.0)
	for i in range(bench_positions.size()):
		_benches_mm.multimesh.set_instance_transform(i, Transform3D(Basis(), bench_positions[i] + Vector3(0.0, 0.25, 0.0)))


func _create_multimesh(node_name: String, mesh: Mesh, count: int, vis_end: float) -> MultiMeshInstance3D:
	var mmi := MultiMeshInstance3D.new()
	mmi.name = node_name
	mmi.visibility_range_end = vis_end
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.instance_count = count
	mm.mesh = mesh
	mmi.multimesh = mm
	add_child(mmi)
	return mmi


func _apply_quality(preset: String) -> void:
	var range_scale: float = 0.72 if preset == "low" else 1.0
	if _lamps_pole_mm:
		_lamps_pole_mm.visibility_range_end = 110.0 * range_scale
	if _lamps_arm_mm:
		_lamps_arm_mm.visibility_range_end = 110.0 * range_scale
	if _lamps_bulb_mm:
		_lamps_bulb_mm.visibility_range_end = 110.0 * range_scale
	if _lamps_pool_mm:
		_lamps_pool_mm.visibility_range_end = 95.0 * range_scale
	if _trees_trunk_mm:
		_trees_trunk_mm.visibility_range_end = 120.0 * range_scale
	if _trees_crown_mm:
		_trees_crown_mm.visibility_range_end = 120.0 * range_scale
	if _trees_crown_accent_mm:
		_trees_crown_accent_mm.visibility_range_end = 115.0 * range_scale
	if _curbs_mm:
		_curbs_mm.visibility_range_end = 110.0 * range_scale
	if _markings_mm:
		_markings_mm.visibility_range_end = 100.0 * range_scale
