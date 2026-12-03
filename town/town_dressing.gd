extends Node3D
## Cheap MultiMesh town dressing (trees, streetlamps with shared night-emissive bulbs,
## roadside benches, and road edge dividers) keeping draw calls minimal on mobile hardware.

static var _lamp_bulb_mat: StandardMaterial3D = null

var _trees_trunk_mm: MultiMeshInstance3D
var _trees_crown_mm: MultiMeshInstance3D
var _lamps_pole_mm: MultiMeshInstance3D
var _lamps_bulb_mm: MultiMeshInstance3D
var _benches_mm: MultiMeshInstance3D


func _ready() -> void:
	_build_multimesh_props()
	AudioManager.quality_changed.connect(_apply_quality)
	_apply_quality(AudioManager.graphics_quality)


static func get_shared_lamp_bulb_material() -> StandardMaterial3D:
	if _lamp_bulb_mat == null:
		_lamp_bulb_mat = StandardMaterial3D.new()
		_lamp_bulb_mat.albedo_color = Color(0.85, 0.85, 0.78, 1.0)
		_lamp_bulb_mat.emission_enabled = true
		_lamp_bulb_mat.emission = Color(1.0, 0.86, 0.46, 1.0)
		_lamp_bulb_mat.emission_energy_multiplier = 0.0
	return _lamp_bulb_mat


func _build_multimesh_props() -> void:
	# 1. Streetlamps along MainRoadEW & CentralAveNS
	var lamp_positions: Array[Vector3] = [
		Vector3(-55, 0, -6.5), Vector3(-35, 0, -6.5), Vector3(-12, 0, -6.5),
		Vector3(10, 0, -6.5), Vector3(26, 0, -6.5), Vector3(44, 0, -6.5), Vector3(62, 0, -6.5),
		Vector3(-55, 0, 6.5), Vector3(-35, 0, 6.5), Vector3(-12, 0, 6.5),
		Vector3(10, 0, 6.5), Vector3(26, 0, 6.5), Vector3(44, 0, 6.5),
		Vector3(6.5, 0, -52), Vector3(6.5, 0, -28), Vector3(6.5, 0, 26), Vector3(6.5, 0, 52),
		Vector3(-24, 0, -35), Vector3(-48, 0, -35), Vector3(-66, 0, 8),
	]

	var pole_mesh := CylinderMesh.new()
	pole_mesh.top_radius = 0.09
	pole_mesh.bottom_radius = 0.13
	pole_mesh.height = 4.6
	pole_mesh.radial_segments = 6
	var pole_mat := StandardMaterial3D.new()
	pole_mat.albedo_color = Color(0.24, 0.27, 0.32, 1.0)
	pole_mesh.material = pole_mat

	_lamps_pole_mm = _create_multimesh("StreetLampPoles", pole_mesh, lamp_positions.size(), 110.0)
	for i in range(lamp_positions.size()):
		var t := Transform3D(Basis(), lamp_positions[i] + Vector3(0.0, 2.3, 0.0))
		_lamps_pole_mm.multimesh.set_instance_transform(i, t)

	var bulb_mesh := BoxMesh.new()
	bulb_mesh.size = Vector3(0.42, 0.22, 0.42)
	bulb_mesh.material = get_shared_lamp_bulb_material()
	_lamps_bulb_mm = _create_multimesh("StreetLampBulbs", bulb_mesh, lamp_positions.size(), 110.0)
	for i in range(lamp_positions.size()):
		var t := Transform3D(Basis(), lamp_positions[i] + Vector3(0.0, 4.65, 0.0))
		_lamps_bulb_mm.multimesh.set_instance_transform(i, t)

	# 2. Tamil Nadu Roadside Neem / Shade Trees
	var tree_positions: Array[Vector3] = [
		Vector3(-35, 0, -18), Vector3(-48, 0, -16), Vector3(58, 0, -18), Vector3(72, 0, 12),
		Vector3(-50, 0, 24), Vector3(-64, 0, 32), Vector3(-28, 0, 24), Vector3(-10, 0, 24),
		Vector3(36, 0, -30), Vector3(54, 0, -28), Vector3(12, 0, 62), Vector3(-12, 0, 62),
		Vector3(-12, 0, -64), Vector3(12, 0, -64), Vector3(-64, 0, -56), Vector3(60, 0, 48),
		Vector3(46, 0, 60), Vector3(-42, 0, 56), Vector3(75, 0, -40), Vector3(-84, 0, -18),
	]

	var trunk_mesh := CylinderMesh.new()
	trunk_mesh.top_radius = 0.22
	trunk_mesh.bottom_radius = 0.34
	trunk_mesh.height = 3.0
	trunk_mesh.radial_segments = 6
	var trunk_mat := StandardMaterial3D.new()
	trunk_mat.albedo_color = Color(0.42, 0.28, 0.16, 1.0)
	trunk_mesh.material = trunk_mat

	_trees_trunk_mm = _create_multimesh("TreeTrunks", trunk_mesh, tree_positions.size(), 120.0)
	for i in range(tree_positions.size()):
		_trees_trunk_mm.multimesh.set_instance_transform(i, Transform3D(Basis(), tree_positions[i] + Vector3(0.0, 1.5, 0.0)))

	var crown_mesh := SphereMesh.new()
	crown_mesh.radius = 2.0
	crown_mesh.height = 3.2
	crown_mesh.radial_segments = 7
	crown_mesh.rings = 3
	var crown_mat := StandardMaterial3D.new()
	crown_mat.albedo_color = Color(0.2, 0.56, 0.24, 1.0)
	crown_mesh.material = crown_mat

	_trees_crown_mm = _create_multimesh("TreeCrowns", crown_mesh, tree_positions.size(), 120.0)
	for i in range(tree_positions.size()):
		_trees_crown_mm.multimesh.set_instance_transform(i, Transform3D(Basis(), tree_positions[i] + Vector3(0.0, 4.1, 0.0)))

	# 3. Shop & Bus Stand Benches
	var bench_positions: Array[Vector3] = [
		Vector3(14.5, 0, -10.5), Vector3(31.0, 0, -10.5),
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
	if _lamps_bulb_mm:
		_lamps_bulb_mm.visibility_range_end = 110.0 * range_scale
	if _trees_trunk_mm:
		_trees_trunk_mm.visibility_range_end = 120.0 * range_scale
	if _trees_crown_mm:
		_trees_crown_mm.visibility_range_end = 120.0 * range_scale
