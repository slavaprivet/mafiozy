extends Node3D
## Деревянные ворота: два столба, перекладина и две створки с раскосами.
##
## Ширина 3.2 м — встают в проём между секциями забора (2.6 м) и читаются как
## вход во двор. Створки ходят на петлях вокруг столбов и открываются по E через
## общий обработчик подсказок мира (тот же, что у замковых ворот).

const BUILD_SECONDS := 3.2
const PIECE_HP := 38.0
const MAX_HP := 100.0
const COST := 8
const GATE_WIDTH := 2.6
const SWING_SECONDS := 0.55
const OPEN_ANGLE := 1.62

var _pieces: Array[Dictionary] = []
var _hp: PackedFloat32Array
var _multimeshes: Dictionary = {}
var _piece_slots: Array[Dictionary] = []
var _base: Array[Transform3D] = []
var _base_rotation: Array[Basis] = []
var _leaf_side: Array[int] = []
var _body: StaticBody3D
var _shapes: Array[CollisionShape3D] = []
var _build_clock := 0.0
var _complete := false
var _integrity := MAX_HP
var _destroyed := false
var _upgraded := false
var _open := false
var _swing := 0.0
var _post_material: StandardMaterial3D
var _log_material: StandardMaterial3D
var _rail_material: StandardMaterial3D


static func specification() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var half := GATE_WIDTH * 0.5
	# Ширина как у секции забора, но проём выше роста героя (капсула 1.9 м):
	# перекладина поднята так, чтобы под ней проходил персонаж.
	for side: float in [-1.0,1.0]:
		result.append({"kind":"post","p":Vector3(side * half,1.175,0.0),"s":Vector3(0.28,2.35,0.28)})
	# Перекладина и верхняя обвязка — брёвна вдоль оси X.
	result.append({"kind":"rail","p":Vector3(0.0,2.18,0.0),"s":Vector3(0.24,3.0,0.24),"r":Vector3(0.0,0.0,PI * 0.5)})
	result.append({"kind":"rail","p":Vector3(0.0,2.32,0.0),"s":Vector3(0.14,2.8,0.14),"r":Vector3(0.0,0.0,PI * 0.5)})
	# Две створки из вертикальных брёвен, схваченные двумя перекладинами и раскосом.
	for side: float in [-1.0,1.0]:
		for index in 5:
			var x: float = side * (0.12 + index * 0.25)
			result.append({"kind":"log","p":Vector3(x,1.0,0.0),"s":Vector3(0.15,1.9,0.15)})
		for y: float in [0.45,1.55]:
			result.append({"kind":"rail","p":Vector3(side * 0.65,y,-0.09),"s":Vector3(0.12,1.15,0.12),"r":Vector3(0.0,0.0,PI * 0.5)})
		result.append({"kind":"rail","p":Vector3(side * 0.65,1.0,-0.11),"s":Vector3(0.11,1.25,0.11),"r":Vector3(0.0,0.0,-side)})
	return result


static func ghost_specification() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for piece in specification():
		result.append({"p":piece.p,"s":piece.s,"r":piece.get("r",Vector3.ZERO)})
	return result


static func footprint() -> Vector3:
	return Vector3(GATE_WIDTH + 0.3,2.5,0.62)


static func target_transform(piece: Dictionary) -> Transform3D:
	var basis := Basis.from_euler(piece.get("r",Vector3.ZERO)).scaled_local(piece.s)
	return Transform3D(basis,piece.p)


func install(at: Transform3D) -> Dictionary:
	global_transform = at
	_pieces = specification(); _hp.resize(_pieces.size())
	_post_material = _material(Color("6f4526"),0.88)
	_log_material = _material(Color("9a6034"),0.86)
	_rail_material = _material(Color("7d4d2b"),0.9)
	_create_multimesh("post",_cylinder_mesh(_post_material)); _create_multimesh("log",_cylinder_mesh(_log_material)); _create_multimesh("rail",_cylinder_mesh(_rail_material))
	_body = StaticBody3D.new(); _body.collision_layer = 1; _body.collision_mask = 1
	_body.set_meta("construction_hut",true); _body.set_meta("construction_hut_owner",self); add_child(_body)
	add_to_group("player_wood_hut_destructible")
	add_to_group("player_wood_gate")
	add_to_group("player_build_snap")
	add_to_group("player_build_upgradable")
	set_meta("snap_width",GATE_WIDTH)
	var counts := {"post":0,"log":0,"rail":0}
	for i in _pieces.size():
		var piece := _pieces[i]; var kind := str(piece.get("kind","log")); var slot := int(counts[kind]); counts[kind] = slot + 1
		var base := target_transform(piece); var rotation := Basis.from_euler(piece.get("r",Vector3.ZERO))
		_piece_slots.append({"kind":kind,"slot":slot}); _base.append(base); _base_rotation.append(rotation)
		_leaf_side.append(_side_of(piece))
		_hp[i] = PIECE_HP
		var shape := CollisionShape3D.new(); var box := BoxShape3D.new(); box.size = piece.s
		shape.shape = box; shape.transform = Transform3D(rotation,piece.p); shape.disabled = true
		_body.add_child(shape); _shapes.append(shape)
	for kind: String in ["post","log","rail"]: (_multimeshes[kind] as MultiMesh).instance_count = int(counts[kind])
	for i in _pieces.size(): _set_piece_transform(i,_start_transform(i,_pieces[i]))
	set_physics_process(true)
	return {"ok":true,"pieces":_pieces.size(),"build_seconds":BUILD_SECONDS}


