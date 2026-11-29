extends Node3D
## Compact log hut: two draw batches, with physics generated from the same parts.

const BUILD_SECONDS := 5.0
const LOG_HP := 55.0
const COST := 15
const COLLAPSE_STEP_SECONDS := 0.055
var _pieces: Array[Dictionary] = []
var _hp: PackedFloat32Array
var _multimeshes: Dictionary = {}
var _piece_slots: Array[Dictionary] = []
var _body: StaticBody3D
var _shapes: Array[CollisionShape3D] = []
var _build_clock := 0.0
var _complete := false
var _collapse_queue: Array[int] = []
var _collapse_clock := 0.0
var _wood_material: StandardMaterial3D
var _plank_material: StandardMaterial3D
var _roof_material: StandardMaterial3D
var _stone_material: StandardMaterial3D
var _interior_material: StandardMaterial3D
var _upgraded := false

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
	# Low porch, a readable threshold and a protected entrance.
	for strip in 4:
		result.append({"kind":"plank","p":Vector3(-0.75+strip*0.5,0.08,-2.42),
			"s":Vector3(0.47,0.12,0.82),"collision":false})
	result.append({"kind":"plank","p":Vector3(0,0.10,-2.88),"s":Vector3(2.15,0.16,0.22),"collision":false})
	for side: float in [-1.0,1.0]:
		for leaf: float in [-1.0,1.0]:
			result.append({"kind":"plank","p":Vector3(side*2.43,1.35,leaf*1.11),
				"s":Vector3(0.13,1.10,0.45),"collision":false})
			for y in [0.99,1.72]:
				result.append({"kind":"plank","p":Vector3(side*2.53,y,leaf*1.11),
					"s":Vector3(0.055,0.08,0.40),"collision":false})
	# Slightly recessed inner wall makes the entrance read as a passage from afar.
	result.append({"kind":"interior","p":Vector3(0,1.24,1.78),
		"s":Vector3(2.28,2.36,0.08),"collision":false})
	for index in 4:
		result.append({"kind":"plank","p":Vector3(-0.78+float(index)*0.52,0.72,1.72),
			"s":Vector3(0.045,0.18,0.10),"collision":false})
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
	# Fascia follows the roof edge without loose hanging braces.
	for side: float in [-1.0,1.0]:
		result.append({"kind":"plank","p":Vector3(side*2.47,2.42,0),"s":Vector3(0.16,0.22,5.15),"collision":false})
	# Short stone chimney behind the ridge gives the hut a finished silhouette.
	for index in 3:
		result.append({"kind":"stone","p":Vector3(-1.38,3.64+float(index)*0.42,1.28),
			"s":Vector3(0.56,0.40,0.56),"collision":false})
	result.append({"kind":"stone","p":Vector3(-1.38,4.92,1.28),
		"s":Vector3(0.73,0.14,0.73),"collision":false})
	return result

## Каменная версия: стены-кладка (каждое бревно делится на два блока со швом
## вразбежку), крыша и пол остаются деревянными.
static func stone_specification() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for piece in specification():
		var kind := str(piece.get("kind","log"))
		if kind != "log":
			result.append(piece)
			continue
		var s: Vector3 = piece.s
		var axis := str(piece.get("axis","x"))
		var length := s.x if axis == "x" else s.z if axis == "z" else s.y
		if axis == "y" or length < 1.1:
			result.append({"kind":"log","axis":axis,"p":piece.p,"s":s})
			continue
		var course := int(round((float(piece.p.y) - 0.24) / 0.4))
		var t := 0.5 if course % 2 == 0 else 0.64
		var a := length * t - 0.02
		var b := length * (1.0 - t) - 0.02
		var dir := Vector3.RIGHT if axis == "x" else Vector3.BACK
		var centre: Vector3 = piece.p
		result.append({"kind":"log","axis":axis,"p":centre - dir * (length * 0.5 - a * 0.5),
			"s":Vector3(a,s.y,s.z) if axis == "x" else Vector3(s.x,s.y,a)})
		result.append({"kind":"log","axis":axis,"p":centre + dir * (length * 0.5 - b * 0.5),
			"s":Vector3(b,s.y,s.z) if axis == "x" else Vector3(s.x,s.y,b)})
	return result


