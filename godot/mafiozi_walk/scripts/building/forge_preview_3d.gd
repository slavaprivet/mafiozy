extends SubViewportContainer
## Одноразовый 3D-рендер кузницы для карточки каталога.

const Forge=preload("res://scripts/building/player_forge.gd")


func _ready()->void:
	custom_minimum_size=Vector2(190,142)
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	stretch=true
	var viewport:=SubViewport.new()
	viewport.name="ForgePreviewViewport"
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
	var stage:=Node3D.new(); stage.name="ExactForgeModel"; viewport.add_child(stage)
	_build_forge(stage)
	var ground:=MeshInstance3D.new(); var plane:=PlaneMesh.new(); plane.size=Vector2(11.0,10.0)
	var ground_mat:=StandardMaterial3D.new(); ground_mat.albedo_color=Color("677460"); ground_mat.roughness=1.0
	plane.material=ground_mat; ground.mesh=plane; ground.position.y=-0.03; stage.add_child(ground)
	var sun:=DirectionalLight3D.new(); sun.rotation_degrees=Vector3(-46,-30,0); sun.light_energy=1.35; sun.shadow_enabled=true; viewport.add_child(sun)
	var fill:=DirectionalLight3D.new(); fill.rotation_degrees=Vector3(-22,150,0); fill.light_color=Color("c7d6e8"); fill.light_energy=0.42; viewport.add_child(fill)
	var camera:=Camera3D.new(); camera.position=Vector3(5.4,3.4,6.2); camera.fov=38.0; viewport.add_child(camera)
	camera.look_at(Vector3(0,1.9,0)); camera.current=true


func _build_forge(parent:Node3D)->void:
	var specs:Array[Dictionary]=Forge.specification(); var grouped:={"block":[],"block_alt":[],"roof":[],"iron":[],"ember":[],"wood":[],"soot":[]}
	for piece:Dictionary in specs: grouped[str(piece.get("kind","block"))].append(Forge.target_transform(piece))
	var stone:=_material(Color("8d8d86"),0.96); var stone_alt:=_material(Color("7f7f79"),0.96)
	var iron:=_material(Color("5a5f66"),0.55,0.35); var ember:=_material(Color("d2691e"),0.7,0.0,Color("ff9a3c"),1.6)
	var wood:=_material(Color("765036"),0.86); var soot:=_material(Color("211e1c"),0.97)
	var slate:=_material(Color("51565a"),0.96)
	for kind:String in grouped:
		var material:StandardMaterial3D=stone
		if kind=="block_alt": material=stone_alt
		elif kind=="iron": material=iron
		elif kind=="ember": material=ember
		elif kind=="wood": material=wood
		elif kind=="soot": material=soot
		elif kind=="roof": material=slate
		var box:=BoxMesh.new(); box.size=Vector3.ONE; box.material=material
		var transforms:Array=grouped[kind]; var mm:=MultiMesh.new(); mm.transform_format=MultiMesh.TRANSFORM_3D
		mm.use_colors=true; mm.mesh=box; mm.instance_count=transforms.size()
		for i in transforms.size():
			mm.set_instance_transform(i,transforms[i])
			var tone:=0.91+float((i*13+5)%9)*0.018 if kind in ["roof","block","block_alt","wood"] else 1.0
			mm.set_instance_color(i,Color(tone,tone,tone))
		var batch:=MultiMeshInstance3D.new(); batch.name=kind.capitalize()+"Preview"; batch.multimesh=mm; parent.add_child(batch)


func _material(color:Color,roughness:float,metallic:float=0.0,emission:Color=Color.BLACK,energy:float=0.0)->StandardMaterial3D:
	var material:=StandardMaterial3D.new(); material.albedo_color=color; material.roughness=roughness; material.metallic=metallic
	if energy>0.0: material.emission_enabled=true; material.emission=emission; material.emission_energy_multiplier=energy
	return material
