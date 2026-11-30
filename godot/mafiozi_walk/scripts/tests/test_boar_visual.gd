extends SceneTree

const BoarVisual = preload("res://scripts/animals/boar_visual.gd")

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var stage := Node3D.new()
	root.add_child(stage)
	var report: Dictionary = BoarVisual.build(stage)
	if (report.legs as Array).size() != 4 or (report.knees as Array).size() != 4 \
			or stage.find_children("Tusk*", "MeshInstance3D", true, false).size() != 4 \
			or stage.find_children("Bristle*", "MeshInstance3D", true, false).size() != 26:
		push_error("BOAR_VISUAL_FAIL anatomy")
		quit(1)
		return
	var light := DirectionalLight3D.new()
	light.rotation = Vector3(-0.75, -0.55, 0)
	light.light_energy = 1.8
	stage.add_child(light)
	var environment := WorldEnvironment.new()
	var sky := Environment.new()
	sky.background_mode = Environment.BG_COLOR
	sky.background_color = Color("b9cbd0")
	sky.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	sky.ambient_light_color = Color("c4d1c5")
	sky.ambient_light_energy = 0.75
	environment.environment = sky
	stage.add_child(environment)
	var floor := MeshInstance3D.new()
	var floor_mesh := PlaneMesh.new()
	floor_mesh.size = Vector2(8, 8)
	floor.mesh = floor_mesh
	var floor_mat := StandardMaterial3D.new()
	floor_mat.albedo_color = Color("8e986c")
	floor.material_override = floor_mat
	stage.add_child(floor)
	var camera := Camera3D.new()
	stage.add_child(camera)
	camera.position = Vector3(2.7, 1.75, -3.7)
	camera.look_at(Vector3(0, 0.65, 0))
	camera.fov = 43
	camera.current = true
	for frame in 5: await process_frame
	var path := ProjectSettings.globalize_path("user://boar_visual.png")
	var snapshot := root.get_texture().get_image()
	snapshot.resize(960, 540)
	var saved := snapshot.save_png(path)
	print("BOAR_VISUAL_PASS image=", path, " saved=", saved)
	quit(0 if saved == OK else 1)
