extends CharacterBody3D
## DSH_BANDIT_WARRIOR60: разбойник-мечник. Идёт в толпе, бьёт мечом с
## разными замахами (боковой, сверху, снизу), умирает физическим падением.

const VillagerVisual = preload("res://scripts/trade/villager_visual60.gd")
const Chest60Script = preload("res://scripts/inventory/chest60.gd")
const CorpseRig = preload("res://scripts/enemies/corpse_rig60.gd")

const GROUP := "bandit60"
const HP_MAX := 75.0
const ATTACK_RANGE := 2.25
const WINDUP := 0.42
const STRIKE := 0.16
const RECOVER := 0.55
const DAMAGE := 14.0
const MOVE_SPEED := 2.6
const SEPARATION := 1.6

var player: Node3D
var squad_center := Vector3.ZERO
var health := HP_MAX
var dead := false
var target: Node3D
var swing := ""
var swing_time := 0.0
var strike_done := false
var cooldown := 0.0

var _visual: Node3D
var _hood: MeshInstance3D
var _sword_hand: Node3D
var _skeleton: Skeleton3D
var _right_arm_bone := -1
var _right_forearm_bone := -1
var _right_arm_rest := Quaternion.IDENTITY
var _right_forearm_rest := Quaternion.IDENTITY
var _blood: CPUParticles3D
var _bleed_until := 0.0
var _air_check := 0.0
var _ai_tick := 0.0
var _pose_skip := 0
var provoked_target: Node3D
var _corpse_chest: Node3D
var _corpse_rig: RigidBody3D
var _corpse_age := 0.0
var _corpse_ready := false
var _bob := 0.0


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
	set_meta("hostile", true)


func _build_model() -> void:
	_visual = VillagerVisual.new()
	add_child(_visual)
	if not _visual.call("build", "bandit"):
		_visual.queue_free()
		_visual = null
		_build_sword()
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
	cloth.albedo_color = Color("3a2f26")
	cloth.roughness = 0.95
	_hood.material_override = cloth
	_hood.position = Vector3(0.0, 0.14, 0.02)
	attach.add_child(_hood)


## Рука с мечом: от плеча, чтобы замах читался силуэтом.
func _build_sword() -> void:
	# Меч крепится к кости правой кисти: никаких «третьих рук» и кувалд.
	if _visual == null: return
	var attach: Variant = _visual.call("_attachment", "hand_r")
	if attach == null or not is_instance_valid(attach):
		return
	var hand := attach as Node3D
	_sword_hand = hand
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color("c2c6ca")
	steel.metallic = 0.7
	steel.roughness = 0.35
	var blade := MeshInstance3D.new()
	var blade_mesh := BoxMesh.new()
	blade_mesh.size = Vector3(0.042, 0.86, 0.012)
	blade.mesh = blade_mesh
	blade.material_override = steel
	blade.position = Vector3(0.0, 0.46, 0.0)
	hand.add_child(blade)
	var guard := MeshInstance3D.new()
	var guard_mesh := BoxMesh.new()
	guard_mesh.size = Vector3(0.19, 0.028, 0.028)
	guard.mesh = guard_mesh
	guard.material_override = steel
	guard.position = Vector3(0.0, 0.03, 0.0)
	hand.add_child(guard)
	var hilt := MeshInstance3D.new()
	var hilt_mesh := BoxMesh.new()
	hilt_mesh.size = Vector3(0.032, 0.15, 0.032)
	hilt.mesh = hilt_mesh
	var leather := StandardMaterial3D.new()
	leather.albedo_color = Color("4a3320")
	leather.roughness = 1.0
	hilt.material_override = leather
	hilt.position = Vector3(0.0, -0.06, 0.0)
	hand.add_child(hilt)
	_cache_arm_bones()


## Кости правой руки: замах играем настоящей рукой модели.
func _cache_arm_bones() -> void:
	if _visual == null: return
	_skeleton = _visual.get("skeleton") as Skeleton3D
	if _skeleton == null: return
	_right_arm_bone = int(_visual.get("_right_arm"))
	_right_forearm_bone = int(_visual.get("_right_forearm"))
	if _right_arm_bone >= 0:
		_right_arm_rest = _skeleton.get_bone_rest(_right_arm_bone).basis.get_rotation_quaternion()
	if _right_forearm_bone >= 0:
		_right_forearm_rest = _skeleton.get_bone_rest(_right_forearm_bone).basis.get_rotation_quaternion()


func _pose_swing(kind: String) -> void:
	if _skeleton == null or _right_arm_bone < 0: return
	var t := clampf(swing_time / WINDUP, 0.0, 1.0)
	var angle := 0.0
	if kind == "top":
		angle = lerpf(1.6, -1.1, t)
	elif kind == "low":
		angle = lerpf(-1.0, 1.2, t)
	else:
		angle = lerpf(-0.9, 1.3, t)
	_skeleton.set_bone_pose_rotation(_right_arm_bone,
		_right_arm_rest * Quaternion(Vector3.RIGHT, -angle))
	if _right_forearm_bone >= 0:
		_skeleton.set_bone_pose_rotation(_right_forearm_bone,
			_right_forearm_rest * Quaternion(Vector3.RIGHT, -0.35 * t))


