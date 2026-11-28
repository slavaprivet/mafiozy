extends SubViewportContainer
## Одноразовый 3D-рендер забора для карточки каталога.

const WoodFence=preload("res://scripts/building/player_wood_fence.gd")


func _ready()->void:
	custom_minimum_size=Vector2(190,142)
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	stretch=true
	var viewport:=SubViewport.new()
	viewport.name="FencePreviewViewport"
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
	var stage:=Node3D.new(); stage.name="ExactWoodFenceModel"; viewport.add_child(stage)
	_build_fence(stage)
	var ground:=MeshInstance3D.new(); var plane:=PlaneMesh.new(); plane.size=Vector2(9.0,8.0)
	var ground_mat:=StandardMaterial3D.new(); ground_mat.albedo_color=Color("677460"); ground_mat.roughness=1.0
	plane.material=ground_mat; ground.mesh=plane; ground.position.y=-0.03; stage.add_child(ground)
	var sun:=DirectionalLight3D.new(); sun.rotation_degrees=Vector3(-48,-32,0); sun.light_energy=1.35; sun.shadow_enabled=true; viewport.add_child(sun)
	var fill:=DirectionalLight3D.new(); fill.rotation_degrees=Vector3(-25,145,0); fill.light_color=Color("c7d6e8"); fill.light_energy=0.42; viewport.add_child(fill)
	# Фронтальный ракурс: видно и точёные верхушки, и перекладины сквозь брёвна.
	var camera:=Camera3D.new(); camera.position=Vector3(3.4,2.3,-4.3); camera.fov=38.0; viewport.add_child(camera)
	camera.look_at(Vector3(0,0.95,0)); camera.current=true


func _build_fence(parent:Node3D)->void:
	var specs:Array[Dictionary]=WoodFence.specification(); var grouped:={"log":[],"tip":[],"rail":[]}
	for piece:Dictionary in specs: grouped[str(piece.get("kind","log"))].append(WoodFence.target_transform(piece))
	var wood:=_material(Color("8a5732"),0.9); var tip:=_material(Color("a56b3e"),0.8); var rail:=_material(Color("6f4526"),0.88)
	var log_mesh:=CylinderMesh.new(); log_mesh.height=1.0; log_mesh.top_radius=0.5; log_mesh.bottom_radius=0.5; log_mesh.radial_segments=8; log_mesh.material=wood
	var tip_mesh:=CylinderMesh.new(); tip_mesh.height=1.0; tip_mesh.top_radius=0.0; tip_mesh.bottom_radius=0.5; tip_mesh.radial_segments=8; tip_mesh.material=tip
	for kind:String in ["log","tip","rail"]:
		var mesh:Mesh=log_mesh
		if kind=="tip": mesh=tip_mesh
		elif kind=="rail":
			var box:=BoxMesh.new(); box.size=Vector3.ONE; box.material=rail; mesh=box
		var transforms:Array=grouped[kind]; var mm:=MultiMesh.new(); mm.transform_format=MultiMesh.TRANSFORM_3D; mm.mesh=mesh; mm.instance_count=transforms.size()
		for i in transforms.size(): mm.set_instance_transform(i,transforms[i])
		var batch:=MultiMeshInstance3D.new(); batch.name=kind.capitalize()+"Preview"; batch.multimesh=mm; parent.add_child(batch)


func _material(color:Color,roughness:float)->StandardMaterial3D:
	var material:=StandardMaterial3D.new(); material.albedo_color=color; material.roughness=roughness; return material