## Створки — всё, что висит вдали от оси: столбы и перекладины остаются на месте.
func _side_of(piece: Dictionary) -> int:
	if str(piece.get("kind","")) == "post": return 0
	var x := float(piece.p.x)
	if absf(x) < 0.05: return 0
	return 1 if x > 0.0 else -1


func _material(color: Color, roughness: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new(); material.albedo_color = color; material.roughness = roughness; return material


func _cylinder_mesh(material: Material) -> CylinderMesh:
	var mesh := CylinderMesh.new(); mesh.height = 1.0; mesh.top_radius = 0.5; mesh.bottom_radius = 0.5
	mesh.radial_segments = 9; mesh.rings = 1; mesh.material = material; return mesh


func _mesh_for(kind: String) -> Mesh:
	if kind == "block": return _block_mesh(_material(Color("8d8d86"),0.96))
	if kind == "post": return _cylinder_mesh(_post_material)
	if kind == "rail": return _cylinder_mesh(_rail_material)
	return _cylinder_mesh(_log_material)


func _create_multimesh(kind: String, mesh: Mesh) -> void:
	var multimesh := MultiMesh.new(); multimesh.transform_format = MultiMesh.TRANSFORM_3D; multimesh.mesh = mesh
	var visual := MultiMeshInstance3D.new(); visual.name = kind.capitalize() + "Batch"; visual.multimesh = multimesh
	_multimeshes[kind] = multimesh; add_child(visual)


func _start_transform(index: int, piece: Dictionary) -> Transform3D:
	var target := target_transform(piece)
	target.origin += Vector3(0.0,-2.2 - float(index % 4) * 0.3,0.0)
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


# --- створки -------------------------------------------------------------

func action() -> Dictionary:
	if not _complete or _destroyed: return {}
	return {"owner":"gate","key":"E",
		"label":"Открыть ворота" if not _open else "Закрыть ворота",
		"world":global_position + Vector3.UP * 2.5}

func is_open() -> bool:
	return _open

func toggle() -> bool:
	if not _complete or _destroyed: return false
	# Пока створки не дошли до крайнего положения, второй раз не дёргаем.
	if not is_equal_approx(_swing,1.0 if _open else 0.0): return false
	_open = not _open
	set_process(true)
	return true

func _process(delta: float) -> void:
	var target := 1.0 if _open else 0.0
	_swing = move_toward(_swing,target,delta / SWING_SECONDS)
	_apply_swing(_swing)
	if is_equal_approx(_swing,target): set_process(false)


func _apply_swing(value: float) -> void:
	for i in _pieces.size():
		var side := _leaf_side[i]
		if side == 0: continue
		var pivot := Vector3(side * GATE_WIDTH * 0.5,0.0,0.0)
		var basis := Basis(Vector3.UP,side * value * OPEN_ANGLE)
		var origin := pivot + basis * (_base[i].origin - pivot)
		_set_piece_transform(i,Transform3D(basis * _base[i].basis,origin))
		if _hp[i] > 0.0:
			_shapes[i].transform = Transform3D(basis * _base_rotation[i],origin)


# --- урон ----------------------------------------------------------------

func apply_melee_hit(_collider: Node, point: Vector3, speed: float, _impulse: Vector3, weapon_id: String = "sword") -> Dictionary:
	# Прочность ворот как у дерева: 100 HP на секцию, меч почти не берёт,
	# топор снимает 3–5 за удар. Ломать долго — так и задумано.
	if not _complete or _destroyed: return {"ok":false,"reason":"building"}
	if _upgraded: return {"ok":false,"reason":"stone"}
	var base := 4.0 if weapon_id == "axe" else 3.2 if weapon_id == "hatchet" else 1.6 if weapon_id == "mace" else 1.2 if weapon_id == "sledge" else 1.0
	var damage := base * clampf(speed / 8.0,0.6,1.6)
	_integrity = maxf(0.0,_integrity - damage)
	if _integrity <= 0.0: _collapse(point,2.0)
	return {"ok":true,"damage":damage,"hp":_integrity,"destroyed":_destroyed}


func apply_explosion(event: Dictionary) -> Dictionary:
	# Катапульта, ядро и пороховая бочка выносят ворота сразу.
	if not _complete or _destroyed: return {"ok":false,"reason":"building","detached":0}
	var world_point: Vector3 = event.get("position",global_position)
	var power := maxf(0.0,float(event.get("power",0.0)))
	if power < 10.0:
		_integrity = maxf(0.0,_integrity - power * 6.0)
		if _integrity > 0.0: return {"ok":true,"detached":0,"hp":_integrity}
	_collapse(world_point,clampf(power / 25.0,2.5,8.0))
	return {"ok":true,"detached":_pieces.size(),"queued":0,"event_id":str(event.get("event_id",""))}


func _collapse(world_point: Vector3, force: float) -> void:
	if _destroyed: return
	_destroyed = true
	_open = false; _swing = 0.0; set_process(false)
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
	mesh_instance.transform = Transform3D(_base[index].basis,Vector3.ZERO); debris.add_child(mesh_instance)
	# Тело без масштаба: иначе обломок масштабируется дважды и выглядит толстым.
	get_parent().add_child(debris); debris.global_transform = Transform3D(Basis.from_euler(piece.get("r",Vector3.ZERO)),to_global(piece.p))
	var away := debris.global_position - world_point
	if away.length_squared() < 0.01: away = Vector3.UP
	debris.apply_central_impulse(away.normalized() * force + Vector3.UP * (0.6 + force * 0.3))
	debris.apply_torque_impulse(Vector3(randf_range(-1.0,1.0),randf_range(-1.0,1.0),randf_range(-1.0,1.0)) * force * 0.5)
	get_tree().create_timer(12.0).timeout.connect(debris.queue_free)


# --- апгрейд в камень ----------------------------------------------------

func upgrade_cost() -> int: return COST

func is_upgraded() -> bool: return _upgraded

## Каменные ворота: столбы с шапками, перекладина и две створки-плиты.
## Проём по высоте как у деревянных ворот.
static func stone_specification() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for side: float in [-1.0,1.0]:
		result.append({"kind":"block","p":Vector3(side * 1.3,1.175,0.0),"s":Vector3(0.50,2.35,0.50)})
		result.append({"kind":"block","p":Vector3(side * 1.3,2.42,0.0),"s":Vector3(0.62,0.14,0.58)})
	result.append({"kind":"block","p":Vector3(0.0,2.18,0.0),"s":Vector3(2.70,0.34,0.44)})
	for side: float in [-1.0,1.0]:
		result.append({"kind":"block","p":Vector3(side * 0.64,1.0,0.0),"s":Vector3(1.18,1.90,0.16)})
	return result


func upgrade_to(tier: String) -> bool:
	if _upgraded or _destroyed or tier != "stone": return false
	_upgraded = true
	_apply_stone()
	_integrity = MAX_HP * 2.5
	_open = false; _swing = 0.0; set_process(false)
	_build_clock = 0.0; _complete = false
	for shape in _shapes: shape.set_deferred("disabled",true)
	set_physics_process(true)
	return true

func _apply_stone() -> void:
	for child: Node in get_children():
		if child is MultiMeshInstance3D: child.queue_free()
	for shape in _shapes: shape.queue_free()
	_shapes.clear(); _piece_slots.clear(); _multimeshes.clear(); _hp.clear()
	_base.clear(); _base_rotation.clear(); _leaf_side.clear()
	_pieces = stone_specification(); _hp.resize(_pieces.size())
	var stone := _material(Color("8d8d86"),0.96)
	var multimesh := MultiMesh.new(); multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = _block_mesh(stone); multimesh.instance_count = _pieces.size()
	_multimeshes["block"] = multimesh
	var visual := MultiMeshInstance3D.new(); visual.name = "BlockBatch"; visual.multimesh = multimesh; add_child(visual)
	for i in _pieces.size():
		var piece := _pieces[i]
		_piece_slots.append({"kind":"block","slot":i}); _hp[i] = MAX_HP
		_base.append(target_transform(piece)); _base_rotation.append(Basis.IDENTITY)
		_leaf_side.append(_side_of(piece))
		var shape := CollisionShape3D.new(); var box := BoxShape3D.new(); box.size = piece.s
		shape.shape = box; shape.transform = Transform3D(Basis.IDENTITY,piece.p); shape.disabled = true
		_body.add_child(shape); _shapes.append(shape)
	for i in _pieces.size(): _set_piece_transform(i,_start_transform(i,_pieces[i]))

func _block_mesh(material: Material) -> BoxMesh:
	var mesh := BoxMesh.new(); mesh.size = Vector3.ONE; mesh.material = material; return mesh


func snapshot() -> Dictionary:
	var alive := 0
	for value in _hp:
		if value > 0.0: alive += 1
	return {"complete":_complete,"build_clock":_build_clock,"pieces":_pieces.size(),"alive":alive,"open":_open,"hp":_integrity,"destroyed":_destroyed,"draw_batches":_multimeshes.size()}