func _reset_swing_pose() -> void:
	if _skeleton == null: return
	if _right_arm_bone >= 0:
		_skeleton.set_bone_pose_rotation(_right_arm_bone, _right_arm_rest)
	if _right_forearm_bone >= 0:
		_skeleton.set_bone_pose_rotation(_right_forearm_bone, _right_forearm_rest)


func _build_blood() -> void:
	_blood = CPUParticles3D.new()
	_blood.emitting = false
	_blood.one_shot = true
	_blood.amount = 16
	_blood.lifetime = 0.8
	_blood.direction = Vector3.UP
	_blood.spread = 60.0
	_blood.initial_velocity_min = 1.0
	_blood.initial_velocity_max = 3.2
	_blood.gravity = Vector3(0, -8, 0)
	_blood.scale_amount_min = 0.04
	_blood.scale_amount_max = 0.09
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


func _physics_process(delta: float) -> void:
	if dead:
		velocity.x = 0.0
		velocity.z = 0.0
		if is_on_floor(): velocity.y = 0.0
		else: velocity.y -= 9.8 * delta
		move_and_slide()
		return
	cooldown = maxf(0.0, cooldown - delta)
	_bob += delta
	# Гравитация и защита от «улёта» в воздух.
	if not is_on_floor():
		velocity.y -= 20.0 * delta
	else:
		velocity.y = 0.0
	if global_position.y > _ground_height_at(global_position) + 3.5:
		global_position.y = _ground_height_at(global_position) + 0.05
		velocity.y = 0.0
	_visual.call("update_pose", delta, Vector3(velocity.x, 0.0, velocity.z),
		"attack" if swing != "" else "walk", swing_time, cooldown)
	# Поиск цели не каждый кадр: 3 раза в секунду достаточно.
	_ai_tick += delta
	if _ai_tick >= 0.3 or not is_instance_valid(target):
		_ai_tick = 0.0
		target = _pick_target()
	if target == null:
		_walk_towards(squad_center, delta)
		_apply_swing(delta)
		return
	var offset := target.global_position - global_position
	offset.y = 0.0
	var distance := offset.length()
	if swing != "":
		_apply_swing(delta)
		velocity.x *= 0.5
		velocity.z *= 0.5
		move_and_slide()
		return
	if distance > ATTACK_RANGE:
		_walk_towards(target.global_position, delta)
		return
	# В зоне удара: выбираем замах и бьём.
	velocity.x = 0.0
	velocity.z = 0.0
	_face(offset, delta)
	if cooldown <= 0.0:
		start_attack(_pick_swing())


func _pick_swing() -> String:
	var variants := ["side", "top", "low"]
	return str(variants[randi() % variants.size()])


func start_attack(kind: String) -> void:
	swing = kind
	swing_time = 0.0
	strike_done = false


func _apply_swing(delta: float) -> void:
	if swing == "": return
	swing_time += delta
	var total := WINDUP + STRIKE + RECOVER
	# Замах играем настоящей правой рукой модели, без отдельных мешей.
	_pose_swing(swing)
	if not strike_done and swing_time >= WINDUP and swing_time <= WINDUP + STRIKE:
		strike_done = true
		_strike()
	if swing_time >= total:
		swing = ""
		swing_time = 0.0
		cooldown = 0.9
		_reset_swing_pose()


func _strike() -> void:
	if target == null or not is_instance_valid(target): return
	var offset := target.global_position - global_position
	offset.y = 0.0
	if offset.length() > ATTACK_RANGE + 0.5: return
	if target.has_method("take_hit"):
		var at: Vector3 = target.global_position + Vector3.UP * 1.1
		target.call("take_hit", at, DAMAGE, "sword", 6.0)
		_at = at
	elif target.has_method("_apply_player_damage"):
		var at: Vector3 = target.global_position + Vector3.UP * 1.1
		target.call("_apply_player_damage", DAMAGE, at, offset.normalized(), "slash", "chest")


var _at := Vector3.ZERO


func _walk_towards(point: Vector3, delta: float) -> void:
	var offset := point - global_position
	offset.y = 0.0
	if offset.length() < 0.8:
		velocity.x = 0.0
		velocity.z = 0.0
		return
	var desired := offset.normalized()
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


func _face(direction: Vector3, delta: float) -> void:
	if direction.length_squared() < 0.0001: return
	rotation.y = lerp_angle(rotation.y, atan2(-direction.x, -direction.z), clampf(delta * 7.0, 0.0, 1.0))


