class_name CharacterRigHelper
extends RefCounted
## Stylized-realistic low-poly articulated 3D character builder matching img 1 - img 4.
## Uses deterministic hierarchical Node3D joint pivots (HipsPivot -> SpinePivot/Legs -> Head/Arms)
## grounded cleanly at y = 0.00 m with mobile-friendly PBR materials and zero Skeleton3D collapse.

static var _shared_mats: Dictionary = {}
static var _shared_blob_mat: StandardMaterial3D = null

const PORTRAIT_BY_PRESET: Dictionary = {
	"detective": "res://assets/portraits/inspector.png",
	"constable": "res://assets/portraits/constable.png",
	"tea_master": "res://assets/portraits/tea_master.png",
	"businessman": "res://assets/portraits/businessman.png",
	"veshti_man": "res://assets/portraits/male_elder_veshti.png",
	"plaid_man": "res://assets/portraits/male_tilak.png",
	"polo_man": "res://assets/portraits/male_young_glasses.png",
	"lungi_man": "res://assets/portraits/male_lungi_rugged.png",
	"saree_silk": "res://assets/portraits/female_maroon_saree.png",
	"saree_elder": "res://assets/portraits/female_elder_mustard.png",
	"kurti_modern": "res://assets/portraits/female_teal_kurti.png",
	"saree_blue": "res://assets/portraits/female_blue_saree.png",
}


static func resolve_preset_for_npc(npc_id: String, npc_role: String = "") -> String:
	var key: String = npc_id.strip_edges().to_lower()
	if key.contains("murugan"):
		return "tea_master"
	if key.contains("constable") or key.contains("velu") or key.contains("mohan"):
		return "constable"
	if key.contains("senthil") or key.contains("kandasamy") or key.contains("ravichandran"):
		return "businessman"
	if key.contains("muthu") or key.contains("perumal") or key.contains("ramasamy"):
		return "veshti_man"
	if key.contains("saravanan") or key.contains("kumar") or key.contains("kuppusamy"):
		return "plaid_man"
	if key.contains("gopi") or key.contains("karthik") or key.contains("anbu"):
		return "polo_man"
	if key.contains("rajendran") or key.contains("ganesan") or key.contains("sekhar"):
		return "lungi_man"
	if key.contains("kavitha") or key.contains("selvi"):
		return "saree_silk"
	if key.contains("meena") or key.contains("divya") or key.contains("anitha") or key.contains("priya"):
		return "kurti_modern"
	if key.contains("revathi") or key.contains("valliammal") or key.contains("lakshmi"):
		return "saree_elder"
	if key.contains("rani") or key.contains("devi") or key.contains("malathi") or key.contains("valli"):
		return "saree_blue"
	if npc_role == "Shopkeeper":
		return "plaid_man"
	return "veshti_man"


static func get_portrait_path(npc_id: String, npc_role: String = "") -> String:
	var preset: String = resolve_preset_for_npc(npc_id, npc_role)
	var p: String = str(PORTRAIT_BY_PRESET.get(preset, "res://assets/portraits/male_tilak.png"))
	if ResourceLoader.exists(p):
		return p
	return "res://assets/portraits/inspector.png"


