extends CharacterBody3D
## DSH_BANDIT60: разбойник-лучник. Ходит толпой, стреляет по ближайшей цели,
## защищает свой отряд. Умирает физическим падением, как игрок, с кровью.

const VillagerVisual = preload("res://scripts/trade/villager_visual60.gd")
const Arrow = preload("res://scripts/enemies/arrow60.gd")
const Corpse60 = preload("res://scripts/enemies/corpse60.gd")
const BowModel = preload("res://scripts/weapons/bow_prototype.gd")
const Chest60Script = preload("res://scripts/inventory/chest60.gd")
const CorpseRig = preload("res://scripts/enemies/corpse_rig60.gd")

const GROUP := "bandit60"
const HP_MAX := 60.0
const ATTACK_RANGE := 32.0
const AIM_SECONDS := 1.15
const RELOAD_SECONDS := 2.2
const ARROW_DAMAGE := 11.0
const MOVE_SPEED := 2.2
const SEPARATION := 1.9

var player: Node3D
var squad_center := Vector3.ZERO
var health := HP_MAX
var dead := false
var target: Node3D
var aim_time := 0.0
var reload := 0.0
var shoot_phase := 0.0

var _visual: Node3D
var _bob := 0.0
var _stagger := Vector3.ZERO
var _air_check := 0.0
var _ai_tick := 0.0
var _pose_skip := 0
var _string_top: MeshInstance3D
var _nocked: Node3D
var _bow_factory: Node3D
var _corpse_chest: Node3D
var _corpse_rig: RigidBody3D
var _corpse_age := 0.0
var _corpse_ready := false
var shots_fired := 0
var dbg_frames := 0
var dbg_distance := 0.0
var _bow_root: Node3D
var _hood: MeshInstance3D
var _blood: CPUParticles3D
var _bleed_until := 0.0


func install(at: Vector3, player_node: Node3D, center: Vector3) -> void:
	player = player_node
	squad_center = center
	global_position = at
	collision_layer = 1
	collision_mask = 1
	_build_model()
	add_to_group(GROUP)
	set_meta("bandit", true)
	set_meta("animal_target", true)
	# Запас прочности: 60 HP, но урон клинка по «дичи» мягче.
	set_meta("hostile", true)


func _build_model() -> void:
	_visual = VillagerVisual.new()
	add_child(_visual)
	if _visual.call("build", "bandit"):
		pass
	else:
		_visual.queue_free()
		_visual = null
	# Лук строим всегда: он не зависит от того, удалась ли одежда.
	_build_bow()
	_build_blood()
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.30
	capsule.height = 1.25
	shape.shape = capsule
	shape.position.y = 0.62
	add_child(shape)


func _build_hood() -> void:
	if _visual == null: return
	var skeleton: Skeleton3D = _visual.get("skeleton")
	if skeleton == null: return
	var head := skeleton.find_bone("head")
	if head < 0: return
	var attach := BoneAttachment3D.new()
	attach.bone_name = skeleton.get_bone_name(head)
	skeleton.add_child(attach)
	_hood = MeshInstance3D.new()
	var cone := CylinderMesh.new()
	cone.top_radius = 0.02
	cone.bottom_radius = 0.20
	cone.height = 0.34
	_hood.mesh = cone
	var cloth := StandardMaterial3D.new()
	cloth.albedo_color = Color("2d2a30")
	cloth.roughness = 0.95
	_hood.material_override = cloth
	_hood.position = Vector3(0.0, 0.14, 0.02)
	attach.add_child(_hood)
	var brim := MeshInstance3D.new()
	var ring := CylinderMesh.new()
	ring.top_radius = 0.24
	ring.bottom_radius = 0.26
	ring.height = 0.10
	brim.mesh = ring
	brim.material_override = cloth
	brim.position = Vector3(0.0, 0.02, 0.0)
	attach.add_child(brim)


