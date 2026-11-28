extends SubViewportContainer
## Одноразовый 3D-рендер ворот для карточки каталога.

const WoodGate=preload("res://scripts/building/player_wood_gate.gd")


func _ready()->void:
	custom_minimum_size=Vector2(190,142)
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	stretch=true
	var viewport:=SubViewport.new()
	viewport.name="GatePreviewViewport"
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
	var stage:=Node3D.new(); stage.name="ExactWoodGateModel"; viewport.add_child(stage)
	_build_gate(stage)
	var ground:=MeshInstance3D.new(); var plane:=PlaneMesh.new(); plane.size=Vector2(10.0,9.0)
	var ground_mat:=StandardMaterial3D.new(); ground_mat.albedo_color=Color("677460"); ground_mat.roughness=1.0
	plane.material=ground_mat; ground.mesh=plane; ground.position.y=-0.03; stage.add_child(ground)
	var sun:=DirectionalLight3D.new(); sun.rotation_degrees=Vector3(-48,-32,0); sun.light_energy=1.35; sun.shadow_enabled=true; viewport.add_child(sun)
	var fill:=DirectionalLight3D.new(); fill.rotation_degrees=Vector3(-25,145,0); fill.light_color=Color("c7d6e8"); fill.light_energy=0.42; viewport.add_child(fill)
	# Чуть сбоку и снизу: створки, столбы и перекладина занимают кадр целиком.
	var camera:=Camera3D.new(); camera.position=Vector3(2.7,1.8,-3.2); camera.fov=38.0; viewport.add_child(camera)
	camera.look_at(Vector3(0,0.95,0)); camera.current=true


func _build_gate(parent:Node3D)->void:
	var specs:Array[Dictionary]=WoodGate.specification(); var grouped:={"post":[],"plank":[],"beam":[]}
	for piece:Dictionary in specs: grouped[str(piece.get("kind","plank"))].append(WoodGate.target_transform(piece))
	var post:=_material(Color("6f4526"),0.88); var plank:=_material(Color("9a6034"),0.86); var beam:=_material(Color("7d4d2b"),0.9)
	var post_mesh:=CylinderMesh.new(); post_mesh.height=1.0; post_mesh.top_radius=0.5; post_mesh.bottom_radius=0.5; post_mesh.radial_segments=9; post_mesh.material=post
	for kind:String in ["post","plank","beam"]:
		var mesh:Mesh=post_mesh
		if kind!="post":
			var box:=BoxMesh.new(); box.size=Vector3.ONE; box.material=beam if kind=="beam" else plank; mesh=box
		var transforms:Array=grouped[kind]; var mm:=MultiMesh.new(); mm.transform_format=MultiMesh.TRANSFORM_3D; mm.mesh=mesh; mm.instance_count=transforms.size()
		for i in transforms.size(): mm.set_instance_transform(i,transforms[i])
		var batch:=MultiMeshInstance3D.new(); batch.name=kind.capitalize()+"Preview"; batch.multimesh=mm; parent.add_child(batch)


func _material(color:Color,roughness:float)->StandardMaterial3D:
	var material:=StandardMaterial3D.new(); material.albedo_color=color; material.roughness=roughness; return material
