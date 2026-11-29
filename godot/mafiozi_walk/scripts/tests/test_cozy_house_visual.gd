extends SceneTree

const House = preload("res://scripts/building/player_cozy_house.gd")
const Preview = preload("res://scripts/building/cozy_house_preview_3d.gd")
var checks := 0
var failures := 0

func check(value: bool, message: String) -> void:
	checks += 1
	if not value:
		failures += 1
		push_error("COZY_HOUSE_VISUAL_FAIL " + message)

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var specs: Array[Dictionary] = House.wood_specification()
	var log_x: Dictionary = {}
	var log_z: Dictionary = {}
	var roof_tiles := 0
	var shutter_count := 0
	var door_colliders := 0
	var lanterns := 0
	var flowers := 0
	var porch_collision := false
	var front_extent := 0.0
	for piece: Dictionary in specs:
		if piece.kind == "log" and piece.axis == "x" and log_x.is_empty(): log_x = piece
		if piece.kind == "log" and piece.axis == "z" and log_z.is_empty(): log_z = piece
		if piece.kind == "roof_shingle": roof_tiles += 1
		if piece.kind == "shutter": shutter_count += 1
		if piece.kind == "door" and bool(piece.get("collide",true)): door_colliders += 1
		if piece.kind == "lantern": lanterns += 1
		if piece.kind == "flower": flowers += 1
		if piece.kind == "plank" and piece.p.z > House.HALF_Z and bool(piece.get("collide",true)): porch_collision = true
		front_extent = maxf(front_extent,piece.p.z + piece.s.z * 0.5)
	check(not log_x.is_empty() and not log_z.is_empty(),"crossed horizontal logs exist")
	check(absf(House.target_transform(log_x).basis.y.normalized().dot(Vector3.RIGHT)) > 0.99,"front logs run horizontally")
	check(absf(House.target_transform(log_z).basis.y.normalized().dot(Vector3.BACK)) > 0.99,"side logs run horizontally")
	check(roof_tiles >= 100 and shutter_count == 4 and door_colliders == 2,"roof, four working shutters and two solid door leaves")
	check(lanterns == 2 and flowers >= 4 and porch_collision,"porch and window details exist")
	check(House.footprint().z * 0.5 >= front_extent,"placement clearance covers the whole porch")
	var root_3d := Node3D.new(); root.add_child(root_3d)
	var house := House.new(); root_3d.add_child(house)
	check(bool(house.install(Transform3D.IDENTITY).get("ok",false)),"house installs")
	house._physics_process(6.0)
	await physics_frame
	check(house.snapshot().complete,"house finishes construction")
	var door_shape: CollisionShape3D = null
	for i in house._pieces.size():
		if house._pieces[i].get("door_leaf",0) == -1.0 and bool(house._pieces[i].get("collide",true)):
			door_shape = house._shapes[i]; break
	check(is_instance_valid(door_shape) and not door_shape.disabled,"closed door has collision")
	var before := door_shape.transform.origin
	house.toggle(); house._process(0.5)
	check(door_shape.transform.origin.distance_to(before) > 0.05,"door collision follows visible swing")
	house._process(0.3)
	await physics_frame
	var entrance_ray := PhysicsRayQueryParameters3D.create(Vector3(0,0.65,House.HALF_Z + 2.0),Vector3(0,0.65,0),1)
	check(root_3d.get_world_3d().direct_space_state.intersect_ray(entrance_ray).is_empty(),"open doorway and central walk path stay clear")
	check(house.action_for(Vector3(0,0,House.HALF_Z + 0.9)).get("part","") == "door","E selects door near entrance")
	check(house.action_for(Vector3(House.HALF_X - 0.9,0,0)).get("part","") == "window_1","E selects window from inside")
	check(house.action_for(Vector3(-House.HALF_X - 0.9,0,0)).get("part","") == "window_-1","E selects opposite window from outside")
	var shutter_shape: CollisionShape3D = null
	for i in house._pieces.size():
		if house._pieces[i].get("window_side",0) == 1 and house._pieces[i].get("kind","") == "shutter":
			shutter_shape = house._shapes[i]; break
	check(is_instance_valid(shutter_shape),"window shutter has a physical collider")
	var open_position := shutter_shape.transform.origin
	check(house.toggle_action("window_1"),"E closes selected window")
	house._process(1.0)
	check(shutter_shape.transform.origin.distance_to(open_position) > 0.3,"shutter collider follows closing animation")
	var shot := PhysicsRayQueryParameters3D.create(Vector3(House.HALF_X + 1.0,1.56,0),
		Vector3(House.HALF_X - 0.9,1.56,0),1)
	await physics_frame
	check(not root_3d.get_world_3d().direct_space_state.intersect_ray(shot).is_empty(),"closed shutter stops a shot")
	check(house.action_for(Vector3(House.HALF_X + 0.7,0,0)).get("label","") == "Открыть ставни","window prompt reflects closed state")
	check(house.toggle_action("window_1"),"E reopens selected window")
	house._process(1.0)
	check(shutter_shape.transform.origin.distance_to(open_position) < 0.01,"opening restores clear window aperture")
	await physics_frame
	check(root_3d.get_world_3d().direct_space_state.intersect_ray(shot).is_empty(),"open window lets a shot through")
	var preview := Preview.new(); root.add_child(preview)
	await process_frame
	check(is_instance_valid(preview.get_node_or_null("CozyHousePreviewViewport/ExactCozyHouseModel/Roof ShinglePreview")),
		"catalog preview uses the same detailed roof")
	var stone: Array[Dictionary] = House.stone_specification()
	for piece: Dictionary in stone:
		if str(piece.get("kind","")) not in ["block","block_alt"]: continue
		if absf(piece.p.z - House.HALF_Z) > 0.1 or piece.p.y > 2.5: continue
		check(absf(piece.p.x) > 0.9,"stone upgrade keeps the door opening")
	if OS.get_cmdline_user_args().has("--capture-cozy"):
		preview.visible = false
		house.toggle(); house._process(0.8)
		var ground := MeshInstance3D.new(); var plane := PlaneMesh.new(); plane.size = Vector2(34,34)
		var ground_material := StandardMaterial3D.new(); ground_material.albedo_color = Color("7f926d")
		plane.material = ground_material; ground.mesh = plane; ground.position.y = -0.04; root_3d.add_child(ground)
		var world := WorldEnvironment.new(); var environment := Environment.new()
		environment.background_mode = Environment.BG_COLOR; environment.background_color = Color("bdd0dc")
		environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		environment.ambient_light_color = Color("dce7e0"); environment.ambient_light_energy = 0.75
		world.environment = environment; root_3d.add_child(world)
		var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-48,-28,0)
		sun.light_energy = 1.4; sun.shadow_enabled = true; root_3d.add_child(sun)
		var camera := Camera3D.new(); camera.position = Vector3(11,6.2,11)
		camera.fov = 46; root_3d.add_child(camera); camera.look_at(Vector3(0,2.3,0)); camera.current = true
		root.size = Vector2i(1280,800)
		for frame in 16: await process_frame
		var path := ProjectSettings.globalize_path("user://cozy_house_visual.png")
		check(root.get_texture().get_image().save_png(path) == OK,"visual screenshot saved")
		print("COZY_HOUSE_CAPTURE ",path)
	check(house.upgrade_to("stone"),"built house upgrades without invalid decorative colliders")
	house._physics_process(6.0)
	await physics_frame
	check(house.snapshot().complete and house.is_upgraded(),"stone upgrade completes")
	check(root_3d.get_world_3d().direct_space_state.intersect_ray(shot).is_empty(),"stone upgrade keeps open shooting aperture")
	var stone_door_colliders := 0
	for i in house._pieces.size():
		if house._pieces[i].get("door_leaf",0) != 0 and is_instance_valid(house._shapes[i]):
			stone_door_colliders += 1
	check(stone_door_colliders == 2,"upgraded house retains two working doors")
	if failures == 0: print("COZY_HOUSE_VISUAL_PASS checks=",checks," pieces=",specs.size()," roof_tiles=",roof_tiles)
	quit(1 if failures > 0 else 0)
