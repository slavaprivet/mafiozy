extends CharacterBody3D
## DSH_SQUAD_ARCHER60: дружелюбный лучник отряда. Зелёная одежда, лук из игры.
## Приказы: за мной, держать позицию, идти в точку.

const VillagerVisual = preload("res://scripts/trade/villager_visual60.gd")
const BowModel = preload("res://scripts/weapons/bow_prototype.gd")
const ArrowScene = preload("res://scripts/enemies/arrow60.gd")
const Chest60Script = preload("res://scripts/inventory/chest60.gd")
const CorpseRig = preload("res://scripts/enemies/corpse_rig60.gd")

const GROUP := "squad_archer"
const HP_MAX := 70.0
const ATTACK_RANGE := 32.0
const ATTACK_SCAN := 150.0
const HOLD_RANGE := 30.0
const HOLD_LEASH := 12.0
const CHASE_RANGE := 55.0
const AIM_SECONDS := 1.0
const RELOAD_SECONDS := 1.9
const ARROW_DAMAGE := 12.0
const MOVE_SPEED := 3.0
const SEPARATION := 1.7

var player: Node3D
var order := "follow"
var order_point := Vector3.ZERO
var focus: Node3D
var _ai_tick := 0.0
var _pose_skip := 0
var nav: Node
var _path: Array = []
var _path_timer := 0.0
var _path_goal := Vector3.ZERO
var health := HP_MAX
var dead := false
var target: Node3D
var aim_time := 0.0
var reload := 0.0

var _visual: Node3D
var _bow_root: Node3D
var _bow_factory: Node3D
var _nocked_arrow: Node3D
var _skeleton: Skeleton3D
var _right_arm_bone := -1
var _right_forearm_bone := -1
var _right_arm_rest := Quaternion.IDENTITY
var _right_forearm_rest := Quaternion.IDENTITY
var _bob := 0.0
var _face_timer := 0.0
var _avoid_side := 1.0
var _stuck_time := 0.0
var _detour := Vector3.ZERO
var _detour_time := 0.0
var _blood: CPUParticles3D
var _plate: PanelContainer
var _plate_label: Label
var _corpse_rig: RigidBody3D
var _corpse_chest: StaticBody3D
var _corpse_age := 0.0
func install(at: Vector3, player_node: Node3D) -> Dictionary:
	player = player_node
	# Свой слой: бойцы отряда не толкаются друг о друга.
	collision_layer = 1
	collision_mask = 1
	_build_model()
	add_to_group(GROUP)
	return {"ok": true, "pos": str(at)}


func _build_model() -> void:
	_visual = VillagerVisual.new()
	add_child(_visual)
	_visual.call("build", "squad")
	_build_bow()
	_build_blood()
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.30
	capsule.height = 1.25
	shape.shape = capsule
	shape.position.y = 0.62
	add_child(shape)
	var skeleton := _visual.get("skeleton") as Skeleton3D
	if skeleton != null:
		_skeleton = skeleton
		_right_arm_bone = int(_visual.get("_left_arm"))
		_right_forearm_bone = int(_visual.get("_left_forearm"))
		if _right_arm_bone >= 0:
			_right_arm_rest = skeleton.get_bone_rest(_right_arm_bone).basis.get_rotation_quaternion()
		if _right_forearm_bone >= 0:
			_right_forearm_rest = skeleton.get_bone_rest(_right_forearm_bone).basis.get_rotation_quaternion()
		if skeleton.find_bone("hand_r") >= 0 and is_instance_valid(_bow_root):
			var grip := BoneAttachment3D.new()
			grip.name = "BowGrip"
			grip.bone_name = "hand_r"
			skeleton.add_child(grip)
			_bow_root.reparent(grip, false)
			_bow_root.position = Vector3(0.0, 0.0, -0.10)
			_bow_root.rotation = Vector3(0.0, PI, PI)
	_nocked_arrow = _bow_factory.call("_build_arrow", _bow_root) as Node3D
	if is_instance_valid(_nocked_arrow): _nocked_arrow.visible = false


