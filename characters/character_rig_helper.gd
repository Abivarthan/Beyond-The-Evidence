class_name CharacterRigHelper
extends RefCounted
## Builds a shared lightweight Skeleton3D humanoid rig + AnimationPlayer animations
## ("idle", "walk", "run", "interact", "vehicle") with zero external asset errors.
## Supports Mixamo retargeting via SkeletonProfileHumanoid if external .glb animations are added later.

static var _shared_anim_lib: AnimationLibrary = null
static var _shared_skin_mat: StandardMaterial3D = null
static var _shared_dark_mat: StandardMaterial3D = null


static func attach_humanoid_rig(visual_body: MeshInstance3D, shirt_color: Color, is_player: bool) -> Dictionary:
	if visual_body == null:
		return {}

	# Hide the Phase 1-4 pill capsule while preserving VisualBody as the rotating container.
	visual_body.mesh = null
	var nose := visual_body.get_node_or_null("FacingNose") as MeshInstance3D
	if nose:
		nose.visible = false

	var old_rig := visual_body.get_node_or_null("HumanoidRig")
	if old_rig:
		old_rig.queue_free()

	var rig_root := Node3D.new()
	rig_root.name = "HumanoidRig"
	# Align feet to ground relative to VisualBody y (~0.88 - 0.90)
	rig_root.position = Vector3(0.0, -visual_body.position.y, 0.0)
	visual_body.add_child(rig_root)

	var skel := Skeleton3D.new()
	skel.name = "Skeleton3D"
	rig_root.add_child(skel)

	var idx_hips: int = skel.add_bone("Hips")
	skel.set_bone_rest(idx_hips, Transform3D(Basis(), Vector3(0.0, 0.92, 0.0)))

	var idx_spine: int = skel.add_bone("Spine")
	skel.set_bone_parent(idx_spine, idx_hips)
	skel.set_bone_rest(idx_spine, Transform3D(Basis(), Vector3(0.0, 0.28, 0.0)))

	var idx_head: int = skel.add_bone("Head")
	skel.set_bone_parent(idx_head, idx_spine)
	skel.set_bone_rest(idx_head, Transform3D(Basis(), Vector3(0.0, 0.36, 0.0)))

	var idx_arm_l: int = skel.add_bone("LeftArm")
	skel.set_bone_parent(idx_arm_l, idx_spine)
	skel.set_bone_rest(idx_arm_l, Transform3D(Basis(), Vector3(-0.32, 0.22, 0.0)))

	var idx_arm_r: int = skel.add_bone("RightArm")
	skel.set_bone_parent(idx_arm_r, idx_spine)
	skel.set_bone_rest(idx_arm_r, Transform3D(Basis(), Vector3(0.32, 0.22, 0.0)))

	var idx_leg_l: int = skel.add_bone("LeftLeg")
	skel.set_bone_parent(idx_leg_l, idx_hips)
	skel.set_bone_rest(idx_leg_l, Transform3D(Basis(), Vector3(-0.14, -0.08, 0.0)))

	var idx_leg_r: int = skel.add_bone("RightLeg")
	skel.set_bone_parent(idx_leg_r, idx_hips)
	skel.set_bone_rest(idx_leg_r, Transform3D(Basis(), Vector3(0.14, -0.08, 0.0)))

	skel.reset_bone_poses()

	var shirt_mat := StandardMaterial3D.new()
	shirt_mat.albedo_color = shirt_color
	shirt_mat.roughness = 0.86

	var trouser_mat := StandardMaterial3D.new()
	trouser_mat.albedo_color = Color(0.22, 0.24, 0.30, 1.0) if not is_player else Color(0.45, 0.38, 0.24, 1.0)
	trouser_mat.roughness = 0.9

	var trim_mat := StandardMaterial3D.new()
	trim_mat.albedo_color = Color(0.18, 0.22, 0.34, 1.0)

	# Attach stylized low-poly meshes cleanly to bones via BoneAttachment3D
	var torso := _attach_limb(skel, "Spine", Vector3(0.48, 0.56, 0.26), Vector3(0.0, 0.05, 0.0), shirt_mat, "TorsoMesh")
	var head := _attach_limb(skel, "Head", Vector3(0.32, 0.34, 0.32), Vector3(0.0, 0.14, 0.0), _get_skin_material(), "HeadMesh")
	var cap := _attach_limb(skel, "Head", Vector3(0.35, 0.10, 0.36), Vector3(0.0, 0.30, -0.02), trim_mat, "CapMesh")
	cap.visible = is_player

	var arm_l := _attach_limb(skel, "LeftArm", Vector3(0.15, 0.48, 0.15), Vector3(0.0, -0.22, 0.0), shirt_mat, "LeftArmMesh")
	var arm_r := _attach_limb(skel, "RightArm", Vector3(0.15, 0.48, 0.15), Vector3(0.0, -0.22, 0.0), shirt_mat, "RightArmMesh")
	var leg_l := _attach_limb(skel, "LeftLeg", Vector3(0.18, 0.78, 0.18), Vector3(0.0, -0.40, 0.0), trouser_mat, "LeftLegMesh")
	var leg_r := _attach_limb(skel, "RightLeg", Vector3(0.18, 0.78, 0.18), Vector3(0.0, -0.40, 0.0), trouser_mat, "RightLegMesh")

	# Eyes direction hint on front (-Z)
	var eyes := MeshInstance3D.new()
	var em := BoxMesh.new()
	em.size = Vector3(0.20, 0.06, 0.04)
	eyes.mesh = em
	eyes.position = Vector3(0.0, 0.04, -0.17)
	eyes.set_surface_override_material(0, _get_dark_material())
	head.add_child(eyes)

	var anim_player := AnimationPlayer.new()
	anim_player.name = "AnimationPlayer"
	rig_root.add_child(anim_player)
	anim_player.add_animation_library("", _get_shared_animation_library())
	anim_player.play("idle")

	return {
		"rig_root": rig_root,
		"skeleton": skel,
		"anim": anim_player,
		"meshes": {
			"torso": torso,
			"arm_l": arm_l,
			"arm_r": arm_r,
			"leg_l": leg_l,
			"leg_r": leg_r,
			"cap": cap,
		},
		"mats": {
			"shirt": shirt_mat,
			"trousers": trouser_mat,
			"trim": trim_mat,
		},
	}


