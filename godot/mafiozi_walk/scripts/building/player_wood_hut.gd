extends Node3D
## Compact log hut: two draw batches, with physics generated from the same parts.

const BUILD_SECONDS := 5.0
const LOG_HP := 55.0
var _pieces: Array[Dictionary] = []
var _hp: PackedFloat32Array
var _multimeshes: Dictionary = {}
var _piece_slots: Array[Dictionary] = []
var _body: StaticBody3D
var _shapes: Array[CollisionShape3D] = []
var _build_clock := 0.0
var _complete := false
var _wood_material: StandardMaterial3D
var _plank_material: StandardMaterial3D
var _roof_material: StandardMaterial3D

static func specification() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var log_d := 0.46
	# Seven tightly overlapping courses. The front has a real doorway.
	for course in range(7):
		var y := 0.24 + course * 0.4
		if course < 5:
			result.append({"kind":"log","axis":"x","p":Vector3(-1.65,y,-2.0),"s":Vector3(1.5,log_d,log_d)})
			result.append({"kind":"log","axis":"x","p":Vector3(1.65,y,-2.0),"s":Vector3(1.5,log_d,log_d)})
		else:
			result.append({"kind":"log","axis":"x","p":Vector3(0.0,y,-2.0),"s":Vector3(5.15,log_d,log_d)})
		result.append({"kind":"log","axis":"x","p":Vector3(0.0,y,2.0),"s":Vector3(5.15,log_d,log_d)})
	# Both side walls retain compact true window holes in their middle courses.
	for side in [-1.0,1.0]:
		for course in range(7):
			var y := 0.24 + course * 0.4
			if course in [2,3]:
				result.append({"kind":"log","axis":"z","p":Vector3(side*2.4,y,-1.45),"s":Vector3(log_d,log_d,1.18)})
				result.append({"kind":"log","axis":"z","p":Vector3(side*2.4,y,1.45),"s":Vector3(log_d,log_d,1.18)})
			else:
				result.append({"kind":"log","axis":"z","p":Vector3(side*2.4,y,0.0),"s":Vector3(log_d,log_d,4.35)})
	# Door frame and two complete window frames.
	for x in [-0.94,0.94]:
		result.append({"kind":"log","axis":"y","p":Vector3(x,1.12,-2.06),"s":Vector3(0.25,2.28,0.25)})
	result.append({"kind":"log","axis":"x","p":Vector3(0.0,2.27,-2.06),"s":Vector3(2.2,0.27,0.27)})
	for side in [-1.0,1.0]:
		for z in [-0.82,0.82]:
			result.append({"kind":"plank","p":Vector3(side*2.43,1.35,z),"s":Vector3(0.16,1.12,0.16)})
		for y in [0.8,1.9]:
			result.append({"kind":"plank","p":Vector3(side*2.43,y,0.0),"s":Vector3(0.16,0.16,1.8)})
	# Floor planks keep the interior from reading as an empty shell.
	for strip in range(6):
		result.append({"kind":"plank","p":Vector3(-2.0+strip*0.8,0.035,0.18),"s":Vector3(0.72,0.05,3.25),"collision":false})
	# Filled log gables make the silhouette read as a house, not an open frame.
	for z in [-2.0,2.0]:
		result.append({"kind":"log","axis":"x","p":Vector3(0.0,2.97,z),"s":Vector3(3.55,0.4,0.4)})
		result.append({"kind":"log","axis":"x","p":Vector3(0.0,3.34,z),"s":Vector3(1.85,0.38,0.38)})
	# Individually readable, darker roof boards with a steep pitch and overhang.
	for side in [-1.0,1.0]:
		for strip in range(10):
			var z := -2.35 + strip * 0.52
			result.append({"kind":"roof","p":Vector3(side*1.25,3.13,z),"s":Vector3(2.95,0.18,0.5),"r":Vector3(0.0,0.0,-side*0.45)})
	result.append({"kind":"log","axis":"z","p":Vector3(0.0,3.78,0.0),"s":Vector3(0.3,0.3,5.15)})
	return result

func install(at: Transform3D) -> Dictionary:
	global_transform = at
	_pieces = specification(); _hp.resize(_pieces.size())
	_wood_material = _material(Color("8a5732"),0.9)
	_plank_material = _material(Color("a56b3e"),0.84)
	_roof_material = _material(Color("5c3b2c"),0.92)
	_create_multimesh("log",_log_mesh()); _create_multimesh("plank",_plank_mesh(_plank_material)); _create_multimesh("roof",_plank_mesh(_roof_material))
	_body = StaticBody3D.new(); _body.collision_layer=1; _body.collision_mask=1
	_body.set_meta("construction_hut",true); add_child(_body)
	var counts := {"log":0,"plank":0,"roof":0}
	for i in _pieces.size():
		var piece:=_pieces[i]; var kind:=str(piece.get("kind","log")); var slot:=int(counts[kind]); counts[kind]=slot+1
		_piece_slots.append({"kind":kind,"slot":slot}); _hp[i]=LOG_HP
		var shape:=CollisionShape3D.new(); var box:=BoxShape3D.new(); box.size=piece.s
		shape.shape=box; shape.transform=_shape_transform(piece); shape.disabled=true
		_body.add_child(shape); _shapes.append(shape)
	for kind:String in ["log","plank","roof"]: (_multimeshes[kind] as MultiMesh).instance_count=int(counts[kind])
	for i in _pieces.size(): _set_piece_transform(i,_start_transform(i,_pieces[i]))
	set_physics_process(true)
	return {"ok":true,"pieces":_pieces.size(),"build_seconds":BUILD_SECONDS}

func _material(color:Color,roughness:float)->StandardMaterial3D:
	var material:=StandardMaterial3D.new(); material.albedo_color=color; material.roughness=roughness; return material