func _build_bow() -> void:
	_bow_factory = BowModel.new()
	add_child(_bow_factory)
	_bow_factory.call("_build_materials")
	_bow_root = _bow_factory.call("_build_bow", self) as Node3D
	if not is_instance_valid(_bow_root): return
	_bow_root.visible = true
	_bow_root.position = Vector3(-0.34, 1.14, -0.26)
	_bow_root.rotation = Vector3(0.0, PI, 0.0)
	_bow_root.scale = Vector3(1.12, 1.12, 1.12)
	_update_bow_strings(0.0)


func _build_blood() -> void:
	_blood = CPUParticles3D.new()
	_blood.emitting = false
	_blood.one_shot = true
	_blood.amount = 8
	_blood.lifetime = 0.5
	_blood.direction = Vector3.UP
	_blood.spread = 55.0
	_blood.initial_velocity_min = 0.8
	_blood.initial_velocity_max = 2.4
	_blood.gravity = Vector3(0, -8, 0)
	_blood.scale_amount_min = 0.012
	_blood.scale_amount_max = 0.026
	var drop := SphereMesh.new()
	drop.radius = 1.0
	drop.height = 2.0
	_blood.mesh = drop
	var red := StandardMaterial3D.new()
	red.albedo_color = Color("8a1a12")
	red.roughness = 0.6
	_blood.material_override = red
	_blood.position = Vector3(0, 1.0, 0)
	add_child(_blood)


## Ближайший враг вокруг (для ответной атаки, без требования приказа).
func _nearest_enemy_nearby() -> Node3D:
	var best: Node3D = null
	var best_distance := 70.0
	for group: String in ["bandit60", "animals60"]:
		for node: Node in get_tree().get_nodes_in_group(group):
			if not (node is Node3D) or bool(node.get("dead")): continue
			var distance := global_position.distance_to((node as Node3D).global_position)
			if distance < best_distance:
				best_distance = distance
				best = node as Node3D
	return best


## Табличка над головой: что делает боец отряда.
func order_title() -> String:
	if dead: return ""
	if target != null and aim_time > 0.0: return "В БОЮ"
	match order:
		"move": return "ИДТИ СЮДА"
		"hold": return "ДЕРЖАТЬ ПОЗИЦИЮ"
		_: return "ЗА МНОЙ"


func _update_plate() -> void:
	if not is_inside_tree(): return
	if not is_instance_valid(_plate):
		_build_plate()
	if not is_instance_valid(_plate): return
	var camera := get_viewport().get_camera_3d() if get_viewport() != null else null
	if camera == null:
		_plate.visible = false
		return
	var anchor := global_position + Vector3.UP * 2.3
	var distance := camera.global_position.distance_to(global_position)
	if dead or distance > 15.0 or camera.is_position_behind(anchor):
		_plate.visible = false
		return
	_plate.visible = true
	_plate_label.text = order_title()
	_plate.reset_size()
	_plate.position = camera.unproject_position(anchor) - _plate.size * 0.5


func _build_plate() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 5
	add_child(layer)
	_plate = PanelContainer.new()
	_plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.86, 0.95, 0.80, 0.92)
	style.border_color = Color("4a6b3a")
	style.set_border_width_all(2)
	style.set_corner_radius_all(8)
	style.content_margin_left = 8
	style.content_margin_right = 8
	style.content_margin_top = 2
	style.content_margin_bottom = 2
	_plate.add_theme_stylebox_override("panel", style)
	_plate_label = Label.new()
	_plate_label.add_theme_font_size_override("font_size", 12)
	_plate_label.add_theme_color_override("font_color", Color("22331c"))
	_plate_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_plate.add_child(_plate_label)
	layer.add_child(_plate)


