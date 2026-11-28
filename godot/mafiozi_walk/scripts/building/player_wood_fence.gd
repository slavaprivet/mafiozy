extends Node3D
## Крестьянский забор: одна секция палисада из точёных брёвен с конусами
## сверху и двумя перекладинами с тыльной стороны.
##
## Секция намеренно узкая (2.6 м): заборы ставятся встык друг к другу, поэтому
## каждая постройка — ровно одна стенка. Механика повторяет кибитку: те же
## Multimesh-пакеты, по куску на бревно, ломается мечом и взрывом.

const BUILD_SECONDS := 2.4
const LOG_HP := 26.0
const SECTION_WIDTH := 2.6
const LOG_COUNT := 14

var _pieces: Array[Dictionary] = []
var _hp: PackedFloat32Array
var _multimeshes: Dictionary = {}
var _piece_slots: Array[Dictionary] = []
var _log_tip: Dictionary = {}
var _body: StaticBody3D
var _shapes: Array[CollisionShape3D] = []
var _build_clock := 0.0
var _complete := false
var _wood_material: StandardMaterial3D
var _tip_material: StandardMaterial3D
var _rail_material: StandardMaterial3D


static func specification() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var step := SECTION_WIDTH / float(LOG_COUNT - 1)
	for i in LOG_COUNT:
		var x := -SECTION_WIDTH * 0.5 + step * i
		# Ровные брёвна с редкими высокими — так забор читается как ручная работа.
		var height := 1.52 + (0.07 if i % 3 == 0 else 0.0)
		result.append({"kind":"log","p":Vector3(x,height * 0.5,0.0),"s":Vector3(0.16,height,0.16)})
		result.append({"kind":"tip","p":Vector3(x,height + 0.10,0.0),"s":Vector3(0.17,0.20,0.17)})
	for y: float in [0.62,1.22]:
		result.append({"kind":"rail","p":Vector3(0.0,y,-0.11),"s":Vector3(SECTION_WIDTH,0.13,0.10)})
	return result


## Плоские коробки для призрака постройки: те же пятна, без скруглений.
static func ghost_specification() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for piece in specification():
		result.append({"p":piece.p,"s":piece.s,"r":Vector3.ZERO})
	return result


static func footprint() -> Vector3:
	return Vector3(SECTION_WIDTH + 0.2,1.95,0.62)


static func target_transform(piece: Dictionary) -> Transform3D:
	return Transform3D(Basis.IDENTITY.scaled_local(piece.s),piece.p)


func install(at: Transform3D) -> Dictionary:
	global_transform = at
	_pieces = specification(); _hp.resize(_pieces.size())
	_wood_material = _material(Color("8a5732"),0.9)
	_tip_material = _material(Color("a56b3e"),0.8)
	_rail_material = _material(Color("6f4526"),0.88)
	_create_multimesh("log",_log_mesh()); _create_multimesh("tip",_tip_mesh()); _create_multimesh("rail",_rail_mesh())
	_body = StaticBody3D.new(); _body.collision_layer = 1; _body.collision_mask = 1
	# Тот же контракт, что у кибитки: меч и осадные снаряды находят владельца по метке.
	_body.set_meta("construction_hut",true); _body.set_meta("construction_hut_owner",self); add_child(_body)
	add_to_group("player_wood_hut_destructible")
	add_to_group("player_build_snap")
	set_meta("snap_width",SECTION_WIDTH)
	var counts := {"log":0,"tip":0,"rail":0}
	for i in _pieces.size():
		var piece := _pieces[i]; var kind := str(piece.get("kind","log")); var slot := int(counts[kind]); counts[kind] = slot + 1
		_piece_slots.append({"kind":kind,"slot":slot}); _hp[i] = LOG_HP
		if kind == "log":
			# Верхушка живёт и падает вместе со своим бревном.
			_log_tip[i] = i + 1
		var shape := CollisionShape3D.new(); var box := BoxShape3D.new(); box.size = piece.s
		shape.shape = box; shape.transform = Transform3D(Basis.IDENTITY,piece.p); shape.disabled = true
		_body.add_child(shape); _shapes.append(shape)
	for kind: String in ["log","tip","rail"]: (_multimeshes[kind] as MultiMesh).instance_count = int(counts[kind])
	for i in _pieces.size(): _set_piece_transform(i,_start_transform(i,_pieces[i]))
	set_physics_process(true)
	return {"ok":true,"pieces":_pieces.size(),"build_seconds":BUILD_SECONDS}