static func attach_humanoid_rig(
	visual_body: MeshInstance3D,
	shirt_color: Color,
	is_player: bool,
	style_preset: String = "auto"
) -> Dictionary:
	if visual_body == null:
		return {}

	var preset: String = style_preset
	if preset == "auto":
		preset = "detective" if is_player else "veshti_man"

	var is_female: bool = preset in ["saree_silk", "saree_elder", "kurti_modern", "saree_blue"]
	var is_elder: bool = preset in ["tea_master", "veshti_man", "saree_elder"]

	# Clear procedural placeholder mesh cleanly while keeping VisualBody node path intact.
	visual_body.mesh = ArrayMesh.new()
	var old_nose := visual_body.get_node_or_null("FacingNose") as Node3D
	if old_nose:
		old_nose.visible = false

	var old_rig := visual_body.get_node_or_null("RigRoot")
	if old_rig:
		old_rig.queue_free()

	var rig_root := Node3D.new()
	rig_root.name = "RigRoot"
	rig_root.position = Vector3(0.0, -visual_body.position.y, 0.0)
	if is_female:
		rig_root.scale = Vector3(0.95, 0.96, 0.95)
	visual_body.add_child(rig_root)

	# Grounded soft blob shadow disc
	var blob := MeshInstance3D.new()
	blob.name = "BlobShadow"
	var blob_mesh := PlaneMesh.new()
	blob_mesh.size = Vector2(0.82, 0.82)
	blob.mesh = blob_mesh
	blob.position = Vector3(0.0, 0.025, 0.0)
	blob.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	blob.visibility_range_end = 55.0
	blob.set_surface_override_material(0, _get_blob_material())
	rig_root.add_child(blob)

	# Materials matching img 1 - img 4
	var shirt_mat := StandardMaterial3D.new()
	shirt_mat.roughness = 0.80
	match preset:
		"detective":
			shirt_mat.albedo_color = shirt_color if is_player else Color(0.76, 0.65, 0.44, 1.0)
		"constable":
			shirt_mat.albedo_color = Color(0.75, 0.64, 0.43, 1.0)
		"tea_master", "businessman":
			shirt_mat.albedo_color = Color(0.96, 0.95, 0.92, 1.0)
		"veshti_man":
			shirt_mat.albedo_color = Color(0.50, 0.67, 0.85, 1.0)
		"plaid_man":
			shirt_mat.albedo_color = Color(1.0, 1.0, 1.0, 1.0)
			if ResourceLoader.exists("res://assets/textures/fabric_shirt_plaid.png"):
				shirt_mat.albedo_texture = ResourceLoader.load("res://assets/textures/fabric_shirt_plaid.png") as Texture2D
		"polo_man":
			shirt_mat.albedo_color = Color(0.55, 0.17, 0.21, 1.0)
		"lungi_man":
			shirt_mat.albedo_color = Color(0.27, 0.36, 0.24, 1.0)
		"saree_silk":
			shirt_mat.albedo_color = Color(0.56, 0.14, 0.22, 1.0)
		"saree_elder":
			shirt_mat.albedo_color = Color(0.21, 0.35, 0.19, 1.0)
		"kurti_modern":
			shirt_mat.albedo_color = Color(0.19, 0.56, 0.62, 1.0)
		"saree_blue":
			shirt_mat.albedo_color = Color(0.17, 0.32, 0.60, 1.0)
		_:
			shirt_mat.albedo_color = shirt_color

	var trouser_mat := StandardMaterial3D.new()
	trouser_mat.roughness = 0.84
	match preset:
		"detective", "constable":
			trouser_mat.albedo_color = Color(0.50, 0.42, 0.27, 1.0)
		"veshti_man":
			trouser_mat.albedo_color = Color(0.96, 0.94, 0.89, 1.0)
		"tea_master", "lungi_man":
			trouser_mat.albedo_color = Color(1.0, 1.0, 1.0, 1.0)
			if ResourceLoader.exists("res://assets/textures/fabric_lungi_checkered.png"):
				trouser_mat.albedo_texture = ResourceLoader.load("res://assets/textures/fabric_lungi_checkered.png") as Texture2D
		"businessman", "plaid_man":
			trouser_mat.albedo_color = Color(0.25, 0.26, 0.29, 1.0)
		"polo_man":
			trouser_mat.albedo_color = Color(0.17, 0.25, 0.41, 1.0)
		"saree_silk":
			trouser_mat.albedo_color = Color(1.0, 1.0, 1.0, 1.0)
			if ResourceLoader.exists("res://assets/textures/fabric_saree_maroon_gold.png"):
				trouser_mat.albedo_texture = ResourceLoader.load("res://assets/textures/fabric_saree_maroon_gold.png") as Texture2D
		"saree_elder":
			trouser_mat.albedo_color = Color(0.84, 0.61, 0.19, 1.0)
		"kurti_modern":
			trouser_mat.albedo_color = Color(0.95, 0.94, 0.90, 1.0)
		"saree_blue":
			trouser_mat.albedo_color = Color(0.19, 0.34, 0.64, 1.0)
		_:
			trouser_mat.albedo_color = Color(0.22, 0.25, 0.31, 1.0)

	var trim_mat := StandardMaterial3D.new()
	trim_mat.albedo_color = Color(0.14, 0.19, 0.34, 1.0) if (is_player or preset in ["detective", "constable"]) else shirt_color.darkened(0.32)
	trim_mat.roughness = 0.68

	var skin_mat: StandardMaterial3D = _mat("skin", Color(0.66, 0.45, 0.32, 1.0), 0.74)
	var dark_mat: StandardMaterial3D = _mat("dark", Color(0.11, 0.11, 0.13, 1.0), 0.78)
	var hair_mat: StandardMaterial3D = _mat("hair_grey", Color(0.50, 0.50, 0.52, 1.0), 0.85) if is_elder else _mat("hair", Color(0.12, 0.10, 0.10, 1.0), 0.82)
	var leather_mat: StandardMaterial3D = _mat("leather", Color(0.36, 0.20, 0.12, 1.0), 0.48)
	var gold_mat: StandardMaterial3D = _mat("gold", Color(0.90, 0.70, 0.22, 1.0), 0.30, 0.55)
	var white_mat: StandardMaterial3D = _mat("white", Color(0.96, 0.95, 0.92, 1.0), 0.82)
	var kumkum_mat: StandardMaterial3D = _mat("kumkum", Color(0.76, 0.11, 0.13, 1.0), 0.62)
	var wood_mat: StandardMaterial3D = _mat("wood", Color(0.52, 0.33, 0.16, 1.0), 0.58)
	var silver_mat: StandardMaterial3D = _mat("silver", Color(0.84, 0.86, 0.90, 1.0), 0.28, 0.72)

	# --- HIPS PIVOT (y = 0.88 -> legs span 0.00 to -0.88 = exact ground contact) ---
	var hips := Node3D.new()
	hips.name = "HipsPivot"
	hips.position = Vector3(0.0, 0.88, 0.0)
	rig_root.add_child(hips)

	var pelvis_m := CylinderMesh.new()
	pelvis_m.top_radius = 0.145 if is_female else 0.150
	pelvis_m.bottom_radius = 0.168 if is_female else 0.155
	pelvis_m.height = 0.20
	pelvis_m.radial_segments = 12
	var pelvis := _make_part("Pelvis", pelvis_m, Vector3(0.0, 0.02, 0.0), trouser_mat)
	pelvis.scale = Vector3(1.04, 1.0, 0.68)
	hips.add_child(pelvis)

	# Draped Lower Garments (Veshti, Lungi, Saree, Kurti hem, Police/Casual Belt)
	if preset == "veshti_man":
		var wrap_m := CylinderMesh.new()
		wrap_m.top_radius = 0.154
		wrap_m.bottom_radius = 0.172
		wrap_m.height = 0.46
		wrap_m.radial_segments = 12
		var wrap := _make_part("VeshtiUpper", wrap_m, Vector3(0.0, -0.14, 0.0), trouser_mat)
		wrap.scale = Vector3(1.04, 1.0, 0.72)
		hips.add_child(wrap)
		var zari_vert := BoxMesh.new()
		zari_vert.size = Vector3(0.028, 0.46, 0.016)
		hips.add_child(_make_part("VeshtiZariVert", zari_vert, Vector3(-0.06, -0.14, -0.122), gold_mat))
		var zari_belt := CylinderMesh.new()
		zari_belt.top_radius = 0.156
		zari_belt.bottom_radius = 0.158
		zari_belt.height = 0.036
		var vb := _make_part("VeshtiGoldBelt", zari_belt, Vector3(0.0, 0.08, 0.0), gold_mat)
		vb.scale = Vector3(1.04, 1.0, 0.72)
		hips.add_child(vb)
	elif preset in ["tea_master", "lungi_man"]:
		var lungi_m := CylinderMesh.new()
		lungi_m.top_radius = 0.156
		lungi_m.bottom_radius = 0.180
		lungi_m.height = 0.50
		lungi_m.radial_segments = 12
		var lungi := _make_part("LungiWrap", lungi_m, Vector3(0.0, -0.17, 0.0), trouser_mat)
		lungi.scale = Vector3(1.04, 1.0, 0.74)
		hips.add_child(lungi)
		var knot_m := SphereMesh.new()
		knot_m.radius = 0.042
		hips.add_child(_make_part("LungiKnot", knot_m, Vector3(0.0, 0.07, -0.115), trouser_mat))
	elif preset in ["saree_silk", "saree_elder", "saree_blue"]:
		var skirt_m := CylinderMesh.new()
		skirt_m.top_radius = 0.146
		skirt_m.bottom_radius = 0.182
		skirt_m.height = 0.48
		skirt_m.radial_segments = 12
		var sk := _make_part("SareeSkirt", skirt_m, Vector3(0.0, -0.15, 0.0), trouser_mat)
		sk.scale = Vector3(1.04, 1.0, 0.75)
		hips.add_child(sk)
		var pleat_mat: Material = gold_mat if preset == "saree_silk" else (_mat("grn_hem", Color(0.18, 0.34, 0.20, 1.0), 0.8) if preset == "saree_elder" else silver_mat)
		var pleat_m := BoxMesh.new()
		pleat_m.size = Vector3(0.055, 0.48, 0.025)
		hips.add_child(_make_part("SareeBorderPleats", pleat_m, Vector3(0.0, -0.15, -0.130), pleat_mat))
	elif preset == "kurti_modern":
		var kurti_m := CylinderMesh.new()
		kurti_m.top_radius = 0.144
		kurti_m.bottom_radius = 0.176
		kurti_m.height = 0.36
		kurti_m.radial_segments = 12
		var kt := _make_part("KurtiLower", kurti_m, Vector3(0.0, -0.07, 0.0), shirt_mat)
		kt.scale = Vector3(1.03, 1.0, 0.72)
		hips.add_child(kt)
	elif preset in ["detective", "constable", "businessman", "plaid_man"]:
		var belt_m := CylinderMesh.new()
		belt_m.top_radius = 0.156
		belt_m.bottom_radius = 0.156
		belt_m.height = 0.048
		belt_m.radial_segments = 12
		var b_mat: Material = dark_mat if preset == "constable" else leather_mat
		var belt := _make_part("WaistBelt", belt_m, Vector3(0.0, 0.08, 0.0), b_mat)
		belt.scale = Vector3(1.05, 1.0, 0.69)
		hips.add_child(belt)
		var bkl := BoxMesh.new()
		bkl.size = Vector3(0.055, 0.048, 0.024)
		hips.add_child(_make_part("BeltBuckle", bkl, Vector3(0.0, 0.08, -0.114), gold_mat if preset == "businessman" else silver_mat))
		if preset == "detective":
			var holster := BoxMesh.new()
			holster.size = Vector3(0.055, 0.14, 0.08)
			hips.add_child(_make_part("SideHolster", holster, Vector3(0.165, -0.01, -0.02), leather_mat))

	# --- SPINE PIVOT (base y = 0.94 -> shoulders ~1.39, neck top ~1.48) ---
	var spine := Node3D.new()
	spine.name = "SpinePivot"
	spine.position = Vector3(0.0, 0.06, 0.0)
	hips.add_child(spine)

	var torso_m := CylinderMesh.new()
	torso_m.top_radius = 0.165 if is_female else (0.194 if preset == "tea_master" else 0.184)
	torso_m.bottom_radius = 0.132 if is_female else 0.146
	torso_m.height = 0.45
	torso_m.radial_segments = 12
	var torso := _make_part("TorsoMesh", torso_m, Vector3(0.0, 0.22, 0.0), shirt_mat)
	torso.scale = Vector3(1.06, 1.0, 0.66)
	spine.add_child(torso)

	# Neck & Shirt Collar
	var neck_m := CylinderMesh.new()
	neck_m.top_radius = 0.050 if is_female else 0.056
	neck_m.bottom_radius = 0.060 if is_female else 0.066
	neck_m.height = 0.12
	neck_m.radial_segments = 10
	spine.add_child(_make_part("Neck", neck_m, Vector3(0.0, 0.48, 0.0), skin_mat))
	if not is_female and preset != "tea_master":
		var collar_m := CylinderMesh.new()
		collar_m.top_radius = 0.086
		collar_m.bottom_radius = 0.098
		collar_m.height = 0.04
		collar_m.radial_segments = 10
		spine.add_child(_make_part("Collar", collar_m, Vector3(0.0, 0.445, 0.0), shirt_mat))

	# Archetype Torso Accessories (img 1 - img 4)
	if is_player or preset in ["detective", "constable"]:
		for sx in [-0.075, 0.075]:
			var pkt := BoxMesh.new()
			pkt.size = Vector3(0.072, 0.082, 0.022)
			spine.add_child(_make_part("UniformPocket", pkt, Vector3(sx, 0.275, -0.118), shirt_mat))
		for ex in [-0.132, 0.132]:
			var ep := BoxMesh.new()
			ep.size = Vector3(0.085, 0.020, 0.050)
			spine.add_child(_make_part("Epaulet", ep, Vector3(ex, 0.445, 0.0), trim_mat))
		var ribbon := BoxMesh.new()
		ribbon.size = Vector3(0.062, 0.018, 0.016)
		spine.add_child(_make_part("RibbonBar", ribbon, Vector3(-0.075, 0.34, -0.122), _mat("ribbon", Color(0.84, 0.24, 0.22, 1.0), 0.5)))
		var plate := BoxMesh.new()
		plate.size = Vector3(0.058, 0.018, 0.016)
		spine.add_child(_make_part("Nameplate", plate, Vector3(0.075, 0.34, -0.122), white_mat))
		if preset == "detective" or is_player:
			var strap_m := BoxMesh.new()
			strap_m.size = Vector3(0.044, 0.50, 0.23)
			var cross := _make_part("SamBrowneStrap", strap_m, Vector3(0.0, 0.22, 0.0), leather_mat)
			cross.rotation.z = deg_to_rad(-34.0)
			spine.add_child(cross)

	elif preset == "tea_master":
		var thundu := BoxMesh.new()
		thundu.size = Vector3(0.095, 0.42, 0.22)
		spine.add_child(_make_part("ShoulderThundu", thundu, Vector3(-0.125, 0.26, -0.015), white_mat))
		var tband := BoxMesh.new()
		tband.size = Vector3(0.098, 0.036, 0.225)
		spine.add_child(_make_part("ThunduStripe", tband, Vector3(-0.125, 0.08, -0.015), _mat("thundu_grn", Color(0.16, 0.52, 0.28, 1.0), 0.8)))

	elif preset == "businessman":
		var chain := TorusMesh.new()
		chain.inner_radius = 0.058
		chain.outer_radius = 0.072
		chain.rings = 10
		chain.ring_segments = 5
		var c := _make_part("GoldChain", chain, Vector3(0.0, 0.425, -0.025), gold_mat)
		c.rotation.x = deg_to_rad(68.0)
		spine.add_child(c)

	elif preset in ["saree_silk", "saree_elder", "saree_blue"]:
		var pallu := BoxMesh.new()
		pallu.size = Vector3(0.11, 0.50, 0.24)
		var pl := _make_part("SareePallu", pallu, Vector3(0.0, 0.22, 0.0), trouser_mat)
		pl.rotation.z = deg_to_rad(30.0)
		spine.add_child(pl)
		var m_chain := TorusMesh.new()
		m_chain.inner_radius = 0.054
		m_chain.outer_radius = 0.068
		m_chain.rings = 10
		m_chain.ring_segments = 5
		var mc := _make_part("Mangalsutra", m_chain, Vector3(0.0, 0.405, -0.025), dark_mat if preset == "saree_blue" else gold_mat)
		mc.rotation.x = deg_to_rad(66.0)
		spine.add_child(mc)
		if preset == "saree_blue":
			var bag := BoxMesh.new()
			bag.size = Vector3(0.095, 0.22, 0.20)
			spine.add_child(_make_part("Handbag", bag, Vector3(0.205, 0.04, 0.02), leather_mat))

	elif preset == "kurti_modern":
		var placket := BoxMesh.new()
		placket.size = Vector3(0.075, 0.14, 0.016)
		spine.add_child(_make_part("KurtiTrim", placket, Vector3(0.0, 0.36, -0.104), white_mat))
		var dup := BoxMesh.new()
		dup.size = Vector3(0.09, 0.48, 0.22)
		spine.add_child(_make_part("Dupatta", dup, Vector3(-0.112, 0.22, -0.01), white_mat))

	# --- HEAD PIVOT (base y = 1.46 -> head center 1.60, crown 1.73, cap top 1.80) ---
	var head := Node3D.new()
	head.name = "HeadPivot"
	head.position = Vector3(0.0, 0.52, 0.0)
	spine.add_child(head)

	var skull := SphereMesh.new()
	skull.radius = 0.112
	skull.height = 0.250
	skull.radial_segments = 12
	skull.rings = 8
	var hmesh := _make_part("HeadMesh", skull, Vector3(0.0, 0.13, 0.0), skin_mat)
	hmesh.scale = Vector3(0.90 if is_female else 0.94, 1.03, 0.96)
	head.add_child(hmesh)

	var nose := BoxMesh.new()
	nose.size = Vector3(0.024, 0.040, 0.028)
	head.add_child(_make_part("Nose", nose, Vector3(0.0, 0.118, -0.110), skin_mat))
	for ex in [-0.105, 0.105]:
		var ear := SphereMesh.new()
		ear.radius = 0.022
		ear.height = 0.050
		head.add_child(_make_part("Ear", ear, Vector3(ex, 0.125, 0.0), skin_mat))

	for ex in [-0.038, 0.038]:
		var sw := SphereMesh.new()
		sw.radius = 0.016
		sw.height = 0.026
		head.add_child(_make_part("EyeWhite", sw, Vector3(ex, 0.145, -0.098), white_mat))
		var si := SphereMesh.new()
		si.radius = 0.010
		si.height = 0.018
		head.add_child(_make_part("EyeIris", si, Vector3(ex, 0.145, -0.108), dark_mat))
		var br := BoxMesh.new()
		br.size = Vector3(0.032, 0.010, 0.014)
		head.add_child(_make_part("Eyebrow", br, Vector3(ex, 0.172, -0.100), hair_mat))

	var hair_m := SphereMesh.new()
	hair_m.radius = 0.116
	hair_m.height = 0.185
	hair_m.radial_segments = 12
	hair_m.rings = 6
	var hair := _make_part("HairCap", hair_m, Vector3(0.0, 0.172, 0.012), hair_mat)
	hair.scale = Vector3(0.95, 0.94, 0.98)
	head.add_child(hair)

	if not is_female:
		if preset in ["detective", "constable", "tea_master", "businessman", "veshti_man", "plaid_man", "lungi_man"]:
			var stache := BoxMesh.new()
			stache.size = Vector3(0.072 if preset in ["detective", "veshti_man", "tea_master"] else 0.058, 0.016, 0.016)
			head.add_child(_make_part("Moustache", stache, Vector3(0.0, 0.082, -0.108), hair_mat))
		if preset == "polo_man":
			var beard := BoxMesh.new()
			beard.size = Vector3(0.102, 0.062, 0.072)
			head.add_child(_make_part("BoxedBeard", beard, Vector3(0.0, 0.052, -0.072), hair_mat))
			for gx in [-0.039, 0.039]:
				var frame := BoxMesh.new()
				frame.size = Vector3(0.042, 0.026, 0.010)
				head.add_child(_make_part("GlassRim", frame, Vector3(gx, 0.146, -0.115), dark_mat))
			var bridge := BoxMesh.new()
			bridge.size = Vector3(0.024, 0.006, 0.010)
			head.add_child(_make_part("GlassBridge", bridge, Vector3(0.0, 0.149, -0.115), dark_mat))
		if preset == "plaid_man":
			for vy in [0.188, 0.199, 0.210]:
				var vstripe := BoxMesh.new()
				vstripe.size = Vector3(0.066, 0.005, 0.010)
				head.add_child(_make_part("Vibhuti", vstripe, Vector3(0.0, vy, -0.106), white_mat))
			var tilak := SphereMesh.new()
			tilak.radius = 0.006
			head.add_child(_make_part("TilakDot", tilak, Vector3(0.0, 0.190, -0.110), kumkum_mat))
	else:
		var bindi := SphereMesh.new()
		bindi.radius = 0.008
		head.add_child(_make_part("Bindi", bindi, Vector3(0.0, 0.175, -0.108), dark_mat if preset in ["kurti_modern", "saree_blue"] else kumkum_mat))
		if preset in ["saree_silk", "saree_elder"]:
			var kum := SphereMesh.new()
			kum.radius = 0.007
			head.add_child(_make_part("HairKumkum", kum, Vector3(0.0, 0.225, -0.090), kumkum_mat))
		for ex in [-0.108, 0.108]:
			var ear_ring := SphereMesh.new()
			ear_ring.radius = 0.014 if preset == "saree_silk" else 0.010
			ear_ring.height = 0.030 if preset == "saree_silk" else 0.018
			head.add_child(_make_part("Earring", ear_ring, Vector3(ex, 0.098, -0.004), gold_mat if preset in ["saree_silk", "saree_elder"] else silver_mat))

		if preset == "kurti_modern":
			var braid := CylinderMesh.new()
			braid.top_radius = 0.028
			braid.bottom_radius = 0.018
			braid.height = 0.30
			head.add_child(_make_part("HairBraid", braid, Vector3(0.065, -0.03, 0.095), hair_mat))
			var jas := CylinderMesh.new()
			jas.top_radius = 0.034
			jas.bottom_radius = 0.034
			jas.height = 0.09
			head.add_child(_make_part("JasmineBraid", jas, Vector3(0.058, 0.08, 0.110), white_mat))
		else:
			var bun := SphereMesh.new()
			bun.radius = 0.052
			bun.height = 0.092
			head.add_child(_make_part("HairBun", bun, Vector3(0.0, 0.12, 0.118), hair_mat))
			if preset != "saree_elder":
				var gar := TorusMesh.new()
				gar.inner_radius = 0.040
				gar.outer_radius = 0.060
				var gm := _make_part("JasmineGarland", gar, Vector3(0.0, 0.125, 0.106), white_mat)
				gm.rotation.x = deg_to_rad(82.0)
				head.add_child(gm)

	# Police Headgear (Peaked Service Cap or Navy Beret)
	var cap_mesh: MeshInstance3D = null
	if is_player or preset == "detective":
		var crown := CylinderMesh.new()
		crown.top_radius = 0.142
		crown.bottom_radius = 0.116
		crown.height = 0.072
		crown.radial_segments = 12
		cap_mesh = _make_part("CapCrown", crown, Vector3(0.0, 0.242, -0.004), shirt_mat)
		cap_mesh.rotation.x = deg_to_rad(-4.0)
		head.add_child(cap_mesh)
		var band := CylinderMesh.new()
		band.top_radius = 0.124
		band.bottom_radius = 0.120
		band.height = 0.032
		cap_mesh.add_child(_make_part("CapBand", band, Vector3(0.0, -0.025, 0.0), trim_mat))
		var brim := BoxMesh.new()
		brim.size = Vector3(0.18, 0.016, 0.105)
		var bm := _make_part("CapBrim", brim, Vector3(0.0, -0.036, -0.118), dark_mat)
		bm.rotation.x = deg_to_rad(14.0)
		cap_mesh.add_child(bm)
		var crest := BoxMesh.new()
		crest.size = Vector3(0.032, 0.036, 0.016)
		cap_mesh.add_child(_make_part("CapCrest", crest, Vector3(0.0, 0.012, -0.126), gold_mat))
	elif preset == "constable":
		var beret := SphereMesh.new()
		beret.radius = 0.130
		beret.height = 0.082
		cap_mesh = _make_part("ConstableBeret", beret, Vector3(0.015, 0.220, 0.0), trim_mat)
		cap_mesh.rotation.z = deg_to_rad(-12.0)
		head.add_child(cap_mesh)
		var c_badge := BoxMesh.new()
		c_badge.size = Vector3(0.028, 0.028, 0.014)
		cap_mesh.add_child(_make_part("BeretCrest", c_badge, Vector3(-0.03, 0.008, -0.122), silver_mat))

	# --- ARMS (LeftArmPivot / RightArmPivot at y = 1.37) ---
	var sleeveless: bool = (preset == "tea_master")
	var arm_l := _build_arm_pivot(spine, "LeftArmPivot", Vector3(-0.215 if not is_female else -0.195, 0.42, 0.0), skin_mat if sleeveless else shirt_mat, skin_mat, gold_mat, preset == "businessman" or preset == "detective" or preset == "kurti_modern")
	var arm_r := _build_arm_pivot(spine, "RightArmPivot", Vector3(0.215 if not is_female else 0.195, 0.42, 0.0), skin_mat if sleeveless else shirt_mat, skin_mat, gold_mat, false)
	if preset == "constable":
		var r_pivot := spine.get_node_or_null("RightArmPivot")
		if r_pivot:
			var lathi := CylinderMesh.new()
			lathi.top_radius = 0.015
			lathi.bottom_radius = 0.013
			lathi.height = 0.72
			var lp := _make_part("PoliceLathi", lathi, Vector3(0.015, -0.62, -0.05), wood_mat)
			lp.rotation.x = deg_to_rad(10.0)
			r_pivot.add_child(lp)

	# --- LEGS (LeftLegPivot / RightLegPivot at HipsPivot y = 0.88, span -0.88 down to y = 0.00) ---
	var leg_l := _build_leg_pivot(hips, "LeftLegPivot", Vector3(-0.088, 0.0, 0.0), preset, trouser_mat, skin_mat, leather_mat, dark_mat, gold_mat)
	var leg_r := _build_leg_pivot(hips, "RightLegPivot", Vector3(0.088, 0.0, 0.0), preset, trouser_mat, skin_mat, leather_mat, dark_mat, gold_mat)

	var anim_player := AnimationPlayer.new()
	anim_player.name = "AnimationPlayer"
	rig_root.add_child(anim_player)

	var lib := AnimationLibrary.new()
	lib.add_animation("idle", _make_idle_anim())
	lib.add_animation("walk", _make_locomotion_anim(0.76, 0.42, 0.04, 0.018))
	lib.add_animation("run", _make_locomotion_anim(0.46, 0.62, 0.14, 0.028))
	lib.add_animation("crossing", _make_crossing_anim())
	lib.add_animation("patrol", _make_locomotion_anim(0.95, 0.28, 0.02, 0.010))
	lib.add_animation("talk", _make_talk_anim())
	lib.add_animation("interact", _make_interact_anim())
	lib.add_animation("vehicle", _make_vehicle_anim())
	anim_player.add_animation_library("", lib)
	anim_player.play("idle")

	return {
		"rig_root": rig_root,
		"skeleton": hips,
		"anim": anim_player,
		"meshes": {
			"torso": torso,
			"arm_l": arm_l,
			"arm_r": arm_r,
			"leg_l": leg_l,
			"leg_r": leg_r,
			"cap": cap_mesh,
		},
		"mats": {
			"shirt": shirt_mat,
			"trousers": trouser_mat,
			"trim": trim_mat,
		},
	}


