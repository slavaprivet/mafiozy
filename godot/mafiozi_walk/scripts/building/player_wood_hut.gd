extends Node3D
## Runtime-built, bounded wooden hut. One MultiMesh draw call; one static body owns
## all per-log shapes, so future huts do not multiply visible draw calls by log count.

const BUILD_SECONDS := 5.0
const LOG_HP := 55.0
var _pieces: Array[Dictionary] = []
var _hp: PackedFloat32Array
var _visual: MultiMeshInstance3D
var _multimesh: MultiMesh
var _body: StaticBody3D
var _shapes: Array[CollisionShape3D] = []
var _build_clock := 0.0
var _complete := false
var _wood_material: StandardMaterial3D

static func specification() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	# Front with a centred 1.2 m door; rear is solid.
	for course in range(6):
		var y := 0.25 + course * 0.43
		if course < 5:
			result.append({"p":Vector3(-1.55,y,-2.0),"s":Vector3(1.7,0.34,0.34)})
			result.append({"p":Vector3(1.55,y,-2.0),"s":Vector3(1.7,0.34,0.34)})
		else:
			result.append({"p":Vector3(0.0,y,-2.0),"s":Vector3(4.8,0.34,0.34)})
		result.append({"p":Vector3(0.0,y,2.0),"s":Vector3(4.8,0.34,0.34)})
	# Side walls. Right wall has a visible window opening in the middle courses.
	for course in range(6):
		var y := 0.25 + course * 0.43
		result.append({"p":Vector3(-2.4,y,0.0),"s":Vector3(0.34,0.34,4.0)})
		if course in [2,3]:
			result.append({"p":Vector3(2.4,y,-1.45),"s":Vector3(0.34,0.34,1.1)})
			result.append({"p":Vector3(2.4,y,1.45),"s":Vector3(0.34,0.34,1.1)})
		else:
			result.append({"p":Vector3(2.4,y,0.0),"s":Vector3(0.34,0.34,4.0)})
	# Door/window lintels and a compact pitched roof made from broad timber panels.
	result.append({"p":Vector3(0.0,2.2,-2.02),"s":Vector3(1.55,0.28,0.42)})
	result.append({"p":Vector3(2.42,1.9,0.0),"s":Vector3(0.42,0.28,1.45)})
	result.append({"p":Vector3(-1.25,3.0,0.0),"s":Vector3(2.75,0.22,4.65),"r":Vector3(0.0,0.0,-0.27)})
	result.append({"p":Vector3(1.25,3.0,0.0),"s":Vector3(2.75,0.22,4.65),"r":Vector3(0.0,0.0,0.27)})
	return result

func install(at: Transform3D) -> Dictionary:
	global_transform = at
	_pieces = specification()
	_hp.resize(_pieces.size())
	_wood_material = StandardMaterial3D.new()
	_wood_material.albedo_color = Color("85502f")
	_wood_material.roughness = 0.82
	var mesh := BoxMesh.new(); mesh.size = Vector3.ONE; mesh.material = _wood_material
	_multimesh = MultiMesh.new(); _multimesh.transform_format = MultiMesh.TRANSFORM_3D
	_multimesh.instance_count = _pieces.size(); _multimesh.mesh = mesh
	_visual = MultiMeshInstance3D.new(); _visual.multimesh = _multimesh; add_child(_visual)
	_body = StaticBody3D.new(); _body.collision_layer = 1; _body.collision_mask = 1
	_body.set_meta("construction_hut", true); add_child(_body)
	for i in _pieces.size():
		_hp[i] = LOG_HP
		var piece := _pieces[i]
		var shape := CollisionShape3D.new(); var box := BoxShape3D.new(); box.size = piece.s
		shape.shape = box; shape.transform = _shape_transform(piece); shape.disabled = true
		_body.add_child(shape); _shapes.append(shape)
		_multimesh.set_instance_transform(i, _start_transform(i, piece))
	set_physics_process(true)
	return {"ok":true,"pieces":_pieces.size(),"build_seconds":BUILD_SECONDS}

