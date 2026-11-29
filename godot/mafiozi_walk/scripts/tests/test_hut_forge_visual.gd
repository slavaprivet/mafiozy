extends SceneTree

const Hut = preload("res://scripts/building/player_wood_hut.gd")
const Forge = preload("res://scripts/building/player_forge.gd")

var checks := 0
var failures := 0

func check(condition: bool, name: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error("HUT_FORGE_VISUAL_FAIL " + name)

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var hut_spec: Array[Dictionary] = Hut.specification()
	var forge_spec: Array[Dictionary] = Forge.specification()
	var porch := 0
	var shutter := 0
	for part in hut_spec:
		if part.kind == "plank" and part.p.z < -2.3: porch += 1
		if part.kind == "plank" and absf(part.p.x) > 2.35 and absf(part.p.z) > 0.8: shutter += 1
	check(porch >= 4 and shutter >= 4,"hut has a porch and open window shutters")
	var wood := 0
	var soot := 0
	for part in forge_spec:
		if part.kind == "wood": wood += 1
		if part.kind == "soot": soot += 1
	check(wood >= 8 and soot >= 5,"forge has a timber workbench and a recessed hearth")
	var stage := Node3D.new(); root.add_child(stage)
	var hut := Hut.new(); stage.add_child(hut)
	check(bool(hut.install(Transform3D(Basis.IDENTITY,Vector3(-5.4,0,0))).get("ok",false)),"hut installs")
	hut._physics_process(5.2)
	var forge := Forge.new(); stage.add_child(forge)
	check(bool(forge.install(Transform3D(Basis(Vector3.UP,PI),Vector3(5.4,0,0))).get("ok",false)),"forge installs")
	forge._physics_process(5.2)
	await physics_frame
	check(hut.snapshot().complete and forge.snapshot().complete,"both finish building")
	check(hut.snapshot().draw_batches == 5 and forge._multimeshes.size() == 7,"decor stays batched")
	check(forge.get_node_or_null("ForgeFire") != null and forge.get_node_or_null("ForgeSparks") != null,"forge fire and sparks run")
	var world := WorldEnvironment.new(); var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR; environment.background_color = Color("b8cbd4")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("dfe6db"); environment.ambient_light_energy = 0.75
	world.environment = environment; stage.add_child(world)
	var ground := MeshInstance3D.new(); var plane := PlaneMesh.new(); plane.size = Vector2(28,18)
	var ground_material := StandardMaterial3D.new(); ground_material.albedo_color = Color("73836a")
	plane.material = ground_material; ground.mesh = plane; ground.position.y = -0.03; stage.add_child(ground)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-48,150,0)
	sun.light_energy = 1.25; sun.shadow_enabled = true; stage.add_child(sun)
	var camera := Camera3D.new(); camera.position = Vector3(0,6,-16)
	camera.fov = 55; stage.add_child(camera); camera.look_at(Vector3(0,2,0)); camera.current = true
	if OS.get_cmdline_user_args().has("--capture-buildings"):
		root.size = Vector2i(1440,800)
		for frame in 30: await process_frame
		var path := ProjectSettings.globalize_path("user://hut_forge_visual.png")
		check(root.get_texture().get_image().save_png(path) == OK,"visual screenshot saved")
		print("HUT_FORGE_CAPTURE ",path)
	if OS.get_cmdline_user_args().has("--capture-close"):
		root.size = Vector2i(1280,800)
		forge.visible = false
		camera.position = Vector3(-1.8,4.8,-9.5); camera.fov = 49
		camera.look_at(Vector3(-5.4,1.8,0))
		for frame in 12: await process_frame
		var hut_path := ProjectSettings.globalize_path("user://hut_close.png")
		check(root.get_texture().get_image().save_png(hut_path) == OK,"hut close screenshot saved")
		forge.visible = true; hut.visible = false
		camera.position = Vector3(2.4,4.8,-9.7); camera.look_at(Vector3(5.4,1.9,0))
		for frame in 12: await process_frame
		var forge_path := ProjectSettings.globalize_path("user://forge_close.png")
		check(root.get_texture().get_image().save_png(forge_path) == OK,"forge close screenshot saved")
		print("HUT_FORGE_CLOSE ",hut_path," ",forge_path)
	if failures == 0: print("HUT_FORGE_VISUAL_PASS checks=",checks," hut=",hut_spec.size()," forge=",forge_spec.size())
	quit(1 if failures > 0 else 0)
