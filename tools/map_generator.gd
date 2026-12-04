@tool
extends EditorScript
## One-Click Top-Down Map Baker for Velanur Town.
## Reads scenes/velanur_town.tscn directly so regenerating after Phase 10B building updates takes 1 click:
## In Godot Script Editor -> File -> Run (Ctrl+Shift+X).
## Outputs res://assets/map/velanur_map.png (1024x1024) + res://assets/map/velanur_map.json.

const TOWN_SCENE_PATH := "res://scenes/velanur_town.tscn"
const OUT_PNG := "res://assets/map/velanur_map.png"
const OUT_JSON := "res://assets/map/velanur_map.json"
const MAP_SIZE := 1024
const WORLD_MIN := Vector2(-130.0, -115.0)
const WORLD_MAX := Vector2(130.0, 115.0)


func _run() -> void:
	var packed := ResourceLoader.load(TOWN_SCENE_PATH) as PackedScene
	if packed == null:
		push_error("MapGenerator: Could not load " + TOWN_SCENE_PATH)
		return
	var town := packed.instantiate()
	var img := Image.create(MAP_SIZE, MAP_SIZE, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.86, 0.81, 0.71, 1.0)) # Warm Sun-Baked Velanur ground tone

	# Subtle map grid lines every 40 meters
	var gx: float = -120.0
	while gx <= 120.0:
		var px: int = int(_w2px(Vector2(gx, 0.0)).x)
		_draw_rect(img, Rect2i(px, 0, 1, MAP_SIZE), Color(0.80, 0.75, 0.65, 1.0))
		gx += 40.0
	var gz: float = -100.0
	while gz <= 100.0:
		var py: int = int(_w2px(Vector2(0.0, gz)).y)
		_draw_rect(img, Rect2i(0, py, MAP_SIZE, 1), Color(0.80, 0.75, 0.65, 1.0))
		gz += 40.0

	# Draw roads
	var roads := town.get_node_or_null("Roads")
	if roads:
		for child in roads.get_children():
			if child is MeshInstance3D and (child as MeshInstance3D).mesh is BoxMesh:
				var mi := child as MeshInstance3D
				var sz: Vector3 = (mi.mesh as BoxMesh).size
				_draw_world_box(img, mi.global_position.x, mi.global_position.z, sz.x + 1.0, sz.z + 1.0, Color(0.32, 0.35, 0.40, 1.0))
				_draw_world_box(img, mi.global_position.x, mi.global_position.z, sz.x - 1.2, sz.z - 1.2, Color(0.39, 0.42, 0.48, 1.0))

	# Draw Park grass & Rail track
	var park := town.get_node_or_null("Landmarks/ParkArea/ParkGrass") as MeshInstance3D
	if park and park.mesh is BoxMesh:
		var psz: Vector3 = (park.mesh as BoxMesh).size
		_draw_world_box(img, park.global_position.x, park.global_position.z, psz.x, psz.z, Color(0.45, 0.64, 0.44, 1.0))

	var rail := town.get_node_or_null("Landmarks/RailTrack") as MeshInstance3D
	if rail and rail.mesh is BoxMesh:
		var rsz: Vector3 = (rail.mesh as BoxMesh).size
		_draw_world_box(img, rail.global_position.x, rail.global_position.z, rsz.x, rsz.z + 0.6, Color(0.28, 0.26, 0.24, 1.0))

	# Draw modular buildings & landmarks cleanly
	_paint_tree_buildings(img, town)

	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://assets/map"))
	img.save_png(ProjectSettings.globalize_path(OUT_PNG))

	var meta := {
		"world_min": [WORLD_MIN.x, WORLD_MIN.y],
		"world_max": [WORLD_MAX.x, WORLD_MAX.y],
		"size": [MAP_SIZE, MAP_SIZE],
	}
	var f := FileAccess.open(OUT_JSON, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(meta, "\t"))
		f.close()

	town.queue_free()
	print("MapGenerator: Baked 1024x1024 map cleanly -> ", OUT_PNG)


func _paint_tree_buildings(img: Image, node: Node) -> void:
	for child in node.get_children():
		if child.has_method("get") and child.get("building_size") != null:
			var bpos: Vector3 = (child as Node3D).global_position
			var bsz: Vector3 = child.get("building_size")
			var col := Color(0.75, 0.44, 0.31, 1.0) # Terracotta roof tone
			if child.name == "Hospital":
				col = Color(0.84, 0.90, 0.94, 1.0)
			elif child.name == "School":
				col = Color(0.88, 0.72, 0.36, 1.0)
			elif child.name == "Temple":
				col = Color(0.82, 0.34, 0.24, 1.0)
			elif child.name.begins_with("House"):
				col = Color(0.76, 0.50, 0.34, 1.0)
			_draw_world_box(img, bpos.x, bpos.z, bsz.x + 0.8, bsz.z + 0.8, Color(0.22, 0.18, 0.16, 1.0))
			_draw_world_box(img, bpos.x, bpos.z, bsz.x, bsz.z, col)
		elif child.name == "PoliceStation":
			var ps: Vector3 = (child as Node3D).global_position
			_draw_world_box(img, ps.x, ps.z - 4.0, 17.5, 13.5, Color(0.16, 0.24, 0.38, 1.0))
			_draw_world_box(img, ps.x, ps.z - 4.0, 16.0, 12.0, Color(0.24, 0.40, 0.64, 1.0))
		_paint_tree_buildings(img, child)


func _w2px(world_xz: Vector2) -> Vector2:
	var u: float = (world_xz.x - WORLD_MIN.x) / (WORLD_MAX.x - WORLD_MIN.x)
	var v: float = (world_xz.y - WORLD_MIN.y) / (WORLD_MAX.y - WORLD_MIN.y)
	return Vector2(clampf(u, 0.0, 1.0) * float(MAP_SIZE), clampf(v, 0.0, 1.0) * float(MAP_SIZE))


func _draw_world_box(img: Image, cx: float, cz: float, wx: float, wz: float, color: Color) -> void:
	var p0: Vector2 = _w2px(Vector2(cx - wx * 0.5, cz - wz * 0.5))
	var p1: Vector2 = _w2px(Vector2(cx + wx * 0.5, cz + wz * 0.5))
	var rx: int = int(floor(minf(p0.x, p1.x)))
	var ry: int = int(floor(minf(p0.y, p1.y)))
	var rw: int = maxi(1, int(ceil(absf(p1.x - p0.x))))
	var rh: int = maxi(1, int(ceil(absf(p1.y - p0.y))))
	_draw_rect(img, Rect2i(rx, ry, rw, rh), color)


func _draw_rect(img: Image, rect: Rect2i, color: Color) -> void:
	var clipped := rect.intersection(Rect2i(0, 0, MAP_SIZE, MAP_SIZE))
	if clipped.size.x <= 0 or clipped.size.y <= 0:
		return
	img.fill_rect(clipped, color)