func _physics_process(delta: float) -> void:
	if dead:
		return
	reload = maxf(0.0, reload - delta)
	_bob += delta
	if not is_on_floor():
		velocity.y -= 20.0 * delta
	else:
		velocity.y = 0.0
	# Поиск цели не каждый кадр: 3 раза в секунду достаточно.
	_ai_tick += delta
	if _ai_tick >= 0.3 or not is_instance_valid(target):
		_ai_tick = 0.0
		target = _pick_target()
	# Сначала приказ: боец не замирает на месте, пока стреляет.
	var goal := _order_point()
	var moving := goal != Vector3.ZERO and global_position.distance_to(goal) > 1.4
	var before_move := global_position
	if moving:
		_move_towards(goal, delta)
	else:
		velocity.x = 0.0
		velocity.z = 0.0
	# Стрельба на ходу: прицеливание идёт независимо от шага.
	if target != null:
		var to_target := target.global_position - global_position
		to_target.y = 0.0
		if to_target.length() <= ATTACK_RANGE:
			if reload <= 0.0:
				aim_time += delta
				_set_draw(clampf(aim_time / AIM_SECONDS, 0.0, 1.0))
				if aim_time >= AIM_SECONDS:
					aim_time = 0.0
					reload = RELOAD_SECONDS
					_set_draw(0.0)
					_shoot()
			elif not is_instance_valid(_visual) or true:
				_set_draw(0.0)
			if not moving:
				_face(to_target, delta)
		else:
			_set_draw(0.0)
	_pose_skip += 1
	var near := true
	if is_instance_valid(player):
		near = global_position.distance_to(player.global_position) < 28.0
	if is_instance_valid(_visual) and (near or _pose_skip % 2 == 0):
		_visual.call("update_pose", delta, Vector3(velocity.x, 0.0, velocity.z),
			"attack" if aim_time > 0.0 else "walk", _bob, reload)
		_set_draw(clampf(aim_time / AIM_SECONDS, 0.0, 1.0) if reload <= 0.0 else 0.0)
	move_and_slide()
	if moving:
		_check_stuck(before_move, Vector3(velocity.x, 0.0, velocity.z).normalized(), delta)

func _order_point() -> Vector3:
	if order == "attack":
		if is_instance_valid(target): return target.global_position if global_position.distance_to(target.global_position) > ATTACK_RANGE * 0.85 else Vector3.ZERO
		return Vector3.ZERO
	if order == "move": return order_point
	if order == "hold": return order_point
	if order == "follow" and is_instance_valid(player):
		var offset := global_position - player.global_position
		offset.y = 0.0
		if offset.length() > 4.5: return player.global_position
	return Vector3.ZERO


func _move_towards(point: Vector3, delta: float) -> void:
	var offset := point - global_position
	offset.y = 0.0
	if offset.length() < 0.8: return
	# Если есть навигационный грид - идём по нему, а не в стену.
	if nav != null:
		_path_timer -= delta
		if _path.is_empty() or _path_timer <= 0.0 or _path_goal.distance_to(point) > 2.0:
			_path = nav.call("find_path", global_position, point)
			_path_timer = 0.8
			_path_goal = point
		while not _path.is_empty() and global_position.distance_to(_path[0] as Vector3) < 1.3:
			_path.pop_front()
		if not _path.is_empty():
			offset = (_path[0] as Vector3) - global_position
			offset.y = 0.0
			if offset.length() < 0.05:
				offset = point - global_position
				offset.y = 0.0
	var goal_dir := offset.normalized()
	var desired := goal_dir
	# Обход по дуге после застревания.
	if _detour_time > 0.0:
		_detour_time -= delta
		var side := _detour - global_position
		side.y = 0.0
		if side.length() > 0.6: desired = side.normalized()
		else: _detour_time = 0.0
	var before := global_position
	# Расталкивание только как БОКОВАЯ добавка: оно не должно гасить движение
	# к цели, иначе толпа встаёт в равновесии и не идёт никуда.
	var push := Vector3.ZERO
	for other: Node in get_tree().get_nodes_in_group(GROUP):
		if other == self or not (other is Node3D): continue
		var away := global_position - (other as Node3D).global_position
		away.y = 0.0
		var length := away.length()
		if length > 0.01 and length < SEPARATION:
			var amount := 1.0 - length / SEPARATION
			if amount > 0.12:
				push += away.normalized() * amount
	push = push.limit_length(0.6)
	desired = (desired + push).normalized() if (desired + push).length_squared() > 0.01 else goal_dir
	desired = _steer(desired)
	# Даже если лучи упёрлись, идём к цели минимальной скоростью.
	if desired.length_squared() < 0.01: desired = goal_dir
	velocity.x = desired.x * MOVE_SPEED
	velocity.z = desired.z * MOVE_SPEED
	_face(desired, delta)
	# Без обхода по дуге: он заставлял бойцов кружить. Лучи-щупальца + расталкивание
	# справляются, а застрявших выталкивает сама физика.