## Лук берём настоящий, из игры: bow_prototype строит ту же модель, что у игрока,
## с тетивой из двух половин. Натяжение двигает точку нок-пойнта.
func _build_bow() -> void:
	_bow_factory = BowModel.new()
	add_child(_bow_factory)
	_bow_factory.call("_build_materials")
	_bow_root = _bow_factory.call("_build_bow", self) as Node3D
	if not is_instance_valid(_bow_root): return
	_bow_root.visible = true
	# Держим перед левым плечом, развернув тетивой к себе.
	_bow_root.position = Vector3(-0.34, 1.14, -0.26)
	_bow_root.rotation = Vector3(0.0, PI, 0.0)
	_bow_root.scale = Vector3(1.15, 1.15, 1.15)
	_update_bow_strings(0.0)
	_cache_arm_bones()
	if is_instance_valid(_skeleton) and _skeleton.find_bone("hand_r") >= 0:
		var grip := BoneAttachment3D.new()
		grip.name = "BowGrip"
		grip.bone_name = "hand_r"
		_skeleton.add_child(grip)
		_bow_root.reparent(grip, false)
		_bow_root.position = Vector3(0.0, 0.0, -0.10)
		_bow_root.rotation = Vector3(0.0, PI, PI)
	_nocked = _bow_factory.call("_build_arrow", _bow_root) as Node3D
	if is_instance_valid(_nocked): _nocked.visible = false


## Кости рук модели: натягивает настоящая правая рука, без «третьих рук».
var _skeleton: Skeleton3D
var _right_arm_bone := -1
var _right_forearm_bone := -1
var _right_arm_rest := Quaternion.IDENTITY


func _cache_arm_bones() -> void:
	if _visual == null: return
	_skeleton = _visual.get("skeleton") as Skeleton3D
	if _skeleton == null: return
	_right_arm_bone = int(_visual.get("_left_arm"))
	_right_forearm_bone = int(_visual.get("_left_forearm"))
	if _right_arm_bone >= 0:
		_right_arm_rest = _skeleton.get_bone_rest(_right_arm_bone).basis.get_rotation_quaternion()


## Правая рука отводится назад и вверх, кисть идёт к тетиве.
func _pose_draw_arm(amount: float) -> void:
	if _skeleton == null or _right_arm_bone < 0: return
	var lift := Quaternion(Vector3.RIGHT, -0.95 * amount)
	var turn := Quaternion(Vector3.UP, 0.55 * amount)
	_skeleton.set_bone_pose_rotation(_right_arm_bone, _right_arm_rest * turn * lift)
	if _right_forearm_bone >= 0:
		var forearm_rest := _skeleton.get_bone_rest(_right_forearm_bone).basis.get_rotation_quaternion()
		_skeleton.set_bone_pose_rotation(_right_forearm_bone,
			forearm_rest * Quaternion(Vector3.RIGHT, -1.15 * amount))


## Тянем тетиву: две половины идут от концов плеч к нок-пойнту.
func _update_bow_strings(draw: float) -> void:
	if not is_instance_valid(_bow_factory) or not is_instance_valid(_bow_root): return
	var top: Vector3 = _bow_root.to_global(Vector3(0.0, 0.66, 0.055))
	var bottom: Vector3 = _bow_root.to_global(Vector3(0.0, -0.66, 0.055))
	var nock: Vector3 = _bow_root.to_global(Vector3(0.0, 0.0, 0.055 - draw * 0.38))
	var string_a: Variant = _bow_factory.get("_string_a")
	var string_b: Variant = _bow_factory.get("_string_b")
	if string_a != null and is_instance_valid(string_a):
		_stretch_string(string_a, top, nock)
	if string_b != null and is_instance_valid(string_b):
		_stretch_string(string_b, bottom, nock)


## Своя растяжка тетивы: игровой `_stretch` падает через look_at, когда
## направление почти вертикальное, а у лука в руке тетива как раз вертикальна.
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

func _build_blood() -> void:
	_blood = CPUParticles3D.new()
	_blood.emitting = false
	_blood.one_shot = true
	_blood.amount = 18
	_blood.lifetime = 0.8
	_blood.direction = Vector3.UP
	_blood.spread = 60.0
	_blood.initial_velocity_min = 1.0
	_blood.initial_velocity_max = 3.5
	_blood.gravity = Vector3(0, -8, 0)
	_blood.scale_amount_min = 0.04
	_blood.scale_amount_max = 0.10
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


# ---------------------------------------------------------------- поведение

