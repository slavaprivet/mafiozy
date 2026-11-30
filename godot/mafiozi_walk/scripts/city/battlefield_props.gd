extends Node3D
## Siege-camp dressing. All coordinates are local to the battlefield origin.
## Static repeated pieces are batched by mesh/material and 55 m visibility cell.

const SEED := 318726
const SHARD_LIMIT := 20
const SHARD_LIFE := 5.0
## Broken components first fall as bounded rigid bodies. Once physics proves contact, a
## substantial component becomes static spatial rubble with matching visible geometry.
const DECOR_ACTIVE_LIMIT := 48
const DECOR_CONTACT_PROBE := 0.075
const DECOR_SUPPORT_FRAMES := 3
const DECOR_BACKLOG_PER_FRAME := 6
const RUBBLE_BANK_CAPACITY := 128
const RUBBLE_SPATIAL_CELL := 8.0
const RUBBLE_MIN_EXTENT := 0.16
const RUBBLE_SUPPORT_AUDITS_PER_FRAME := 12
const TREE_LOG_LIMIT := 32
const TREE_PICKUP_DISTANCE := 2.35
const TREE_MARK_LIMIT := 48
const TREE_MARKS_PER_TREE := 4
const TREE_BRANCH_COUNT := 5

var _rng := RandomNumberGenerator.new()
var _materials: Dictionary = {}
var _batch_materials: Dictionary = {}
var _meshes: Dictionary = {}
var _pending: Dictionary = {}
var _batches: Dictionary = {}
var _groups: Dictionary = {}
var _decor_supports: Dictionary = {}
var _decor_dependents: Dictionary = {}
var _decor_pending_support: Dictionary = {}
var _shards: Array[Dictionary] = []
var _stats: Dictionary = {}
var _installed := false
var _rubble_root: Node3D
var _rubble_bodies: Dictionary = {}
var _rubble_batches: Dictionary = {}
var _structural_rubble := 0
var _rubble_entries: Dictionary = {}
var _rubble_entry_ids: Array[int] = []
var _rubble_next_id := 0
var _rubble_audit_cursor := 0
var _falling_debris: Array[Dictionary] = []
var _debris_backlog: Array[Dictionary] = []
var _resource_inventory: Node
var _player_actor: CharacterBody3D
var _falling_trees: Array[Dictionary] = []
var _tree_logs: Array[WeakRef] = []
var _pickup_chunk_meshes: Dictionary = {}
var _pending_tree_logs: Array[Dictionary] = []
var _tree_hp_label: Label3D
var _tree_hp_meter: Image
var _tree_hp_texture: ImageTexture
var _tree_damage_label: Label3D
var _tree_damage_tween: Tween
var _tree_mark_multi: MultiMesh
var _tree_mark_owner: Array[String] = []
var _tree_mark_cursor:=0

func install(_castle: Node3D) -> Dictionary:
	if _installed:
		return get_stats()
	_installed = true
	_rng.seed = SEED
	_make_resources()
	_stats = {"carts": 0, "tents": 0, "barriers": 0, "watchtowers": 0, "trees": 0, "crates": 0, "barrels": 0, "shields": 0, "firepits": 0, "stone_piles": 0, "smoke_plumes": 0, "stones": 0, "grass": 0, "brush": 0, "mesh_instances": 0, "mesh_pieces": 0, "colliders": 0, "breakable_groups": 0, "batches_by_z_sector": {}}
	_build_siege_line()
	_build_camp()
	_build_active_siege()
	_build_terrain_dressing()
	_flush_batches()
	_build_tree_mark_bank()
	_build_tree_hp_label()
	_stats["grass"] = 0
	_stats["brush"] = 0
	_stats["legacy_grass_replaced"] = true
	_stats["breakable_groups"] = _groups.size()
	set_process(false)
	return get_stats()

func get_stats() -> Dictionary:
	var result := _stats.duplicate(true)
	result["persistent_rubble"] = _structural_rubble
	return result

func _make_resources() -> void:
	_material("oak", Color(0.35, 0.20, 0.11), 0.94)
	_material("oak_edge", Color(0.22, 0.115, 0.065), 0.97)
	_material("tree_bark", Color(0.29, 0.145, 0.065), 0.96)
	_material("tree_bark_dark", Color(0.18, 0.075, 0.032), 0.98)
	_material("tree_cut",Color.WHITE,1.0)
	(_materials["tree_cut"] as StandardMaterial3D).vertex_color_use_as_albedo = true
	(_materials["tree_cut"] as StandardMaterial3D).cull_mode = BaseMaterial3D.CULL_DISABLED
	_material("log_detail",Color.WHITE,0.96)
	(_materials["log_detail"] as StandardMaterial3D).vertex_color_use_as_albedo = true
	_material("char", Color(0.105, 0.095, 0.083), 1.0)
	_material("iron", Color(0.16, 0.18, 0.19), 0.82)
	_material("rust", Color(0.31, 0.175, 0.105), 0.95)
	_material("canvas", Color(0.59, 0.48, 0.32), 1.0)
	_material("canvas_dark", Color(0.37, 0.30, 0.24), 1.0)
	_material("red", Color(0.42, 0.09, 0.085), 0.95)
	_material("red_edge", Color(0.63, 0.38, 0.12), 0.86)
	_material("stone", Color(0.43, 0.42, 0.37), 1.0)
	_material("stone_dark", Color(0.25, 0.25, 0.24), 1.0)
	_material("ash", Color(0.17, 0.16, 0.14), 1.0)
	_material("grass", Color(0.29, 0.31, 0.17), 1.0)
	_material("grass_dry", Color(0.45, 0.38, 0.20), 1.0)
	_material("rope", Color(0.48, 0.36, 0.22), 1.0)
	_material("ember", Color(0.87, 0.28, 0.07), 0.75)
	# Authored crown vertex colours carry the actual leaf palette; this neutral
	# tint keeps their dark/light layering instead of multiplying it nearly black.
	_material("leaf", Color(0.27, 0.42, 0.19), 0.91)
	(_materials["leaf"] as StandardMaterial3D).vertex_color_use_as_albedo = true
	var ember: StandardMaterial3D = _materials["ember"]
	ember.emission_enabled = true
	ember.emission = Color(0.72, 0.16, 0.025)
	ember.emission_energy_multiplier = 0.8
	for bucket in ["solid", "detail", "vegetation_grass", "glow"]:
		var shared := StandardMaterial3D.new()
		shared.albedo_color = Color.WHITE
		shared.roughness = 0.93
		shared.vertex_color_use_as_albedo = true
		shared.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
		if bucket == "glow":
			shared.emission_enabled = true
			shared.emission = Color(0.72, 0.16, 0.025)
			shared.emission_energy_multiplier = 0.8
		_batch_materials[bucket] = shared
	var detailed := ShaderMaterial.new()
	detailed.shader = load("res://assets/terrain/camp49.gdshader")
	detailed.set_shader_parameter("detail_map",load("res://assets/terrain/camp_detail49.png"))
	_batch_materials["solid"] = detailed
	var cloth := ShaderMaterial.new()
	var cloth_shader := Shader.new()
	cloth_shader.code = detailed.shader.code
	cloth.shader = cloth_shader
	cloth.set_shader_parameter("detail_map",load("res://assets/terrain/camp_detail49.png"))
	_batch_materials["cloth"] = cloth
	var foliage := ShaderMaterial.new()
	foliage.shader = load("res://assets/terrain/tree_wind57.gdshader")
	foliage.set_shader_parameter("wind_strength",0.085)
	_batch_materials["foliage"] = foliage
	_meshes["barrel_body"] = _make_barrel_body()
	var box := BoxMesh.new()
	box.size = Vector3.ONE
	_meshes["box"] = box
	# Six triangles form a bent, tapered leaf with both visible sides. The old
	# thin box blades read as upright sticks and used twelve triangles each.
	var leaf_tool := SurfaceTool.new()
	leaf_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var blade_left := Vector3(-0.5, 0, 0)
	var blade_right := Vector3(0.5, 0, 0)
	var leaf_left := Vector3(-0.26, 0.56, 0.03)
	var leaf_right := Vector3(0.26, 0.56, 0.03)
	var leaf_tip := Vector3(0.06, 1.0, 0.10)
	for triangle: Array in [[blade_left, blade_right, leaf_right],
			[blade_left, leaf_right, leaf_left], [leaf_left, leaf_right, leaf_tip]]:
		for vertex: Vector3 in triangle:
			leaf_tool.add_vertex(vertex)
		for reverse_index: int in [2, 1, 0]:
			leaf_tool.add_vertex(triangle[reverse_index])
	leaf_tool.generate_normals()
	_meshes["grass_blade"] = leaf_tool.commit()
	var drum := CylinderMesh.new()
	drum.top_radius = 0.5
	drum.bottom_radius = 0.5
	drum.height = 1.0
	drum.radial_segments = 12
	_meshes["drum"] = drum
	var cone := CylinderMesh.new()
	cone.top_radius = 0.22
	cone.bottom_radius = 0.5
	cone.height = 1.0
	cone.radial_segments = 7
	_meshes["cone"] = cone
	var wheel := TorusMesh.new()
	wheel.inner_radius = 0.42
	wheel.outer_radius = 0.54
	wheel.rings = 16
	wheel.ring_segments = 7
	_meshes["wheel"] = wheel
	var rock := SphereMesh.new()
	rock.radius = 0.5
	rock.height = 1.0
	rock.radial_segments = 7
	rock.rings = 4
	_meshes["rock"] = rock
	_meshes["tent_roof"] = _make_tent_roof()
	_meshes["tree_trunk"] = _make_tree_trunk()
	_meshes["tree_crown"] = _make_tree_crown()
	_meshes["pickup_log"] = _make_pickup_log()

func _make_tree_trunk() -> ArrayMesh:
	# One shared irregular trunk replaces the perfectly straight seven-sided cone.
	# Height stays normalized, so trunks, branches and falling trees still share one
	# MultiMesh draw.  Vertex colours only modulate the existing bark tint.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sides := 9
	var heights := [-0.50, -0.41, -0.19, 0.06, 0.29, 0.50]
	var radii := [0.59, 0.51, 0.43, 0.36, 0.29, 0.22]
	var offsets := [Vector2(0.0, 0.0), Vector2(0.012, -0.008),
		Vector2(-0.008, 0.012), Vector2(0.016, 0.006),
		Vector2(-0.012, -0.010), Vector2(0.004, -0.014)]
	for ring in heights.size() - 1:
		for side in sides:
			var next := (side + 1) % sides
			var angle_a := float(side) * TAU / float(sides)
			var angle_b := float(next) * TAU / float(sides)
			var irregular_a := 1.0 + sin(float(side) * 2.37) * 0.055
			var irregular_b := 1.0 + sin(float(next) * 2.37) * 0.055
			var low_a := Vector3(cos(angle_a) * radii[ring] * irregular_a + offsets[ring].x,
				heights[ring], sin(angle_a) * radii[ring] * irregular_a + offsets[ring].y)
			var low_b := Vector3(cos(angle_b) * radii[ring] * irregular_b + offsets[ring].x,
				heights[ring], sin(angle_b) * radii[ring] * irregular_b + offsets[ring].y)
			var high_a := Vector3(cos(angle_a) * radii[ring + 1] * irregular_a + offsets[ring + 1].x,
				heights[ring + 1], sin(angle_a) * radii[ring + 1] * irregular_a + offsets[ring + 1].y)
			var high_b := Vector3(cos(angle_b) * radii[ring + 1] * irregular_b + offsets[ring + 1].x,
				heights[ring + 1], sin(angle_b) * radii[ring + 1] * irregular_b + offsets[ring + 1].y)
			for data: Array in [[low_a, angle_a], [low_b, angle_b], [high_b, angle_b],
					[low_a, angle_a], [high_b, angle_b], [high_a, angle_a]]:
				var stripe := 0.78 + 0.20 * (0.5 + 0.5 * sin(float(side) * 2.9 + float(ring) * 0.7))
				var height_warmth := 0.97 + float(ring) * 0.006
				st.set_color(Color(stripe * height_warmth, stripe * 0.91, stripe * 0.82, 1.0))
				st.set_normal(Vector3(cos(float(data[1])), 0.11, sin(float(data[1]))).normalized())
				st.add_vertex(data[0])
	return st.commit()

func _make_tree_crown() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var clusters := [
		[Vector3(0,-0.03,0),Vector3(1.02,0.92,0.94)],
		[Vector3(-0.70,-0.08,-0.10),Vector3(0.73,0.68,0.69)],
		[Vector3(0.69,-0.05,0.14),Vector3(0.77,0.70,0.71)],
		[Vector3(-0.22,0.12,0.65),Vector3(0.72,0.74,0.68)],
		[Vector3(0.20,0.18,-0.64),Vector3(0.70,0.72,0.66)],
		[Vector3(-0.05,0.72,0.02),Vector3(0.64,0.72,0.61)],
		[Vector3(-0.50,0.35,0.43),Vector3(0.61,0.61,0.59)],
		[Vector3(0.52,0.32,-0.42),Vector3(0.63,0.60,0.59)],
		[Vector3(0.48,0.24,0.48),Vector3(0.57,0.58,0.55)],
		[Vector3(-0.46,0.22,-0.49),Vector3(0.58,0.57,0.56)],
		[Vector3(0.03,-0.34,0.08),Vector3(0.78,0.48,0.72)]
	]
	var phi := 1.61803398875
	var raw := [Vector3(-1,phi,0),Vector3(1,phi,0),Vector3(-1,-phi,0),Vector3(1,-phi,0),
		Vector3(0,-1,phi),Vector3(0,1,phi),Vector3(0,-1,-phi),Vector3(0,1,-phi),
		Vector3(phi,0,-1),Vector3(phi,0,1),Vector3(-phi,0,-1),Vector3(-phi,0,1)]
	var faces := [0,11,5, 0,5,1, 0,1,7, 0,7,10, 0,10,11, 1,5,9, 5,11,4,
		11,10,2, 10,7,6, 7,1,8, 3,9,4, 3,4,2, 3,2,6, 3,6,8, 3,8,9,
		4,9,5, 2,4,11, 6,2,10, 8,6,7, 9,8,1]
	for cluster_index: int in clusters.size():
		var cluster: Array=clusters[cluster_index]
		var center: Vector3 = cluster[0]
		var scale: Vector3 = cluster[1]
		var cluster_tint:=Color("789d58") if cluster_index==5 else (Color("506b3a") if center.y<0.0 else Color("668b49"))
		for face_at in range(0,faces.size(),3):
			var triangle: Array[Vector3] = []
			for corner in 3:
				var unit: Vector3 = raw[faces[face_at+corner]].normalized()
				triangle.append(center+Vector3(unit.x*scale.x,unit.y*scale.y,unit.z*scale.z))
			var normal := (triangle[1]-triangle[0]).cross(triangle[2]-triangle[0]).normalized()
			var sunward := clampf(normal.dot(Vector3(-0.38,0.82,-0.42).normalized()),-1.0,1.0)
			for point: Vector3 in triangle:
				var height_tint:=cluster_tint.lightened(clampf((point.y+0.8)*0.030+maxf(0.0,sunward)*0.055,0.0,0.13))
				if sunward < -0.22: height_tint=height_tint.darkened(minf(0.10,-sunward*0.07))
				st.set_color(height_tint); st.set_normal(normal); st.add_vertex(point)
	return st.commit()