## Обход препятствий: лучи вперёд на двух высотах, как у разбойников.
func _steer(desired: Vector3) -> Vector3:
	var space := get_world_3d().direct_space_state
	if space == null: return desired
	for height: float in [0.55, 1.15]:
		var origin := global_position + Vector3.UP * height
		for offset: float in [0.0, 0.4, -0.4, 0.8, -0.8, 1.2, -1.2]:
			var dir := desired.rotated(Vector3.UP, offset)
			var query := PhysicsRayQueryParameters3D.create(origin, origin + dir * 2.0, 1, [get_rid()])
			var hit := space.intersect_ray(query)
			if hit.is_empty(): return dir
			var normal: Vector3 = hit.get("normal", Vector3.UP)
			if normal.y < 0.55: return dir
	return desired


## Проверка застревания: если за 0.7 с почти не сдвинулись, берём точку вбок.
func _check_stuck(before: Vector3, desired: Vector3, delta: float) -> void:
	var moved := global_position.distance_to(before)
	if moved < 0.02:
		_stuck_time += delta
	else:
		_stuck_time = maxf(0.0, _stuck_time - delta * 2.0)
	if _stuck_time > 0.7 and _detour_time <= 0.0:
		_stuck_time = 0.0
		_avoid_side = -_avoid_side
		_detour = global_position + desired.cross(Vector3.UP) * (4.0 * _avoid_side)
		_detour_time = 1.3


func _face(direction: Vector3, delta: float) -> void:
	if direction.length_squared() < 0.0001: return
	# Толпа толкается, направление дёргается - поворачиваем не чаще 8 раз в
	# секунду и мягко, иначе бойцы крутятся на месте волчком.
	_face_timer += delta
	if _face_timer < 0.12: return
	_face_timer = 0.0
	var target_yaw := atan2(-direction.x, -direction.z)
	rotation.y = lerp_angle(rotation.y, target_yaw, 0.45)


func _pick_target() -> Node3D:
	if is_instance_valid(focus) and not bool(focus.get("dead")):
		return focus
	var scan := ATTACK_SCAN if order == "attack" else (HOLD_RANGE if order == "hold" else ATTACK_RANGE)
	var best: Node3D = null
	var best_distance := scan
	for group: String in ["bandit60", "animals60"]:
		for node: Node in get_tree().get_nodes_in_group(group):
			if not (node is Node3D) or bool(node.get("dead")): continue
			var distance := global_position.distance_to((node as Node3D).global_position)
			if distance < best_distance and _sees(node as Node3D):
				best = node as Node3D
				best_distance = distance
	return best


