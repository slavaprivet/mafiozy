extends Node3D
## Высокая стена: секция палисада втрое выше забора и втрое дороже.
##
## Дерево — толстые брёвна с заострёнными верхушками, два пояса перекладин
## и раскосы с тыльной стороны. Камень — крупная кладка на плинтусе с
## зубцами сверху. Оружием такая стена не берётся вовсе: только ядро,
## катапульта или пороховая бочка.

const BUILD_SECONDS := 3.2
const LOG_HP := 75.0
const MAX_HP := 300.0
const COST := 15
const WIDTH := 2.6
const HEIGHT := 5.2
const LOG_COUNT := 12

var _pieces: Array[Dictionary] = []
var _hp: PackedFloat32Array
var _multimeshes: Dictionary = {}
var _piece_slots: Array[Dictionary] = []
var _log_tip: Dictionary = {}
var _body: StaticBody3D
var _shapes: Array[CollisionShape3D] = []
var _build_clock := 0.0
var _complete := false
var _integrity := MAX_HP
var _destroyed := false
var _upgraded := false
var _wood_material: StandardMaterial3D
var _tip_material: StandardMaterial3D
var _rail_material: StandardMaterial3D


static func specification() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var step := WIDTH / float(LOG_COUNT)
	for i in LOG_COUNT:
		var x := -WIDTH * 0.5 + step * (float(i) + 0.5)
		# Ровные стволы с редкими высокими — как ручной палисад.
		var height := 4.9 + (0.16 if i % 4 == 0 else 0.0)
		result.append({"kind":"log","p":Vector3(x,height * 0.5,0.0),"s":Vector3(0.34,height,0.34)})
		result.append({"kind":"tip","p":Vector3(x,height + 0.26,0.0),"s":Vector3(0.35,0.52,0.35)})
	for y: float in [1.35,3.85]:
		result.append({"kind":"rail","p":Vector3(0.0,y,0.19),"s":Vector3(WIDTH + 0.06,0.20,0.12)})
	# Раскосы с тыльной стороны держат стену и не торчат по бокам.
	for side: float in [-1.0,1.0]:
		result.append({"kind":"brace","p":Vector3(side * 0.30,2.55,-0.32),"r":Vector3(0.0,0.0,side * 0.4),"s":Vector3(1.9,0.15,0.12)})
	return result


static func ghost_specification() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for piece in specification():
		result.append({"p":piece.p,"s":piece.s,"r":piece.get("r",Vector3.ZERO)})
	return result


## Каменная версия: плинтус, шесть рядов крупных блоков и зубцы сверху.
static func stone_specification() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for index in 3:
		result.append({"kind":"block","p":Vector3(-0.9 + index * 0.9,0.25,0.0),"s":Vector3(0.88,0.5,0.62)})
	for course in 6:
		var y := 0.75 + course * 0.72
		var wide := course % 2 == 1
		var blocks: Array = [[-0.87,0.82],[0.0,0.82],[0.87,0.82]] if wide else [[-0.65,1.26],[0.65,1.26]]
		for entry: Array in blocks:
			result.append({"kind":"block","p":Vector3(float(entry[0]),y,0.0),"s":Vector3(float(entry[1]),0.68,0.56)})
	for index in 3:
		result.append({"kind":"block","p":Vector3(-0.9 + index * 0.9,4.78,0.0),"s":Vector3(0.86,0.22,0.66)})
	for index in 4:
		result.append({"kind":"block","p":Vector3(-0.975 + index * 0.65,5.14,0.0),"s":Vector3(0.42,0.5,0.58)})
	return result


static func footprint() -> Vector3:
	return Vector3(WIDTH + 0.24,6.0,0.9)


static func target_transform(piece: Dictionary) -> Transform3D:
	var basis := Basis.from_euler(piece.get("r",Vector3.ZERO)).scaled_local(piece.s)
	return Transform3D(basis,piece.p)