func _log_mesh()->CylinderMesh:
	var mesh:=CylinderMesh.new(); mesh.height=1.0; mesh.top_radius=0.5; mesh.bottom_radius=0.5
	mesh.radial_segments=10; mesh.rings=1; mesh.material=_wood_material; return mesh

func _plank_mesh(material:Material)->BoxMesh:
	var mesh:=BoxMesh.new(); mesh.size=Vector3.ONE; mesh.material=material; return mesh

func _create_multimesh(kind:String,mesh:Mesh)->void:
	var mm:=MultiMesh.new(); mm.transform_format=MultiMesh.TRANSFORM_3D; mm.mesh=mesh
	var visual:=MultiMeshInstance3D.new(); visual.name=kind.capitalize()+"Batch"; visual.multimesh=mm
	_multimeshes[kind]=mm; add_child(visual)

static func target_transform(piece:Dictionary)->Transform3D:
	if str(piece.get("kind","log")) in ["plank","roof"]:
		return Transform3D(Basis.from_euler(piece.get("r",Vector3.ZERO)).scaled_local(piece.s),piece.p)
	var axis:=str(piece.get("axis","x")); var rotation:=Vector3.ZERO; var scale:Vector3=piece.s
	if axis=="x": rotation.z=PI*0.5; scale=Vector3(piece.s.y,piece.s.x,piece.s.z)
	elif axis=="z": rotation.x=PI*0.5; scale=Vector3(piece.s.x,piece.s.z,piece.s.y)
	return Transform3D(Basis.from_euler(rotation).scaled_local(scale),piece.p)

func _target_transform(piece:Dictionary)->Transform3D:
	return target_transform(piece)

func _shape_transform(piece:Dictionary)->Transform3D:
	return Transform3D(Basis.from_euler(piece.get("r",Vector3.ZERO)),piece.p)

func _start_transform(i:int,piece:Dictionary)->Transform3D:
	var target:=_target_transform(piece); var angle:=float(i)*2.39996
	target.origin+=Vector3(cos(angle)*5.5,2.2+float(i%5)*0.48,sin(angle)*5.5)
	target.basis=target.basis.rotated(Vector3.UP,angle*0.55); return target

func _set_piece_transform(index:int,value:Transform3D)->void:
	var mapping:Dictionary=_piece_slots[index]
	(_multimeshes[str(mapping.kind)] as MultiMesh).set_instance_transform(int(mapping.slot),value)

func _physics_process(delta:float)->void:
	if _complete:return
	_build_clock=minf(BUILD_SECONDS,_build_clock+delta)
	for i in _pieces.size():
		var delay:=float(i)/maxf(1.0,float(_pieces.size()))*2.2
		var t:=clampf((_build_clock-delay)/2.8,0.0,1.0); t=t*t*(3.0-2.0*t)
		_set_piece_transform(i,_start_transform(i,_pieces[i]).interpolate_with(_target_transform(_pieces[i]),t))
	if _build_clock>=BUILD_SECONDS:
		_complete=true
		for i in _pieces.size(): _set_piece_transform(i,_target_transform(_pieces[i]))
		for i in _shapes.size():
			if bool(_pieces[i].get("collision",true)): _shapes[i].set_deferred("disabled",false)
		set_physics_process(false)

func apply_melee_hit(_collider:Node,point:Vector3,speed:float,_impulse:Vector3,weapon_id:String="sword")->Dictionary:
	if not _complete:return {"ok":false,"reason":"building"}
	var local:=to_local(point); var best:=-1; var distance:=INF
	for i in _pieces.size():
		if _hp[i]<=0.0:continue
		var d:float=local.distance_squared_to(_pieces[i].p)
		if d<distance:distance=d;best=i
	if best<0:return {"ok":false,"reason":"empty"}
	var multiplier:=1.8 if weapon_id in ["axe","hatchet"] else 1.0
	var damage:=clampf(speed*5.0*multiplier,6.0,42.0); _hp[best]=maxf(0.0,_hp[best]-damage)
	if _hp[best]<=0.0:_break_piece(best,point)
	return {"ok":true,"damage":damage,"piece":best,"destroyed":_hp[best]<=0.0}

func _break_piece(index:int,world_point:Vector3)->void:
	_shapes[index].set_deferred("disabled",true)
	_set_piece_transform(index,Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*0.001),Vector3(0,-1000,0)))
	var piece:=_pieces[index]; var debris:=RigidBody3D.new(); debris.mass=4.0; debris.collision_layer=1; debris.collision_mask=1
	var box:=BoxShape3D.new(); box.size=piece.s
	var collision:=CollisionShape3D.new(); collision.shape=box; debris.add_child(collision)
	var mesh_instance:=MeshInstance3D.new(); var kind:=str(piece.get("kind","log"))
	if kind=="log": mesh_instance.mesh=_log_mesh()
	elif kind=="roof": mesh_instance.mesh=_plank_mesh(_roof_material)
	else: mesh_instance.mesh=_plank_mesh(_plank_material)
	mesh_instance.transform=Transform3D(_target_transform(piece).basis,Vector3.ZERO); debris.add_child(mesh_instance)
	get_parent().add_child(debris); debris.global_transform=Transform3D(Basis.from_euler(piece.get("r",Vector3.ZERO)),to_global(piece.p))
	debris.apply_central_impulse((debris.global_position-world_point).normalized()*2.0+Vector3.UP*1.4)
	get_tree().create_timer(5.0).timeout.connect(debris.queue_free)

func snapshot()->Dictionary:
	var alive:=0
	for value in _hp:
		if value>0.0:alive+=1
	return {"complete":_complete,"build_clock":_build_clock,"pieces":_pieces.size(),"alive":alive,"draw_batches":_multimeshes.size()}
