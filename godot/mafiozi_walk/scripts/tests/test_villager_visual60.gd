extends SceneTree
## Isolated rig/render check plus the live villager behavior check in test_villagers60.gd.

const Visual = preload("res://scripts/trade/villager_visual60.gd")
var failures: Array[String] = []
var checks := 0


func check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures.append(label)
		push_error("VILLAGER_VISUAL60 " + label)


func _initialize() -> void: call_deferred("run")


func run() -> void:
	var viewport := SubViewport.new()
	viewport.name = "MedievalVillagerPreview"
	viewport.size = Vector2i(1200, 650)
	viewport.own_world_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var stage := Node3D.new()
	viewport.add_child(stage)
	var camera := Camera3D.new()
	camera.position = Vector3(0, 1.85, -5.5)
	camera.fov = 45
	stage.add_child(camera)
	camera.look_at(Vector3(0, 0.95, 0))
	camera.current = true
	var light := DirectionalLight3D.new()
	light.rotation = Vector3(-0.8, 0.5, -0.3)
	light.light_energy = 1.5
	stage.add_child(light)
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("b6c9d3")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("e6dfcc")
	environment.ambient_light_energy = 0.85
	var world := WorldEnvironment.new()
	world.environment = environment
	stage.add_child(world)
	var floor := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(12, 8)
	floor.mesh = plane
	var ground := StandardMaterial3D.new()
	ground.albedo_color = Color("92977a")
	floor.material_override = ground
	stage.add_child(floor)
	var roles := ["woodcutter", "miner", "warrior"]
	var visuals: Array[Node3D] = []
	for index in roles.size():
		var visual: Node3D = Visual.new()
		visual.position = Vector3((index - 1) * 2.25, 0, 0)
		stage.add_child(visual)
		visuals.append(visual)
		check(visual.build(roles[index]), roles[index] + " uses the player rig")
		var rig: Skeleton3D = visual.get("skeleton")
		check(is_instance_valid(rig) and rig.find_bone("thigh_l") >= 0,
			roles[index] + " has an animated leg")
		check(visual.find_children("*", "BoneAttachment3D", true, false).size() >= 3,
			roles[index] + " clothing and tool follow bones")
		var tool: Node3D = visual.find_child("HeldTool", true, false)
		check(is_instance_valid(tool) and tool.global_position.distance_to((tool.get_parent() as Node3D).global_position) < 0.05,
			roles[index] + " holds the tool at the hand")
		check(visual.find_children("*", "MeshInstance3D", true, false).size() > 8,
			roles[index] + " has detailed medieval parts")
		var leg := rig.find_bone("thigh_l")
		var rest := rig.get_bone_pose_rotation(leg)
		for frame in 18: visual.update_pose(0.016, Vector3(2.0, 0, 0), "walk", 0, 0)
		check(rig.get_bone_pose_rotation(leg).angle_to(rest) > 0.03,
			roles[index] + " animates walking with the player gait")
		check(visual.find_child("FaceVariant", true, false) != null,
			roles[index] + " has an individual face attachment")
		if index < 2:
			var cargo: Node3D = visual.get("cargo_visual")
			check(cargo.get_parent() is BoneAttachment3D,
				roles[index] + " carries the yield on a moving body bone")
	for frame in 5: await process_frame
	if DisplayServer.get_name() != "headless":
		var image := viewport.get_texture().get_image()
		var pixels := 0
		for y in range(190, 350, 10):
			for x in range(250, 950, 10):
				var color := image.get_pixel(x, y)
				if Vector3(color.r, color.g, color.b).distance_to(Vector3(0.714, 0.788, 0.827)) > 0.25:
					pixels += 1
		check(pixels > 100, "the three characters render in the preview")
		var output := OS.get_environment("MAFIOZI_VILLAGER_CAPTURE")
		if output != "":
			DirAccess.make_dir_recursive_absolute(output.get_base_dir())
			image.save_png(output)
			camera.position = Vector3(5.0, 1.85, -4.0)
			camera.look_at(Vector3(0, 0.95, 0))
			for frame in 3: await process_frame
			viewport.get_texture().get_image().save_png(output.trim_suffix(".png") + "_side.png")
			camera.position = Vector3(0, 1.85, -5.5)
			camera.look_at(Vector3(0, 0.95, 0))
			for index in visuals.size():
				var visual := visuals[index]
				if index < 2:
					visual.update_pose(0.016, Vector3.ZERO, "chop", 0.0, 0.0)
				else:
					visual.update_pose(0.016, Vector3.ZERO, "fight", 0.0, 0.55)
			for frame in 3: await process_frame
			viewport.get_texture().get_image().save_png(output.trim_suffix(".png") + "_actions.png")
			for index in 2:
				var visual := visuals[index]
				var cargo: Node3D = visual.get("cargo_visual")
				cargo.visible = true
				visual.update_pose(0.016, Vector3(1.95, 0, 0), "carry", 0.0, 0.0)
			for frame in 3: await process_frame
			viewport.get_texture().get_image().save_png(output.trim_suffix(".png") + "_carry.png")
			camera.position = Vector3(0, 1.75, -1.55)
			camera.look_at(Vector3(0, 1.55, 0))
			for frame in 3: await process_frame
			viewport.get_texture().get_image().save_png(output.trim_suffix(".png") + "_face.png")
	var packed: PackedScene = load("res://scenes/castle.tscn")
	var scene := packed.instantiate()
	root.add_child(scene)
	current_scene = scene
	var deadline := Time.get_ticks_msec() + 240000
	while Time.get_ticks_msec() < deadline and scene.get("preview_ready") != true:
		await process_frame
	var villagers: Array = scene.get("preview_villagers60")
	check(villagers.size() == 3, "all three medieval villagers spawn in the actual game")
	for villager: Node in villagers:
		var visual: Node = villager.get("_medieval_visual")
		check(is_instance_valid(visual) and is_instance_valid(visual.get("skeleton")),
			str(villager.get("role")) + " uses the new rig in the live scene")
	print("VILLAGER_VISUAL60_RESULT ", JSON.stringify({"checks": checks, "failures": failures}))
	quit(0 if failures.is_empty() else 1)
