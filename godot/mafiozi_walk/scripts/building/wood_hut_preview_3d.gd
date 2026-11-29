extends SubViewportContainer
## One-shot 3D catalogue render built from the exact production hut specification.

const WoodHut=preload("res://scripts/building/player_wood_hut.gd")

func _ready()->void:
	custom_minimum_size=Vector2(190,142)
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	stretch=true
	var viewport:=SubViewport.new()
	viewport.name="HutPreviewViewport"
	viewport.size=Vector2i(456,340)
	viewport.own_world_3d=true
	viewport.transparent_bg=false
	viewport.msaa_3d=Viewport.MSAA_4X
	viewport.render_target_update_mode=SubViewport.UPDATE_ONCE
	add_child(viewport)
	var environment:=WorldEnvironment.new(); var env:=Environment.new()
	env.background_mode=Environment.BG_COLOR; env.background_color=Color("9eb4b8")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color=Color("dce3d4"); env.ambient_light_energy=0.72
	environment.environment=env; viewport.add_child(environment)
	var stage:=Node3D.new(); stage.name="ExactWoodHutModel"; viewport.add_child(stage)
	_build_hut(stage)
	var ground:=MeshInstance3D.new(); var plane:=PlaneMesh.new(); plane.size=Vector2(9.0,8.0)
	var ground_mat:=StandardMaterial3D.new(); ground_mat.albedo_color=Color("677460"); ground_mat.roughness=1.0
	plane.material=ground_mat; ground.mesh=plane; ground.position.y=-0.03; stage.add_child(ground)
	var sun:=DirectionalLight3D.new(); sun.rotation_degrees=Vector3(-48,-32,0); sun.light_energy=1.35; sun.shadow_enabled=true; viewport.add_child(sun)
	var fill:=DirectionalLight3D.new(); fill.rotation_degrees=Vector3(-25,145,0); fill.light_color=Color("c7d6e8"); fill.light_energy=0.42; viewport.add_child(fill)
	# Front three-quarter view keeps the real doorway and one side window readable.
	var camera:=Camera3D.new(); camera.position=Vector3(7.4,5.0,-8.1); camera.fov=36.0; viewport.add_child(camera)
	camera.look_at(Vector3(0,1.75,0)); camera.current=true

func _build_hut(parent:Node3D)->void:
	var specs:Array[Dictionary]=WoodHut.specification(); var grouped:={"log":[],"plank":[],"roof":[],"stone":[],"interior":[]}
	for piece:Dictionary in specs: grouped[str(piece.get("kind","log"))].append(WoodHut.target_transform(piece))
	var wood:=_material(Color("8a5732"),0.9); var plank:=_material(Color("a56b3e"),0.84); var roof:=_material(Color("5c3b2c"),0.92)
	var stone:=_material(Color("8d8a7e"),0.96); var interior:=_material(Color("4f362b"),0.94)
	var log_mesh:=CylinderMesh.new(); log_mesh.height=1.0; log_mesh.top_radius=0.5; log_mesh.bottom_radius=0.5; log_mesh.radial_segments=10; log_mesh.material=wood
	for kind:String in grouped:
		var mesh:Mesh=log_mesh
		if kind!="log":
			var box:=BoxMesh.new(); box.size=Vector3.ONE
			box.material=roof if kind=="roof" else stone if kind=="stone" else interior if kind=="interior" else plank
			mesh=box
		var transforms:Array=grouped[kind]; var mm:=MultiMesh.new(); mm.transform_format=MultiMesh.TRANSFORM_3D
		mm.use_colors=true; mm.mesh=mesh; mm.instance_count=transforms.size()
		for i in transforms.size():
			mm.set_instance_transform(i,transforms[i])
			var tone:=0.90+float((i*17+3)%9)*0.02 if kind in ["log","plank","roof"] else 1.0
			mm.set_instance_color(i,Color(tone,tone*0.98,tone*0.95))
		var batch:=MultiMeshInstance3D.new(); batch.name=kind.capitalize()+"Preview"; batch.multimesh=mm; parent.add_child(batch)

func _material(color:Color,roughness:float)->StandardMaterial3D:
	var material:=StandardMaterial3D.new(); material.albedo_color=color; material.roughness=roughness; return material
