extends Node3D
## Сторожевая башня из брёвен: сруб с дверным проёмом, площадка с перилами и
## наружная лестница. Механика залаза повторяет осадную башню: W поднимает,
## S спускает, наверху игрок сходит на настил и может стрелять.
##
## Прочность как у забора/ворот: 100 HP на башню, меч почти не берёт, топор
## 3–5, взрыв выносит сразу.

const BUILD_SECONDS := 5.0
const MAX_HP := 100.0
const COST := 30
const CLIMB_SPEED := 2.2
const HALF := 1.5
const SHAFT := 2.6
const PLATFORM_Y := 4.15
const RAIL_TOP := 5.15
const TOWER_WIDTH := 3.2

var player: CharacterBody3D
var _pieces: Array[Dictionary] = []
var _hp: PackedFloat32Array
var _multimeshes: Dictionary = {}
var _piece_slots: Array[Dictionary] = []
var _body: StaticBody3D
var _shapes: Array[CollisionShape3D] = []
var _build_clock := 0.0
var _complete := false
var _integrity := MAX_HP
var _destroyed := false
var _upgraded := false
var _climbing := false
var _post_material: StandardMaterial3D
var _log_material: StandardMaterial3D
var _plank_material: StandardMaterial3D


static func specification() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	# Угловые столбы.
	for sx: float in [-1.0,1.0]:
		for sz: float in [-1.0,1.0]:
			result.append({"kind":"post","axis":"y","p":Vector3(sx * HALF,2.6,sz * HALF),"s":Vector3(0.32,5.2,0.32)})
	# Сруб до 2.45 м: курсы бревна идут внахлёст, без щелей между венцами.
	# Три стены глухие, в передней дверной проём 1.0 м.
	for course in 8:
		var y := 0.26 + course * 0.31
		result.append({"kind":"log","axis":"x","p":Vector3(0.0,y,-HALF),"s":Vector3(SHAFT + 0.25,0.34,0.34)})
		for side: float in [-1.0,1.0]:
			result.append({"kind":"log","axis":"z","p":Vector3(side * HALF,y,0.0),"s":Vector3(0.34,0.34,SHAFT + 0.25)})
		if y < 2.0:
			for side: float in [-1.0,1.0]:
				result.append({"kind":"log","axis":"x","p":Vector3(side * 0.98,y,HALF),"s":Vector3(0.98,0.34,0.34)})
		else:
			result.append({"kind":"log","axis":"x","p":Vector3(0.0,y,HALF),"s":Vector3(SHAFT + 0.25,0.34,0.34)})
	# Настил площадки.
	for index in 6:
		var z := -1.2 + index * 0.48
		result.append({"kind":"plank","p":Vector3(0.0,PLATFORM_Y,z),"s":Vector3(SHAFT + 0.3,0.14,0.44)})
	# Перила: столбики по периметру с проёмом под лестницу на +X.
	for side in 4:
		for index in 4:
			var t := -1.2 + index * 0.8
			match side:
				0: result.append({"kind":"post","axis":"y","p":Vector3(t,PLATFORM_Y + 0.55,-1.30),"s":Vector3(0.14,1.05,0.14)})
				1: result.append({"kind":"post","axis":"y","p":Vector3(t,PLATFORM_Y + 0.55,1.30),"s":Vector3(0.14,1.05,0.14)})
				2: result.append({"kind":"post","axis":"y","p":Vector3(-1.30,PLATFORM_Y + 0.55,t),"s":Vector3(0.14,1.05,0.14)})
				_:
					if absf(t) > 0.4: result.append({"kind":"post","axis":"y","p":Vector3(1.30,PLATFORM_Y + 0.55,t),"s":Vector3(0.14,1.05,0.14)})
	for side in 3:
		match side:
			0: result.append({"kind":"plank","p":Vector3(0.0,RAIL_TOP,-1.30),"s":Vector3(SHAFT + 0.2,0.12,0.12)})
			1: result.append({"kind":"plank","p":Vector3(0.0,RAIL_TOP,1.30),"s":Vector3(SHAFT + 0.2,0.12,0.12)})
			_: result.append({"kind":"plank","p":Vector3(-1.30,RAIL_TOP,0.0),"s":Vector3(0.12,0.12,SHAFT + 0.2)})
	# Лестница снаружи правой стены: брёвна толще, поэтому стойки вынесены
	# за плоскость стены, иначе лестница оказалась бы вмурована в сруб.
	for side: float in [-1.0,1.0]:
		result.append({"kind":"plank","p":Vector3(1.76,2.1,side * 0.34),"s":Vector3(0.09,4.2,0.09)})
	for rung in 10:
		result.append({"kind":"plank","p":Vector3(1.76,0.3 + rung * 0.4,0.0),"s":Vector3(0.07,0.07,0.72)})
	return result