func install(at: Transform3D) -> Dictionary:
	global_transform = at
	_pieces = specification(); _hp.resize(_pieces.size())
	_wood_material = _material(Color("8a5732"),0.9)
	_plank_material = _material(Color("a56b3e"),0.84)
	_roof_material = _material(Color("5c3b2c"),0.92)
	_stone_material = _material(Color("8d8a7e"),0.96)
	_interior_material = _material(Color("4f362b"),0.94)
	_create_multimesh("log",_log_mesh()); _create_multimesh("plank",_plank_mesh(_plank_material)); _create_multimesh("roof",_plank_mesh(_roof_material))
	_create_multimesh("stone",_plank_mesh(_stone_material)); _create_multimesh("interior",_plank_mesh(_interior_material))
	_body = StaticBody3D.new(); _body.collision_layer=1; _body.collision_mask=1
	_body.set_meta("construction_hut",true); _body.set_meta("construction_hut_owner",self); add_child(_body)
	add_to_group("player_wood_hut_destructible")
	add_to_group("player_build_upgradable")
	var counts := {"log":0,"plank":0,"roof":0,"stone":0,"interior":0}
	for i in _pieces.size():
		var piece:=_pieces[i]; var kind:=str(piece.get("kind","log")); var slot:=int(counts[kind]); counts[kind]=slot+1
		_piece_slots.append({"kind":kind,"slot":slot}); _hp[i]=LOG_HP
		var shape:=CollisionShape3D.new(); var box:=BoxShape3D.new(); box.size=piece.s
		shape.shape=box; shape.transform=_shape_transform(piece); shape.disabled=true
		_body.add_child(shape); _shapes.append(shape)
	for kind:String in counts:
		var mm := _multimeshes[kind] as MultiMesh
		mm.instance_count = int(counts[kind])
		for slot in mm.instance_count:
			var tone := 0.90 + float((slot*17+3)%9)*0.02 if kind in ["log","plank","roof"] else 1.0
			mm.set_instance_color(slot,Color(tone,tone*0.98,tone*0.95))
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
	var mm:=MultiMesh.new(); mm.transform_format=MultiMesh.TRANSFORM_3D; mm.use_colors=true; mm.mesh=mesh
	var visual:=MultiMeshInstance3D.new(); visual.name=kind.capitalize()+"Batch"; visual.multimesh=mm
	_multimeshes[kind]=mm; add_child(visual)

static func target_transform(piece:Dictionary)->Transform3D:
	if str(piece.get("kind","log")) in ["plank","roof","stone","interior"]:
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
	if not _complete:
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
	if _complete and not _collapse_queue.is_empty():
		_collapse_clock+=delta
		while _collapse_clock>=COLLAPSE_STEP_SECONDS and not _collapse_queue.is_empty():
			_collapse_clock-=COLLAPSE_STEP_SECONDS
			var index:int=_collapse_queue.pop_front()
			if _hp[index]>0.0:
				_hp[index]=0.0
				_break_piece(index,to_global(_pieces[index].p-Vector3(0.0,0.8,0.0)),2.8)
				_schedule_support_failure([index],false)
	if _complete and _collapse_queue.is_empty(): set_physics_process(false)

func apply_melee_hit(_collider:Node,point:Vector3,speed:float,_impulse:Vector3,weapon_id:String="sword")->Dictionary:
	if not _complete:return {"ok":false,"reason":"building"}
	if _upgraded:return {"ok":false,"reason":"stone"}
	var local:=to_local(point); var best:=-1; var distance:=INF
	for i in _pieces.size():
		if _hp[i]<=0.0:continue
		var d:float=local.distance_squared_to(_pieces[i].p)
		if d<distance:distance=d;best=i
	if best<0:return {"ok":false,"reason":"empty"}
	# Hand weapons can scar or eventually chop one log.  They are not siege charges:
	# a sword must never unzip the hut course by course like the old implementation.
	var multiplier:=1.55 if weapon_id=="axe" else 1.25 if weapon_id=="hatchet" else 0.55 if weapon_id=="sledge" else 0.28 if weapon_id=="mace" else 0.14
	var damage:=clampf(speed*5.0*multiplier,1.0,26.0); _hp[best]=maxf(0.0,_hp[best]-damage)
	if _hp[best]<=0.0:
		_break_piece(best,point,1.25)
		_schedule_support_failure([best])
	return {"ok":true,"damage":damage,"piece":best,"destroyed":_hp[best]<=0.0}