func _make_pickup_log() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segments := 12
	var low := -0.43
	var high := 0.43
	for index in segments:
		var a := float(index) * TAU / float(segments)
		var b := float(index + 1) * TAU / float(segments)
		var normal_a := Vector3(cos(a), 0, sin(a))
		var normal_b := Vector3(cos(b), 0, sin(b))
		var p0 := Vector3(normal_a.x * 0.21, low, normal_a.z * 0.21)
		var p1 := Vector3(normal_b.x * 0.21, low, normal_b.z * 0.21)
		var p2 := Vector3(normal_a.x * 0.18, high, normal_a.z * 0.18)
		var p3 := Vector3(normal_b.x * 0.18, high, normal_b.z * 0.18)
		var bark := Color("75401f") if index % 3 else Color("8b5129")
		for data: Array in [[p0, normal_a], [p1, normal_b], [p3, normal_b],
				[p0, normal_a], [p3, normal_b], [p2, normal_a]]:
			st.set_color(bark)
			st.set_normal(data[1])
			st.add_vertex(data[0])
		for cap_data: Array in [[high, Vector3.UP, Color("e2b16b"), 0.18],
				[low, Vector3.DOWN, Color("cf9251"), 0.21]]:
			var y: float = cap_data[0]
			var normal: Vector3 = cap_data[1]
			var edge_color: Color = cap_data[2]
			var radius: float = cap_data[3]
			var center := Vector3(0, y, 0)
			var edge_a := Vector3(cos(a) * radius, y, sin(a) * radius)
			var edge_b := Vector3(cos(b) * radius, y, sin(b) * radius)
			var triangle := [center, edge_a, edge_b] if y > 0 else [center, edge_b, edge_a]
			for corner in triangle.size():
				st.set_color(Color("a96734") if corner == 0 else edge_color)
				st.set_normal(normal)
				st.add_vertex(triangle[corner])
	var mesh := st.commit()
	mesh.surface_set_material(0, _materials["log_detail"])
	return mesh

func _make_tent_roof() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side in [-1.0,1.0]:
		for ix in 8:
			for iz in 4:
				var x0 := -3.08+float(ix)*6.16/8.0
				var x1 := -3.08+float(ix+1)*6.16/8.0
				var t0 := float(iz)/4.0; var t1 := float(iz+1)/4.0
				var p00 := _cloth_point(x0,t0,side)
				var p10 := _cloth_point(x1,t0,side)
				var p01 := _cloth_point(x0,t1,side)
				var p11 := _cloth_point(x1,t1,side)
				_roof_triangle(st,p00,p10,p11)
				_roof_triangle(st,p00,p11,p01)
	# Closed rear gable; the front has a real aperture in the canvas mesh.
	_roof_triangle(st, Vector3(-3.08, 3.72, 0), Vector3(-3.08, 0.32, -2.58), Vector3(-3.08, 0.32, 2.58))
	var lintel_y := 2.15
	var shoulder_z := 2.58 * (3.72 - lintel_y) / 3.4
	for side in [-1.0, 1.0]:
		var eave := Vector3(3.08, 0.32, side * 2.58)
		var foot := Vector3(3.08, 0.32, side * 0.85)
		var corner := Vector3(3.08, lintel_y, side * 0.85)
		var shoulder := Vector3(3.08, lintel_y, side * shoulder_z)
		_roof_triangle(st, eave, foot, corner)
		_roof_triangle(st, eave, corner, shoulder)
	_roof_triangle(st, Vector3(3.08, 3.72, 0),
		Vector3(3.08, lintel_y, -shoulder_z), Vector3(3.08, lintel_y, shoulder_z))
	return st.commit()

func _cloth_point(x: float,t: float,side: float) -> Vector3:
	var sag := -.085*sin((x+3.08)/6.16*PI)*sin(t*PI)
	var fold := .028*sin((x+3.08)*TAU/1.54)*sin(t*PI)
	return Vector3(x,3.72-3.4*t+sag+fold,side*2.58*t)

func _make_barrel_body() -> ArrayMesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var profile := [Vector2(-.5,.43),Vector2(-.36,.48),Vector2(0,.50),Vector2(.36,.48),Vector2(.5,.43)]
	for stave in 16:
		var a := float(stave)*TAU/16.0; var b := float(stave+1)*TAU/16.0
		for ring in 4:
			var low: Vector2 = profile[ring]; var high: Vector2 = profile[ring+1]
			var p0 := Vector3(cos(a)*low.y,low.x,sin(a)*low.y)
			var p1 := Vector3(cos(b)*low.y,low.x,sin(b)*low.y)
			var p2 := Vector3(cos(a)*high.y,high.x,sin(a)*high.y)
			var p3 := Vector3(cos(b)*high.y,high.x,sin(b)*high.y)
			for point: Vector3 in [p0,p3,p2,p0,p1,p3]:
				st.set_color(Color.WHITE*(.92 if stave%3==0 else 1.0)); st.add_vertex(point)
	st.generate_normals()
	return st.commit()