func _physics_process(delta: float) -> void:
	if dead:
		velocity.x = 0.0
		velocity.z = 0.0
		if is_on_floor(): velocity.y = 0.0
		else: velocity.y -= 9.8 * delta
		move_and_slide()
		return
	reload = maxf(0.0, reload - delta)
	dbg_frames += 1
	_bob += delta
	if is_instance_valid(_visual):
		_visual.call("update_pose", delta, Vector3(velocity.x, 0.0, velocity.z),
			"attack" if aim_time > 0.0 else "walk", _bob, reload)
	_update_bleed()
	# Поиск цели не каждый кадр: 3 раза в секунду достаточно.
	_ai_tick += delta
	if _ai_tick >= 0.3 or not is_instance_valid(target):
		_ai_tick = 0.0
		target = _pick_target()
	if target == null:
		_walk_towards(squad_center, delta)
		return
	var to_target := target.global_position - global_position
	to_target.y = 0.0
	var distance := to_target.length()
	if distance > ATTACK_RANGE:
		_walk_towards(target.global_position, delta)
		return
	# Встали, натягиваем тетиву и стреляем.
	velocity.x = 0.0
	velocity.z = 0.0
	_face(to_target, delta)
	if reload > 0.0:
		_set_draw(0.0)
		return
	aim_time += delta
	var draw := clampf(aim_time / AIM_SECONDS, 0.0, 1.0)
	_set_draw(draw)
	if aim_time >= AIM_SECONDS:
		aim_time = 0.0
		reload = RELOAD_SECONDS
		_set_draw(0.0)
		_shoot()


func _walk_towards(point: Vector3, delta: float) -> void:
	var offset := point - global_position
	offset.y = 0.0
	if offset.length() < 0.7:
		velocity.x = 0.0
		velocity.z = 0.0
		_set_draw(0.0)
		return
	var desired := offset.normalized()
	# Держим дистанцию в толпе.
	for other: Node in get_tree().get_nodes_in_group(GROUP):
		if other == self or not (other is Node3D): continue
		var away := global_position - (other as Node3D).global_position
		away.y = 0.0
		var length := away.length()
		if length > 0.01 and length < SEPARATION:
			desired += away.normalized() * (1.0 - length / SEPARATION) * 1.4
	if desired.length_squared() > 0.0001: desired = desired.normalized()
	velocity.x = desired.x * MOVE_SPEED
	velocity.z = desired.z * MOVE_SPEED
	_face(desired, delta)
	velocity.y = -1.0
	move_and_slide()
	_set_draw(0.0)


func _face(direction: Vector3, delta: float) -> void:
	if direction.length_squared() < 0.0001: return
	rotation.y = lerp_angle(rotation.y, atan2(-direction.x, -direction.z), clampf(delta * 6.0, 0.0, 1.0))


func _pick_target() -> Node3D:
	var best: Node3D = null
	var best_distance := ATTACK_RANGE
	if is_instance_valid(player) and not _is_player_dead():
		var distance := global_position.distance_to(player.global_position)
		if distance < best_distance and (distance < 12.0 or _has_line_of_sight(player)):
			best = player
			best_distance = distance
	for group: String in ["villager60", "merchant60", "squad_archer", "animals60"]:
		for node: Node in get_tree().get_nodes_in_group(group):
			if not (node is Node3D) or bool(node.get("dead")): continue
			var distance := global_position.distance_to((node as Node3D).global_position)
			# Люди в приоритете, но зверей тоже бьём.
			if group == "animals60": distance *= 1.25
			if distance < best_distance and (distance < 12.0 or _has_line_of_sight(node as Node3D)):
				best = node as Node3D
				best_distance = distance
	return best


func _is_player_dead() -> bool:
	var scene := get_tree().current_scene
	if scene == null: return false
	return bool(scene.get("preview_dead"))


func _has_line_of_sight(node: Node3D) -> bool:
	var space := get_world_3d().direct_space_state
	var from := global_position + Vector3.UP * 1.4
	var to := node.global_position + Vector3.UP * 1.0
	var query := PhysicsRayQueryParameters3D.create(from, to, 1, [get_rid()])
	var hit := space.intersect_ray(query)
	return hit.is_empty() or hit.get("collider") == node