## Same event shape as castle_site.apply_explosion().  Cannonballs, catapult stones
## and powder barrels can therefore strike both structures through one contract.
func apply_explosion(event:Dictionary)->Dictionary:
	if not _complete:return {"ok":false,"reason":"building","detached":0}
	var world_point:Vector3=event.get("position",global_position)
	var local_point:=to_local(world_point)
	var radius:=maxf(0.35,float(event.get("radius",1.0)))
	var power:=maxf(0.0,float(event.get("power",0.0)))
	# Каменная кладка оружием не берётся и снарядом сносится целиком.
	if _upgraded and power >= 10.0:
		radius = maxf(radius,6.0)
		power = maxf(power,400.0)
	var direction:Vector3=event.get("direction",Vector3.UP)
	if direction.length_squared()<0.01:direction=Vector3.UP
	var direct:Array[int]=[]
	for i in _pieces.size():
		if _hp[i]<=0.0:continue
		var distance:=_distance_to_piece(i,local_point)
		if distance>radius:continue
		var falloff:=1.0-distance/maxf(radius,0.001)
		var damage:=power*(0.48+0.72*falloff)
		_hp[i]=maxf(0.0,_hp[i]-damage)
		if _hp[i]<=0.0:direct.append(i)
	for index:int in direct:
		_break_piece(index,world_point,clampf(power/55.0,1.8,8.0),direction)
	if not direct.is_empty():_schedule_support_failure(direct)
	return {"ok":not direct.is_empty(),"detached":direct.size(),"queued":_collapse_queue.size(),"event_id":str(event.get("event_id",""))}

func _distance_to_piece(index:int,point:Vector3)->float:
	var bounds:=_piece_bounds(index)
	var nearest:=Vector3(clampf(point.x,bounds.min.x,bounds.max.x),clampf(point.y,bounds.min.y,bounds.max.y),clampf(point.z,bounds.min.z,bounds.max.z))
	return point.distance_to(nearest)

func _piece_bounds(index:int)->Dictionary:
	var transform:=_target_transform(_pieces[index]); var basis:=transform.basis
	var extent:=Vector3(absf(basis.x.x)+absf(basis.y.x)+absf(basis.z.x),absf(basis.x.y)+absf(basis.y.y)+absf(basis.z.y),absf(basis.x.z)+absf(basis.y.z)+absf(basis.z.z))*0.5
	return {"min":transform.origin-extent,"max":transform.origin+extent}

func _pieces_touch(a:int,b:int,tolerance:float=0.16)->bool:
	var aa:=_piece_bounds(a);var bb:=_piece_bounds(b)
	return float(aa.min.x)<=float(bb.max.x)+tolerance and float(bb.min.x)<=float(aa.max.x)+tolerance and float(aa.min.y)<=float(bb.max.y)+tolerance and float(bb.min.y)<=float(aa.max.y)+tolerance and float(aa.min.z)<=float(bb.max.z)+tolerance and float(bb.min.z)<=float(aa.max.z)+tolerance

func _schedule_support_failure(lost:Array[int]=[],reset_clock:bool=true)->void:
	# Recompute connectivity from pieces that physically reach the ground.  Anything
	# cut off from that graph becomes delayed rigid debris, giving the same readable
	# hole-then-collapse rhythm as the castle rather than deleting the whole model.
	var supported:Dictionary={};var frontier:Array[int]=[]
	for i in _pieces.size():
		if _hp[i]<=0.0 or not bool(_pieces[i].get("collision",true)):continue
		var bounds:=_piece_bounds(i)
		if float(bounds.min.y)<=0.12:
			supported[i]=true;frontier.append(i)
	while not frontier.is_empty():
		var current:int=frontier.pop_front()
		for other in _pieces.size():
			if other==current or supported.has(other) or _hp[other]<=0.0 or not bool(_pieces[other].get("collision",true)):continue
			if _pieces_touch(current,other):supported[other]=true;frontier.append(other)
	for i in _pieces.size():
		if _hp[i]>0.0 and bool(_pieces[i].get("collision",true)) and not supported.has(i) and not _collapse_queue.has(i):_collapse_queue.append(i)
	# Timber courses can still be connected around a hole through the far corners.
	# Like the castle's vertical-shadow audit, a course immediately above a lost
	# support must nevertheless fall, then its loss propagates upward next tick.
	for broken:int in lost:
		var bb:=_piece_bounds(broken)
		for i in _pieces.size():
			if _hp[i]<=0.0 or not bool(_pieces[i].get("collision",true)) or _collapse_queue.has(i):continue
			var cb:=_piece_bounds(i)
			if float(cb.min.y)<float(bb.max.y)-0.12:continue
			var gap_x:=maxf(0.0,maxf(float(bb.min.x)-float(cb.max.x),float(cb.min.x)-float(bb.max.x)))
			var gap_z:=maxf(0.0,maxf(float(bb.min.z)-float(cb.max.z),float(cb.min.z)-float(bb.max.z)))
			if gap_x<=0.20 and gap_z<=0.20:_collapse_queue.append(i)
	if not _collapse_queue.is_empty():
		_collapse_queue.sort_custom(func(a:int,b:int)->bool:return float(_pieces[a].p.y)<float(_pieces[b].p.y))
		if reset_clock:_collapse_clock=0.0
		set_physics_process(true)