func _roof_triangle(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	# Explicit back faces keep the canvas visible from the camp and from inside.
	var normal := (c-a).cross(b-a).normalized()
	for v in [a,b,c]:
		st.set_normal(normal); st.add_vertex(v)
	for v in [c,b,a]:
		st.set_normal(-normal); st.add_vertex(v)

func _material(id: String, color: Color, roughness: float) -> void:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	_materials[id] = m

func _terrain_y(x: float, z: float) -> float:
	var terrain := get_parent()
	if is_instance_valid(terrain) and terrain.has_method("terrain_height"):
		return float(terrain.call("terrain_height", x, z))
	return 0.0

func _piece(mesh: String, material: String, pos: Vector3, size: Vector3, rotation := Vector3.ZERO, group := "", no_shadow := false) -> void:
	if material in ["grass", "grass_dry"]: return
	# Looking along the assault axis spans both flanks; two depth sectors cull the
	# distant camp while avoiding a separate draw call for each side of the road.
	var cell := Vector2i(0, int(floor((pos.z - 80.0) / 85.0)))
	# Small opaque rubble shares the same batch as large opaque cover: both use
	# vertex colours and only wheel/tent-roof meshes may cast shadows.
	var bucket := "foliage" if material == "leaf" else ("vegetation_grass" if material in ["grass", "grass_dry"] else ("glow" if material == "ember" else "solid"))
	var key := "%s|%s|%d|%d" % [mesh, bucket, cell.x, cell.y]
	if not _pending.has(key):
		_pending[key] = {"mesh": mesh, "bucket": bucket, "cell": cell, "no_shadow": no_shadow, "parts": []}
	var lift := float(_groups[group]["ground_offset"]) if group != "" and _groups.has(group) else _terrain_y(pos.x, pos.z)
	# Rotate *after* local scaling. Global scaling flattened wagon wheels and roof slopes.
	var xf := Transform3D(Basis.from_euler(rotation) * Basis().scaled(size), pos + Vector3.UP * lift)
	var tint: Color = (_materials[material] as StandardMaterial3D).albedo_color
	# Per-instance weathering preserves the shared material and draw batches.
	if material in ["oak", "oak_edge", "tree_bark", "tree_bark_dark", "char", "canvas", "canvas_dark"]:
		var grain := sin(pos.x * 17.17 + pos.y * 3.91 + pos.z * 9.73)
		var wear := 0.88 + 0.12 * grain
		if group.begins_with("palisade_") or group.begins_with("tree_"):
			wear *= 0.80
		tint = Color(tint.r * wear, tint.g * wear, tint.b * wear, tint.a)
	var family := 0.0 if material in ["oak","oak_edge","tree_bark","tree_bark_dark","char","rope"] else (0.333 if material in ["canvas","canvas_dark","red","red_edge"] else (0.667 if material in ["iron","rust"] else 1.0))
	var grain_axis := 0.0 if size.x>size.y and size.x>size.z else (0.5 if size.y>size.z else 1.0)
	var wind_phase := fposmod(sin(pos.x*12.9898+pos.z*78.233)*43758.5453,1.0) if material=="leaf" else 0.0
	var wind_amount:=0.72+fposmod(wind_phase*7.31,1.0)*0.33 if material=="leaf" else 1.0
	(_pending[key]["parts"] as Array).append({"xf": xf, "group": group, "color": tint,"custom":Color(family,grain_axis,wind_phase,wind_amount)})
	_stats["mesh_pieces"] += 1

func _box(material: String, pos: Vector3, size: Vector3, rotation := Vector3.ZERO, group := "", no_shadow := false) -> void:
	_piece("box", material, pos, size, rotation, group, no_shadow)

func _flush_batches() -> void:
	var keys := _pending.keys()
	keys.sort()
	for key in keys:
		var record: Dictionary = _pending[key]
		var pieces: Array = record["parts"]
		var base: Mesh = _meshes[record["mesh"]]
		var mesh: Mesh = base.duplicate()
		mesh.surface_set_material(0, _batch_materials["cloth"] if record["mesh"]=="tent_roof" else _batch_materials[record["bucket"]])
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.use_custom_data = true
		mm.mesh = mesh
		mm.instance_count = pieces.size()
		for i in pieces.size():
			var item: Dictionary = pieces[i]
			mm.set_instance_transform(i, item["xf"])
			mm.set_instance_color(i, item["color"])
			mm.set_instance_custom_data(i,item["custom"])
			if item["group"] != "":
				(_groups[item["group"]]["indices"] as Array).append([key, i])
		var node := MultiMeshInstance3D.new()
		node.name = "Batched_%s" % key.replace("|", "_")
		node.multimesh = mm
		if record["bucket"] == "foliage":
			# The shared vertex shader bends crowns slightly outside their static AABB.
			node.extra_cull_margin = 0.45
		var casts_shadow: bool = record["mesh"] in ["tent_roof", "wheel"] and not record["no_shadow"]
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if casts_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if record["bucket"] == "vegetation_grass":
			node.set_meta("category", "vegetation_grass")
		add_child(node)
		_batches[key] = node
		_stats["mesh_instances"] += 1
		var sector := str((record["cell"] as Vector2i).y)
		var sectors: Dictionary = _stats["batches_by_z_sector"]
		sectors[sector] = int(sectors.get(sector, 0)) + 1
	_pending.clear()

func _group(id: String, center: Vector3, health: float, kind: String, collision_size := Vector3.ZERO) -> void:
	var lift := _terrain_y(center.x, center.z)
	_groups[id] = {"center": center + Vector3.UP * lift, "ground_offset": lift, "reach": maxf(2.2, collision_size.x * 0.5), "height": collision_size.y, "health": health, "kind": kind, "indices": [], "collider": null, "destroyed": false}
	if collision_size != Vector3.ZERO:
		var body := StaticBody3D.new()
		body.name = "Cover_%s" % id
		body.position = center + Vector3.UP * (lift + collision_size.y * 0.5)
		body.set_meta("category", "cover")
		body.set_meta("battlefield_group", id)
		body.set_meta("surface", "wood" if kind=="wood" else "stone")
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = collision_size
		shape.shape = box
		body.add_child(shape)
		add_child(body)
		_groups[id]["collider"] = body
		_stats["colliders"] += 1

func _build_siege_line() -> void:
	# Two layered barricades; the gate road and routes round both wings stay open.
	for side in [-1.0, 1.0]:
		for row in 2:
			for i in 3:
				var p := Vector3(side * (21.0 + i * 5.0 + row * 2.0), 0, 103.0 + row * 18.0 + i * 2.1)
				_build_barricade(p, side, "barrier_%d_%d_%d" % [int(side), row, i])
	_build_cart(Vector3(63.0, 0, 143.0), 0.36, "cart_supply")
	_build_cart(Vector3(-63.0, 0, 158.0), -0.44, "cart_broken", true)
	_build_fallen_wheel(Vector3(-58.6, 0.18, 162.2), 0.76, 0.38)
	for side in [-1.0, 1.0]:
		for i in 2:
			_build_barricade(Vector3(side * (23.0 + i * 5.0), 0, 178.0 + i * 3.0), side, "outer_barrier_%d_%d" % [int(side), i])
		for row in 2:
			_build_palisade(Vector3(side * 21.0, 0, 149.0 + row * 31.0), side, "palisade_%d_%d" % [int(side), row])
	for p in [Vector3(-36, 0, 126), Vector3(36, 0, 166), Vector3(-48, 0, 177)]:
		_build_shield(p, _rng.randf_range(-1.0, 1.0), "")

func _build_barricade(p: Vector3, yaw: float, id: String) -> void:
	_group(id, p, 80.0, "wood", Vector3(3.8, 1.15, 1.4))
	var basis := Basis(Vector3.UP, yaw * 0.22)
	for j in 3:
		var z := (j - 1) * 0.42
		_box("oak_edge", p + basis * Vector3(0, 0.34 + j * 0.27, z), Vector3(3.8, 0.16, 0.20), Vector3(0, yaw * 0.22, 0), id)
	for x in [-1.55, 0.0, 1.55]:
		var stake := p + basis * Vector3(x, 0, -0.65)
		var rotation := Vector3(1.08, yaw * 0.22, 0)
		var stake_basis := Basis.from_euler(rotation)
		# Fit the actual tilted vertices to sloping terrain; group lift is applied later.
		var vertices: PackedVector3Array = _meshes["cone"].surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var lowest := INF
		var group_lift := _terrain_y(p.x, p.z)
		for vertex: Vector3 in vertices:
			var point := stake + stake_basis * (vertex * Vector3(0.42, 1.36, 0.42))
			lowest = minf(lowest, point.y + group_lift - _terrain_y(point.x, point.z))
		var center := stake + Vector3.UP * (-lowest - 0.02)
		_piece("cone", "oak", center, Vector3(0.42, 1.36, 0.42), rotation, id)
		_box("iron", center + stake_basis * Vector3(0, -0.38, 0), Vector3(0.42, 0.1, 0.43), rotation, id)
	_stats["barriers"] += 1

func _build_palisade(p: Vector3, side: float, id: String) -> void:
	# Tall clustered pickets give the attackers a readable defensive line from 100 m.
	# One long damage group made all 23 stakes vanish when a stone struck one end.
	# Four touching panels keep the same batched meshes but make a local breach.
	var common_ground := _terrain_y(p.x, p.z)
	for section in 4:
		var first := section * 6
		var last: int = mini(first + 5, 22)
		var mid_x := (float(first + last) * 0.5 - 11.0) * 1.08
		var width := float(last - first + 1) * 1.08
		var section_id := "%s_section_%d" % [id, section]
		_group(section_id, p + Vector3(mid_x, 0, 0), 140.0, "wood",
			Vector3(width, 2.6, 0.85))
		# Preserve the original flat line across undulating ground; the new collider
		# and all its visual pieces must share one support height.
		var section_group: Dictionary = _groups[section_id]
		var lift_delta := common_ground - float(section_group["ground_offset"])
		section_group["ground_offset"] = common_ground
		var collider: StaticBody3D = section_group["collider"]
		collider.position.y += lift_delta
		# Keep the long top rail level, but drive every picket into the actual
		# bank below it. The previous common footing left up to a metre of air
		# under the end panels and an equally suspended collision box.
		var lowest_foot := common_ground
		var tallest_tip := 2.6
		for i in range(first, last + 1):
			var stake_x := p.x + (float(i) - 11.0) * 1.08
			lowest_foot = minf(lowest_foot, _terrain_y(stake_x, p.z) - 0.25)
			tallest_tip = maxf(tallest_tip, 3.0 + 0.6 * sin(float(i) * 1.7) + 0.35)
		var extra_depth := common_ground - lowest_foot
		var collider_shape: CollisionShape3D = collider.get_child(0) as CollisionShape3D
		var grounded_box := BoxShape3D.new()
		grounded_box.size = Vector3(width, tallest_tip + extra_depth, 0.85)
		collider_shape.shape = grounded_box
		collider.position.y += (tallest_tip - 2.6 - extra_depth) * 0.5
		section_group["center"] = p + Vector3(mid_x, lowest_foot, 0)
		section_group["height"] = grounded_box.size.y
		for i in range(first, last + 1):
			var x := (float(i) - 11.0) * 1.08
			var height := 3.0 + 0.6 * sin(float(i) * 1.7)
			var stake_foot := _terrain_y(p.x + x, p.z) - 0.25
			var stake_depth := maxf(0.0, common_ground - stake_foot)
			var center := p + Vector3(x, (height - stake_depth) * 0.5, 0)
			_piece("cone", "oak_edge" if i % 4 else "char", center,
				Vector3(0.42, height + stake_depth, 0.42), Vector3(0, 0, side * 0.08), section_id)
			_piece("cone", "iron", p + Vector3(x, height + 0.14, 0),
				Vector3(0.14, 0.42, 0.14), Vector3.ZERO, section_id)
		for height in [0.72, 1.63, 2.27]:
			_box("oak", p + Vector3(mid_x, height, -0.30),
				Vector3(width - 0.10, 0.16, 0.18), Vector3.ZERO, section_id)
		# Bracing belongs to the section it supports and leaves with that section.
		for brace_x in [-8.4, 0.0, 8.4]:
			if absf(brace_x - mid_x) <= width * 0.5:
				_box("oak_edge", p + Vector3(brace_x, 1.28, -0.65),
					Vector3(0.15, 2.6, 0.18), Vector3(-0.35, 0, 0), section_id)

func _build_cart(p: Vector3, yaw: float, id: String, broken := false) -> void:
	_group(id, p, 180.0, "wood", Vector3(3.9, 1.3, 2.2))
	_piece("rock", "ash", p + Vector3.UP * 0.025, Vector3(5.3, 0.045, 3.0), Vector3.ZERO, "", true)
	var b := Basis(Vector3.UP, yaw)
	# Slatted bed, four distinct corner posts, iron staples and separate rolling wheels.
	for j in 6:
		var z := (float(j) - 2.5) * 0.31
		_box("oak", p + b * Vector3(0, 1.05, z), Vector3(3.9, 0.13, 0.29), Vector3(0, yaw, 0), id)
	for side in [-1.0, 1.0]:
		for j in 3:
			_box("oak_edge", p + b * Vector3((j - 1) * 1.2, 1.50, side * 0.98), Vector3(1.27, 0.35, 0.11), Vector3(0, yaw, 0), id)
		for x in [-1.72, 1.72]:
			_box("oak", p + b * Vector3(x, 1.42, side * 0.98), Vector3(0.16, 1.0, 0.18), Vector3(0, yaw, 0), id)
		_box("iron", p + b * Vector3(0, 0.75, side * 0.84), Vector3(3.6, 0.10, 0.10), Vector3(0, yaw, 0), id)
		for x in [-1.18, 1.18]:
			if broken and side > 0 and x > 0:
				continue
			_build_wheel(p + b * Vector3(x, 0.83, side * 1.17), 0.83, yaw, id)
	for z in [-0.66, 0.66]:
		_box("oak_edge", p + b * Vector3(2.56, 0.83, z), Vector3(2.3, 0.14, 0.13), Vector3(0, yaw, 0), id)
	_box("iron", p + b * Vector3(3.65, 0.70, 0), Vector3(0.14, 0.10, 1.65), Vector3(0, yaw, 0), id)
	if not broken:
		for i in 5:
			var xp := _rng.randf_range(-1.35, 1.35)
			var zp := _rng.randf_range(-0.55, 0.55)
			_build_crate(p + b * Vector3(xp, 1.15, zp), 0.47, "cart_crate_%d" % i, false, id)
			# Cargo shares the cart body: dropped shields and bodies rest on visible crates.
			# The single owner collider removes every cargo shape with the cart.
			var cargo_shape := CollisionShape3D.new()
			var cargo_box := BoxShape3D.new()
			cargo_box.size = Vector3.ONE * 0.47
			cargo_shape.shape = cargo_box
			cargo_shape.position = b * Vector3(xp, 1.385 - 0.65, zp)
			(_groups[id]["collider"] as StaticBody3D).add_child(cargo_shape)
		_piece("drum", "canvas_dark", p + b * Vector3(-0.65, 1.54, 0.20), Vector3(0.66, 1.55, 0.66), Vector3(0, yaw, PI * 0.5), id)
		# The rolled canvas axis is local X after the quarter-turn around Z.
		for dx in [-0.28, 0.28]:
			_piece("drum", "rope", p + b * Vector3(-0.65 + dx, 1.54, 0.20), Vector3(0.69, 0.06, 0.69), Vector3(0, yaw, PI * 0.5), id)
	else:
		for i in 7:
			var offset := Vector3(_rng.randf_range(-4, -1.5), 0, _rng.randf_range(-2, 2))
			_box("oak", p + b * offset + Vector3.UP * 0.08, Vector3(_rng.randf_range(0.45, 1.25), 0.10, 0.13), Vector3(0, yaw + _rng.randf_range(-0.8, 0.8), 0), "", true)
	_stats["carts"] += 1

func _build_wheel(p: Vector3, radius: float, yaw: float, group: String) -> void:
	# Torus axis is Y; turn into a vertical wheel and attach radial wooden spokes.
	_piece("wheel", "oak_edge", p, Vector3(radius * 2.0, 0.23, radius * 2.0), Vector3(PI * 0.5, yaw, 0), group)
	_piece("drum", "iron", p, Vector3(0.27, 0.29, 0.27), Vector3(PI * 0.5, yaw, 0), group)
	for i in 8:
		var a := float(i) * TAU / 8.0
		var radial := Basis(Vector3.UP, yaw) * Vector3(cos(a), sin(a), 0)
		_box("oak", p + radial * radius * 0.45, Vector3(radius * 0.95, 0.09, 0.10), Vector3(0, yaw, a), group)

func _build_fallen_wheel(p: Vector3, radius: float, yaw: float) -> void:
	# A loose wheel lies flat as one rigid arrangement, even on uneven terrain.
	var parts: Array[Dictionary] = [
		{"mesh": "wheel", "material": "oak_edge", "p": p, "size": Vector3(radius * 2.0, 0.23, radius * 2.0), "rotation": Vector3(0, yaw, 0)},
		{"mesh": "drum", "material": "iron", "p": p, "size": Vector3(0.27, 0.29, 0.27), "rotation": Vector3(0, yaw, 0)}
	]
	for i in 8:
		var a := float(i) * TAU / 8.0
		var radial := Basis(Vector3.UP, yaw) * Vector3(cos(a), 0, sin(a))
		parts.append({"mesh": "box", "material": "oak", "p": p + radial * radius * 0.45,
			"size": Vector3(radius * 0.95, 0.09, 0.10), "rotation": Vector3(0, yaw - a, 0)})
	# Lean onto the rim as well as the projecting hub, avoiding a hovering hoop.
	var lean := Basis(Vector3.RIGHT, 0.18)
	for part: Dictionary in parts:
		part.p = p + lean * (part.p - p)
		part.rotation = (lean * Basis.from_euler(part.rotation)).get_euler()
	var terrain_lift := _terrain_y(p.x, p.z)
	var lowest := INF
	for part: Dictionary in parts:
		var basis := Basis.from_euler(part.rotation) * Basis().scaled(part.size)
		var vertices: PackedVector3Array = _meshes[part.mesh].surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		for vertex: Vector3 in vertices:
			var point: Vector3 = part.p + basis * vertex
			lowest = minf(lowest, point.y + terrain_lift - _terrain_y(point.x, point.z))
	for part: Dictionary in parts:
		var point: Vector3 = part.p
		# Cancel per-piece terrain offsets so spokes remain attached to their rim.
		point.y += terrain_lift - _terrain_y(point.x, point.z) - lowest - 0.015
		_piece(part.mesh, part.material, point, part.size, part.rotation)

func _build_camp() -> void:
	for p in [Vector3(-77, 0, 198), Vector3(-65, 0, 205), Vector3(-33, 0, 224), Vector3(-33, 0, 240), Vector3(33, 0, 240), Vector3(33, 0, 205), Vector3(65, 0, 225), Vector3(77, 0, 202)]:
		_build_tent(p, "tent_%d" % _stats["tents"])
	for p in [Vector3(-53, 0, 195), Vector3(58, 0, 191), Vector3(-31, 0, 231), Vector3(31, 0, 231)]:
		_build_banner(p, "canvas_dark")
	for p in [Vector3(-16, 0, 157), Vector3(16, 0, 157)]:
		_build_banner(p)
	for p in [Vector3(-44, 0, 207), Vector3(43, 0, 221)]:
		_build_firepit(p)
	_build_cart(Vector3(-72, 0, 227), 0.18, "camp_cart_left")
	_build_cart(Vector3(72, 0, 232), -0.24, "camp_cart_right")
	_build_watchtower(Vector3(-79, 0, 164), "watchtower_left")
	_build_watchtower(Vector3(79, 0, 180), "watchtower_right")
	for p in [Vector3(-31, 0, 198), Vector3(35, 0, 220), Vector3(72, 0, 201)]:
		_build_barrel(p, 0.56, "barrel_%d" % _stats["barrels"])
	for p in [Vector3(-13, 0, 163), Vector3(13, 0, 171), Vector3(-15, 0, 190), Vector3(15, 0, 193)]:
		_build_barrel(p, 0.64, "front_barrel_%d" % _stats["barrels"])
		_build_shield(p + Vector3(1.25, 0, -0.7), 0.3, "")
		for i in 5:
			_box("oak_edge", p + Vector3(_rng.randf_range(-2.5, 2.5), 0.09, _rng.randf_range(-1.7, 1.7)), Vector3(_rng.randf_range(0.5, 1.6), 0.09, 0.16), Vector3(0, _rng.randf_range(0, TAU), 0), "", true)
	for i in 10:
		var side := -1.0 if i < 5 else 1.0
		var p := Vector3(side * _rng.randf_range(31, 76), 0, _rng.randf_range(185, 239))
		_build_crate(p, _rng.randf_range(0.45, 0.8), "crate_%d" % i)
	for p in [Vector3(-58, 0, 218), Vector3(50, 0, 217), Vector3(-33, 0, 190)]:
		_build_shield(p, _rng.randf_range(-0.8, 0.8), "")
	for i in 18:
		var side := -1.0 if i < 9 else 1.0
		var p := Vector3(side * _rng.randf_range(22.0, 80.0), 0, _rng.randf_range(139.0, 236.0))
		_build_discarded_spear(p, _rng.randf_range(0, TAU))

func _build_discarded_spear(p: Vector3, yaw: float) -> void:
	# A grounded shaft with a distinct iron leaf tip and leather wrapped grip.
	var b := Basis(Vector3.UP, yaw)
	_box("oak", p + b * Vector3(0, 0.055, 0), Vector3(0.055, 0.06, 2.75), Vector3(0, yaw, 0), "", true)
	_box("rope", p + b * Vector3(0, 0.075, -0.87), Vector3(0.082, 0.07, 0.34), Vector3(0, yaw, 0), "", true)
	_piece("cone", "iron", p + b * Vector3(0, 0.07, 1.55), Vector3(0.18, 0.48, 0.12), Vector3(PI * 0.5, yaw, 0), "", true)

func _build_active_siege() -> void:
	# Terrain owns the continuous, irregular wheel ruts; prop geometry must not
	# create regular bright road markings over them.
	for p in [Vector3(-10, 0, 139), Vector3(10, 0, 169), Vector3(-10, 0, 196), Vector3(10, 0, 211)]:
		_build_stone_pile(p, "stone_pile_%d" % _stats["stone_piles"])
	for p in [Vector3(-8, 0, 151), Vector3(8, 0, 163), Vector3(-8, 0, 183), Vector3(8, 0, 203), Vector3(-9, 0, 223)]:
		_build_shield(p, _rng.randf_range(-0.5, 0.5), "", true)
		for j in 4:
			var q: Vector3 = p + Vector3(_rng.randf_range(-2.2, 2.2), 0.075, _rng.randf_range(-1.5, 1.5))
			_box("oak_edge", q, Vector3(_rng.randf_range(0.7, 1.8), 0.09, 0.17), Vector3(0, _rng.randf_range(0, TAU), 0), "", true)
	for p in [Vector3(-26, 0, 149), Vector3(27, 0, 180), Vector3(-17, 0, 209)]:
		_build_smouldering_wreck(p)
	_build_watchtower(Vector3(-16, 0, 220), "command_tower_left")
	_build_watchtower(Vector3(16, 0, 220), "command_tower_right")
	for p in [Vector3(-28,0,200),Vector3(28,0,200),Vector3(-23,0,238),Vector3(23,0,238),
			Vector3(-71,0,153),Vector3(71,0,160),Vector3(-54,0,132),Vector3(55,0,137),
			Vector3(-63,0,196),Vector3(64,0,214)]:
		_build_tree(p, "tree_%d" % _stats["trees"])

func _build_stone_pile(p: Vector3, id: String) -> void:
	_group(id, p, 115.0, "stone", Vector3(2.45, 0.72, 2.0))
	_piece("rock", "ash", p + Vector3.UP * 0.035, Vector3(3.1, 0.055, 2.5), Vector3.ZERO, "", true)
	for i in 11:
		var x := _rng.randf_range(-1.12, 1.12)
		var z := _rng.randf_range(-0.86, 0.86)
		var h := _rng.randf_range(0.26, 0.54)
		_piece("rock", "stone" if i % 3 else "stone_dark", p + Vector3(x, h * 0.55, z), Vector3(h * 1.5, h, h * 1.18), Vector3(0, _rng.randf_range(0, TAU), 0), id)
	_stats["stone_piles"] += 1

func _build_smouldering_wreck(p: Vector3) -> void:
	_piece("rock", "ash", p + Vector3.UP * 0.03, Vector3(3.8, 0.05, 2.8), Vector3.ZERO, "", true)
	for i in 7:
		var q := p + Vector3(_rng.randf_range(-1.5, 1.5), 0.12, _rng.randf_range(-1.1, 1.1))
		_box("char", q, Vector3(_rng.randf_range(0.9, 2.2), 0.14, 0.19), Vector3(0, _rng.randf_range(0, TAU), 0), "", true)
	for i in 3:
		var glow := p + Vector3(_rng.randf_range(-0.48, 0.48), 0.13, _rng.randf_range(-0.35, 0.35))
		_piece("rock", "ember", glow, Vector3(0.18, 0.075, 0.15), Vector3.ZERO, "", true)
	_stats["smoke_plumes"] += 1

func _build_tent(p: Vector3, id: String) -> void:
	_group(id, p, 95.0, "canvas")
	_groups[id]["reach"] = 3.075 # Preserve the original stone-damage reach.
	# Ridge across the field, so the triangular gable faces approaching players.
	var yaw := PI * 0.5 + _rng.randf_range(-0.16, 0.16)
	var b := Basis(Vector3.UP, yaw)
	_tent_collision(id, yaw)
	_piece("tent_roof", "canvas", p, Vector3.ONE, Vector3(0, yaw, 0), id)
	for side in [-1.0, 1.0]:
		# Seam and rolled eave make the continuous cloth roof read at walking distance.
		_box("canvas_dark", p + b * Vector3(0, 0.36, side * 2.58), Vector3(6.12, 0.12, 0.10), Vector3(0, yaw, 0), id)
		for x in [-2.90, 2.90]:
			# Tie the roof slope to the existing peg instead of tilting a loose rod.
			var roof_tie := Vector3(x, 3.72 - 3.4 * 1.95 / 2.58, side * 1.95)
			var peg_on_ground: Vector3 = p + b * Vector3(x, 0.0, side * 3.55)
			var peg_offset: float = _terrain_y(peg_on_ground.x, peg_on_ground.z) - \
				float(_groups[id]["ground_offset"]) - 0.02
			var peg_tie := Vector3(x, 0.28 + peg_offset, side * 3.55)
			var rope_delta := b * (roof_tie - peg_tie)
			var rope_rotation := Basis(Quaternion(Vector3.UP, rope_delta.normalized())).get_euler()
			_box("rope", p + b * (roof_tie + peg_tie) * 0.5,
				Vector3(0.055, rope_delta.length(), 0.055), rope_rotation, id)
			_piece("cone", "oak_edge", p + b * Vector3(x, 0.16 + peg_offset, side * 3.55),
				Vector3(0.14, 0.32, 0.14), Vector3.ZERO, id)
	_box("oak_edge", p + Vector3.UP * 3.72, Vector3(6.2, 0.09, 0.09), Vector3(0, yaw, 0), id)
	for side in [-1.0, 1.0]:
		_box("oak", p + b * Vector3(side * 3.02, 1.85, 0), Vector3(0.11, 3.70, 0.11), Vector3.ZERO, id)
	# Ground cloth and folded entrance flap.
	_box("canvas_dark", p + Vector3.UP * 0.045, Vector3(5.88, 0.065, 5.02), Vector3(0, yaw, 0), id)
	_box("red", p + b * Vector3(3.22, 1.13, -1.44), Vector3(0.07, 2.15, 1.18), Vector3(0, yaw + 0.22, 0), id)
	_piece("rock", "ash", p + Vector3.UP * 0.025, Vector3(6.3, 0.045, 5.4), Vector3.ZERO, "", true)
	_stats["tents"] += 1

func _tent_collision(id: String, yaw: float) -> void:
	# One static body replaces the former solid box. Canvas follows the visible mesh.
	var body := StaticBody3D.new()
	body.name = "Cover_%s" % id
	body.position = _groups[id]["center"]
	body.rotation.y = yaw
	body.set_meta("category", "cover")
	body.set_meta("battlefield_group", id)
	var faces: PackedVector3Array = (_meshes["tent_roof"] as ArrayMesh).get_faces()
	var collision_faces := PackedVector3Array()
	# Visual mesh includes reverse triangles; physics uses one face with backface collision.
	for i in range(0, faces.size(), 6):
		for j in 3: collision_faces.append(faces[i + j])
	var canvas := ConcavePolygonShape3D.new()
	canvas.backface_collision = true
	canvas.set_faces(collision_faces)
	var canvas_shape := CollisionShape3D.new()
	canvas_shape.shape = canvas
	body.add_child(canvas_shape)
	for side in [-1.0, 1.0]:
		var post := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(0.11, 3.70, 0.11)
		post.shape = box
		post.position = Vector3(side * 3.02, 1.85, 0)
		body.add_child(post)
	var flap := CollisionShape3D.new()
	var flap_box := BoxShape3D.new()
	flap_box.size = Vector3(0.07, 2.15, 1.18)
	flap.shape = flap_box
	flap.position = Vector3(3.22, 1.13, -1.44)
	flap.rotation.y = 0.22
	body.add_child(flap)
	add_child(body)
	_groups[id]["collider"] = body
	_stats["colliders"] += 1

func _build_watchtower(p: Vector3, id: String) -> void:
	# Four real legs carry the deck. Damage can remove one or two without dropping the
	# intact deck; a third failed load path makes the supported silhouette collapse.
	var deck_id := id + "_deck"
	_group(deck_id, p + Vector3.UP * 3.2, 180.0, "wood")
	_groups[deck_id]["height"] = 5.2
	var support_ids: Array[String] = []
	var support_index := 0
	for x: float in [-1.55, 1.55]:
		for z: float in [-1.55, 1.55]:
			var support_id := "%s_leg_%d" % [id, support_index]
			support_index += 1
			support_ids.append(support_id)
			_group(support_id, p + Vector3(x, 0.0, z), 65.0, "wood",
				Vector3(0.26, 5.3, 0.26))
			_box("oak_edge", p + Vector3(x, 2.65, z), Vector3(0.26, 5.3, 0.26),
				Vector3.ZERO, support_id)
			_box("iron", p + Vector3(x, 0.8, z), Vector3(0.32, 0.11, 0.32),
				Vector3.ZERO, support_id)
	_decor_supports[deck_id] = support_ids
	for support_id: String in support_ids:
		if not _decor_dependents.has(support_id):
			_decor_dependents[support_id] = []
		(_decor_dependents[support_id] as Array).append(deck_id)
	var body := StaticBody3D.new()
	body.name = "Cover_%s" % deck_id
	body.position = p + Vector3.UP * _terrain_y(p.x, p.z)
	body.set_meta("category", "cover")
	body.set_meta("battlefield_group", deck_id)
	add_child(body)
	_tower_shape(body, Vector3(3.6, 0.16, 3.65), Vector3(0, 5.1, 0))
	for side: float in [-1.0, 1.0]:
		for level: float in [3.85, 5.75]:
			_tower_shape(body, Vector3(3.4, 0.15, 0.17),
				Vector3(0, level, side * 1.54))
			_tower_shape(body, Vector3(0.17, 0.15, 3.4),
				Vector3(side * 1.54, level, 0))
		_tower_shape(body, Vector3(0.11, 1.15, 3.62),
			Vector3(side * 1.70, 5.80, 0))
		_tower_shape(body, Vector3(3.62, 1.15, 0.11),
			Vector3(0, 5.80, side * 1.70))
	_tower_shape(body, Vector3(1.1, 5.0, 0.10), Vector3(-1.0, 2.5, -1.93))
	_groups[deck_id]["collider"] = body
	_stats["colliders"] += 1
	for side in [-1.0, 1.0]:
		for level in [1.25, 3.15]:
			_box("oak", p + Vector3(0, level, side * 1.54), Vector3(3.4, 0.15, 0.17), Vector3.ZERO, deck_id)
			_box("oak", p + Vector3(side * 1.54, level, 0), Vector3(0.17, 0.15, 3.4), Vector3.ZERO, deck_id)
		_box("oak", p + Vector3(0, 2.62, side * 1.53), Vector3(0.15, 3.8, 0.17), Vector3(0, 0, side * 0.69), deck_id)
	# Cross braces tie the high platform to its legs. Keep the ladder face clear.
	var brace_length := Vector2(3.1, 3.4).length()
	var brace_angle := atan2(3.1, 3.4)
	for slope in [-1.0, 1.0]:
		_box("oak_edge", p + Vector3(0, 2.15, 1.54),
			Vector3(0.15, brace_length, 0.16), Vector3(0, 0, slope * brace_angle), deck_id)
	for side in [-1.0, 1.0]:
		_box("oak_edge", p + Vector3(side * 1.54, 2.15, 0),
			Vector3(0.16, brace_length, 0.15), Vector3(side * brace_angle, 0, 0), deck_id)
	for i in 9:
		_box("oak", p + Vector3((float(i) - 4.0) * 0.39, 5.1, 0), Vector3(0.37, 0.16, 3.65), Vector3.ZERO, deck_id)
	for side in [-1.0, 1.0]:
		_box("oak_edge", p + Vector3(side * 1.70, 5.80, 0), Vector3(0.11, 1.15, 3.62), Vector3.ZERO, deck_id)
		_box("oak_edge", p + Vector3(0, 5.80, side * 1.7), Vector3(3.62, 1.15, 0.11), Vector3.ZERO, deck_id)
	for i in 11:
		_box("oak_edge", p + Vector3(-1.0, 0.35 + i * 0.43, -1.93), Vector3(1.1, 0.075, 0.12), Vector3.ZERO, deck_id)
	_box("oak_edge", p + Vector3(-1.52, 2.6, -1.93), Vector3(0.10, 5.0, 0.10), Vector3.ZERO, deck_id)
	_box("oak_edge", p + Vector3(-0.50, 2.6, -1.93), Vector3(0.10, 5.0, 0.10), Vector3.ZERO, deck_id)
	_box("oak", p + Vector3(0, 6.48, 0), Vector3(0.12, 1.45, 0.12), Vector3.ZERO, deck_id)
	_box("red", p + Vector3(0.64, 6.78, 0), Vector3(1.20, 0.72, 0.04), Vector3.ZERO, deck_id)
	_stats["watchtowers"] += 1

func _tower_shape(body: StaticBody3D, size: Vector3, local_center: Vector3,
		rotation := Vector3.ZERO) -> void:
	var collision := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	collision.shape = box
	collision.position = local_center
	collision.rotation = rotation
	body.add_child(collision)

func _build_banner(p: Vector3, cloth := "red") -> void:
	var id := "banner_%d" % int(_stats.get("banners", 0))
	# The visible pole is solid and all four parts fall with it on a hit.
	_group(id, p, 35.0, "wood", Vector3(0.13, 4.2, 0.13))
	# Keep blade damage on the timber pole, but release cloth and slats.
	_groups[id]["debris_kind"] = "canvas"
	_groups[id]["debris_cloth"] = cloth
	_box("oak_edge", p + Vector3.UP * 2.1, Vector3(0.13, 4.2, 0.13), Vector3.ZERO, id)
	_box("iron", p + Vector3.UP * 4.16, Vector3(1.25, 0.08, 0.08), Vector3.ZERO, id)
	_box(cloth, p + Vector3(0.87, 3.28, 0), Vector3(1.72, 1.74, 0.055), Vector3(0, 0, 0.08), id)
	_box("red_edge", p + Vector3(0.55, 2.87, 0.035), Vector3(1.0, 0.10, 0.028), Vector3.ZERO, id)
	_stats["banners"] = int(_stats.get("banners", 0)) + 1

func _build_crate(p: Vector3, size: float, id: String, collider := true, owner_group := "") -> void:
	if collider:
		_group(id, p, 25.0, "wood", Vector3.ONE * size)
	var half := size * 0.5
	var group := id if collider else owner_group
	_box("oak", p + Vector3.UP * half, Vector3(size, size, size), Vector3.ZERO, group)
	for side in [-1.0, 1.0]:
		_box("oak_edge", p + Vector3(0, half, side * half), Vector3(size * 0.92, size * 0.09, size * 0.08), Vector3(0, 0, 0.58), group)
		_box("iron", p + Vector3(side * half, half, 0), Vector3(size * 0.045, size * 0.90, size * 0.045), Vector3.ZERO, group)
	_stats["crates"] += 1

func _build_barrel(p: Vector3, size: float, id: String) -> void:
	_group(id, p, 30.0, "wood", Vector3(size, size * 1.5, size))
	_piece("barrel_body", "oak", p + Vector3.UP * size * 0.72, Vector3(size, size * 1.42, size), Vector3.ZERO, id)
	for h in [0.19, 0.57, 1.12]:
		_piece("drum", "iron", p + Vector3.UP * h * size, Vector3(size * 1.05, size * 0.075, size * 1.05), Vector3.ZERO, id)
	_piece("drum", "oak_edge", p + Vector3.UP * size * 1.45, Vector3(size * 0.82, size * 0.065, size * 0.82), Vector3.ZERO, id)
	_stats["barrels"] += 1

func _build_shield(p: Vector3, yaw: float, group: String, fallen := false) -> void:
	var tilt := 0.11 if fallen else PI * 0.5 + 0.12
	var height := 0.13 if fallen else 0.73
	var rot := Vector3(tilt, yaw, 0.11)
	var basis := Basis.from_euler(rot)
	var ground_chunks: Array[Dictionary] = []
	var terrain := get_parent()
	for child: Node in terrain.get_children():
		if not child is MeshInstance3D or child.get_meta("surface", "") != "battlefield_ground": continue
		var bounds: AABB = child.mesh.get_aabb()
		if p.x + 1.0 < bounds.position.x or p.x - 1.0 > bounds.end.x or p.z + 1.0 < bounds.position.z or p.z - 1.0 > bounds.end.z: continue
		var arrays: Array = child.mesh.surface_get_arrays(0)
		ground_chunks.append({"bounds": bounds, "vertices": arrays[Mesh.ARRAY_VERTEX],
			"indices": arrays[Mesh.ARRAY_INDEX], "steps_x": terrain.STEPS_X, "steps_z": terrain.STEPS_Z})
	var lift := float(_groups[group]["ground_offset"]) if group != "" and _groups.has(group) else _terrain_y(p.x, p.z)
	var lowest := INF
	# Ground the whole shield without separating its face, rim and boss.
	for part: Array in [["drum", Vector3(1.26, 0.10, 1.26)], ["wheel", Vector3(1.28, 0.13, 1.28)], ["drum", Vector3(0.27, 0.15, 0.27)]]:
		var vertices: PackedVector3Array = _meshes[part[0]].surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		for vertex: Vector3 in vertices:
			var point: Vector3 = p + Vector3.UP * (height + lift) + basis * (vertex * part[1])
			lowest = minf(lowest, point.y - _shield_ground_height(point.x, point.z, ground_chunks))
	height -= lowest + 0.015
	_piece("drum", "red", p + Vector3.UP * height, Vector3(1.26, 0.10, 1.26), rot, group)
	_piece("wheel", "iron", p + Vector3.UP * height, Vector3(1.28, 0.13, 1.28), rot, group)
	_piece("drum", "iron", p + Vector3.UP * height, Vector3(0.27, 0.15, 0.27), rot, group)
	_stats["shields"] += 1

func _shield_ground_height(x: float, z: float, chunks: Array[Dictionary]) -> float:
	# Use the existing visible/collision triangles, not the unsampled height formula.
	for chunk: Dictionary in chunks:
		var bounds: AABB = chunk.bounds
		if x < bounds.position.x or x > bounds.end.x or z < bounds.position.z or z > bounds.end.z: continue
		var gx: float = (x - bounds.position.x) / bounds.size.x * chunk.steps_x
		var gz: float = (z - bounds.position.z) / bounds.size.z * chunk.steps_z
		var ix := clampi(int(floor(gx)), 0, int(chunk.steps_x) - 1)
		var iz := clampi(int(floor(gz)), 0, int(chunk.steps_z) - 1)
		var offset: int = (iz * chunk.steps_x + ix) * 6 + (0 if gx - ix + gz - iz <= 1.0 else 3)
		var a: Vector3 = chunk.vertices[chunk.indices[offset]]
		var b: Vector3 = chunk.vertices[chunk.indices[offset + 1]]
		var c: Vector3 = chunk.vertices[chunk.indices[offset + 2]]
		var denominator := (b.z - c.z) * (a.x - c.x) + (c.x - b.x) * (a.z - c.z)
		var wa := ((b.z - c.z) * (x - c.x) + (c.x - b.x) * (z - c.z)) / denominator
		var wb := ((c.z - a.z) * (x - c.x) + (a.x - c.x) * (z - c.z)) / denominator
		return wa * a.y + wb * b.y + (1.0 - wa - wb) * c.y
	return _terrain_y(x, z)

func _build_firepit(p: Vector3) -> void:
	for i in 9:
		var angle := TAU * float(i) / 9.0
		var q := p + Vector3(cos(angle) * 0.82, 0.11, sin(angle) * 0.82)
		_piece("rock", "stone_dark", q, Vector3(0.37, 0.22, 0.31), Vector3(0, angle, 0), "", true)
	for i in 6:
		var angle := TAU * float(i) / 6.0
		_box("char", p + Vector3(cos(angle) * 0.25, 0.12, sin(angle) * 0.25), Vector3(0.60, 0.16, 0.12), Vector3(0, angle, 0), "", true)
	_piece("rock", "ember", p + Vector3.UP * 0.12, Vector3(0.14, 0.07, 0.14), Vector3.ZERO, "", true)
	_stats["firepits"] += 1

func _build_terrain_dressing() -> void:
	# Scars, charred growth and rubble are deterministic. The road is kept clean.
	for p in [Vector3(-81,0,112),Vector3(79,0,145),Vector3(-75,0,180),Vector3(83,0,205),
			Vector3(-88,0,226),Vector3(84,0,232),Vector3(-43,0,223),Vector3(46,0,229)]:
		_build_tree(p, "tree_%d" % _stats["trees"])
	for i in 115:
		var x := _rng.randf_range(-91.0, 91.0)
		var z := _rng.randf_range(92.0, 249.0)
		if absf(x) < 13.0:
			continue
		var p := Vector3(x, 0, z)
		if i % 4 == 0:
			_piece("rock", "ash", p + Vector3.UP * 0.02, Vector3(_rng.randf_range(0.9, 2.3), 0.055, _rng.randf_range(0.6, 1.4)), Vector3(0, _rng.randf_range(0, TAU), 0), "", true)
		else:
			var s := _rng.randf_range(0.25, 0.95)
			_piece("rock", "stone" if i % 3 else "stone_dark", p + Vector3.UP * s * 0.28, Vector3(s, s * 0.55, s * 0.79), Vector3(0, _rng.randf_range(0, TAU), 0), "", true)
			_stats["stones"] += 1
	for i in 240:
		var x := _rng.randf_range(-92, 92)
		var z := _rng.randf_range(85, 249)
		if absf(x) < 12.0 or (z > 186 and 31.0 < absf(x) and absf(x) < 72.0):
			continue
		var p := Vector3(x, 0.19, z)
		var s := _rng.randf_range(0.19, 0.48)
		for j in 2:
			var rotation := Vector3(0, _rng.randf_range(0, TAU), _rng.randf_range(-0.4, 0.4))
			# Use the existing tapered leaf batch, not a twelve-triangle box.
			var blade := Vector3(p.x + j * 0.08, -0.015, p.z)
			_piece("grass_blade", "grass_dry" if i % 3 else "grass", blade,
				Vector3(0.07, s, 0.07), rotation, "", true)
		_stats["grass"] += 1
	# Surviving grass gathers in ragged patches between the three battle routes.
	# These short crossed blades share the existing box/vegetation MultiMesh;
	# no new colliders, shadow pass or draw family is introduced.
	var foliage_rng := RandomNumberGenerator.new()
	foliage_rng.seed = SEED + 528
	for i: int in 1050:
		var x := foliage_rng.randf_range(-86.0, 86.0)
		var z := foliage_rng.randf_range(98.0, 244.0)
		var side_x := absf(x)
		if side_x < 11.5 or absf(side_x - 48.0) < 6.0:
			continue
		if z < 116.0 and side_x < 21.0:
			continue
		if z > 188.0 and side_x > 28.0 and side_x < 80.0 and foliage_rng.randf() < 0.48:
			continue
		var patch := 0.5 + 0.5 * sin(x * 0.18 + z * 0.15) * sin(z * 0.21 - x * 0.08)
		if foliage_rng.randf() > 0.28 + 0.65 * patch:
			continue
		var tuft_size := foliage_rng.randf_range(0.28, 0.58)
		for blade_index: int in 4:
			var angle := foliage_rng.randf_range(0.0, TAU)
			var height := tuft_size * foliage_rng.randf_range(0.72, 1.25)
			var tilt := foliage_rng.randf_range(-0.38, 0.38)
			var blade := Vector3(x + cos(angle) * 0.14, -0.025,
				z + sin(angle) * 0.14)
			_piece("grass_blade", "grass" if i % 4 == 0 else "grass_dry", blade,
				Vector3(0.14, height, 0.12), Vector3(0, angle, tilt), "", true)
		_stats["grass"] += 1
	# Low dry scrub and cut stems give the margins an uneven player-height
	# silhouette. They are nonblocking dressing, never placed in attack lanes.
	for i: int in 110:
		var x := foliage_rng.randf_range(-85.0, 85.0)
		var z := foliage_rng.randf_range(126.0, 242.0)
		var side_x := absf(x)
		if side_x < 15.0 or absf(side_x - 48.0) < 8.0:
			continue
		if z > 190.0 and side_x > 29.0 and side_x < 80.0 and foliage_rng.randf() < 0.65:
			continue
		for stem_index: int in 7:
			var angle := float(stem_index) * TAU / 7.0 + foliage_rng.randf_range(-0.18, 0.18)
			var height := foliage_rng.randf_range(0.44, 0.87)
			var tilt := foliage_rng.randf_range(-0.48, 0.48)
			var stem := Vector3(x + cos(angle) * 0.23, -0.028,
				z + sin(angle) * 0.23)
			_piece("grass_blade", "grass_dry" if stem_index % 3 else "grass", stem,
				Vector3(0.21, height, 0.14), Vector3(0, angle, tilt), "", true)
		_stats["brush"] += 1

func _build_tree(p: Vector3, id: String) -> void:
	var tall := _rng.randf_range(5.8, 8.1)
	_group(id, p, 120.0, "wood", Vector3(0.9, tall, 0.9))
	var trunk_rotation := Vector3(0, _rng.randf_range(0, TAU), 0.08)
	var trunk_basis := Basis.from_euler(trunk_rotation)
	_piece("tree_trunk", "tree_bark", p + Vector3.UP * tall * 0.5, Vector3(1.04, tall, 1.04), trunk_rotation, id)
	for i in TREE_BRANCH_COUNT:
		var a := float(i) * TAU / float(TREE_BRANCH_COUNT) + 0.3
		var high := tall * (0.51 + float(i % 3) * 0.055)
		# Start inside the actual tilted trunk, then grow outward and upward.
		var start := p + Vector3.UP * tall * 0.5 + trunk_basis * Vector3(0, high - tall * 0.5, 0)
		var reach := tall * (0.145 + float(i % 2) * 0.012)
		var tip := start + Vector3(cos(a) * reach, tall * (0.175 + float(i % 2) * 0.012), sin(a) * reach)
		var direction := tip - start
		var rotation := Basis(Quaternion(Vector3.UP, direction.normalized())).get_euler()
		_piece("tree_trunk","tree_bark_dark",(start+tip)*0.5,Vector3(0.36,direction.length(),0.36),rotation,id)
	# One combined crown per tree: a readable natural silhouette at two
	# draw calls per sector, with all swaying done by the shared GPU shader.
	var crown_scale := Vector3(tall*_rng.randf_range(0.245,0.270), tall*_rng.randf_range(0.226,0.242),
		tall*_rng.randf_range(0.245,0.270))
	var crown_height := tall*_rng.randf_range(0.768,0.786)
	var crown_yaw := trunk_rotation.y+_rng.randf_range(-0.24,0.24)
	_piece("tree_crown","leaf",p+Vector3.UP*crown_height,crown_scale,
		Vector3(0,crown_yaw,0),id,true)
	for i in 3:
		var a := float(i) * TAU / 3.0
		var root_start:=p+Vector3.UP*0.18
		var root_tip:=p+Vector3(cos(a)*0.82,0.04,sin(a)*0.82)
		var root_direction:=root_tip-root_start
		var root_rotation:=Basis(Quaternion(Vector3.UP,root_direction.normalized())).get_euler()
		_piece("tree_trunk","tree_bark_dark",(root_start+root_tip)*0.5,Vector3(0.20,root_direction.length(),0.20),root_rotation,id)
	_groups[id]["max_health"] = 120.0
	_groups[id]["tree_tall"] = tall
	_groups[id]["tree_yield"] = clampi(roundi(tall*0.58),3,5)
	_groups[id]["tree_rotation"] = trunk_rotation
	_groups[id]["tree_crown_scale"] = crown_scale
	_groups[id]["tree_crown_height"] = crown_height
	_groups[id]["tree_crown_yaw"] = crown_yaw
	_groups[id]["tree_mark_slots"] = []
	_stats["trees"] += 1

## Called by weapon/projectile integration. Nothing is simulated while undamaged.
## A blade cuts wooden cover only. A stone also tears down canvas and shields.
func apply_damage(world_point: Vector3, radius: float, impulse: float, damage_type := "stone") -> int:
	var local_point := to_local(world_point)
	var hit := 0
	for id in _groups:
		var g: Dictionary = _groups[id]
		if g["destroyed"] or (damage_type == "sword" and g["kind"] != "wood"):
			continue
		var center: Vector3 = g["center"]
		var offset := local_point - center
		var height: float = g["height"]
		var vertical_gap := maxf(0.0, absf(offset.y - height * 0.5) - height * 0.5)
		if Vector3(offset.x, vertical_gap, offset.z).length() > radius + float(g["reach"]):
			continue
		g["health"] = float(g["health"]) - maxf(0.0, impulse)
		if g["health"] <= 0.0:
			_destroy_group(id, local_point)
			hit += 1
	return hit

func bind_resource_inventory(inventory: Node) -> bool:
	if not is_instance_valid(inventory) or not inventory.has_method("add_resource"): return false
	_resource_inventory = inventory
	return true

func bind_player(actor: CharacterBody3D) -> bool:
	if not is_instance_valid(actor): return false
	_player_actor=actor; return true

## Exact melee bridge: the collider already names the group, so no global scan is
## performed.  The weapon host supplies one admitted fresh contact and its damage.
func apply_melee_hit(id: String, world_point: Vector3, weapon: String, damage: float) -> Dictionary:
	var g: Dictionary = _groups.get(id,{})
	if g.is_empty() or bool(g.get("destroyed",false)) or not id.begins_with("tree_") \
			or str(g.get("kind",""))!="wood" or weapon not in ["sword","axe","hatchet"]:
		return {"accepted":false}
	var amount := maxf(0.0,damage)
	if amount<=0.0: return {"accepted":false}
	var old_health:=float(g.get("health",0.0))
	g["health"] = maxf(0.0,float(g.get("health",0.0))-amount)
	var dealt:=old_health-float(g["health"])
	var local_hit:=to_local(world_point)
	_add_tree_cut_mark(id,g,local_hit)
	var fell := float(g["health"])<=0.0
	_show_tree_health(g,local_hit,dealt,fell)
	if fell: _begin_tree_fall(id,local_hit)
	return {"accepted":true,"id":id,"health":float(g["health"]),
		"max_health":float(g.get("max_health",120.0)),"fell":fell}

func _build_tree_hp_label() -> void:
	_tree_hp_label = Label3D.new()
	_tree_hp_label.name = "SharedTreeHealth"
	_tree_hp_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_tree_hp_label.font_size = 40
	_tree_hp_label.pixel_size = 0.0054
	_tree_hp_label.outline_size = 10
	_tree_hp_label.outline_modulate = Color("191811")
	_tree_hp_label.modulate = Color("f0e6cd")
	_tree_hp_label.no_depth_test = true
	_tree_hp_label.visible = false
	add_child(_tree_hp_label)
	_tree_hp_meter = Image.create_empty(176, 14, false, Image.FORMAT_RGBA8)
	_tree_hp_texture = ImageTexture.create_from_image(_tree_hp_meter)
	var meter := Sprite3D.new()
	meter.name = "TreeHealthMeter"
	meter.texture = _tree_hp_texture
	meter.pixel_size = _tree_hp_label.pixel_size
	meter.offset.y = -33.0
	meter.billboard = _tree_hp_label.billboard
	meter.no_depth_test = true
	meter.render_priority = 1
	_tree_hp_label.add_child(meter)
	_tree_damage_label = Label3D.new()
	_tree_damage_label.name = "SharedTreeDamagePopup"
	_tree_damage_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_tree_damage_label.font_size = 52
	_tree_damage_label.pixel_size = 0.0042
	_tree_damage_label.outline_size = 12
	_tree_damage_label.modulate = Color("ff3d32")
	_tree_damage_label.no_depth_test = true
	_tree_damage_label.visible = false
	add_child(_tree_damage_label)

func _build_tree_mark_bank() -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var edge := [Vector3(-0.20,0,0), Vector3(0,0.065,0), Vector3(0.20,0,0), Vector3(0,-0.065,0)]
	var inset := Vector3(0,0,-0.028)
	for side in 4:
		for point: Vector3 in [edge[side], edge[(side+1)%4], inset]:
			tool.set_color(Color("6f361b") if point != inset else Color("d29550"))
			tool.add_vertex(point)
	tool.generate_normals()
	var mesh := tool.commit()
	mesh.surface_set_material(0, _materials["tree_cut"])
	_tree_mark_multi=MultiMesh.new(); _tree_mark_multi.transform_format=MultiMesh.TRANSFORM_3D; _tree_mark_multi.mesh=mesh; _tree_mark_multi.instance_count=TREE_MARK_LIMIT
	for slot in TREE_MARK_LIMIT: _tree_mark_multi.set_instance_transform(slot,Transform3D(Basis().scaled(Vector3.ZERO),Vector3.ZERO)); _tree_mark_owner.append("")
	var node:=MultiMeshInstance3D.new(); node.name="TreeCutMarks"; node.multimesh=_tree_mark_multi; node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# The bank starts with hidden zero-scale slots, so give culling a stable field bound
	# instead of letting its initial empty AABB hide later marks far from the origin.
	node.custom_aabb=AABB(Vector3(-260.0,-4.0,-260.0),Vector3(520.0,34.0,520.0)); add_child(node)
	_stats["mesh_instances"]+=1

func _add_tree_cut_mark(id: String,g: Dictionary,local_hit: Vector3) -> void:
	if _tree_mark_multi==null: return
	var center:=Vector3(g.center); var tall:=float(g.get("tree_tall",6.0))
	var height:=clampf(local_hit.y,center.y+0.42,center.y+tall*0.68)
	var outward:=Vector3(local_hit.x-center.x,0.0,local_hit.z-center.z)
	if outward.length_squared()<0.002: outward=Vector3.FORWARD.rotated(Vector3.UP,float(g.get("tree_rotation",Vector3.ZERO).y))
	outward=outward.normalized()
	var height_ratio:=clampf((height-center.y)/tall,0.0,0.72)
	var radius:=lerpf(0.54,0.24,height_ratio)-0.004
	var tangent:=Vector3.UP.cross(outward).normalized()
	var angle:=deg_to_rad(-34.0+float((int(g.get("tree_mark_counter",0))*23)%68))
	g["tree_mark_counter"]=int(g.get("tree_mark_counter",0))+1
	var slash:=tangent*cos(angle)+Vector3.UP*sin(angle)
	var narrow:=outward.cross(slash).normalized()
	var pose:=Transform3D(Basis(slash,narrow,outward),Vector3(center.x,height,center.z)+outward*radius)
	var slots:Array=g.get("tree_mark_slots",[])
	var slot:int
	if slots.size()>=TREE_MARKS_PER_TREE:
		slot=int(slots.pop_front())
	else:
		slot=_tree_mark_cursor; _tree_mark_cursor=(_tree_mark_cursor+1)%TREE_MARK_LIMIT
		var previous:=_tree_mark_owner[slot]
		if not previous.is_empty() and _groups.has(previous): (_groups[previous].get("tree_mark_slots",[]) as Array).erase(slot)
	_tree_mark_owner[slot]=id; slots.append(slot); g["tree_mark_slots"]=slots; _tree_mark_multi.set_instance_transform(slot,pose)

func _clear_tree_cut_marks(g: Dictionary) -> void:
	if _tree_mark_multi==null: return
	for slot: int in g.get("tree_mark_slots",[]):
		_tree_mark_multi.set_instance_transform(slot,Transform3D(Basis().scaled(Vector3.ZERO),Vector3.ZERO)); _tree_mark_owner[slot]=""
	g["tree_mark_slots"]=[]

func _show_tree_health(g: Dictionary,local_hit: Vector3,dealt: float,fell: bool) -> void:
	if not is_instance_valid(_tree_hp_label) or not is_instance_valid(_tree_damage_label): return
	var tall:=float(g.get("tree_tall",6.0)); var center:=Vector3(g.center)
	_tree_hp_label.position=Vector3(center.x,center.y+minf(tall*0.64,4.25),center.z)
	var health:=float(g.health); var maximum:=float(g.get("max_health",120.0))
	var ratio := clampf(health / maxf(maximum, 1.0), 0.0, 1.0)
	_tree_hp_label.text = "%s  %d / %d" % ["Срублено" if fell else "Дерево", roundi(health), roundi(maximum)]
	var fill := roundi(172.0 * ratio)
	var tint := Color("acc47b") if ratio > 0.55 else (Color("ddb063") if ratio > 0.25 else Color("db7162"))
	_tree_hp_meter.fill(Color("25251f"))
	_tree_hp_meter.fill_rect(Rect2i(2, 2, 172, 10), Color("594c37"))
	if fill > 0:
		_tree_hp_meter.fill_rect(Rect2i(2, 2, fill, 10), tint)
	_tree_hp_texture.update(_tree_hp_meter)
	_tree_hp_label.visible = true
	_tree_hp_label.set_meta("hide_at",Time.get_ticks_msec()+(1250 if fell else 2600))
	if _tree_damage_tween!=null and _tree_damage_tween.is_valid(): _tree_damage_tween.kill()
	# Keep combat text on one stable tree-relative anchor. Consecutive contacts can
	# land on different bark points; following them made the UI visibly jump.
	_tree_damage_label.position=Vector3(center.x,center.y+minf(tall*0.50,3.35),center.z)
	_tree_damage_label.text="−%d HP"%maxi(1,roundi(dealt))
	_tree_damage_label.modulate=Color("ff3d32")
	_tree_damage_label.visible=true
	_tree_damage_tween=create_tween().set_parallel(true)
	_tree_damage_tween.tween_property(_tree_damage_label,"position:y",_tree_damage_label.position.y+0.24,0.92).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_tree_damage_tween.tween_property(_tree_damage_label,"modulate:a",0.0,0.92).set_delay(0.08)
	_tree_damage_tween.chain().tween_callback(func(): _tree_damage_label.visible=false)
	set_process(true)

func _begin_tree_fall(id: String, hit_point: Vector3) -> void:
	var g: Dictionary = _groups[id]
	if bool(g.get("destroyed",false)): return
	g["destroyed"] = true
	_clear_tree_cut_marks(g)
	for ref: Variant in g.get("indices",[]):
		var pair: Array = ref
		var batch: MultiMeshInstance3D = _batches.get(pair[0])
		if not is_instance_valid(batch): continue
		var hidden := batch.multimesh.get_instance_transform(int(pair[1]))
		hidden.basis = Basis().scaled(Vector3.ZERO)
		batch.multimesh.set_instance_transform(int(pair[1]),hidden)
	var collider: StaticBody3D = g.get("collider")
	if is_instance_valid(collider):
		collider.set_deferred("collision_layer",0); collider.set_deferred("collision_mask",0); collider.queue_free()
	var root := Node3D.new()
	root.name = "Falling_%s"%id
	root.position = Vector3(g.center)
	add_child(root)
	var tall := float(g.get("tree_tall",6.5))
	var rotation: Vector3 = g.get("tree_rotation",Vector3.ZERO)
	var wood_mesh: Mesh=(_meshes["tree_trunk"] as Mesh).duplicate(); wood_mesh.surface_set_material(0,_batch_materials["solid"])
	var wood_multi:=MultiMesh.new(); wood_multi.transform_format=MultiMesh.TRANSFORM_3D; wood_multi.use_colors=true; wood_multi.mesh=wood_mesh; wood_multi.instance_count=1+TREE_BRANCH_COUNT
	wood_multi.set_instance_transform(0,Transform3D(Basis.from_euler(rotation)*Basis().scaled(Vector3(1.04,tall,1.04)),Vector3.UP*tall*0.5)); wood_multi.set_instance_color(0,(_materials["tree_bark"] as StandardMaterial3D).albedo_color)
	var trunk_basis:=Basis.from_euler(rotation)
	for i in TREE_BRANCH_COUNT:
		var a:=float(i)*TAU/float(TREE_BRANCH_COUNT)+0.3
		var high:=tall*(0.51+float(i%3)*0.055)
		var start:=Vector3.UP*tall*0.5+trunk_basis*Vector3(0,high-tall*0.5,0)
		var reach:=tall*(0.145+float(i%2)*0.012)
		var tip:=start+Vector3(cos(a)*reach,tall*(0.175+float(i%2)*0.012),sin(a)*reach)
		var direction:=tip-start
		var branch_rotation:=Basis(Quaternion(Vector3.UP,direction.normalized()))
		wood_multi.set_instance_transform(i+1,Transform3D(branch_rotation*Basis().scaled(Vector3(0.36,direction.length(),0.36)),(start+tip)*0.5)); wood_multi.set_instance_color(i+1,(_materials["tree_bark_dark"] as StandardMaterial3D).albedo_color)
	var wood:=MultiMeshInstance3D.new(); wood.multimesh=wood_multi; wood.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; root.add_child(wood)
	var crown := MeshInstance3D.new(); crown.mesh=_meshes["tree_crown"]; crown.material_override=_materials["leaf"]
	crown.position.y=float(g.get("tree_crown_height",tall*0.78)); crown.rotation.y=float(g.get("tree_crown_yaw",rotation.y)); crown.scale=Vector3(g.get("tree_crown_scale",Vector3(tall*0.255,tall*0.235,tall*0.255))); root.add_child(crown)
	var away := Vector3(g.center)-hit_point; away.y=0.0
	if away.length_squared()<0.01: away=Vector3.FORWARD.rotated(Vector3.UP,rotation.y)
	away=away.normalized()
	_falling_trees.append({"root":root,"group":g,"time":0.0,"direction":away,
		"axis":Vector3.UP.cross(away).normalized()})
	set_process(true)

func _finish_tree_fall(entry: Dictionary) -> void:
	var g: Dictionary=entry.group
	var root: Node3D=entry.root
	if is_instance_valid(root): root.queue_free()
	_spawn_tree_logs(g,Vector3(entry.direction))

func _spawn_tree_logs(g: Dictionary, direction: Vector3) -> void:
	var count:=int(g.get("tree_yield",3))
	var tall:=float(g.get("tree_tall",6.0))
	for i in count:
		_pending_tree_logs.append({"position":Vector3(g.center)+Vector3.UP*(0.40+0.08*float(i))+direction*(1.0+float(i)*minf(0.75,tall/11.0)),"rotation":float(i)*1.37,"impulse":direction*(0.34+float(i)*0.06)+Vector3.UP*0.25,"units":1,"stack":false})
	_drain_pending_tree_logs()

func _drain_pending_tree_logs() -> void:
	_cleanup_tree_logs()
	while _tree_logs.size()<TREE_LOG_LIMIT and not _pending_tree_logs.is_empty():
		_spawn_log_body(_pending_tree_logs.pop_front())

func _stone_block_mesh() -> BoxMesh:
	return _pickup_chunk_mesh("stone") as BoxMesh

## Блок камня и кусок руды - отдельные меши со своим материалом; каждый обломок
## валуна подбирается как бревно, поэтому меш должен читаться и по одному.
func _pickup_chunk_mesh(resource: String) -> Mesh:
	var cached: Mesh = _pickup_chunk_meshes.get(resource)
	if is_instance_valid(cached): return cached
	var material:=StandardMaterial3D.new()
	var mesh: Mesh
	if resource == "iron":
		material.albedo_color=Color("4a3a2c"); material.roughness=0.72; material.metallic=0.35
		var nugget:=SphereMesh.new(); nugget.radius=0.19; nugget.height=0.30
		nugget.radial_segments=6; nugget.rings=3; nugget.material=material
		mesh=nugget
	elif resource.ends_with("_meat"):
		mesh=_make_meat_mesh()
	elif resource.ends_with("_pelt"):
		mesh=_make_pelt_mesh(resource)
	else:
		material.albedo_color=Color("6f6e67"); material.roughness=0.96
		var block:=BoxMesh.new(); block.size=Vector3(0.40,0.24,0.32); block.material=material
		mesh=block
	_pickup_chunk_meshes[resource]=mesh; return mesh

## Кусок мяса: сплюснутая плоть с торчащей костью, цвета запечены в вершины.
func _make_meat_mesh() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var chunk := SphereMesh.new()
	chunk.radius = 0.13
	chunk.height = 0.20
	chunk.radial_segments = 9
	chunk.rings = 5
	_append_tinted(tool, chunk, Transform3D(Basis().scaled(Vector3(1.05, 0.82, 1.25)), Vector3.ZERO), Color("8f2f26"))
	var fat := SphereMesh.new()
	fat.radius = 0.085
	fat.height = 0.09
	_append_tinted(tool, fat, Transform3D(Basis().scaled(Vector3(1.0, 0.35, 0.8)), Vector3(0.02, 0.10, 0.02)), Color("b0604a"))
	var bone := CylinderMesh.new()
	bone.top_radius = 0.026
	bone.bottom_radius = 0.032
	bone.height = 0.22
	bone.radial_segments = 6
	_append_tinted(tool, bone, Transform3D(Basis.from_euler(Vector3(0.85, 0.0, 0.30)), Vector3(0.11, 0.02, -0.07)), Color("e7dcc4"))
	var knob := SphereMesh.new()
	knob.radius = 0.035
	knob.height = 0.06
	_append_tinted(tool, knob, Transform3D(Basis.IDENTITY, Vector3(0.20, 0.08, -0.09)), Color("efe6d2"))
	tool.generate_normals()
	var mesh := tool.commit()
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.roughness = 0.72
	mesh.surface_set_material(0, material)
	return mesh

## Шкура: распластанный меховой лоскут с лапами и светлой изнанкой.
func _make_pelt_mesh(resource: String) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hide := SphereMesh.new()
	hide.radius = 0.5
	hide.height = 1.0
	hide.radial_segments = 10
	hide.rings = 4
	var wolf := resource == "wolf_pelt"
	var boar := resource == "boar_pelt"
	var hide_color := Color("6e6e73") if wolf else Color("66513a") if boar else Color("54402a")
	var paw_color := Color("59595e") if wolf else Color("49382c") if boar else Color("5c4730")
	var inner_color := Color("8a8a90") if wolf else Color("a08762") if boar else Color("6d5334")
	_append_tinted(tool, hide, Transform3D(Basis().scaled(Vector3(0.40, 0.075, 0.32)), Vector3.ZERO), hide_color)
	for side in [-1.0, 1.0]:
		var paw := SphereMesh.new()
		paw.radius = 0.5
		paw.height = 1.0
		paw.radial_segments = 7
		paw.rings = 3
		_append_tinted(tool, paw, Transform3D(Basis().scaled(Vector3(0.085, 0.035, 0.075)),
			Vector3(0.24 * side, 0.0, -0.16)), paw_color)
		_append_tinted(tool, paw, Transform3D(Basis().scaled(Vector3(0.075, 0.030, 0.065)),
			Vector3(0.22 * side, 0.0, 0.17)), paw_color)
	# Светлая изнанка и хребет.
	var inner := SphereMesh.new()
	inner.radius = 0.5
	inner.height = 1.0
	inner.radial_segments = 9
	inner.rings = 3
	_append_tinted(tool, inner, Transform3D(Basis().scaled(Vector3(0.20, 0.020, 0.155)),
		Vector3(0.0, 0.045, -0.01)), inner_color)
	tool.generate_normals()
	var mesh := tool.commit()
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.roughness = 1.0
	mesh.surface_set_material(0, material)
	return mesh

## Сливает примитив в общий меш с запечённым цветом вершин.
func _append_tinted(tool: SurfaceTool, mesh: Mesh, transform: Transform3D, tint: Color) -> void:
	var arrays := mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	if indices.is_empty():
		for index in vertices.size(): indices.append(index)
	var normal_basis := transform.basis.inverse().transposed()
	for index in indices:
		tool.set_color(tint)
		tool.set_normal((normal_basis * normals[index]).normalized())
		tool.add_vertex(transform * vertices[index])


func _spawn_log_body(spec: Dictionary) -> RigidBody3D:
	var units:=maxi(1,int(spec.get("units",1))); var stack:=bool(spec.get("stack",false))
	var body:=RigidBody3D.new(); body.name="PickupLogStack" if stack else "PickupLog"; body.mass=0.72 if stack else 0.42; body.can_sleep=true; body.linear_damp=5.5; body.angular_damp=9.0; body.collision_layer=4; body.collision_mask=1
	var physics:=PhysicsMaterial.new(); physics.friction=1.0; physics.bounce=0.0; body.physics_material_override=physics
	var resource:=str(spec.get("resource","wood"))
	body.set_meta("battlefield_log",true); body.set_meta("wood_units",units); body.set_meta("inventory_stack",stack)
	body.set_meta("pickup_resource",resource)
	if resource != "wood" and resource != "":
		var blocks:=mini(4,units) if stack else 1
		var item_scale:=maxf(0.2,float(spec.get("scale",1.0)))
		var chunk_mesh:=_pickup_chunk_mesh(resource)
		var pile:=MultiMesh.new(); pile.transform_format=MultiMesh.TRANSFORM_3D
		pile.mesh=chunk_mesh; pile.instance_count=blocks
		for index in blocks:
			# Одиночный кусок лежит ровно по центру тела: иначе он висит над землёй.
			var offset:=Vector3.ZERO if blocks==1 else Vector3(-0.16+float(index%2)*0.32,0.14+float(index/2)*0.26,0.0)
			pile.set_instance_transform(index,Transform3D(Basis.from_euler(Vector3(0.0,float(index)*0.6,0.0)),offset))
		var pile_visual:=MultiMeshInstance3D.new(); pile_visual.multimesh=pile
		pile_visual.scale=Vector3.ONE*item_scale; body.add_child(pile_visual)
		var bounds:=chunk_mesh.get_aabb().size*item_scale
		var stone_shape:=CollisionShape3D.new(); var stone_box:=BoxShape3D.new()
		if stack:
			stone_box.size=Vector3(0.62,0.30+float(ceili(float(blocks)/2.0)-1.0)*0.26,0.42)
		else:
			# Коллайдер по габаритам предмета: мясо и шкура ложатся на землю.
			stone_box.size=Vector3(maxf(0.18,bounds.x),maxf(0.10,bounds.y),maxf(0.18,bounds.z))
		stone_shape.shape=stone_box; body.add_child(stone_shape)
		# Камень тяжелее бревна: обломок лежит устойчиво и не катится под ногами.
		var piece_mass:=1.55 if resource=="stone" else (1.25 if resource=="iron" else 0.45)
		body.mass=piece_mass*float(blocks)
		body.position=spec.position; body.rotation.y=float(spec.get("rotation",0.0)); add_child(body)
		var stone_impulse:Vector3=spec.get("impulse",Vector3.ZERO)
		if not stone_impulse.is_zero_approx(): body.apply_central_impulse(stone_impulse)
		var stone_spin:Vector3=spec.get("spin",Vector3.ZERO)
		if not stone_spin.is_zero_approx(): body.angular_velocity=stone_spin
		_tree_logs.append(weakref(body)); return body
	var visible_count:=mini(6,units) if stack else 1
	if stack:
		var multi := MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_3D
		multi.mesh = _meshes["pickup_log"]
		multi.instance_count = visible_count
		for index in visible_count:
			var position := Vector3(0.0,float(index/2)*0.22,(float(index%2)-0.5)*0.27)
			multi.set_instance_transform(index, Transform3D(Basis.from_euler(Vector3(0,0,PI*0.5)), position))
		var visual := MultiMeshInstance3D.new()
		visual.multimesh = multi
		visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		body.add_child(visual)
	else:
		var visual := MeshInstance3D.new()
		visual.mesh = _meshes["pickup_log"]
		visual.rotation.z = PI * 0.5
		body.add_child(visual)
	var shape:=CollisionShape3D.new(); var box:=BoxShape3D.new(); var rows:=ceili(float(visible_count)/2.0) if stack else 1
	box.size=Vector3(0.86,0.28+float(rows-1)*0.20,0.50 if stack else 0.32); shape.shape=box; body.add_child(shape)
	body.position=spec.position; body.rotation.y=float(spec.get("rotation",0.0)); add_child(body)
	var impulse:Vector3=spec.get("impulse",Vector3.ZERO)
	if not impulse.is_zero_approx(): body.apply_central_impulse(impulse)
	_tree_logs.append(weakref(body)); return body

## Снос постройки: материал падает на землю стопкой у основания и подбирается
## обычным E — дерево даёт дерево, каменная кладка даёт камень.
func drop_building_material(world_position: Vector3, amount: int, resource: String) -> Dictionary:
	if amount <= 0: return {"ok":false,"accepted":0}
	_cleanup_tree_logs()
	if _tree_logs.size() >= TREE_LOG_LIMIT: return {"ok":false,"accepted":0,"reason":"physical_limit"}
	var body := _spawn_log_body({"position":to_local(world_position + Vector3.UP * 0.45),
		"rotation":0.0,"impulse":Vector3.UP * 0.12,"units":amount,"stack":amount > 1,
		"resource":resource})
	return {"ok":is_instance_valid(body),"accepted":amount if is_instance_valid(body) else 0}


func drop_building_wood(world_position: Vector3, amount: int) -> Dictionary:
	return drop_building_material(world_position,amount,"wood")


## Названия добычи для подсказки E. Новые виды лута добавляются здесь.
const PICKUP_NOUNS := {
	"wood": "бревно", "stone": "камень", "iron": "железо",
	"wolf_meat": "мясо волка", "wolf_pelt": "шкуру волка",
	"bear_meat": "мясо медведя", "bear_pelt": "шкуру медведя",
	"boar_meat": "мясо кабана", "boar_pelt": "шкуру кабана",
}

func drop_inventory_resource(id: String,amount: int,player_world: Vector3,forward: Vector3) -> Dictionary:
	if not PICKUP_NOUNS.has(id) or amount<=0: return {"ok":false,"accepted":0}
	_cleanup_tree_logs()
	if _tree_logs.size()>=TREE_LOG_LIMIT: return {"ok":false,"accepted":0,"reason":"physical_limit"}
	var direction:=Vector3(forward.x,0.0,forward.z).normalized()
	if direction.length_squared()<0.01: direction=Vector3.FORWARD
	var local_drop:=to_local(player_world+direction*1.45+Vector3.UP*(0.34 if amount==1 else 0.48))
	var body:=_spawn_log_body({"position":local_drop,"rotation":atan2(-direction.z,direction.x),"impulse":direction*0.12,"units":amount,"stack":amount>1,"resource":id})
	return {"ok":is_instance_valid(body),"accepted":amount if is_instance_valid(body) else 0}

func tree_log_action(player_world: Vector3) -> Dictionary:
	var log:=_nearest_tree_log(player_world)
	if not is_instance_valid(log): return {}
	var units:=maxi(1,int(log.get_meta("wood_units",1)))
	var resource:=str(log.get_meta("pickup_resource","wood"))
	var stacked:=bool(log.get_meta("inventory_stack",false))
	var noun := str(PICKUP_NOUNS.get(resource, "добычу"))
	if resource != "wood":
		return {"owner":"tree_log","key":"E","label":("Поднять %s ×%d" % [noun, units]) if stacked else ("Поднять %s" % noun),
			"world":log.global_position+Vector3.UP*0.42}
	return {"owner":"tree_log","key":"E","label":"Поднять древесину ×%d"%units if stacked else "Поднять бревно",
		"world":log.global_position+Vector3.UP*0.42}

## DSH_ANIMAL60: с туши падает физический лут - мясо и шкура. Куски лежат на
## земле и подбираются тем же E, что брёвна и камень.
func spawn_animal_loot(world_position: Vector3, resource: String, amount: int,
		size := 1.0) -> Dictionary:
	if not PICKUP_NOUNS.has(resource) or amount <= 0: return {"ok":false,"accepted":0}
	_cleanup_tree_logs()
	if _tree_logs.size() >= TREE_LOG_LIMIT: return {"ok":false,"accepted":0,"reason":"physical_limit"}
	var local_drop := to_local(world_position + Vector3.UP * 0.22)
	var body := _spawn_log_body({"position":local_drop,
		"rotation":_rng.randf_range(0.0,TAU),
		"impulse":Vector3(_rng.randf_range(-0.12,0.12),0.08,_rng.randf_range(-0.12,0.12)),
		"units":amount,"stack":false,"resource":resource,"scale":size})
	return {"ok":is_instance_valid(body),"accepted":amount if is_instance_valid(body) else 0}

func pickup_tree_log(player_world: Vector3) -> bool:
	if not is_instance_valid(_resource_inventory): return false
	var log:=_nearest_tree_log(player_world)
	if not is_instance_valid(log): return false
	if bool(log.get_meta("pickup_claimed",false)): return false
	log.set_meta("pickup_claimed",true)
	var units:=maxi(1,int(log.get_meta("wood_units",1)))
	var resource:=str(log.get_meta("pickup_resource","wood"))
	if not bool(_resource_inventory.call("add_resource",resource,units)):
		log.set_meta("pickup_claimed",false); return false
	log.queue_free(); _cleanup_tree_logs(); _drain_pending_tree_logs.call_deferred(); return true

func _nearest_tree_log(player_world: Vector3) -> RigidBody3D:
	var nearest: RigidBody3D
	var best:=TREE_PICKUP_DISTANCE*TREE_PICKUP_DISTANCE
	for reference: WeakRef in _tree_logs:
		var candidate:=reference.get_ref() as RigidBody3D
		if not is_instance_valid(candidate) or candidate.is_queued_for_deletion() \
				or bool(candidate.get_meta("pickup_claimed",false)): continue
		var distance:=player_world.distance_squared_to(candidate.global_position)
		if distance<best: best=distance; nearest=candidate
	return nearest

func _cleanup_tree_logs() -> void:
	var alive: Array[WeakRef]=[]
	for reference: WeakRef in _tree_logs:
		var log:=reference.get_ref() as RigidBody3D
		if not is_instance_valid(log) or log.is_queued_for_deletion(): continue
		if log.global_position.y < -25.0:
			log.queue_free()
			continue
		alive.append(reference)
	_tree_logs=alive

func _advance_tree_logs() -> void:
	_cleanup_tree_logs()
	if _tree_logs.is_empty(): return
	var player_speed:=Vector3.ZERO
	if is_instance_valid(_player_actor): player_speed=Vector3(_player_actor.velocity.x,0.0,_player_actor.velocity.z)
	for reference: WeakRef in _tree_logs:
		var body:=reference.get_ref() as RigidBody3D
		if not is_instance_valid(body): continue
		var horizontal:=Vector3(body.linear_velocity.x,0.0,body.linear_velocity.z)
		if horizontal.length()>2.7:
			horizontal=horizontal.normalized()*2.7; body.linear_velocity.x=horizontal.x; body.linear_velocity.z=horizontal.z
		if body.angular_velocity.length()>4.5: body.angular_velocity=body.angular_velocity.normalized()*4.5
		if horizontal.length()<0.035 and body.angular_velocity.length()<0.18:
			# Keep vertical velocity intact: zeroing it near an airborne apex can leave a
			# pickup floating. High damping plus the engine's normal contact sleep handles Y.
			body.linear_velocity=Vector3(0.0,body.linear_velocity.y,0.0)
			body.angular_velocity=Vector3.ZERO
		if not is_instance_valid(_player_actor) or player_speed.length()<0.25: continue
		var offset:=body.global_position-_player_actor.global_position; offset.y=0.0
		if offset.length()>1.05 or offset.length_squared()<0.001: continue
		var move_direction:=player_speed.normalized()
		if move_direction.dot(offset.normalized())<0.25: continue
		body.sleeping=false
		var target:=move_direction*minf(2.7,player_speed.length()*0.68)
		# A horizontal velocity blend is deliberate: a capsule contact/central impulse
		# can turn a round-looking pickup into a ramp and launch the player. The box
		# collider never touches the player; this bounded foot nudge only changes X/Z.
		var nudged:=horizontal.lerp(target,0.55)
		body.linear_velocity=Vector3(nudged.x,body.linear_velocity.y,nudged.z)

## Decor support is a real graph. A watchtower deck remains on any two opposite legs;
## losing a third support removes the last load path and queues the supported structure.
func decor_support_state(id: String) -> Dictionary:
	if not _decor_supports.has(id):
		return {"supported": true, "reason": "self_supporting", "sources": 0}
	var target: Dictionary = _groups.get(id, {})
	if target.is_empty() or bool(target.get("destroyed", false)):
		return {"supported": false, "reason": "dead", "sources": 0}
	var target_centre: Vector3 = target.get("center", Vector3.ZERO)
	var count := 0
	var left := false
	var right := false
	var front := false
	var back := false
	var lowest_top := INF
	var sources: Array[String] = []
	for support_id: String in _decor_supports[id]:
		var support: Dictionary = _groups.get(support_id, {})
		if support.is_empty() or bool(support.get("destroyed", false)):
			continue
		count += 1
		sources.append(support_id)
		var centre: Vector3 = support.get("center", Vector3.ZERO)
		lowest_top = minf(lowest_top, centre.y + float(support.get("height", 0.0)))
		if centre.x < target_centre.x - 0.05: left = true
		elif centre.x > target_centre.x + 0.05: right = true
		if centre.z < target_centre.z - 0.05: front = true
		elif centre.z > target_centre.z + 0.05: back = true
	var balanced := (left and right) or (front and back)
	var supported := count >= 2 and balanced
	return {
		"supported": supported,
		"reason": "multiple_supports" if supported else "unsupported",
		"sources": count,
		"source_ids": sources,
		"balanced": balanced,
		"support_top": lowest_top if lowest_top < INF else 0.0,
	}

func _destroy_group(id: String, hit_point: Vector3) -> void:
	var g: Dictionary = _groups[id]
	if id.begins_with("tree_"):
		_begin_tree_fall(id,hit_point)
		return
	g["destroyed"] = true
	# Read the original component transforms before the batched silhouettes are hidden.
	_spawn_group_debris(g, hit_point)
	for ref in g["indices"]:
		var pair: Array = ref
		var batch: MultiMeshInstance3D = _batches[pair[0]]
		# Keep the old origin when hiding an instance. Moving it to world zero
		# expands this sector's AABB across the whole map after the first hit.
		var hidden := batch.multimesh.get_instance_transform(pair[1])
		hidden.basis = Basis().scaled(Vector3.ZERO)
		batch.multimesh.set_instance_transform(pair[1], hidden)
	var collider: StaticBody3D = g["collider"]
	if is_instance_valid(collider):
		collider.set_deferred("collision_layer", 0)
		collider.set_deferred("collision_mask", 0)
		collider.queue_free()
	_spawn_splinters(g["center"], hit_point,
		str(g.get("debris_kind", g["kind"])), str(g.get("debris_cloth", "canvas")))
	for dependent: String in _decor_dependents.get(id, []):
		_decor_pending_support[dependent] = Time.get_ticks_msec() + 180

func _ensure_rubble_storage() -> void:
	if is_instance_valid(_rubble_root):
		return
	_rubble_root = Node3D.new()
	_rubble_root.name = "PersistentDecorRubble33"
	add_child(_rubble_root)

func _rubble_body_at(at: Vector3) -> StaticBody3D:
	var gx := int(floor(at.x / RUBBLE_SPATIAL_CELL))
	var gy := int(floor(at.y / RUBBLE_SPATIAL_CELL))
	var gz := int(floor(at.z / RUBBLE_SPATIAL_CELL))
	var key := "%d|%d|%d" % [gx, gy, gz]
	var existing: StaticBody3D = _rubble_bodies.get(key)
	if is_instance_valid(existing):
		return existing
	var body := StaticBody3D.new()
	body.name = "DecorRubbleCollision33_%s" % key.replace("|", "_")
	body.position = Vector3(float(gx), float(gy), float(gz)) * RUBBLE_SPATIAL_CELL
	body.collision_layer = 1
	body.collision_mask = 1
	body.set_meta("battlefield_rubble", true)
	body.set_meta("rubble_spatial_key", key)
	body.set_meta("surface", "stone")
	_rubble_root.add_child(body)
	_rubble_bodies[key] = body
	return body

func _rubble_visual_bank(batch_key: String, mesh: Mesh, material: Material) -> Dictionary:
	var record: Dictionary = _rubble_batches.get(batch_key, {})
	if record.is_empty():
		record = {"banks": []}
		_rubble_batches[batch_key] = record
	for candidate: Dictionary in record["banks"]:
		if int(candidate["count"]) < RUBBLE_BANK_CAPACITY:
			return candidate
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = mesh
	multi.instance_count = RUBBLE_BANK_CAPACITY
	multi.visible_instance_count = 0
	var node := MultiMeshInstance3D.new()
	node.name = "DecorRubble_%s_%d" % [batch_key.replace("|", "_"),
		(record["banks"] as Array).size()]
	node.multimesh = multi
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_rubble_root.add_child(node)
	var data := PackedFloat32Array()
	data.resize(RUBBLE_BANK_CAPACITY * 12)
	var bank := {"multi": multi, "count": 0, "slots": [], "pose_buffer": data}
	(record["banks"] as Array).append(bank)
	return bank


## Keep the complete fixed bank on CPU. Partial instance writes can restore stale
## motion-vector cache regions after a quiet render frame (Godot 4.7.2/TAA).
## Updating only this 128-instance buffer preserves every surviving fragment pose.
func _write_rubble_bank_pose(bank: Dictionary, slot: int, pose: Transform3D) -> void:
	var data: PackedFloat32Array = bank["pose_buffer"]
	var at := slot * 12
	data[at] = pose.basis.x.x
	data[at + 1] = pose.basis.y.x
	data[at + 2] = pose.basis.z.x
	data[at + 3] = pose.origin.x
	data[at + 4] = pose.basis.x.y
	data[at + 5] = pose.basis.y.y
	data[at + 6] = pose.basis.z.y
	data[at + 7] = pose.origin.y
	data[at + 8] = pose.basis.x.z
	data[at + 9] = pose.basis.y.z
	data[at + 10] = pose.basis.z.z
	data[at + 11] = pose.origin.z
	bank["pose_buffer"] = data
	(bank["multi"] as MultiMesh).buffer = data

func _promote_decor_rubble(body: RigidBody3D, mesh_instance: MeshInstance3D,
		shape_instance: CollisionShape3D, material: Material) -> bool:
	if not is_instance_valid(body) or not is_instance_valid(mesh_instance) \
		or mesh_instance.mesh == null or not is_instance_valid(shape_instance) \
		or shape_instance.shape == null:
		return false
	var support_hit := _decor_support_contact_hit(body, shape_instance)
	if support_hit.is_empty():
		return false
	_ensure_rubble_storage()
	var collision_body := _rubble_body_at(body.position)
	var collision := CollisionShape3D.new()
	collision.shape = shape_instance.shape.duplicate()
	var collision_xf := body.transform * shape_instance.transform
	collision_xf.origin -= collision_body.position
	collision.transform = collision_xf
	collision_body.add_child(collision)
	var material_id := material.get_instance_id() if material != null else 0
	var key := "%d|%d|%s" % [mesh_instance.mesh.get_instance_id(), material_id,
		str(collision_body.get_meta("rubble_spatial_key", ""))]
	var bank := _rubble_visual_bank(key, mesh_instance.mesh, material)
	var multi := bank["multi"] as MultiMesh
	var slot := int(bank["count"])
	_write_rubble_bank_pose(bank, slot, body.transform * mesh_instance.transform)
	multi.visible_instance_count = slot + 1
	bank["count"] = slot + 1
	var piece_id := _rubble_next_id
	_rubble_next_id += 1
	(bank["slots"] as Array).append(piece_id)
	var support_body := support_hit.get("collider") as StaticBody3D
	var support_shape: CollisionShape3D = null
	var hit_shape := int(support_hit.get("shape", -1))
	if is_instance_valid(support_body) and hit_shape >= 0:
		var owner_id := support_body.shape_find_owner(hit_shape)
		var owner: Object = support_body.shape_owner_get_owner(owner_id)
		if owner is CollisionShape3D:
			support_shape = owner as CollisionShape3D
	_rubble_entries[piece_id] = {"id": piece_id, "collision": collision,
		"bank": bank, "slot": slot, "support_body": support_body,
		"support_shape": support_shape, "support_world_xf": support_shape.global_transform \
			if is_instance_valid(support_shape) else support_body.global_transform,
		"body_xf": body.transform,
		"shape_xf": shape_instance.transform, "shape": shape_instance.shape.duplicate(),
		"mesh_xf": mesh_instance.transform, "mesh": mesh_instance.mesh,
		"material": material}
	_rubble_entry_ids.append(piece_id)
	_structural_rubble += 1
	return true

func _audit_persistent_decor_rubble() -> void:
	var remaining := mini(RUBBLE_SUPPORT_AUDITS_PER_FRAME, _rubble_entry_ids.size())
	while remaining > 0 and not _rubble_entry_ids.is_empty():
		if _rubble_audit_cursor >= _rubble_entry_ids.size():
			_rubble_audit_cursor = 0
		var piece_id := _rubble_entry_ids[_rubble_audit_cursor]
		_rubble_audit_cursor += 1
		remaining -= 1
		var entry: Dictionary = _rubble_entries.get(piece_id, {})
		if entry.is_empty():
			continue
		var support_body: Variant = entry.get("support_body")
		var support_shape: Variant = entry.get("support_shape")
		var valid_support: bool = is_instance_valid(support_body) \
			and not support_body.is_queued_for_deletion() \
			and (support_body.collision_layer & 1) != 0
		if typeof(support_shape) == TYPE_OBJECT:
			valid_support = valid_support and is_instance_valid(support_shape) \
				and not support_shape.is_queued_for_deletion() and not support_shape.disabled
		if valid_support:
			var support_node: Node3D = support_shape if is_instance_valid(support_shape) else support_body
			var previous: Transform3D = entry["support_world_xf"]
			var current: Transform3D = support_node.global_transform
			# Ignore sub-5mm translation and sub-0.001 basis noise; compare to promotion,
			# so gradual motion still releases rubble. Existing audit budget bounds cost.
			valid_support = previous.origin.distance_squared_to(current.origin) <= 0.000025 \
				and previous.basis.x.distance_squared_to(current.basis.x) <= 0.000001 \
				and previous.basis.y.distance_squared_to(current.basis.y) <= 0.000001 \
				and previous.basis.z.distance_squared_to(current.basis.z) <= 0.000001
		if not valid_support:
			_release_persistent_decor_rubble(piece_id, entry)

func _release_persistent_decor_rubble(piece_id: int, entry: Dictionary) -> void:
	var bank: Dictionary = entry.get("bank", {})
	var multi: MultiMesh = bank.get("multi")
	var slots: Array = bank.get("slots", [])
	var slot := int(entry.get("slot", -1))
	var last := slots.size() - 1
	if multi == null or slot < 0 or slot > last:
		return
	if slot != last:
		var moved_id := int(slots[last])
		var moved: Dictionary = _rubble_entries[moved_id]
		# Use the fragment's retained pose: renderer readback during repeated bank
		# compaction can return a cleared slot and make a surviving piece invisible.
		var moved_xf: Transform3D = moved["body_xf"] * moved["mesh_xf"]
		_write_rubble_bank_pose(bank, slot, moved_xf)
		slots[slot] = moved_id
		moved["slot"] = slot
	slots.pop_back()
	bank["count"] = last
	multi.visible_instance_count = last
	var collision: CollisionShape3D = entry.get("collision")
	if is_instance_valid(collision):
		collision.set_deferred("disabled", true)
		collision.queue_free()
	_rubble_entries.erase(piece_id)
	var position := _rubble_entry_ids.find(piece_id)
	if position >= 0:
		_rubble_entry_ids.remove_at(position)
		if position < _rubble_audit_cursor:
			_rubble_audit_cursor -= 1
	_structural_rubble -= 1
	_debris_backlog.push_front({"restore": entry,
		"due_frame": Engine.get_physics_frames() + 2})

func _restore_persistent_decor_rubble(entry: Dictionary) -> void:
	var body := RigidBody3D.new()
	body.name = "RestoredDecorRubble33"
	body.collision_layer = 1
	body.collision_mask = 1
	body.contact_monitor = true
	body.max_contacts_reported = 4
	var mesh_xf: Transform3D = entry.get("mesh_xf", Transform3D.IDENTITY)
	var size := mesh_xf.basis.get_scale().abs()
	body.mass = clampf(size.x * size.y * size.z * 3.8, 0.35, 80.0)
	var shape := CollisionShape3D.new()
	shape.name = "Shape"
	shape.shape = (entry.get("shape") as Shape3D).duplicate()
	shape.transform = entry.get("shape_xf", Transform3D.IDENTITY)
	body.add_child(shape)
	var visual := MeshInstance3D.new()
	visual.name = "Mesh"
	visual.mesh = entry.get("mesh")
	visual.material_override = entry.get("material")
	visual.transform = mesh_xf
	body.add_child(visual)
	body.transform = entry.get("body_xf", Transform3D.IDENTITY)
	add_child(body)
	body.linear_velocity = Vector3.DOWN * 0.2
	_falling_debris.append({"body": body, "age": 0.0, "support_frames": 0,
		"material": entry.get("material")})

func _decor_debris_body(xf: Transform3D, mesh: Mesh, material: Material,
		hit_point: Vector3) -> RigidBody3D:
	var scaled_basis := xf.basis
	var size := scaled_basis.get_scale().abs()
	var body := RigidBody3D.new()
	body.name = "DecorStructuralDebris33"
	body.position = xf.origin
	body.rotation = scaled_basis.get_euler()
	body.mass = clampf(size.x * size.y * size.z * (3.8 if material != null else 2.0),
		0.35, 80.0)
	body.collision_layer = 1
	body.collision_mask = 1
	body.contact_monitor = true
	body.max_contacts_reported = 4
	var shape_instance := CollisionShape3D.new()
	shape_instance.name = "Shape"
	if mesh is BoxMesh:
		var box := BoxShape3D.new()
		box.size = size
		shape_instance.shape = box
	else:
		var convex := mesh.create_convex_shape()
		shape_instance.shape = convex
		shape_instance.scale = size
	body.add_child(shape_instance)
	var visual := MeshInstance3D.new()
	visual.name = "Mesh"
	visual.mesh = mesh
	visual.scale = size
	visual.material_override = material
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.add_child(visual)
	add_child(body)
	var away := (body.position - hit_point).normalized()
	body.linear_velocity = (away * 0.55 + Vector3.UP * 0.45).normalized() \
		* randf_range(2.2, 5.8)
	body.angular_velocity = Vector3(randf_range(-2.8, 2.8), randf_range(-2.8, 2.8),
		randf_range(-2.8, 2.8))
	return body

## Destroyed silhouettes do not become invented ramps. Every substantial visual component
## is released from its own batch transform, falls under gravity and becomes persistent
## rubble only after the physics query proves that it is touching support.
func _spawn_group_debris(g: Dictionary, hit_point: Vector3) -> void:
	for ref: Variant in g.get("indices", []):
		var pair: Array = ref
		var batch: MultiMeshInstance3D = _batches.get(pair[0])
		if not is_instance_valid(batch) or batch.multimesh == null:
			continue
		var slot := int(pair[1])
		if slot < 0 or slot >= batch.multimesh.instance_count:
			continue
		var xf := batch.multimesh.get_instance_transform(slot)
		var size := xf.basis.get_scale().abs()
		if maxf(size.x, maxf(size.y, size.z)) < RUBBLE_MIN_EXTENT:
			continue
		var material := batch.material_override
		if material == null and batch.multimesh.mesh != null \
			and batch.multimesh.mesh.get_surface_count() > 0:
			material = batch.multimesh.mesh.surface_get_material(0)
		var record := {"xf": xf, "mesh": batch.multimesh.mesh, "material": material,
			"hit": hit_point}
		if _falling_debris.size() >= DECOR_ACTIVE_LIMIT:
			_debris_backlog.append(record)
		else:
			_falling_debris.append({"body": _decor_debris_body(xf, record["mesh"],
				record["material"], hit_point), "age": 0.0, "support_frames": 0,
				"material": material})

func rubble_snapshot() -> Dictionary:
	var collision_shapes := 0
	for body: StaticBody3D in _rubble_bodies.values():
		if not is_instance_valid(body):
			continue
		for child: Node in body.get_children():
			if child is CollisionShape3D and (child as CollisionShape3D).shape != null:
				collision_shapes += 1
	var banks := 0
	var capacity := 0
	for record: Dictionary in _rubble_batches.values():
		for bank: Dictionary in record.get("banks", []):
			banks += 1
			capacity += int((bank.get("multi") as MultiMesh).instance_count)
	return {
		"persistent_pieces": _structural_rubble,
		"collision_shapes": collision_shapes,
		"static_rubble_bodies": _rubble_bodies.size(),
		"batches": _rubble_batches.size(),
		"banks": banks,
		"visual_capacity": capacity,
		"active_debris": _falling_debris.size(),
		"debris_backlog": _debris_backlog.size(),
	}

func _decor_support_contact_hit(body: RigidBody3D, shape: CollisionShape3D) -> Dictionary:
	if not is_instance_valid(body) or not is_instance_valid(shape) or shape.shape == null:
		return {}
	var world := get_world_3d()
	if world == null:
		return {}
	var local_points: Array[Vector3] = []
	if shape.shape is BoxShape3D:
		var half: Vector3 = (shape.shape as BoxShape3D).size * 0.5
		for sx: float in [-1.0, 1.0]:
			for sy: float in [-1.0, 1.0]:
				for sz: float in [-1.0, 1.0]:
					local_points.append(Vector3(sx * half.x, sy * half.y, sz * half.z))
	elif shape.shape is ConvexPolygonShape3D:
		for point: Vector3 in (shape.shape as ConvexPolygonShape3D).get_points():
			local_points.append(point)
	if local_points.is_empty():
		return {}
	var bottom := INF
	var world_points: Array[Vector3] = []
	for point: Vector3 in local_points:
		var position: Vector3 = shape.global_transform * point
		world_points.append(position)
		bottom = minf(bottom, position.y)
	var bottom_center := Vector3.ZERO
	var bottom_count := 0
	for point: Vector3 in world_points:
		if point.y <= bottom + 0.025:
			bottom_center += point
			bottom_count += 1
	if bottom_count > 0:
		world_points.push_front(bottom_center / float(bottom_count))
	var checked := 0
	for point: Vector3 in world_points:
		if point.y > bottom + 0.025:
			continue
		var query := PhysicsRayQueryParameters3D.create(
			point + Vector3.UP * 0.25,
			point + Vector3.DOWN * DECOR_CONTACT_PROBE, 1, [body.get_rid()])
		var hit: Dictionary = world.direct_space_state.intersect_ray(query)
		if hit.get("collider") is StaticBody3D \
				and (hit.get("normal", Vector3.ZERO) as Vector3).dot(Vector3.UP) > 0.45:
			return hit
		checked += 1
		if checked >= 8:
			break
	return {}

func _has_decor_support_contact(body: RigidBody3D, shape: CollisionShape3D) -> bool:
	return not _decor_support_contact_hit(body, shape).is_empty()

func _drain_decor_backlog() -> void:
	var moved := 0
	while moved < DECOR_BACKLOG_PER_FRAME and _falling_debris.size() < DECOR_ACTIVE_LIMIT \
		and not _debris_backlog.is_empty():
		if int(_debris_backlog[0].get("due_frame", 0)) > Engine.get_physics_frames():
			break
		var next: Dictionary = _debris_backlog.pop_front()
		if next.has("restore"):
			_restore_persistent_decor_rubble(next["restore"])
		else:
			var body := _decor_debris_body(next["xf"], next["mesh"], next["material"], next["hit"])
			_falling_debris.append({"body": body, "age": 0.0, "support_frames": 0,
				"material": next["material"]})
		moved += 1

func _physics_process(delta: float) -> void:
	_advance_tree_logs()
	_audit_persistent_decor_rubble()
	if not _decor_pending_support.is_empty():
		var now := Time.get_ticks_msec()
		for id: String in _decor_pending_support.keys():
			if now < int(_decor_pending_support.get(id, 0)):
				continue
			_decor_pending_support.erase(id)
			if bool(_groups.get(id, {}).get("destroyed", false)):
				continue
			if not bool(decor_support_state(id).get("supported", false)):
				_destroy_group(id, _groups[id].get("center", Vector3.ZERO))
	for index: int in range(_falling_debris.size() - 1, -1, -1):
		var entry: Dictionary = _falling_debris[index]
		var body: RigidBody3D = entry.get("body")
		if not is_instance_valid(body):
			_falling_debris.remove_at(index)
			continue
		var age := float(entry.get("age", 0.0)) + delta
		entry["age"] = age
		var resting := body.linear_velocity.length() < 0.55 \
			and body.angular_velocity.length() < 1.25
		var shape_instance := body.get_node_or_null("Shape") as CollisionShape3D
		var contact := resting and _has_decor_support_contact(body, shape_instance)
		entry["support_frames"] = int(entry.get("support_frames", 0)) + 1 if contact else 0
		if age < 0.9 or int(entry["support_frames"]) < DECOR_SUPPORT_FRAMES:
			continue
		body.linear_velocity = Vector3.ZERO
		body.angular_velocity = Vector3.ZERO
		var visual := body.get_node_or_null("Mesh") as MeshInstance3D
		if _promote_decor_rubble(body, visual, shape_instance, entry.get("material")):
			_falling_debris.remove_at(index)
			body.queue_free()
	_drain_decor_backlog()

func _spawn_splinters(center: Vector3, hit_point: Vector3, kind: String,
		cloth_material := "canvas") -> void:
	while _shards.size() + 5 > SHARD_LIMIT:
		var oldest: Dictionary = _shards.pop_front()
		if is_instance_valid(oldest["body"]):
			oldest["body"].queue_free()
	var origin := center + Vector3.UP * 0.8
	var away := (origin - hit_point).normalized()
	for i in 5:
		var body := RigidBody3D.new()
		var cloth_scrap := kind == "canvas" and i < 3
		var canvas_slat := kind == "canvas" and i >= 3
		if cloth_scrap:
			body.mass = 0.16
			body.gravity_scale = 0.55
			body.linear_damp = 0.65
		elif canvas_slat:
			body.mass = 0.45
		else:
			body.mass = 0.6 if kind == "wood" else 1.4
		body.position = origin + Vector3(_rng.randf_range(-0.45, 0.45), _rng.randf_range(0.1, 0.6), _rng.randf_range(-0.45, 0.45))
		body.collision_layer = 1
		body.collision_mask = 1
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		if cloth_scrap:
			box.size = Vector3(0.48, 0.025, 0.34)
		elif canvas_slat:
			box.size = Vector3(0.45, 0.07, 0.08)
		else:
			box.size = Vector3(0.36, 0.08, 0.11) if kind == "wood" else Vector3(0.18, 0.14, 0.16)
		shape.shape = box
		body.add_child(shape)
		var visual := MeshInstance3D.new()
		visual.mesh = _meshes["box"]
		visual.scale = box.size
		if cloth_scrap:
			visual.material_override = _materials[cloth_material]
		elif canvas_slat:
			visual.material_override = _materials["oak"]
		else:
			visual.material_override = _materials["oak"] if kind == "wood" else _materials["stone"]
		body.add_child(visual)
		add_child(body)
		body.linear_velocity = away * _rng.randf_range(1.5, 3.2) + Vector3(_rng.randf_range(-1.5, 1.5), _rng.randf_range(2.5, 4.2), _rng.randf_range(-1.5, 1.5))
		body.angular_velocity = Vector3(_rng.randf_range(-3, 3), _rng.randf_range(-3, 3), _rng.randf_range(-3, 3))
		_shards.append({"body": body, "life": SHARD_LIFE})
	set_process(true)

func _process(delta: float) -> void:
	for i in range(_falling_trees.size()-1,-1,-1):
		var entry: Dictionary=_falling_trees[i]
		entry.time=minf(1.0,float(entry.time)+delta/0.98)
		var eased:=pow(float(entry.time),1.42)
		var root: Node3D=entry.root
		if is_instance_valid(root): root.quaternion=Quaternion(Vector3(entry.axis),eased*deg_to_rad(87.0))
		if float(entry.time)>=1.0:
			_finish_tree_fall(entry)
			_falling_trees.remove_at(i)
	for i in range(_shards.size() - 1, -1, -1):
		_shards[i]["life"] = float(_shards[i]["life"]) - delta
		if _shards[i]["life"] <= 0.0:
			var body: RigidBody3D = _shards[i]["body"]
			if is_instance_valid(body):
				body.queue_free()
			_shards.remove_at(i)
	if is_instance_valid(_tree_hp_label) and _tree_hp_label.visible \
			and Time.get_ticks_msec()>int(_tree_hp_label.get_meta("hide_at",0)):
		_tree_hp_label.visible=false
	if _shards.is_empty() and _falling_trees.is_empty() \
			and (not is_instance_valid(_tree_hp_label) or not _tree_hp_label.visible):
		set_process(false)