func _set_draw(amount: float) -> void:
	_update_bow_strings(amount)
	_pose_draw_arm(amount)
	if is_instance_valid(_nocked):
		_nocked.visible = amount > 0.0
		_nocked.position = Vector3(0.0, 0.0, 0.35 - amount * 0.38)
	# Натяжение видно и по корпусу: чуть откидывается назад.
	if is_instance_valid(_visual):
		_visual.rotation.x = -0.10 * amount


func _shoot() -> void:
	if target == null or not is_instance_valid(target): return
	# Стрела вылетает из лука в руке, а не из головы.
	var from: Vector3 = _nocked.global_position if is_instance_valid(_nocked) else \
		_bow_root.global_position if is_instance_valid(_bow_root) else global_position + Vector3.UP * 1.3
	if is_instance_valid(_nocked): _nocked.visible = false
	var to := target.global_position + Vector3.UP * 1.1
	var direction := _ballistic_direction(from, to, Arrow.SPEED, Arrow.GRAVITY)
	# A small release error makes the target hittable without guaranteeing every shot.
	direction = (direction + Vector3(randf_range(-0.018, 0.018),
		randf_range(-0.012, 0.012), randf_range(-0.018, 0.018))).normalized()
	shots_fired += 1
	var arrow := Arrow.new() as Node3D
	var host := get_tree().current_scene
	if host == null: host = get_parent()
	host.add_child(arrow)
	# Своих не задеваем: стрела пролетает мимо отряда и втыкается в цель.
	var exclude: Array = [get_rid()]
	for other: Node in get_tree().get_nodes_in_group("bandit60"):
		if other == self or not (other is CollisionObject3D): continue
		if target != null and other == target: continue
		exclude.append((other as CollisionObject3D).get_rid())
	arrow.call("launch", from, direction, self, ARROW_DAMAGE, exclude)


# ---------------------------------------------------------------- урон и смерть

## Навесная стрельба: угол считается так, чтобы стрела долетала до цели.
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
	_bleed_until = Time.get_ticks_msec() + 4000
	if is_instance_valid(_blood):
		_blood.emitting = true
		_blood.restart()
		_blood.position = to_local(at)
	if health <= 0.0:
		_die(at)
		return {"ok": true, "damage": damage, "dead": true}
	return {"ok": true, "damage": damage, "dead": false}


func _update_bleed() -> void:
	if Time.get_ticks_msec() > _bleed_until: return
	if randf() < 0.08 and is_instance_valid(_blood):
		_blood.emitting = true
		_blood.restart()


func _die(hit_at: Vector3) -> void:
	if dead: return
	dead = true
	if is_instance_valid(_visual): _visual.call("close_eyes")
	collision_layer = 0
	# Маску оставляем: тело должно лежать на земле, а не проваливаться.
	collision_mask = 1
	# Физику выключаем сразу: труп не должен ни падать, ни улетать.
	set_physics_process(false)
	# Лук убираем: иначе он висит в воздухе после падения.
	if is_instance_valid(_bow_root): _bow_root.visible = false
	remove_from_group(GROUP)
	add_to_group("corpse60")
	set_meta("animal_target", false)
	if is_instance_valid(_blood):
		_blood.position = Vector3(0, 0.4, 0)
		_blood.emitting = true
		_blood.restart()
	_snap_to_ground()
	if is_instance_valid(_visual):
		_corpse_rig = CorpseRig.new() as RigidBody3D
		add_child(_corpse_rig)
		_corpse_rig.call("install", _visual, global_position,
			(global_position - hit_at).normalized() * 26.0)
	_become_corpse()
	var scene := get_tree().current_scene
	if scene != null and scene.has_method("_notify_player"):
		scene.call("_notify_player", "Разбойник убит", false)


## Труп - это сам разбойник: та же модель в капюшоне, что упала от удара.
## Внутрь кладём скрытый контейнер, его и обыскивают по E. Через 5 минут
## тело исчезает вместе с недограбленным.
## Ставим тело на грунт и выключаем физику: труп лежит, пока его не обыщут.
## Мгновенно ставим тело на грунт и выключаем физику: труп больше не двигается.
## Вызывается сразу в момент смерти, до любых таймеров.
func _snap_to_ground() -> void:
	set_physics_process(false)
	velocity = Vector3.ZERO
	var ground_y := _ground_height_at(global_position)
	global_position = Vector3(global_position.x, ground_y + 0.04, global_position.z)
	print("CORPSE snap at ", global_position)