static func _build_arm_pivot(parent_node: Node3D, pivot_name: String, offset: Vector3, upper_mat: Material, skin_mat: Material, gold_mat: Material, has_watch: bool) -> MeshInstance3D:
	var pivot := Node3D.new()
	pivot.name = pivot_name
	pivot.position = offset
	parent_node.add_child(pivot)

	var sh := SphereMesh.new()
	sh.radius = 0.056
	sh.height = 0.11
	var sleeve_upper := _make_part("Shoulder", sh, Vector3.ZERO, upper_mat)
	pivot.add_child(sleeve_upper)

	var sl := CylinderMesh.new()
	sl.top_radius = 0.052
	sl.bottom_radius = 0.048
	sl.height = 0.21
	pivot.add_child(_make_part("UpperArm", sl, Vector3(0.0, -0.105, 0.0), upper_mat))

	var fa := CylinderMesh.new()
	fa.top_radius = 0.044
	fa.bottom_radius = 0.036
	fa.height = 0.25
	pivot.add_child(_make_part("Forearm", fa, Vector3(0.0, -0.32, 0.0), skin_mat))

	if has_watch:
		var wm := CylinderMesh.new()
		wm.top_radius = 0.040
		wm.bottom_radius = 0.040
		wm.height = 0.026
		pivot.add_child(_make_part("Wristwatch", wm, Vector3(0.0, -0.41, 0.0), gold_mat))

	var hm := SphereMesh.new()
	hm.radius = 0.040
	hm.height = 0.088
	pivot.add_child(_make_part("Hand", hm, Vector3(0.0, -0.465, 0.0), skin_mat))
	return sleeve_upper


