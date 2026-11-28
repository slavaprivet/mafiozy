extends SubViewportContainer
## Одноразовый 3D-рендер уютного дома для карточки каталога.

const CozyHouse=preload("res://scripts/building/player_cozy_house.gd")


func _ready()->void:
	custom_minimum_size=Vector2(190,142)
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	stretch=true
	var viewport:=SubViewport.new()
	viewport.name="CozyHousePreviewViewport"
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
	var stage:=Node3D.new(); stage.name="ExactCozyHouseModel"; viewport.add_child(stage)
	_build_house(stage)
	var ground:=MeshInstance3D.new(); var plane:=PlaneMesh.new(); plane.size=Vector2(18.0,16.0)
	var ground_mat:=StandardMaterial3D.new(); ground_mat.albedo_color=Color("677460"); ground_mat.roughness=1.0
	plane.material=ground_mat; ground.mesh=plane; ground.position.y=-0.03; stage.add_child(ground)
	var sun:=DirectionalLight3D.new(); sun.rotation_degrees=Vector3(-44,-32,0); sun.light_energy=1.35; sun.shadow_enabled=true; viewport.add_child(sun)
	var fill:=DirectionalLight3D.new(); fill.rotation_degrees=Vector3(-20,150,0); fill.light_color=Color("c7d6e8"); fill.light_energy=0.42; viewport.add_child(fill)
	var camera:=Camera3D.new(); camera.position=Vector3(9.5,6.0,11.5); camera.fov=42.0; viewport.add_child(camera)
	camera.look_at(Vector3(0,2.4,0)); camera.current=true


func _build_house(parent:Node3D)->void:
	var specs:Array[Dictionary]=CozyHouse.wood_specification()
	var grouped:={"log":[],"plank":[],"roof":[],"block":[],"block_alt":[],"stone_roof":[],"iron":[],"ember":[]}
	for piece:Dictionary in specs:
		var kind := str(piece.get("kind","log"))
		if not grouped.has(kind): grouped[kind]=[]
		grouped[kind].append(CozyHouse.target_transform(piece))
	var wood:=_material(Color("8a5732"),0.9); var plank:=_material(Color("9a6034"),0.85); var roof:=_material(Color("6b4a32"),0.9)
	var stone:=_material(Color("8d8d86"),0.96); var stone_alt:=_material(Color("7f7f79"),0.96)
	var iron:=_material(Color("5a5f66"),0.55,0.35); var ember:=_material(Color("d2691e"),0.7,0.0,Color("ff9a3c"),1.6)
	for kind:String in ["log","plank","roof","block","block_alt","stone_roof","iron","ember"]:
		var material:StandardMaterial3D=wood
		if kind=="plank": material=plank
		elif kind=="roof": material=roof
		elif kind=="block": material=stone
		elif kind=="block_alt" or kind=="stone_roof": material=stone_alt
		elif kind=="iron": material=iron
		elif kind=="ember": material=ember
		var mesh:Mesh
		if kind=="log":
			var log:=CylinderMesh.new(); log.height=1.0; log.top_radius=0.5; log.bottom_radius=0.5; log.radial_segments=8; log.material=material; mesh=log
		else:
			var box:=BoxMesh.new(); box.size=Vector3.ONE; box.material=material; mesh=box
		var transforms:Array=grouped[kind]; var mm:=MultiMesh.new(); mm.transform_format=MultiMesh.TRANSFORM_3D; mm.mesh=mesh; mm.instance_count=transforms.size()
		for i in transforms.size(): mm.set_instance_transform(i,transforms[i])
		var batch:=MultiMeshInstance3D.new(); batch.name=kind.capitalize()+"Preview"; batch.multimesh=mm; parent.add_child(batch)


func _material(color:Color,roughness:float,metallic:float=0.0,emission:Color=Color.BLACK,energy:float=0.0)->StandardMaterial3D:
	var material:=StandardMaterial3D.new(); material.albedo_color=color; material.roughness=roughness; material.metallic=metallic
	if energy>0.0: material.emission_enabled=true; material.emission=emission; material.emission_energy_multiplier=energy
	return material