## Каменная версия: сруб из мелких блоков вразбежку между угловыми столбами,
## как кладка забора, а настил, перила и лестница остаются деревянными.
static func stone_specification() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for sx: float in [-1.0,1.0]:
		for sz: float in [-1.0,1.0]:
			result.append({"kind":"post","axis":"y","p":Vector3(sx * HALF,2.2,sz * HALF),"s":Vector3(0.44,4.4,0.44)})
	var block_h := 0.46
	for course in 8:
		var y := 0.28 + course * 0.5
		var wide := course % 2 == 1
		var blocks: Array = [[-0.87,0.8],[0.0,0.8],[0.87,0.8]] if wide \
			else [[-0.98,0.6],[-0.33,0.6],[0.33,0.6],[0.98,0.6]]
		for wall in 3:
			for entry: Array in blocks:
				var offset := float(entry[0]); var length := float(entry[1])
				match wall:
					0: result.append({"kind":"log","axis":"x","p":Vector3(offset,y,-HALF),"s":Vector3(length,block_h,0.34)})
					1: result.append({"kind":"log","axis":"z","p":Vector3(-HALF,y,offset),"s":Vector3(0.34,block_h,length)})
					_: result.append({"kind":"log","axis":"z","p":Vector3(HALF,y,offset),"s":Vector3(0.34,block_h,length)})
		# Передняя стена: проём двери до 2.05 м.
		if y < 2.05:
			for side: float in [-1.0,1.0]:
				result.append({"kind":"log","axis":"x","p":Vector3(side * 0.95,y,HALF),"s":Vector3(0.9,block_h,0.34)})
		else:
			for entry: Array in blocks:
				result.append({"kind":"log","axis":"x","p":Vector3(float(entry[0]),y,HALF),"s":Vector3(float(entry[1]),block_h,0.34)})
	# Деревянные части берём из обычной модели: настил, перила и лестница.
	for piece in specification():
		var kind := str(piece.get("kind",""))
		if kind == "plank":
			result.append(piece)
		elif kind == "post" and float(piece.p.y) > PLATFORM_Y:
			var copy: Dictionary = piece.duplicate(true)
			copy["kind"] = "plank"
			result.append(copy)
	return result


static func ghost_specification() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for piece in specification():
		var s: Vector3 = piece.s
		result.append({"p":piece.p,"s":s,"r":Vector3.ZERO})
	return result


static func footprint() -> Vector3:
	return Vector3(TOWER_WIDTH + 0.6,5.4,TOWER_WIDTH + 0.6)


static func target_transform(piece: Dictionary) -> Transform3D:
	if str(piece.get("kind","log")) in ["plank"]:
		return Transform3D(Basis.from_euler(piece.get("r",Vector3.ZERO)).scaled_local(piece.s),piece.p)
	var axis := str(piece.get("axis","y")); var rotation := Vector3.ZERO; var scale:Vector3 = piece.s
	if axis == "x": rotation.z = PI * 0.5; scale = Vector3(piece.s.y,piece.s.x,piece.s.z)
	elif axis == "z": rotation.x = PI * 0.5; scale = Vector3(piece.s.x,piece.s.z,piece.s.y)
	return Transform3D(Basis.from_euler(rotation).scaled_local(scale),piece.p)


func bind_player(actor: CharacterBody3D) -> void:
	player = actor


