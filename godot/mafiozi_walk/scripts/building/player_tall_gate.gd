extends Node3D
## Высокие врата: створки в высоту стены, дерево или камень, открываются по E,
## прилипают к заборам, стенам и другим постройкам.

const BUILD_SECONDS := 3.6
const MAX_HP := 300.0
const COST := 24
const WIDTH := 3.4
const HEIGHT := 5.2
const OPEN_ANGLE := 1.62

var _pieces: Array[Dictionary] = []
var _hp: PackedFloat32Array
var _multimeshes: Dictionary = {}
var _piece_slots: Array[Dictionary] = []
var _body: StaticBody3D
var _shapes: Array[CollisionShape3D] = []
var _base: Array[Transform3D] = []
var _leaf_side: Array[float] = []
var _build_clock := 0.0
var _complete := false
var _integrity := MAX_HP
var _destroyed := false
var _upgraded := false
var _open := false
var _swing := 0.0


static func specification() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	# Столбы по краям.
	for side: float in [-1.0,1.0]:
		result.append({"kind":"post","axis":"y","p":Vector3(side * 1.62,2.6,0.0),"s":Vector3(0.44,5.2,0.44)})
		result.append({"kind":"tip","p":Vector3(side * 1.62,5.4,0.0),"s":Vector3(0.46,0.5,0.46)})
	result.append({"kind":"rail","p":Vector3(0.0,4.9,0.0),"s":Vector3(3.5,0.32,0.46)})
	# Двери: створки как у замковых — доски, пояса, раскос и ручки.
	for side: float in [-1.0,1.0]:
		for index in 3:
			result.append({"kind":"plank","p":Vector3(side * (0.26 + float(index) * 0.47),2.3,0.0),"s":Vector3(0.44,4.6,0.2)})
		result.append({"kind":"rail","p":Vector3(side * 0.72,0.75,0.12),"s":Vector3(1.4,0.24,0.14)})
		result.append({"kind":"rail","p":Vector3(side * 0.72,3.85,0.12),"s":Vector3(1.4,0.24,0.14)})
		result.append({"kind":"rail","p":Vector3(side * 0.72,2.3,0.16),"r":Vector3(0.0,0.0,side * 1.0),"s":Vector3(1.75,0.2,0.1)})
		# Ручка-кольцо: два бруска крест-накрест.
		result.append({"kind":"rail","p":Vector3(side * 0.12,2.3,0.16),"s":Vector3(0.1,0.5,0.1)})
		result.append({"kind":"rail","p":Vector3(side * 0.12,2.3,0.16),"r":Vector3(0.0,0.0,1.57),"s":Vector3(0.1,0.5,0.1)})
	return result


static func stone_specification() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for side: float in [-1.0,1.0]:
		result.append({"kind":"block","p":Vector3(side * 1.62,2.6,0.0),"s":Vector3(0.56,5.2,0.56)})
		result.append({"kind":"block","p":Vector3(side * 1.62,5.28,0.0),"s":Vector3(0.68,0.24,0.68)})
	result.append({"kind":"block","p":Vector3(0.0,4.98,0.0),"s":Vector3(3.3,0.34,0.5)})
	# Створки — деревянные, как у замковых, даже у каменных врат.
	for side: float in [-1.0,1.0]:
		for index in 3:
			result.append({"kind":"plank","p":Vector3(side * (0.26 + float(index) * 0.47),2.3,0.0),"s":Vector3(0.44,4.5,0.2)})
		result.append({"kind":"rail","p":Vector3(side * 0.72,2.3,0.16),"r":Vector3(0.0,0.0,side * 1.0),"s":Vector3(1.7,0.2,0.1)})
	return result


static func ghost_specification() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for piece in specification():
		result.append({"p":piece.p,"s":piece.s,"r":piece.get("r",Vector3.ZERO)})
	return result


static func footprint() -> Vector3:
	return Vector3(WIDTH + 0.4,6.0,0.7)


static func target_transform(piece: Dictionary) -> Transform3D:
	return Transform3D(Basis.from_euler(piece.get("r",Vector3.ZERO)).scaled_local(piece.s),piece.p)