static func _attach_limb(skel: Skeleton3D, bone_name: String, size: Vector3, offset: Vector3, mat: Material, mesh_name: String) -> MeshInstance3D:
	var att := BoneAttachment3D.new()
	att.bone_name = bone_name
	skel.add_child(att)

	var m := MeshInstance3D.new()
	m.name = mesh_name
	m.visibility_range_end = 90.0
	var bm := BoxMesh.new()
	bm.size = size
	m.mesh = bm
	m.position = offset
	m.set_surface_override_material(0, mat)
	att.add_child(m)
	return m


static func _get_shared_animation_library() -> AnimationLibrary:
	if _shared_anim_lib != null:
		return _shared_anim_lib

	var lib := AnimationLibrary.new()
	lib.add_animation("idle", _make_idle_anim())
	lib.add_animation("walk", _make_stride_anim(0.8, 0.42, 0.04))
	lib.add_animation("run", _make_stride_anim(0.5, 0.72, 0.14))
	lib.add_animation("interact", _make_interact_anim())
	lib.add_animation("vehicle", _make_vehicle_anim())
	_shared_anim_lib = lib
	return _shared_anim_lib


static func _make_idle_anim() -> Animation:
	var anim := Animation.new()
	anim.length = 2.0
	anim.loop_mode = Animation.LOOP_LINEAR
	var tr_spine: int = anim.add_track(Animation.TYPE_ROTATION_3D)
	anim.track_set_path(tr_spine, "Skeleton3D:Spine")
	anim.rotation_track_insert_key(tr_spine, 0.0, Quaternion.IDENTITY)
	anim.rotation_track_insert_key(tr_spine, 1.0, Quaternion.from_euler(Vector3(-0.04, 0.0, 0.0)))
	anim.rotation_track_insert_key(tr_spine, 2.0, Quaternion.IDENTITY)
	return anim