func install(at: Transform3D) -> Dictionary:
	global_transform = at
	_pieces = specification(); _hp.resize(_pieces.size())
	_post_material = _material(Color("6f4526"),0.88)
	_log_material = _material(Color("8a5732"),0.9)
	_plank_material = _material(Color("9a6034"),0.86)
	_create_multimesh("post",_cylinder_mesh(_post_material))
	_create_multimesh("log",_cylinder_mesh(_log_material))
	_create_multimesh("plank",_box_mesh(_plank_material))
	_body = StaticBody3D.new(); _body.collision_layer = 1; _body.collision_mask = 1
	_body.set_meta("construction_hut",true); _body.set_meta("construction_hut_owner",self); add_child(_body)
	add_to_group("player_wood_hut_destructible")
	add_to_group("player_build_snap")
	add_to_group("player_build_upgradable")
	set_meta("snap_width",TOWER_WIDTH)
	var counts := {"post":0,"log":0,"plank":0}
	for i in _pieces.size():
		var piece := _pieces[i]; var kind := str(piece.get("kind","log")); var slot := int(counts[kind]); counts[kind] = slot + 1
		_piece_slots.append({"kind":kind,"slot":slot}); _hp[i] = MAX_HP
		var shape := CollisionShape3D.new(); var box := BoxShape3D.new(); box.size = piece.s
		shape.shape = box
		shape.transform = Transform3D(Basis.from_euler(Vector3(0.0,0.0,PI * 0.5) if str(piece.get("axis","")) == "x" else Vector3(PI * 0.5,0.0,0.0) if str(piece.get("axis","")) == "z" else Vector3.ZERO),piece.p)
		shape.disabled = true
		_body.add_child(shape); _shapes.append(shape)
	for kind: String in ["post","log","plank"]: (_multimeshes[kind] as MultiMesh).instance_count = int(counts[kind])
	for i in _pieces.size(): _set_piece_transform(i,_start_transform(i,_pieces[i]))
	set_physics_process(true)
	return {"ok":true,"pieces":_pieces.size(),"build_seconds":BUILD_SECONDS}