func _target_transform(piece: Dictionary) -> Transform3D:
	var basis := Basis.from_euler(piece.get("r",Vector3.ZERO)).scaled(piece.s)
	return Transform3D(basis, piece.p)

func _shape_transform(piece: Dictionary) -> Transform3D:
	return Transform3D(Basis.from_euler(piece.get("r",Vector3.ZERO)), piece.p)

func _start_transform(i: int, piece: Dictionary) -> Transform3D:
	var target := _target_transform(piece)
	var angle := float(i) * 2.39996
	target.origin += Vector3(cos(angle)*5.5, 2.2 + float(i%5)*0.48, sin(angle)*5.5)
	target.basis = target.basis.rotated(Vector3.UP, angle*0.55)
	return target

func _physics_process(delta: float) -> void:
	if _complete: return
	_build_clock = minf(BUILD_SECONDS, _build_clock + delta)
	for i in _pieces.size():
		var delay := float(i) / maxf(1.0,float(_pieces.size())) * 2.2
		var t := clampf((_build_clock-delay)/2.8,0.0,1.0)
		t = t*t*(3.0-2.0*t)
		_multimesh.set_instance_transform(i,_start_transform(i,_pieces[i]).interpolate_with(_target_transform(_pieces[i]),t))
	if _build_clock >= BUILD_SECONDS:
		_complete = true
		for shape in _shapes: shape.set_deferred("disabled",false)
		set_physics_process(false)

func apply_melee_hit(_collider: Node, point: Vector3, speed: float, _impulse: Vector3, weapon_id: String = "sword") -> Dictionary:
	if not _complete: return {"ok":false,"reason":"building"}
	var local := to_local(point); var best := -1; var distance := INF
	for i in _pieces.size():
		if _hp[i] <= 0.0: continue
		var d: float = local.distance_squared_to(_pieces[i].p)
		if d < distance: distance=d; best=i
	if best < 0: return {"ok":false,"reason":"empty"}
	var multiplier := 1.8 if weapon_id in ["axe","hatchet"] else 1.0
	var damage := clampf(speed*5.0*multiplier,6.0,42.0)
	_hp[best] = maxf(0.0,_hp[best]-damage)
	if _hp[best] <= 0.0: _break_piece(best,point)
	return {"ok":true,"damage":damage,"piece":best,"destroyed":_hp[best]<=0.0}

func _break_piece(index: int, world_point: Vector3) -> void:
	_shapes[index].set_deferred("disabled",true)
	_multimesh.set_instance_transform(index,Transform3D(Basis.IDENTITY.scaled(Vector3(0.001,0.001,0.001)),Vector3(0,-1000,0)))
	var debris := RigidBody3D.new(); debris.mass=4.0; debris.collision_layer=1; debris.collision_mask=1
	var box := BoxShape3D.new(); box.size=_pieces[index].s
	var collision := CollisionShape3D.new(); collision.shape=box; debris.add_child(collision)
	var mesh := MeshInstance3D.new(); var cube:=BoxMesh.new(); cube.size=_pieces[index].s; cube.material=_wood_material; mesh.mesh=cube; debris.add_child(mesh)
	get_parent().add_child(debris); debris.global_transform=Transform3D(Basis.from_euler(_pieces[index].get("r",Vector3.ZERO)),to_global(_pieces[index].p))
	debris.apply_central_impulse((debris.global_position-world_point).normalized()*2.0+Vector3.UP*1.4)
	get_tree().create_timer(5.0).timeout.connect(debris.queue_free)

func snapshot() -> Dictionary:
	var alive:=0
	for value in _hp:
		if value>0.0: alive+=1
	return {"complete":_complete,"build_clock":_build_clock,"pieces":_pieces.size(),"alive":alive}