func _material(color: Color, roughness: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new(); material.albedo_color = color; material.roughness = roughness; return material


func _log_mesh() -> CylinderMesh:
	var mesh := CylinderMesh.new(); mesh.height = 1.0; mesh.top_radius = 0.5; mesh.bottom_radius = 0.5
	mesh.radial_segments = 8; mesh.rings = 1; mesh.material = _wood_material; return mesh


func _tip_mesh() -> CylinderMesh:
	var mesh := CylinderMesh.new(); mesh.height = 1.0; mesh.top_radius = 0.0; mesh.bottom_radius = 0.5
	mesh.radial_segments = 8; mesh.rings = 1; mesh.material = _tip_material; return mesh


func _rail_mesh() -> BoxMesh:
	var mesh := BoxMesh.new(); mesh.size = Vector3.ONE; mesh.material = _rail_material; return mesh


func _mesh_for(kind: String) -> Mesh:
	if kind == "tip": return _tip_mesh()
	if kind == "rail": return _rail_mesh()
	return _log_mesh()


func _create_multimesh(kind: String, mesh: Mesh) -> void:
	var multimesh := MultiMesh.new(); multimesh.transform_format = MultiMesh.TRANSFORM_3D; multimesh.mesh = mesh
	var visual := MultiMeshInstance3D.new(); visual.name = kind.capitalize() + "Batch"; visual.multimesh = multimesh
	_multimeshes[kind] = multimesh; add_child(visual)


func _start_transform(index: int, piece: Dictionary) -> Transform3D:
	var target := target_transform(piece)
	target.origin += Vector3(0.0,-1.8 - float(index % 4) * 0.35,0.0)
	return target


func _set_piece_transform(index: int, value: Transform3D) -> void:
	var mapping: Dictionary = _piece_slots[index]
	(_multimeshes[str(mapping.kind)] as MultiMesh).set_instance_transform(int(mapping.slot),value)


func _physics_process(delta: float) -> void:
	if _complete: return
	_build_clock = minf(BUILD_SECONDS,_build_clock + delta)
	for i in _pieces.size():
		# Брёвна вбиваются в землю по очереди, слева направо.
		var delay := float(i) / maxf(1.0,float(_pieces.size())) * 1.1
		var t := clampf((_build_clock - delay) / 1.2,0.0,1.0); t = t * t * (3.0 - 2.0 * t)
		_set_piece_transform(i,_start_transform(i,_pieces[i]).interpolate_with(target_transform(_pieces[i]),t))
	if _build_clock >= BUILD_SECONDS:
		_complete = true
		for i in _pieces.size(): _set_piece_transform(i,target_transform(_pieces[i]))
		for shape in _shapes: shape.set_deferred("disabled",false)
		set_physics_process(false)


func apply_melee_hit(_collider: Node, point: Vector3, speed: float, _impulse: Vector3, weapon_id: String = "sword") -> Dictionary:
	if not _complete: return {"ok":false,"reason":"building"}
	var local := to_local(point); var best := -1; var distance := INF
	for i in _pieces.size():
		if str(_pieces[i].get("kind","log")) != "log" or _hp[i] <= 0.0: continue
		var d: float = local.distance_squared_to(_pieces[i].p)
		if d < distance: distance = d; best = i
	if best < 0: return {"ok":false,"reason":"empty"}
	var multiplier := 1.55 if weapon_id == "axe" else 1.25 if weapon_id == "hatchet" else 0.55 if weapon_id == "sledge" else 0.28 if weapon_id == "mace" else 0.14
	var damage := clampf(speed * 5.0 * multiplier,1.0,26.0); _hp[best] = maxf(0.0,_hp[best] - damage)
	if _hp[best] <= 0.0:
		_break_piece(best,point,1.6)
		if _log_tip.has(best): _break_piece(int(_log_tip[best]),point,1.2)
	return {"ok":true,"damage":damage,"piece":best,"destroyed":_hp[best] <= 0.0}


func apply_explosion(event: Dictionary) -> Dictionary:
	if not _complete: return {"ok":false,"reason":"building","detached":0}
	var world_point: Vector3 = event.get("position",global_position)
	var local_point := to_local(world_point)
	var radius := maxf(0.35,float(event.get("radius",1.0)))
	var power := maxf(0.0,float(event.get("power",0.0)))
	var direct: Array[int] = []
	for i in _pieces.size():
		if str(_pieces[i].get("kind","log")) != "log" or _hp[i] <= 0.0: continue
		var distance := local_point.distance_to(_pieces[i].p)
		if distance > radius: continue
		var falloff := 1.0 - distance / maxf(radius,0.001)
		_hp[i] = maxf(0.0,_hp[i] - power * (0.5 + 0.7 * falloff))
		if _hp[i] <= 0.0: direct.append(i)
	for index: int in direct:
		_break_piece(index,world_point,clampf(power / 40.0,1.5,6.0))
		if _log_tip.has(index): _break_piece(int(_log_tip[index]),world_point,1.2)
	return {"ok":not direct.is_empty(),"detached":direct.size(),"queued":0,"event_id":str(event.get("event_id",""))}


func _break_piece(index: int, world_point: Vector3, force: float = 2.0) -> void:
	_shapes[index].set_deferred("disabled",true)
	_set_piece_transform(index,Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 0.001),Vector3(0,-1000,0)))
	var piece := _pieces[index]; var kind := str(piece.get("kind","log"))
	var debris := RigidBody3D.new(); debris.mass = 3.0; debris.collision_layer = 1; debris.collision_mask = 1
	var box := BoxShape3D.new(); box.size = piece.s
	var collision := CollisionShape3D.new(); collision.shape = box; debris.add_child(collision)
	var mesh_instance := MeshInstance3D.new(); mesh_instance.mesh = _mesh_for(kind)
	mesh_instance.transform = Transform3D(target_transform(piece).basis,Vector3.ZERO); debris.add_child(mesh_instance)
	get_parent().add_child(debris); debris.global_transform = Transform3D(target_transform(piece).basis,to_global(piece.p))
	var away := debris.global_position - world_point
	if away.length_squared() < 0.01: away = Vector3.UP
	debris.apply_central_impulse(away.normalized() * force + Vector3.UP * (0.6 + force * 0.3))
	debris.apply_torque_impulse(Vector3(randf_range(-1.0,1.0),randf_range(-1.0,1.0),randf_range(-1.0,1.0)) * force * 0.5)
	get_tree().create_timer(10.0).timeout.connect(debris.queue_free)


func snapshot() -> Dictionary:
	var alive := 0
	for value in _hp:
		if value > 0.0: alive += 1
	return {"complete":_complete,"build_clock":_build_clock,"pieces":_pieces.size(),"alive":alive,"draw_batches":_multimeshes.size()}