func _break_piece(index:int,world_point:Vector3,force:float=2.0,direction:Vector3=Vector3.ZERO)->void:
	_shapes[index].set_deferred("disabled",true)
	_set_piece_transform(index,Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*0.001),Vector3(0,-1000,0)))
	var piece:=_pieces[index]; var debris:=RigidBody3D.new(); debris.mass=4.0; debris.collision_layer=1; debris.collision_mask=1
	var box:=BoxShape3D.new(); box.size=piece.s
	var collision:=CollisionShape3D.new(); collision.shape=box; debris.add_child(collision)
	var mesh_instance:=MeshInstance3D.new(); var kind:=str(piece.get("kind","log"))
	if kind=="log": mesh_instance.mesh=_log_mesh()
	elif kind=="roof": mesh_instance.mesh=_plank_mesh(_roof_material)
	elif kind=="stone": mesh_instance.mesh=_plank_mesh(_stone_material)
	elif kind=="interior": mesh_instance.mesh=_plank_mesh(_interior_material)
	else: mesh_instance.mesh=_plank_mesh(_plank_material)
	mesh_instance.transform=Transform3D(_target_transform(piece).basis,Vector3.ZERO); debris.add_child(mesh_instance)
	get_parent().add_child(debris); debris.global_transform=Transform3D(Basis.from_euler(piece.get("r",Vector3.ZERO)),to_global(piece.p))
	var away:=debris.global_position-world_point
	if away.length_squared()<0.01:away=direction
	if away.length_squared()<0.01:away=Vector3.UP
	debris.apply_central_impulse(away.normalized()*force+Vector3.UP*(0.7+force*0.35))
	debris.apply_torque_impulse(Vector3(randf_range(-1.0,1.0),randf_range(-1.0,1.0),randf_range(-1.0,1.0))*force*0.55)
	get_tree().create_timer(12.0).timeout.connect(debris.queue_free)

# --- апгрейд в камень ----------------------------------------------------

func upgrade_cost() -> int: return COST

func is_upgraded() -> bool: return _upgraded

func upgrade_to(tier: String) -> bool:
	if _upgraded or not _complete or tier != "stone": return false
	_upgraded = true
	_apply_stone()
	_build_clock = 0.0; _complete = false
	for shape in _shapes: shape.set_deferred("disabled",true)
	set_physics_process(true)
	return true

## Кладка вместо брёвен: стены собираются из блоков, крыша и пол — дерево.
func _apply_stone() -> void:
	for child: Node in get_children():
		if child is MultiMeshInstance3D: child.queue_free()
	for shape in _shapes: shape.queue_free()
	_shapes.clear(); _piece_slots.clear(); _multimeshes.clear(); _hp.clear()
	_pieces = stone_specification(); _hp.resize(_pieces.size())
	var materials := {"log":_material(Color("8d8d86"),0.96),
		"plank":_material(Color("9a6034"),0.86),"roof":_material(Color("6b4a32"),0.9),
		"stone":_stone_material,"interior":_interior_material}
	var counts := {"log":0,"plank":0,"roof":0,"stone":0,"interior":0}
	for i in _pieces.size():
		var piece := _pieces[i]; var kind := str(piece.get("kind","log"))
		_piece_slots.append({"kind":kind,"slot":counts[kind]}); counts[kind] = int(counts[kind]) + 1
		_hp[i] = LOG_HP * 2.5
		var shape := CollisionShape3D.new(); var box := BoxShape3D.new(); box.size = piece.s
		shape.shape = box; shape.transform = _shape_transform(piece); shape.disabled = true
		_body.add_child(shape); _shapes.append(shape)
	for kind: String in counts:
		var multimesh := MultiMesh.new(); multimesh.transform_format = MultiMesh.TRANSFORM_3D; multimesh.use_colors = true
		multimesh.mesh = _block_mesh(materials[kind]); multimesh.instance_count = int(counts[kind])
		_multimeshes[kind] = multimesh
		var visual := MultiMeshInstance3D.new(); visual.name = kind.capitalize() + "Batch"; visual.multimesh = multimesh; add_child(visual)
	for i in _pieces.size(): _set_piece_transform(i,_start_transform(i,_pieces[i]))

func _block_mesh(material: Material) -> BoxMesh:
	var mesh := BoxMesh.new(); mesh.size = Vector3.ONE; mesh.material = material; return mesh


func snapshot()->Dictionary:
	var alive:=0
	for value in _hp:
		if value>0.0:alive+=1
	return {"complete":_complete,"build_clock":_build_clock,"pieces":_pieces.size(),"alive":alive,"draw_batches":_multimeshes.size()}