static func _build_leg_pivot(parent_node: Node3D, pivot_name: String, offset: Vector3, preset: String, trouser_mat: Material, skin_mat: Material, leather_mat: Material, dark_mat: Material, gold_mat: Material) -> MeshInstance3D:
	var pivot := Node3D.new()
	pivot.name = pivot_name
	pivot.position = offset
	parent_node.add_child(pivot)

	var hip := SphereMesh.new()
	hip.radius = 0.072
	hip.height = 0.14
	var main_leg := _make_part("LegTop", hip, Vector3.ZERO, trouser_mat)
	pivot.add_child(main_leg)

	var is_draped: bool = preset in ["veshti_man", "saree_silk", "saree_elder", "saree_blue", "kurti_modern"]
	var is_mid_calf_lungi: bool = preset in ["tea_master", "lungi_man"]

	if is_mid_calf_lungi:
		var top_wrap := CylinderMesh.new()
		top_wrap.top_radius = 0.078
		top_wrap.bottom_radius = 0.076
		top_wrap.height = 0.44
		pivot.add_child(_make_part("LungiLeg", top_wrap, Vector3(0.0, -0.22, 0.0), trouser_mat))
		var calf := CylinderMesh.new()
		calf.top_radius = 0.054
		calf.bottom_radius = 0.042
		calf.height = 0.36
		pivot.add_child(_make_part("Calf", calf, Vector3(0.0, -0.60, 0.0), skin_mat))
	else:
		var shaft := CylinderMesh.new()
		shaft.top_radius = 0.076 if is_draped else 0.068
		shaft.bottom_radius = 0.072 if is_draped else 0.056
		shaft.height = 0.74
		pivot.add_child(_make_part("LegShaft", shaft, Vector3(0.0, -0.37, 0.0), trouser_mat))
		if preset == "veshti_man" or preset == "saree_silk":
			var hem := CylinderMesh.new()
			hem.top_radius = 0.074
			hem.bottom_radius = 0.076
			hem.height = 0.042
			pivot.add_child(_make_part("ZariHem", hem, Vector3(0.0, -0.71, 0.0), gold_mat))

	# Grounded footwear at local -0.88 (= world y = 0.00)
	if preset in ["veshti_man", "tea_master", "lungi_man", "saree_silk", "saree_elder", "kurti_modern", "saree_blue"]:
		var ankle := CylinderMesh.new()
		ankle.top_radius = 0.044
		ankle.bottom_radius = 0.040
		ankle.height = 0.09
		pivot.add_child(_make_part("Ankle", ankle, Vector3(0.0, -0.785, 0.0), skin_mat))
		var sandal := BoxMesh.new()
		sandal.size = Vector3(0.095, 0.046, 0.19)
		pivot.add_child(_make_part("Sandals", sandal, Vector3(0.0, -0.857, -0.025), leather_mat if preset == "veshti_man" else dark_mat))
	else:
		var boot := BoxMesh.new()
		boot.size = Vector3(0.105, 0.096, 0.21)
		var shoe_mat: Material = _mat("white", Color(0.92, 0.92, 0.90, 1.0), 0.7) if preset == "polo_man" else (dark_mat if preset == "constable" else leather_mat)
		pivot.add_child(_make_part("Shoe", boot, Vector3(0.0, -0.832, -0.028), shoe_mat))

	return main_leg