func install(at: Transform3D) -> Dictionary:
	global_transform = at
	_pieces = specification(); _hp.resize(_pieces.size())
	_wood_material = _material(Color("7d4d2b"),0.92)
	_tip_material = _material(Color("b0764a"),0.78)
	_rail_material = _material(Color("5f3a20"),0.9)
	_create_multimesh("log",_log_mesh()); _create_multimesh("tip",_tip_mesh())
	_create_multimesh("rail",_box_mesh(_rail_material)); _create_multimesh("brace",_box_mesh(_rail_material))
	_body = StaticBody3D.new(); _body.collision_layer = 1; _body.collision_mask = 1
	_body.set_meta("construction_hut",true); _body.set_meta("construction_hut_owner",self); add_child(_body)
	add_to_group("player_wood_hut_destructible")
	add_to_group("player_build_snap")
	add_to_group("player_build_upgradable")
	set_meta("snap_width",WIDTH)
	var counts := {"log":0,"tip":0,"rail":0,"brace":0}
	for i in _pieces.size():
		var piece := _pieces[i]; var kind := str(piece.get("kind","log")); var slot := int(counts[kind]); counts[kind] = slot + 1
		_piece_slots.append({"kind":kind,"slot":slot}); _hp[i] = LOG_HP
		if kind == "log": _log_tip[i] = i + 1
		var shape := CollisionShape3D.new(); var box := BoxShape3D.new(); box.size = piece.s
		shape.shape = box; shape.transform = Transform3D(Basis.from_euler(piece.get("r",Vector3.ZERO)),piece.p); shape.disabled = true
		_body.add_child(shape); _shapes.append(shape)
	for kind: String in ["log","tip","rail","brace"]: (_multimeshes[kind] as MultiMesh).instance_count = int(counts[kind])
	for i in _pieces.size(): _set_piece_transform(i,_start_transform(i,_pieces[i]))
	set_physics_process(true)
	return {"ok":true,"pieces":_pieces.size(),"build_seconds":BUILD_SECONDS}


func _material(color: Color, roughness: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new(); material.albedo_color = color; material.roughness = roughness; return material


func _log_mesh() -> CylinderMesh:
	var mesh := CylinderMesh.new(); mesh.height = 1.0; mesh.top_radius = 0.5; mesh.bottom_radius = 0.5
	mesh.radial_segments = 10; mesh.rings = 1; mesh.material = _wood_material; return mesh


func _tip_mesh() -> CylinderMesh:
	var mesh := CylinderMesh.new(); mesh.height = 1.0; mesh.top_radius = 0.0; mesh.bottom_radius = 0.5
	mesh.radial_segments = 10; mesh.rings = 1; mesh.material = _tip_material; return mesh


func _box_mesh(material: Material) -> BoxMesh:
	var mesh := BoxMesh.new(); mesh.size = Vector3.ONE; mesh.material = material; return mesh


func _mesh_for(kind: String) -> Mesh:
	if kind == "block": return _box_mesh(_material(Color("8d8d86"),0.96))
	if kind == "tip": return _tip_mesh()
	if kind == "rail" or kind == "brace": return _box_mesh(_rail_material)
	return _log_mesh()


func _create_multimesh(kind: String, mesh: Mesh) -> void:
	var multimesh := MultiMesh.new(); multimesh.transform_format = MultiMesh.TRANSFORM_3D; multimesh.mesh = mesh
	var visual := MultiMeshInstance3D.new(); visual.name = kind.capitalize() + "Batch"; visual.multimesh = multimesh
	_multimeshes[kind] = multimesh; add_child(visual)


func _start_transform(index: int, piece: Dictionary) -> Transform3D:
	var target := target_transform(piece)
	target.origin += Vector3(0.0,-HEIGHT - 1.2 - float(index % 5) * 0.4,0.0)
	return target


func _set_piece_transform(index: int, value: Transform3D) -> void:
	var mapping: Dictionary = _piece_slots[index]
	(_multimeshes[str(mapping.kind)] as MultiMesh).set_instance_transform(int(mapping.slot),value)


func _physics_process(delta: float) -> void:
	if _complete: return
	_build_clock = minf(BUILD_SECONDS,_build_clock + delta)
	for i in _pieces.size():
		# Стена поднимается снизу, ряд за рядом.
		var delay := float(i) / maxf(1.0,float(_pieces.size())) * 1.5
		var t := clampf((_build_clock - delay) / 1.4,0.0,1.0); t = t * t * (3.0 - 2.0 * t)
		_set_piece_transform(i,_start_transform(i,_pieces[i]).interpolate_with(target_transform(_pieces[i]),t))
	if _build_clock >= BUILD_SECONDS:
		_complete = true
		for i in _pieces.size(): _set_piece_transform(i,target_transform(_pieces[i]))
		for shape in _shapes: shape.set_deferred("disabled",false)
		set_physics_process(false)


## Оружием такую стену не пробить — ни деревянную, ни каменную.
func apply_melee_hit(_collider: Node, _point: Vector3, _speed: float, _impulse: Vector3, _weapon_id: String = "sword") -> Dictionary:
	if not _complete or _destroyed: return {"ok":false,"reason":"building"}
	return {"ok":false,"reason":"fortified"}


func apply_explosion(event: Dictionary) -> Dictionary:
	if not _complete or _destroyed: return {"ok":false,"reason":"building","detached":0}
	var world_point: Vector3 = event.get("position",global_position)
	var power := maxf(0.0,float(event.get("power",0.0)))
	if power < 12.0:
		_integrity = maxf(0.0,_integrity - power * 5.0)
		if _integrity > 0.0: return {"ok":true,"detached":0,"hp":_integrity}
	_collapse(world_point,clampf(power / 22.0,2.5,8.0))
	return {"ok":true,"detached":_pieces.size(),"queued":0,"event_id":str(event.get("event_id",""))}


func _collapse(world_point: Vector3, force: float) -> void:
	if _destroyed: return
	_destroyed = true
	for i in _pieces.size():
		if _hp[i] <= 0.0: continue
		_hp[i] = 0.0
		_break_piece(i,world_point,force * randf_range(0.7,1.1))
	set_physics_process(false)


func _break_piece(index: int, world_point: Vector3, force: float = 2.0) -> void:
	_shapes[index].set_deferred("disabled",true)
	_set_piece_transform(index,Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 0.001),Vector3(0,-1000,0)))
	var piece := _pieces[index]; var kind := str(piece.get("kind","log"))
	var debris := RigidBody3D.new(); debris.mass = 4.0; debris.collision_layer = 1; debris.collision_mask = 1
	var box := BoxShape3D.new(); box.size = piece.s
	var collision := CollisionShape3D.new(); collision.shape = box; debris.add_child(collision)
	var mesh_instance := MeshInstance3D.new(); mesh_instance.mesh = _mesh_for(kind)
	mesh_instance.transform = Transform3D(target_transform(piece).basis,Vector3.ZERO); debris.add_child(mesh_instance)
	get_parent().add_child(debris); debris.global_transform = Transform3D(Basis.IDENTITY,to_global(piece.p))
	var away := debris.global_position - world_point
	if away.length_squared() < 0.01: away = Vector3.UP
	debris.apply_central_impulse(away.normalized() * force + Vector3.UP * (0.8 + force * 0.35))
	debris.apply_torque_impulse(Vector3(randf_range(-1.0,1.0),randf_range(-1.0,1.0),randf_range(-1.0,1.0)) * force * 0.5)
	get_tree().create_timer(10.0).timeout.connect(debris.queue_free)