## Высота грунта под точкой. Луч несколько раз перезапускается, пропуская
## живых существ: иначе тело «садилось» на медведя или другого бойца и висело
## в воздухе вместе с ним.
func _ground_height_at(point: Vector3) -> float:
	var space := get_world_3d().direct_space_state
	var exclude: Array[RID] = []
	var from := point + Vector3.UP * 10.0
	for attempt in 8:
		var query := PhysicsRayQueryParameters3D.create(from, from - Vector3.UP * 26.0, 1, exclude)
		var hit := space.intersect_ray(query)
		if hit.is_empty(): break
		var collider: Node = hit.get("collider")
		var position: Vector3 = hit.get("position")
		var is_creature := collider is CharacterBody3D
		if collider != null and collider.has_method("take_hit"): is_creature = true
		if not is_creature:
			return position.y
		if collider is CollisionObject3D:
			exclude.append((collider as CollisionObject3D).get_rid())
		else:
			break
	# Запасной вариант: высота из поля боя.
	var scene := get_tree().current_scene
	if scene != null:
		for node: Node in scene.get_children():
			if node.has_method("terrain_height"):
				return float(node.call("terrain_height", point.x, point.z))
	return point.y - 0.5


func _settle_corpse() -> void:
	if not is_inside_tree(): return
	set_physics_process(false)
	velocity = Vector3.ZERO
	var space := get_world_3d().direct_space_state
	var from := global_position + Vector3.UP * 6.0
	var query := PhysicsRayQueryParameters3D.create(from, from - Vector3.UP * 12.0, 1)
	var hit := space.intersect_ray(query)
	if not hit.is_empty():
		var ground: Vector3 = hit.get("position")
		global_position = Vector3(global_position.x, ground.y + 0.05, global_position.z)
	if is_instance_valid(_corpse_chest):
		(_corpse_chest as Node3D).global_position = global_position


func _become_corpse() -> void:
	if _corpse_ready: return
	_corpse_ready = true
	if is_instance_valid(_label_hint()):
		pass
	var chest := Chest60Script.new() as StaticBody3D
	chest.name = "CorpseLoot"
	add_child(chest)
	chest.global_position = global_position
	var scene := get_tree().current_scene
	var inventory: Node = scene.get("preview_resource_inventory") if scene != null else null
	chest.call("install", chest.global_position, player, inventory, null)
	chest.remove_from_group("chest60")
	chest.collision_layer = 0
	chest.collision_mask = 0
	for shape: Node in chest.find_children("*", "CollisionShape3D", true, false):
		shape.queue_free()
	for child: Node in chest.find_children("*", "MeshInstance3D", true, false):
		(child as MeshInstance3D).visible = false
	var hint: Variant = chest.get("_hint")
	if hint != null and is_instance_valid(hint):
		(hint as Label3D).visible = false
	chest.set("is_corpse", true)
	chest.set("prompt_label", "Обыскать тело")
	chest.set("window_title", "ТЕЛО · ЛУЧНИК-НАЛЁТЧИК")
	chest.set("storage_title", "ТЕЛО · ЛУЧНИК-НАЛЁТЧИК")
	chest.set("res_storage", {"coins": randi_range(1, 20)})
	chest.set("item_storage", {"bow": 1})
	_corpse_chest = chest


func _label_hint() -> Label3D:
	return null


func prompt() -> Dictionary:
	if not dead or not is_instance_valid(player): return {}
	var body_at: Vector3 = _corpse_rig.global_position if is_instance_valid(_corpse_rig) else global_position
	if body_at.distance_to(player.global_position) > 3.2: return {}
	return {"owner": "corpse60", "key": "E", "label": "Обыскать тело",
		"world": body_at}


func open_loot() -> bool:
	return dead and is_instance_valid(_corpse_chest) and bool(_corpse_chest.call("open"))


func _unhandled_input(event: InputEvent) -> void:
	pass # The main scene opens only the body selected by the camera.


func _process(delta: float) -> void:
	if not dead: return
	if is_instance_valid(_corpse_rig) and is_instance_valid(_corpse_chest):
		_corpse_chest.global_position = _corpse_rig.global_position
	_corpse_age += delta
	if _corpse_age >= 300.0:
		queue_free()