static func _make_part(node_name: String, mesh: Mesh, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.position = pos
	mi.visibility_range_end = 95.0
	if mat:
		mi.set_surface_override_material(0, mat)
	return mi


static func _make_idle_anim() -> Animation:
	var anim := Animation.new()
	anim.length = 2.4
	anim.loop_mode = Animation.LOOP_LINEAR
	var t_spine: int = anim.add_track(Animation.TYPE_POSITION_3D)
	anim.track_set_path(t_spine, "HipsPivot/SpinePivot:position")
	anim.position_track_insert_key(t_spine, 0.0, Vector3(0.0, 0.06, 0.0))
	anim.position_track_insert_key(t_spine, 1.2, Vector3(0.0, 0.072, 0.0))
	anim.position_track_insert_key(t_spine, 2.4, Vector3(0.0, 0.06, 0.0))
	var t_head: int = anim.add_track(Animation.TYPE_ROTATION_3D)
	anim.track_set_path(t_head, "HipsPivot/SpinePivot/HeadPivot:rotation")
	anim.rotation_track_insert_key(t_head, 0.0, Quaternion.IDENTITY)
	anim.rotation_track_insert_key(t_head, 1.2, Quaternion.from_euler(Vector3(0.02, 0.06, 0.0)))
	anim.rotation_track_insert_key(t_head, 2.4, Quaternion.IDENTITY)
	return anim


static func _make_locomotion_anim(length_s: float, swing_rad: float, lean_rad: float, bob_m: float) -> Animation:
	var anim := Animation.new()
	anim.length = length_s
	anim.loop_mode = Animation.LOOP_LINEAR
	var q1: float = length_s * 0.25
	var h: float = length_s * 0.5
	var q3: float = length_s * 0.75

	var t_sp_rot: int = anim.add_track(Animation.TYPE_ROTATION_3D)
	anim.track_set_path(t_sp_rot, "HipsPivot/SpinePivot:rotation")
	anim.rotation_track_insert_key(t_sp_rot, 0.0, Quaternion.from_euler(Vector3(-lean_rad, 0.0, 0.0)))

	var t_hips_pos: int = anim.add_track(Animation.TYPE_POSITION_3D)
	anim.track_set_path(t_hips_pos, "HipsPivot:position")
	anim.position_track_insert_key(t_hips_pos, 0.0, Vector3(0.0, 0.88, 0.0))
	anim.position_track_insert_key(t_hips_pos, q1, Vector3(0.0, 0.88 + bob_m, 0.0))
	anim.position_track_insert_key(t_hips_pos, h, Vector3(0.0, 0.88, 0.0))
	anim.position_track_insert_key(t_hips_pos, q3, Vector3(0.0, 0.88 + bob_m, 0.0))
	anim.position_track_insert_key(t_hips_pos, length_s, Vector3(0.0, 0.88, 0.0))

	var t_ll: int = anim.add_track(Animation.TYPE_ROTATION_3D)
	anim.track_set_path(t_ll, "HipsPivot/LeftLegPivot:rotation")
	anim.rotation_track_insert_key(t_ll, 0.0, Quaternion.from_euler(Vector3(swing_rad, 0.0, 0.0)))
	anim.rotation_track_insert_key(t_ll, h, Quaternion.from_euler(Vector3(-swing_rad, 0.0, 0.0)))
	anim.rotation_track_insert_key(t_ll, length_s, Quaternion.from_euler(Vector3(swing_rad, 0.0, 0.0)))

	var t_rl: int = anim.add_track(Animation.TYPE_ROTATION_3D)
	anim.track_set_path(t_rl, "HipsPivot/RightLegPivot:rotation")
	anim.rotation_track_insert_key(t_rl, 0.0, Quaternion.from_euler(Vector3(-swing_rad, 0.0, 0.0)))
	anim.rotation_track_insert_key(t_rl, h, Quaternion.from_euler(Vector3(swing_rad, 0.0, 0.0)))
	anim.rotation_track_insert_key(t_rl, length_s, Quaternion.from_euler(Vector3(-swing_rad, 0.0, 0.0)))

	var t_al: int = anim.add_track(Animation.TYPE_ROTATION_3D)
	anim.track_set_path(t_al, "HipsPivot/SpinePivot/LeftArmPivot:rotation")
	anim.rotation_track_insert_key(t_al, 0.0, Quaternion.from_euler(Vector3(-swing_rad * 0.78, 0.0, 0.0)))
	anim.rotation_track_insert_key(t_al, h, Quaternion.from_euler(Vector3(swing_rad * 0.78, 0.0, 0.0)))
	anim.rotation_track_insert_key(t_al, length_s, Quaternion.from_euler(Vector3(-swing_rad * 0.78, 0.0, 0.0)))

	var t_ar: int = anim.add_track(Animation.TYPE_ROTATION_3D)
	anim.track_set_path(t_ar, "HipsPivot/SpinePivot/RightArmPivot:rotation")
	anim.rotation_track_insert_key(t_ar, 0.0, Quaternion.from_euler(Vector3(swing_rad * 0.78, 0.0, 0.0)))
	anim.rotation_track_insert_key(t_ar, h, Quaternion.from_euler(Vector3(-swing_rad * 0.78, 0.0, 0.0)))
	anim.rotation_track_insert_key(t_ar, length_s, Quaternion.from_euler(Vector3(swing_rad * 0.78, 0.0, 0.0)))

	return anim


static func _make_crossing_anim() -> Animation:
	var anim: Animation = _make_locomotion_anim(0.68, 0.44, 0.05, 0.018)
	var t_hd: int = anim.add_track(Animation.TYPE_ROTATION_3D)
	anim.track_set_path(t_hd, "HipsPivot/SpinePivot/HeadPivot:rotation")
	anim.rotation_track_insert_key(t_hd, 0.0, Quaternion.from_euler(Vector3(0.0, -0.28, 0.0)))
	anim.rotation_track_insert_key(t_hd, 0.34, Quaternion.from_euler(Vector3(0.0, 0.28, 0.0)))
	anim.rotation_track_insert_key(t_hd, 0.68, Quaternion.from_euler(Vector3(0.0, -0.28, 0.0)))
	return anim


static func _make_talk_anim() -> Animation:
	var anim := Animation.new()
	anim.length = 1.6
	anim.loop_mode = Animation.LOOP_LINEAR
	var t_ar: int = anim.add_track(Animation.TYPE_ROTATION_3D)
	anim.track_set_path(t_ar, "HipsPivot/SpinePivot/RightArmPivot:rotation")
	anim.rotation_track_insert_key(t_ar, 0.0, Quaternion.from_euler(Vector3(0.25, 0.0, -0.10)))
	anim.rotation_track_insert_key(t_ar, 0.55, Quaternion.from_euler(Vector3(0.75, 0.15, -0.18)))
	anim.rotation_track_insert_key(t_ar, 1.10, Quaternion.from_euler(Vector3(0.40, -0.05, -0.12)))
	anim.rotation_track_insert_key(t_ar, 1.60, Quaternion.from_euler(Vector3(0.25, 0.0, -0.10)))

	var t_hd: int = anim.add_track(Animation.TYPE_ROTATION_3D)
	anim.track_set_path(t_hd, "HipsPivot/SpinePivot/HeadPivot:rotation")
	anim.rotation_track_insert_key(t_hd, 0.0, Quaternion.IDENTITY)
	anim.rotation_track_insert_key(t_hd, 0.6, Quaternion.from_euler(Vector3(-0.08, 0.10, 0.0)))
	anim.rotation_track_insert_key(t_hd, 1.2, Quaternion.from_euler(Vector3(0.05, -0.08, 0.0)))
	anim.rotation_track_insert_key(t_hd, 1.6, Quaternion.IDENTITY)
	return anim


static func _make_interact_anim() -> Animation:
	var anim := Animation.new()
	anim.length = 0.45
	var t_ar: int = anim.add_track(Animation.TYPE_ROTATION_3D)
	anim.track_set_path(t_ar, "HipsPivot/SpinePivot/RightArmPivot:rotation")
	anim.rotation_track_insert_key(t_ar, 0.0, Quaternion.IDENTITY)
	anim.rotation_track_insert_key(t_ar, 0.2, Quaternion.from_euler(Vector3(1.10, 0.0, 0.0)))
	anim.rotation_track_insert_key(t_ar, 0.45, Quaternion.IDENTITY)
	return anim


static func _make_vehicle_anim() -> Animation:
	var anim := Animation.new()
	anim.length = 0.5
	var t_hips: int = anim.add_track(Animation.TYPE_POSITION_3D)
	anim.track_set_path(t_hips, "HipsPivot:position")
	anim.position_track_insert_key(t_hips, 0.0, Vector3(0.0, 0.62, 0.0))
	var t_ll: int = anim.add_track(Animation.TYPE_ROTATION_3D)
	anim.track_set_path(t_ll, "HipsPivot/LeftLegPivot:rotation")
	anim.rotation_track_insert_key(t_ll, 0.0, Quaternion.from_euler(Vector3(1.2, 0.0, 0.0)))
	var t_rl: int = anim.add_track(Animation.TYPE_ROTATION_3D)
	anim.track_set_path(t_rl, "HipsPivot/RightLegPivot:rotation")
	anim.rotation_track_insert_key(t_rl, 0.0, Quaternion.from_euler(Vector3(1.2, 0.0, 0.0)))
	return anim


static func _mat(key: String, col: Color, rough: float = 0.8, metal: float = 0.0) -> StandardMaterial3D:
	if not _shared_mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = col
		m.roughness = rough
		m.metallic = metal
		_shared_mats[key] = m
	return _shared_mats[key]


static func _get_blob_material() -> StandardMaterial3D:
	if _shared_blob_mat == null:
		if ResourceLoader.exists("res://assets/materials/blob_shadow_mat.tres"):
			_shared_blob_mat = load("res://assets/materials/blob_shadow_mat.tres") as StandardMaterial3D
		if _shared_blob_mat == null:
			_shared_blob_mat = StandardMaterial3D.new()
			_shared_blob_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			_shared_blob_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			_shared_blob_mat.albedo_color = Color(0.08, 0.08, 0.10, 0.52)
	return _shared_blob_mat