## Видит ли боец цель глазами: близко - да, дальше - проверяем луч.
func _sees(node: Node3D) -> bool:
	var distance := global_position.distance_to(node.global_position)
	if distance <= 24.0: return true
	var space := get_world_3d().direct_space_state
	var from := global_position + Vector3.UP * 1.4
	var to := node.global_position + Vector3.UP * 1.0
	var query := PhysicsRayQueryParameters3D.create(from, to, 1, [get_rid()])
	var hit := space.intersect_ray(query)
	if hit.is_empty(): return true
	var collider: Node = hit.get("collider")
	var probe: Node = collider
	while probe != null:
		if probe == node: return true
		probe = probe.get_parent()
	return false

func _set_draw(amount: float) -> void:
	if is_instance_valid(_nocked_arrow):
		_nocked_arrow.visible = amount > 0.0
		_nocked_arrow.position = Vector3(0.0, 0.0, 0.35 - amount * 0.38)
	if is_instance_valid(_bow_root):
		var top: Vector3 = _bow_root.to_global(Vector3(0.0, 0.66, 0.055))
		var bottom: Vector3 = _bow_root.to_global(Vector3(0.0, -0.66, 0.055))
		var nock: Vector3 = _bow_root.to_global(Vector3(0.0, 0.0, 0.055 - amount * 0.38))
		var string_a: Variant = _bow_factory.get("_string_a")
		var string_b: Variant = _bow_factory.get("_string_b")
		if string_a != null and is_instance_valid(string_a): _stretch_string(string_a, top, nock)
		if string_b != null and is_instance_valid(string_b): _stretch_string(string_b, bottom, nock)
	if _skeleton != null and _right_arm_bone >= 0:
		var lift := Quaternion(Vector3.RIGHT, -0.95 * amount)
		var turn := Quaternion(Vector3.UP, 0.55 * amount)
		_skeleton.set_bone_pose_rotation(_right_arm_bone, _right_arm_rest * turn * lift)
		if _right_forearm_bone >= 0:
			_skeleton.set_bone_pose_rotation(_right_forearm_bone,
				_right_forearm_rest * Quaternion(Vector3.RIGHT, -1.15 * amount))


func _stretch_string(node: MeshInstance3D, a: Vector3, b: Vector3) -> void:
	var span := b - a
	var length := span.length()
	if length < 1.0e-5:
		node.visible = false
		return
	node.visible = true
	var dir := span / length
	var helper := Vector3.UP if absf(dir.dot(Vector3.UP)) < 0.9 else Vector3.RIGHT
	var x_axis := helper.cross(dir).normalized()
	var y_axis := dir.cross(x_axis).normalized()
	node.global_transform = Transform3D(Basis(x_axis, y_axis, dir * length), (a + b) * 0.5)


func _update_bow_strings(draw: float) -> void:
	_set_draw(draw)


func _shoot() -> void:
	if target == null or not is_instance_valid(target): return
	var from: Vector3 = _nocked_arrow.global_position if is_instance_valid(_nocked_arrow) else \
		_bow_root.global_position if is_instance_valid(_bow_root) else global_position + Vector3.UP * 1.3
	var to := target.global_position + Vector3.UP * 1.0
	var direction := _ballistic_direction(from, to, 42.0, 9.8)
	direction = (direction + Vector3(randf_range(-0.018, 0.018),
		randf_range(-0.012, 0.012), randf_range(-0.018, 0.018))).normalized()
	var arrow := ArrowScene.new() as Node3D
	var host := get_tree().current_scene
	if host == null: host = get_parent()
	host.add_child(arrow)
	# Своих не задеваем: все лучники отряда исключены из луча стрелы.
	var exclude: Array = [get_rid()]
	for mate: Node in get_tree().get_nodes_in_group(GROUP):
		if mate == self or not (mate is CollisionObject3D): continue
		exclude.append((mate as CollisionObject3D).get_rid())
	arrow.call("launch", from, direction, self, ARROW_DAMAGE, exclude)