func install(at: Transform3D) -> Dictionary:
	global_transform = at
	_body = StaticBody3D.new(); _body.collision_layer = 1; _body.collision_mask = 1
	_body.set_meta("construction_hut",true); _body.set_meta("construction_hut_owner",self); add_child(_body)
	add_to_group("player_wood_hut_destructible")
	add_to_group("player_build_snap")
	add_to_group("player_build_upgradable")
	add_to_group("player_tall_gate")
	set_meta("snap_width",WIDTH)
	_rebuild(specification(),false)
	set_physics_process(true)
	return {"ok":true,"pieces":_pieces.size(),"build_seconds":BUILD_SECONDS}


func _rebuild(specs: Array, stone: bool) -> void:
	for child: Node in get_children():
		if child is MultiMeshInstance3D: child.queue_free()
	for shape in _shapes: shape.queue_free()
	_shapes.clear(); _piece_slots.clear(); _hp.clear(); _multimeshes.clear()
	_base.clear(); _leaf_side.clear()
	_pieces.clear(); for piece: Dictionary in specs: _pieces.append(piece)
	_hp.resize(_pieces.size())
	var materials := {"post":Color("7d4d2b"), "tip":Color("b0764a"), "rail":Color("5f3a20"),
		"plank":Color("9a6034"), "block":Color("8d8d86")}
	var counts := {}
	for i in _pieces.size():
		var piece := _pieces[i]; var kind := str(piece.get("kind","plank")); var slot := int(counts.get(kind,0)); counts[kind] = slot + 1
		_hp[i] = 40.0; _piece_slots.append({"kind":kind,"slot":slot})
		_base.append(target_transform(piece)); _leaf_side.append(_side_of(piece))
		var shape := CollisionShape3D.new(); var box := BoxShape3D.new(); box.size = piece.s
		shape.shape = box; shape.transform = Transform3D(Basis.from_euler(piece.get("r",Vector3.ZERO)),piece.p)
		shape.disabled = true; _body.add_child(shape); _shapes.append(shape)
	for kind: String in counts:
		var multimesh := MultiMesh.new(); multimesh.transform_format = MultiMesh.TRANSFORM_3D
		multimesh.instance_count = int(counts[kind])
		var mesh: Mesh
		if kind == "post" or kind == "tip":
			var cylinder := CylinderMesh.new(); cylinder.height = 1.0
			cylinder.top_radius = 0.0 if kind == "tip" else 0.5; cylinder.bottom_radius = 0.5
			cylinder.radial_segments = 10; mesh = cylinder
		else:
			mesh = BoxMesh.new()
		var material := StandardMaterial3D.new(); material.albedo_color = materials.get(kind,Color("8d8d86")); material.roughness = 0.92
		mesh.material = material
		multimesh.mesh = mesh; _multimeshes[kind] = multimesh
		var visual := MultiMeshInstance3D.new(); visual.name = kind.capitalize() + "Batch"; visual.multimesh = multimesh; add_child(visual)
	for i in _pieces.size(): _set_piece_transform(i,_start_transform(i,_pieces[i]))


func _side_of(piece: Dictionary) -> float:
	if str(piece.get("kind","")) == "post": return 0.0
	return -1.0 if float(piece.p.x) < -0.02 else 1.0


func _start_transform(index: int, piece: Dictionary) -> Transform3D:
	var target := _base[index]
	target.origin += Vector3(0.0,-HEIGHT - 1.0 - float(index % 5) * 0.4,0.0)
	return target


func _set_piece_transform(index: int, value: Transform3D) -> void:
	var mapping: Dictionary = _piece_slots[index]
	(_multimeshes[str(mapping.kind)] as MultiMesh).set_instance_transform(int(mapping.slot),value)


func _physics_process(delta: float) -> void:
	if _complete: return
	_build_clock = minf(BUILD_SECONDS,_build_clock + delta)
	for i in _pieces.size():
		var delay := float(i) / maxf(1.0,float(_pieces.size())) * 1.6
		var t := clampf((_build_clock - delay) / 1.4,0.0,1.0); t = t * t * (3.0 - 2.0 * t)
		_set_piece_transform(i,_start_transform(i,_pieces[i]).interpolate_with(_base[i],t))
	if _build_clock >= BUILD_SECONDS:
		_complete = true
		for i in _pieces.size(): _set_piece_transform(i,_base[i])
		for shape in _shapes: shape.set_deferred("disabled",false)
		set_physics_process(false)