func _material(color: Color, roughness: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new(); material.albedo_color = color; material.roughness = roughness; return material


func _cylinder_mesh(material: Material) -> CylinderMesh:
	var mesh := CylinderMesh.new(); mesh.height = 1.0; mesh.top_radius = 0.5; mesh.bottom_radius = 0.5
	mesh.radial_segments = 9; mesh.rings = 1; mesh.material = material; return mesh


func _box_mesh(material: Material) -> BoxMesh:
	var mesh := BoxMesh.new(); mesh.size = Vector3.ONE; mesh.material = material; return mesh


func _mesh_for(kind: String) -> Mesh:
	if kind == "block": return _block_mesh(_material(Color("8d8d86"),0.96))
	if kind == "wood": return _block_mesh(_material(Color("9a6034"),0.86))
	if kind == "post": return _cylinder_mesh(_post_material)
	if kind == "plank": return _box_mesh(_plank_material)
	return _cylinder_mesh(_log_material)


func _create_multimesh(kind: String, mesh: Mesh) -> void:
	var multimesh := MultiMesh.new(); multimesh.transform_format = MultiMesh.TRANSFORM_3D; multimesh.mesh = mesh
	var visual := MultiMeshInstance3D.new(); visual.name = kind.capitalize() + "Batch"; visual.multimesh = multimesh
	_multimeshes[kind] = multimesh; add_child(visual)


func _start_transform(index: int, piece: Dictionary) -> Transform3D:
	var target := target_transform(piece)
	target.origin += Vector3(0.0,-6.4 - float(index % 5) * 0.4,0.0)
	return target


func _set_piece_transform(index: int, value: Transform3D) -> void:
	var mapping: Dictionary = _piece_slots[index]
	(_multimeshes[str(mapping.kind)] as MultiMesh).set_instance_transform(int(mapping.slot),value)


func _physics_process(delta: float) -> void:
	if not _complete:
		_build_clock = minf(BUILD_SECONDS,_build_clock + delta)
		for i in _pieces.size():
			var delay := float(i) / maxf(1.0,float(_pieces.size())) * 3.2
			var t := clampf((_build_clock - delay) / 1.8,0.0,1.0); t = t * t * (3.0 - 2.0 * t)
			_set_piece_transform(i,_start_transform(i,_pieces[i]).interpolate_with(target_transform(_pieces[i]),t))
		if _build_clock >= BUILD_SECONDS:
			_complete = true
			for i in _pieces.size(): _set_piece_transform(i,target_transform(_pieces[i]))
			for shape in _shapes: shape.set_deferred("disabled",false)
		return
	if _destroyed or not is_instance_valid(player): return
	climb_assist(player,delta)


## Подъём по наружной лестнице: W вверх, S вниз, наверху сход на настил.
func climb_assist(actor: CharacterBody3D, delta: float) -> void:
	if not _complete or _destroyed or not is_instance_valid(actor): return
	if not is_finite(delta) or delta <= 0.0 or delta > 0.25: return
	var local := to_local(actor.global_position)
	var on_ladder := local.x > 1.68 and local.x < 2.35 and absf(local.z) < 0.55
	var in_zone := local.y > -0.3 and local.y < PLATFORM_Y + 0.18 and on_ladder
	if not in_zone:
		_climbing = false
		return
	var axis := 0.0
	if InputMap.has_action(&"preview_move_forward") and Input.is_action_pressed(&"preview_move_forward"): axis += 1.0
	if InputMap.has_action(&"preview_move_back") and Input.is_action_pressed(&"preview_move_back"): axis -= 1.0
	var just_forward := InputMap.has_action(&"preview_move_forward") and Input.is_action_just_pressed(&"preview_move_forward")
	if not _climbing and not just_forward and axis >= 0.0: return
	_climbing = true
	if is_zero_approx(axis): return
	var bottom := 0.04
	var top := PLATFORM_Y
	var next_y := clampf(local.y + CLIMB_SPEED * axis * delta,bottom,top)
	var grab := minf(1.0,delta * 7.0)
	var next_local := Vector3(lerpf(local.x,1.92,grab),next_y,lerpf(local.z,0.0,grab))
	if axis > 0.0 and next_y >= top - 0.001:
		next_local = Vector3(1.15,PLATFORM_Y + 0.16,0.0)
		_climbing = false
	if axis < 0.0 and next_y <= bottom + 0.001:
		next_local.x = 2.4
	actor.global_position = to_global(next_local)
	actor.velocity = Vector3(0.0,CLIMB_SPEED * axis,0.0)


func climbing() -> bool:
	return _climbing


# --- урон ----------------------------------------------------------------

func apply_melee_hit(_collider: Node, point: Vector3, speed: float, _impulse: Vector3, weapon_id: String = "sword") -> Dictionary:
	if not _complete or _destroyed: return {"ok":false,"reason":"building"}
	if _upgraded: return {"ok":false,"reason":"stone"}
	var base := 4.0 if weapon_id == "axe" else 3.2 if weapon_id == "hatchet" else 1.6 if weapon_id == "mace" else 1.2 if weapon_id == "sledge" else 1.0
	var damage := base * clampf(speed / 8.0,0.6,1.6)
	_integrity = maxf(0.0,_integrity - damage)
	if _integrity <= 0.0: _collapse(point,2.4)
	return {"ok":true,"damage":damage,"hp":_integrity,"destroyed":_destroyed}


func apply_explosion(event: Dictionary) -> Dictionary:
	if not _complete or _destroyed: return {"ok":false,"reason":"building","detached":0}
	var world_point: Vector3 = event.get("position",global_position)
	var power := maxf(0.0,float(event.get("power",0.0)))
	if power < 10.0:
		_integrity = maxf(0.0,_integrity - power * 6.0)
		if _integrity > 0.0: return {"ok":true,"detached":0,"hp":_integrity}
	_collapse(world_point,clampf(power / 25.0,3.0,9.0))
	return {"ok":true,"detached":_pieces.size(),"queued":0,"event_id":str(event.get("event_id",""))}


func _collapse(world_point: Vector3, force: float) -> void:
	if _destroyed: return
	_destroyed = true
	for i in _pieces.size():
		if _hp[i] <= 0.0: continue
		_hp[i] = 0.0
		# Мелкие перекладины не плодим в обломки: иначе после взрыва их десятки.
		if str(_pieces[i].get("kind","")) == "plank" and float(_pieces[i].s.y) < 0.2: continue
		_break_piece(i,world_point,force * randf_range(0.7,1.1))
	set_physics_process(false)


func _break_piece(index: int, world_point: Vector3, force: float = 2.0) -> void:
	_shapes[index].set_deferred("disabled",true)
	_set_piece_transform(index,Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 0.001),Vector3(0,-1000,0)))
	var piece := _pieces[index]; var kind := str(piece.get("kind","log"))
	var debris := RigidBody3D.new(); debris.mass = 5.0; debris.collision_layer = 1; debris.collision_mask = 1
	var box := BoxShape3D.new(); box.size = piece.s
	var collision := CollisionShape3D.new(); collision.shape = box; debris.add_child(collision)
	var mesh_instance := MeshInstance3D.new(); mesh_instance.mesh = _mesh_for(kind)
	mesh_instance.transform = Transform3D(target_transform(piece).basis,Vector3.ZERO); debris.add_child(mesh_instance)
	get_parent().add_child(debris)
	debris.global_transform = Transform3D(Basis.IDENTITY,to_global(piece.p))
	var away := debris.global_position - world_point
	if away.length_squared() < 0.01: away = Vector3.UP
	debris.apply_central_impulse(away.normalized() * force + Vector3.UP * (0.6 + force * 0.3))
	debris.apply_torque_impulse(Vector3(randf_range(-1.0,1.0),randf_range(-1.0,1.0),randf_range(-1.0,1.0)) * force * 0.5)
	get_tree().create_timer(14.0).timeout.connect(debris.queue_free)