# --- апгрейд в камень ----------------------------------------------------

func upgrade_cost() -> int: return COST

func is_upgraded() -> bool: return _upgraded

func upgrade_to(tier: String) -> bool:
	if _upgraded or _destroyed or tier != "stone": return false
	_upgraded = true
	_apply_stone()
	_integrity = MAX_HP
	_build_clock = 0.0; _complete = false
	for shape in _shapes: shape.set_deferred("disabled",true)
	set_physics_process(true)
	return true


func _apply_stone() -> void:
	for child: Node in get_children():
		if child is MultiMeshInstance3D: child.queue_free()
	for shape in _shapes: shape.queue_free()
	_shapes.clear(); _piece_slots.clear(); _multimeshes.clear(); _hp.clear(); _log_tip.clear()
	_pieces = stone_specification(); _hp.resize(_pieces.size())
	var stone := _material(Color("8d8d86"),0.96)
	var multimesh := MultiMesh.new(); multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = _box_mesh(stone); multimesh.instance_count = _pieces.size()
	_multimeshes["block"] = multimesh
	var visual := MultiMeshInstance3D.new(); visual.name = "BlockBatch"; visual.multimesh = multimesh; add_child(visual)
	for i in _pieces.size():
		var piece := _pieces[i]
		_piece_slots.append({"kind":"block","slot":i}); _hp[i] = LOG_HP
		var shape := CollisionShape3D.new(); var box := BoxShape3D.new(); box.size = piece.s
		shape.shape = box; shape.transform = Transform3D(Basis.IDENTITY,piece.p); shape.disabled = true
		_body.add_child(shape); _shapes.append(shape)
	for i in _pieces.size(): _set_piece_transform(i,_start_transform(i,_pieces[i]))


func snapshot() -> Dictionary:
	return {"complete":_complete,"pieces":_pieces.size(),"hp":_integrity,"destroyed":_destroyed,
		"upgraded":_upgraded,"draw_batches":_multimeshes.size()}