func _process(delta: float) -> void:
	if not _complete or _destroyed: return
	var target := OPEN_ANGLE if _open else 0.0
	if is_equal_approx(_swing,target): return
	_swing = move_toward(_swing,target,delta * 2.6)
	_apply_swing()


func _apply_swing() -> void:
	for i in _pieces.size():
		if i >= _base.size(): continue
		var side := _leaf_side[i]
		if side == 0.0: continue
		var pivot := Vector3(1.55 * side,0.0,0.0)
		var rotation := Basis(Vector3.UP,-_swing * side)
		var transform := _base[i]
		transform.origin = pivot + rotation * (transform.origin - pivot)
		transform.basis = rotation * transform.basis
		_set_piece_transform(i,transform)


func action() -> Dictionary:
	if not _complete or _destroyed: return {}
	return {"owner":"tall_gate","key":"E","label":"Открыть" if not _open else "Закрыть","world":global_position + Vector3.UP * 2.4}


func toggle() -> bool:
	if not _complete or _destroyed: return false
	_open = not _open
	set_process(true)
	return true


func upgrade_cost() -> int: return COST
func is_upgraded() -> bool: return _upgraded


func upgrade_to(tier: String) -> bool:
	if _upgraded or _destroyed or tier != "stone": return false
	_upgraded = true
	_open = false; _swing = 0.0
	_rebuild(stone_specification(),true)
	_integrity = MAX_HP
	_build_clock = 0.0; _complete = false
	for shape in _shapes: shape.set_deferred("disabled",true)
	set_physics_process(true)
	return true


func apply_melee_hit(_collider: Node, _point: Vector3, _speed: float, _impulse: Vector3, _weapon_id: String = "sword") -> Dictionary:
	if not _complete or _destroyed: return {"ok":false,"reason":"building"}
	if _upgraded: return {"ok":false,"reason":"stone"}
	var damage := 2.0
	_integrity = maxf(0.0,_integrity - damage)
	if _integrity <= 0.0: _collapse(_point)
	return {"ok":true,"damage":damage,"hp":_integrity,"destroyed":_destroyed}


func apply_explosion(event: Dictionary) -> Dictionary:
	if not _complete or _destroyed: return {"ok":false,"reason":"building","detached":0}
	var point: Vector3 = event.get("position",global_position)
	var power := maxf(0.0,float(event.get("power",0.0)))
	if power < 12.0 and not _upgraded and _integrity > power * 4.0:
		_integrity = maxf(0.0,_integrity - power * 4.0)
		return {"ok":true,"detached":0,"hp":_integrity}
	_collapse(point)
	return {"ok":true,"detached":_pieces.size(),"queued":0,"event_id":str(event.get("event_id",""))}


func _collapse(point: Vector3) -> void:
	if _destroyed: return
	_destroyed = true
	for i in _pieces.size():
		_hp[i] = 0.0
		if i < _shapes.size() and is_instance_valid(_shapes[i]): _shapes[i].set_deferred("disabled",true)
		_set_piece_transform(i,Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 0.001),Vector3(0,-1000,0)))
		var piece := _pieces[i]
		var debris := RigidBody3D.new(); debris.mass = 4.0; debris.collision_layer = 1; debris.collision_mask = 1
		var box := BoxShape3D.new(); box.size = piece.s
		var collision := CollisionShape3D.new(); collision.shape = box; debris.add_child(collision)
		var mesh_instance := MeshInstance3D.new(); mesh_instance.mesh = (_multimeshes[str(piece.get("kind","plank"))] as MultiMesh).mesh
		mesh_instance.transform = Transform3D(target_transform(piece).basis,Vector3.ZERO); debris.add_child(mesh_instance)
		get_parent().add_child(debris); debris.global_transform = Transform3D(Basis.IDENTITY,to_global(piece.p))
		var away := debris.global_position - point
		if away.length_squared() < 0.01: away = Vector3.UP
		debris.apply_central_impulse(away.normalized() * 3.0 + Vector3.UP * 2.0)
		get_tree().create_timer(10.0).timeout.connect(debris.queue_free)
	set_physics_process(false)


func snapshot() -> Dictionary:
	return {"complete":_complete,"pieces":_pieces.size(),"hp":_integrity,"destroyed":_destroyed,
		"upgraded":_upgraded,"open":_open,"draw_batches":_multimeshes.size()}