# --- апгрейд в камень ----------------------------------------------------

func upgrade_cost() -> int: return COST

func is_upgraded() -> bool: return _upgraded

func upgrade_to(tier: String) -> bool:
	if _upgraded or _destroyed or tier != "stone": return false
	_upgraded = true
	_apply_stone()
	_integrity = MAX_HP * 2.5
	_climbing = false
	_build_clock = 0.0; _complete = false
	for shape in _shapes: shape.set_deferred("disabled",true)
	set_physics_process(true)
	return true

## Каменной становится только кладка сруба и столбы: настил, перила и лестница
## остаются деревянными — так и логичнее, и залезать по дереву привычнее.
func _apply_stone() -> void:
	for child: Node in get_children():
		if child is MultiMeshInstance3D: child.queue_free()
	for shape in _shapes: shape.queue_free()
	_shapes.clear(); _piece_slots.clear(); _multimeshes.clear(); _hp.clear()
	_pieces = stone_specification(); _hp.resize(_pieces.size())
	var stone := _material(Color("8d8d86"),0.96)
	var wood := _material(Color("9a6034"),0.86)
	var counts := {"block":0,"wood":0}
	for i in _pieces.size():
		var piece := _pieces[i]
		var kind := "block" if str(piece.get("kind","")) in ["post","log"] else "wood"
		_piece_slots.append({"kind":kind,"slot":counts[kind]}); counts[kind] = int(counts[kind]) + 1
		_hp[i] = MAX_HP
		var shape := CollisionShape3D.new(); var box := BoxShape3D.new(); box.size = piece.s
		shape.shape = box
		# Блоки и доски прямоугольные: коллайдер выровнен по осям.
		shape.transform = Transform3D(Basis.IDENTITY,piece.p)
		shape.disabled = true
		_body.add_child(shape); _shapes.append(shape)
	for kind: String in ["block","wood"]:
		var multimesh := MultiMesh.new(); multimesh.transform_format = MultiMesh.TRANSFORM_3D
		multimesh.mesh = _block_mesh(stone if kind == "block" else wood)
		multimesh.instance_count = int(counts[kind])
		_multimeshes[kind] = multimesh
		var visual := MultiMeshInstance3D.new(); visual.name = kind.capitalize() + "Batch"; visual.multimesh = multimesh; add_child(visual)
	for i in _pieces.size(): _set_piece_transform(i,_start_transform(i,_pieces[i]))

func _block_mesh(material: Material) -> BoxMesh:
	var mesh := BoxMesh.new(); mesh.size = Vector3.ONE; mesh.material = material; return mesh


func snapshot() -> Dictionary:
	var alive := 0
	for value in _hp:
		if value > 0.0: alive += 1
	return {"complete":_complete,"build_clock":_build_clock,"pieces":_pieces.size(),"alive":alive,
		"hp":_integrity,"destroyed":_destroyed,"climbing":_climbing,"draw_batches":_multimeshes.size()}