## Кто нас ударил - ближайший враг в радиусе 70 м.
func _nearest_foe_nearby() -> Node3D:
	var best: Node3D = null
	var best_distance := 70.0
	for group: String in ["villager60", "merchant60", "squad_archer", "animals60"]:
		for node: Node in get_tree().get_nodes_in_group(group):
			if not (node is Node3D) or bool(node.get("dead")): continue
			var distance := global_position.distance_to((node as Node3D).global_position)
			if distance < best_distance:
				best_distance = distance
				best = node as Node3D
	return best


func _pick_target() -> Node3D:
	if is_instance_valid(provoked_target) and not bool(provoked_target.get("dead")):
		return provoked_target
	var best: Node3D = null
	var best_distance := 18.0
	var scene := get_tree().current_scene
	if is_instance_valid(player) and (scene == null or not bool(scene.get("preview_dead"))):
		var distance := global_position.distance_to(player.global_position)
		if distance < best_distance:
			best = player
			best_distance = distance
	for group: String in ["villager60", "merchant60", "squad_archer", "animals60"]:
		for node: Node in get_tree().get_nodes_in_group(group):
			if not (node is Node3D) or bool(node.get("dead")): continue
			var distance := global_position.distance_to((node as Node3D).global_position)
			if group == "animals60": distance *= 1.25
			if distance < best_distance:
				best = node as Node3D
				best_distance = distance
	return best


func take_hit(at: Vector3, damage: float, weapon: String = "sword", speed: float = 0.0) -> Dictionary:
	if dead: return {"ok": false}
	health = maxf(0.0, health - damage)
	# Провокация: если нас достали, идём в ответ на ближайшего врага.
	if health > 0.0 and not is_instance_valid(provoked_target):
		provoked_target = _nearest_foe_nearby()
	_bleed_until = Time.get_ticks_msec() + 4000
	if is_instance_valid(_blood):
		_blood.position = to_local(at)
		_blood.emitting = true
		_blood.restart()
	if health <= 0.0:
		_die(at)
		return {"ok": true, "damage": damage, "dead": true}
	return {"ok": true, "damage": damage, "dead": false}


func _die(hit_at: Vector3) -> void:
	if dead: return
	dead = true
	if is_instance_valid(_visual): _visual.call("close_eyes")
	collision_layer = 0
	# Маску оставляем: тело должно лежать на земле, а не проваливаться.
	collision_mask = 1
	remove_from_group(GROUP)
	add_to_group("corpse60")
	set_meta("animal_target", false)
	# Меч убираем: в воздухе он не должен висеть.
	if is_instance_valid(_sword_hand):
		for child: Node in _sword_hand.get_children():
			if child is MeshInstance3D: (child as MeshInstance3D).visible = false
	_snap_to_ground()
	if is_instance_valid(_visual):
		_corpse_rig = CorpseRig.new() as RigidBody3D
		add_child(_corpse_rig)
		_corpse_rig.call("install", _visual, global_position,
			(global_position - hit_at).normalized() * 26.0)
	_become_corpse()
	var scene := get_tree().current_scene
	if scene != null and scene.has_method("_notify_player"):
		scene.call("_notify_player", "Разбойник-мечник убит", false)


## Труп — сам мечник: та же модель в капюшоне, что упала от удара.
## Внутри скрытый контейнер с 1-20 монетами и мечом, обыск по E.
## Ставим тело на грунт и выключаем физику.
## Мгновенно ставим тело на грунт и выключаем физику.
func _snap_to_ground() -> void:
	set_physics_process(false)
	velocity = Vector3.ZERO
	var ground_y := _ground_height_at(global_position)
	global_position = Vector3(global_position.x, ground_y + 0.04, global_position.z)


## Высота грунта: пропускаем живых существ, чтобы тело не висело на них.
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
	var chest := Chest60Script.new() as StaticBody3D
	chest.name = "CorpseLoot"
	add_child(chest)
	chest.global_position = global_position
	var scene := get_tree().current_scene
	var inventory: Node = scene.get("preview_resource_inventory") if scene != null else null
	chest.call("install", chest.global_position, player, inventory, null)
	chest.remove_from_group("chest60")
	# Контейнер не должен ничего толкать: иначе тело «улетает» от своей же
	# коробки. Он нужен только для окна обыска.
	chest.collision_layer = 0
	chest.collision_mask = 0
	for shape: Node in chest.find_children("*", "CollisionShape3D", true, false):
		shape.queue_free()
	for child: Node in chest.find_children("*", "MeshInstance3D", true, false):
		(child as MeshInstance3D).visible = false
	chest.set("is_corpse", true)
	chest.set("prompt_label", "Обыскать тело")
	chest.set("window_title", "ТЕЛО · ВОИН-НАЛЁТЧИК")
	chest.set("storage_title", "ТЕЛО · ВОИН-НАЛЁТЧИК")
	var hint: Variant = chest.get("_hint")
	if hint != null and is_instance_valid(hint):
		(hint as Label3D).visible = false
	chest.set("res_storage", {"coins": randi_range(1, 20)})
	chest.set("item_storage", {"sword": 1})
	_corpse_chest = chest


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