## Навесная стрельба: считаем угол так, чтобы стрела реально долетала.
func _ballistic_direction(from: Vector3, to: Vector3, speed: float, gravity: float) -> Vector3:
	var delta := to - from
	var horizontal := Vector3(delta.x, 0.0, delta.z)
	var distance := horizontal.length()
	if distance < 0.6: return delta.normalized()
	var v2 := speed * speed
	var disc := v2 * v2 - gravity * (gravity * distance * distance + 2.0 * delta.y * v2)
	if disc < 0.0:
		return (horizontal.normalized() * 0.72 + Vector3.UP * 0.69).normalized()
	var root := sqrt(disc)
	var tan_low := (v2 - root) / (gravity * distance)
	return (horizontal.normalized() + Vector3.UP * tan_low).normalized()


func take_hit(at: Vector3, damage: float, weapon: String = "sword", speed: float = 0.0) -> Dictionary:
	if dead: return {"ok": false}
	health = maxf(0.0, health - damage)
	# Ответная атака: если нас бьют, ищем ближайшего врага и открываем огонь,
	# даже если приказ был «держать позицию».
	if health > 0.0 and order != "attack":
		var attacker := _nearest_enemy_nearby()
		if is_instance_valid(attacker):
			order = "attack"
			focus = attacker
			order_point = attacker.global_position
	if is_instance_valid(_blood):
		_blood.position = to_local(at)
		_blood.emitting = true
		_blood.restart()
	if health <= 0.0:
		dead = true
		if is_instance_valid(_visual): _visual.call("close_eyes")
		collision_layer = 0
		collision_mask = 1
		set_physics_process(false)
		if is_instance_valid(_bow_root): _bow_root.visible = false
		remove_from_group(GROUP)
		add_to_group("corpse60")
		if is_instance_valid(_visual):
			_corpse_rig = CorpseRig.new() as RigidBody3D
			add_child(_corpse_rig)
			_corpse_rig.call("install", _visual, global_position,
				(global_position - at).normalized() * 26.0)
		_make_loot()
		return {"ok": true, "damage": damage, "dead": true}
	return {"ok": true, "damage": damage}


func _make_loot() -> void:
	_corpse_chest = Chest60Script.new() as StaticBody3D
	_corpse_chest.name = "CorpseLoot"
	add_child(_corpse_chest)
	var scene := get_tree().current_scene
	var inventory_node: Node = scene.get("preview_resource_inventory") if scene != null else null
	_corpse_chest.call("install", global_position, player, inventory_node, null)
	_corpse_chest.remove_from_group("chest60")
	_corpse_chest.collision_layer = 0
	_corpse_chest.collision_mask = 0
	for shape: Node in _corpse_chest.find_children("*", "CollisionShape3D", true, false):
		shape.queue_free()
	for part: Node in _corpse_chest.find_children("*", "MeshInstance3D", true, false):
		(part as MeshInstance3D).visible = false
	_corpse_chest.set("is_corpse", true)
	_corpse_chest.set("window_title", "ТЕЛО · ЛУЧНИК ОТРЯДА")
	_corpse_chest.set("storage_title", "ТЕЛО · ЛУЧНИК ОТРЯДА")
	_corpse_chest.set("item_storage", {"bow": 1})
	var hint: Label3D = _corpse_chest.get("_hint")
	if is_instance_valid(hint): hint.visible = false


func prompt() -> Dictionary:
	if not dead or not is_instance_valid(player): return {}
	var at: Vector3 = _corpse_rig.global_position if is_instance_valid(_corpse_rig) else global_position
	if at.distance_to(player.global_position) > 3.2: return {}
	return {"owner": "corpse60", "key": "E", "label": "Обыскать тело", "world": at}


func open_loot() -> bool:
	return dead and is_instance_valid(_corpse_chest) and bool(_corpse_chest.call("open"))


func _process(delta: float) -> void:
	if not dead: return
	_corpse_age += delta
	if is_instance_valid(_corpse_rig) and is_instance_valid(_corpse_chest):
		_corpse_chest.global_position = _corpse_rig.global_position
	if _corpse_age >= 300.0: queue_free()
