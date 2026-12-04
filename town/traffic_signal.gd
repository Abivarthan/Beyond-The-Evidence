extends Node3D
class_name TrafficSignalPost
## Visible stylized-realistic 3-color Traffic Signal Pole with cantilever head + pedestrian walk beacon.

var _mat_red: StandardMaterial3D
var _mat_yellow: StandardMaterial3D
var _mat_green: StandardMaterial3D
var _mat_ped_walk: StandardMaterial3D
var _mat_ped_stop: StandardMaterial3D
var _built: bool = false


func _ready() -> void:
	if not _built:
		build_geometry()


func build_geometry(arm_length: float = 2.6) -> void:
	if _built:
		return
	_built = true

	var pole_mat := StandardMaterial3D.new()
	pole_mat.albedo_color = Color(0.24, 0.26, 0.29, 1.0)
	pole_mat.metallic = 0.55
	pole_mat.roughness = 0.45

	var band_yellow := StandardMaterial3D.new()
	band_yellow.albedo_color = Color(0.95, 0.75, 0.14, 1.0)
	band_yellow.roughness = 0.55

	var box_mat := StandardMaterial3D.new()
	box_mat.albedo_color = Color(0.10, 0.11, 0.13, 1.0)
	box_mat.roughness = 0.72

	_mat_red = _make_lamp_mat(Color(0.96, 0.16, 0.12, 1.0))
	_mat_yellow = _make_lamp_mat(Color(0.98, 0.74, 0.10, 1.0))
	_mat_green = _make_lamp_mat(Color(0.14, 0.88, 0.34, 1.0))
	_mat_ped_walk = _make_lamp_mat(Color(0.20, 0.92, 0.48, 1.0))
	_mat_ped_stop = _make_lamp_mat(Color(0.95, 0.22, 0.18, 1.0))

	# Vertical steel mast (5.1m tall)
	var mast_m := CylinderMesh.new()
	mast_m.top_radius = 0.085
	mast_m.bottom_radius = 0.115
	mast_m.height = 5.1
	mast_m.radial_segments = 10
	var mast := _mi("Mast", mast_m, Vector3(0.0, 2.55, 0.0), pole_mat)
	add_child(mast)

	# Yellow safety collar near bottom
	var collar_m := CylinderMesh.new()
	collar_m.top_radius = 0.122
	collar_m.bottom_radius = 0.126
	collar_m.height = 0.75
	add_child(_mi("SafetyBand", collar_m, Vector3(0.0, 0.85, 0.0), band_yellow))

	# Concrete pedestal plinth
	var base_m := CylinderMesh.new()
	base_m.top_radius = 0.22
	base_m.bottom_radius = 0.26
	base_m.height = 0.24
	add_child(_mi("Plinth", base_m, Vector3(0.0, 0.12, 0.0), pole_mat))

	# Cantilever arm extending along local -X over incoming lane
	var arm_m := CylinderMesh.new()
	arm_m.top_radius = 0.06
	arm_m.bottom_radius = 0.075
	arm_m.height = arm_length
	arm_m.radial_segments = 8
	var arm := _mi("CantileverArm", arm_m, Vector3(-arm_length * 0.5, 4.90, 0.0), pole_mat)
	arm.rotation.z = deg_to_rad(90.0)
	add_child(arm)

	# Dual-sided Signal Housing (mounted at arm end & pole mid so visible from all angles)
	var head := _create_signal_box(box_mat, _mat_red, _mat_yellow, _mat_green)
	head.position = Vector3(-arm_length * 0.78, 4.55, 0.0)
	add_child(head)

	# Pedestrian Walk/Don't Walk indicator at 2.4m eye level facing crosswalk
	var ped_box_m := BoxMesh.new()
	ped_box_m.size = Vector3(0.26, 0.44, 0.22)
	add_child(_mi("PedBox", ped_box_m, Vector3(0.0, 2.35, -0.14), box_mat))

	var lens_m := SphereMesh.new()
	lens_m.radius = 0.075
	lens_m.height = 0.12
	add_child(_mi("PedStop", lens_m, Vector3(0.0, 2.45, -0.23), _mat_ped_stop))
	add_child(_mi("PedWalk", lens_m, Vector3(0.0, 2.25, -0.23), _mat_ped_walk))

	set_aspect("RED", false)


func set_aspect(phase: String, ped_walk: bool) -> void:
	if not _built:
		return
	var is_red: bool = (phase == "RED")
	var is_yel: bool = (phase == "YELLOW")
	var is_grn: bool = (phase == "GREEN")
	_set_lamp(_mat_red, is_red)
	_set_lamp(_mat_yellow, is_yel)
	_set_lamp(_mat_green, is_grn)
	_set_lamp(_mat_ped_walk, ped_walk)
	_set_lamp(_mat_ped_stop, not ped_walk)


func _create_signal_box(box_mat: Material, m_r: Material, m_y: Material, m_g: Material) -> Node3D:
	var holder := Node3D.new()
	var body_m := BoxMesh.new()
	body_m.size = Vector3(0.38, 1.02, 0.34)
	holder.add_child(_mi("Housing", body_m, Vector3.ZERO, box_mat))

	var lens_m := CylinderMesh.new()
	lens_m.top_radius = 0.115
	lens_m.bottom_radius = 0.115
	lens_m.height = 0.38
	lens_m.radial_segments = 12

	var ys := [0.30, 0.0, -0.30]
	var mats := [m_r, m_y, m_g]
	for i in range(3):
		var l := _mi("Lens_%d" % i, lens_m, Vector3(0.0, ys[i], 0.0), mats[i])
		l.rotation.x = deg_to_rad(90.0)
		holder.add_child(l)
	return holder


func _make_lamp_mat(col: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col * 0.25
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = 0.08
	m.roughness = 0.2
	return m


func _set_lamp(m: StandardMaterial3D, lit: bool) -> void:
	if m == null:
		return
	m.emission_energy_multiplier = 2.6 if lit else 0.05
	m.albedo_color = m.emission if lit else m.emission * 0.18


func _mi(n: String, mesh: Mesh, pos: Vector3, mat: Material) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.name = n
	m.mesh = mesh
	m.position = pos
	m.visibility_range_end = 150.0
	if mat:
		m.set_surface_override_material(0, mat)
	return m