static func _make_stride_anim(length_s: float, swing_rad: float, lean_rad: float) -> Animation:
	var anim := Animation.new()
	anim.length = length_s
	anim.loop_mode = Animation.LOOP_LINEAR
	var h: float = length_s * 0.5

	var t_spine: int = anim.add_track(Animation.TYPE_ROTATION_3D)
	anim.track_set_path(t_spine, "Skeleton3D:Spine")
	anim.rotation_track_insert_key(t_spine, 0.0, Quaternion.from_euler(Vector3(-lean_rad, 0.0, 0.0)))

	var t_ll: int = anim.add_track(Animation.TYPE_ROTATION_3D)
	anim.track_set_path(t_ll, "Skeleton3D:LeftLeg")
	anim.rotation_track_insert_key(t_ll, 0.0, Quaternion.from_euler(Vector3(swing_rad, 0.0, 0.0)))
	anim.rotation_track_insert_key(t_ll, h, Quaternion.from_euler(Vector3(-swing_rad, 0.0, 0.0)))
	anim.rotation_track_insert_key(t_ll, length_s, Quaternion.from_euler(Vector3(swing_rad, 0.0, 0.0)))

	var t_rl: int = anim.add_track(Animation.TYPE_ROTATION_3D)
	anim.track_set_path(t_rl, "Skeleton3D:RightLeg")
	anim.rotation_track_insert_key(t_rl, 0.0, Quaternion.from_euler(Vector3(-swing_rad, 0.0, 0.0)))
	anim.rotation_track_insert_key(t_rl, h, Quaternion.from_euler(Vector3(swing_rad, 0.0, 0.0)))
	anim.rotation_track_insert_key(t_rl, length_s, Quaternion.from_euler(Vector3(-swing_rad, 0.0, 0.0)))

	var t_al: int = anim.add_track(Animation.TYPE_ROTATION_3D)
	anim.track_set_path(t_al, "Skeleton3D:LeftArm")
	anim.rotation_track_insert_key(t_al, 0.0, Quaternion.from_euler(Vector3(-swing_rad * 0.85, 0.0, 0.0)))
	anim.rotation_track_insert_key(t_al, h, Quaternion.from_euler(Vector3(swing_rad * 0.85, 0.0, 0.0)))
	anim.rotation_track_insert_key(t_al, length_s, Quaternion.from_euler(Vector3(-swing_rad * 0.85, 0.0, 0.0)))

	var t_ar: int = anim.add_track(Animation.TYPE_ROTATION_3D)
	anim.track_set_path(t_ar, "Skeleton3D:RightArm")
	anim.rotation_track_insert_key(t_ar, 0.0, Quaternion.from_euler(Vector3(swing_rad * 0.85, 0.0, 0.0)))
	anim.rotation_track_insert_key(t_ar, h, Quaternion.from_euler(Vector3(-swing_rad * 0.85, 0.0, 0.0)))
	anim.rotation_track_insert_key(t_ar, length_s, Quaternion.from_euler(Vector3(swing_rad * 0.85, 0.0, 0.0)))

	return anim


static func _make_interact_anim() -> Animation:
	var anim := Animation.new()
	anim.length = 0.45
	var t_ar: int = anim.add_track(Animation.TYPE_ROTATION_3D)
	anim.track_set_path(t_ar, "Skeleton3D:RightArm")
	anim.rotation_track_insert_key(t_ar, 0.0, Quaternion.IDENTITY)
	anim.rotation_track_insert_key(t_ar, 0.2, Quaternion.from_euler(Vector3(1.15, 0.0, 0.0)))
	anim.rotation_track_insert_key(t_ar, 0.45, Quaternion.IDENTITY)
	return anim


static func _make_vehicle_anim() -> Animation:
	var anim := Animation.new()
	anim.length = 0.5
	var t_ll: int = anim.add_track(Animation.TYPE_ROTATION_3D)
	anim.track_set_path(t_ll, "Skeleton3D:LeftLeg")
	anim.rotation_track_insert_key(t_ll, 0.0, Quaternion.from_euler(Vector3(1.2, 0.0, 0.0)))
	var t_rl: int = anim.add_track(Animation.TYPE_ROTATION_3D)
	anim.track_set_path(t_rl, "Skeleton3D:RightLeg")
	anim.rotation_track_insert_key(t_rl, 0.0, Quaternion.from_euler(Vector3(1.2, 0.0, 0.0)))
	return anim


static func _get_skin_material() -> StandardMaterial3D:
	if _shared_skin_mat == null:
		_shared_skin_mat = StandardMaterial3D.new()
		_shared_skin_mat.albedo_color = Color(0.68, 0.46, 0.34, 1.0)
	return _shared_skin_mat


static func _get_dark_material() -> StandardMaterial3D:
	if _shared_dark_mat == null:
		_shared_dark_mat = StandardMaterial3D.new()
		_shared_dark_mat.albedo_color = Color(0.12, 0.12, 0.14, 1.0)
	return _shared_dark_mat
