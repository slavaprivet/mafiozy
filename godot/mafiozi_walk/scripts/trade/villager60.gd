extends CharacterBody3D
## DSH_VILLAGER60: жители поселения.
## Роли: воин и работник (лесоруб или каменотёс).
## Не нанят - бродит у своего дома. Подошёл, E - разговор и наём за монеты.
## Работник: идёт к ближайшему дереву/валуну, реально рубит его (замах,
## удар, щепки), берёт ресурс и несёт к флагу поселения, складывая в склад.
## Воин: идёт за игроком и бьёт волков и медведей.

const GROUP := "villager60"
const CHOP_SECONDS := 5.0
const MedievalVisual = preload("res://scripts/trade/villager_visual60.gd")
const ROLES := {
	"woodcutter": {"title": "Лесоруб", "kind": "wood", "price": 25},
	"miner": {"title": "Каменотёс", "kind": "stone", "price": 25},
	"warrior": {"title": "Воин", "kind": "", "price": 40},
}

var role := "woodcutter"
var player: Node3D
var inventory: Node
var props: Node
var home := Vector3.ZERO
var hired := false
var order := "work"
var cargo := 0
var delivered_total := 0
var hungry := false
var health := 100.0
var dead := false
var cargo_kind := "wood"
var dialogue_motion := "none" # Voluntary movement, never changes hired/money.
var _dialogue_enemy: Node3D
var _dialogue_fight_origin := Vector3.ZERO
var _dialogue_last_strike: Dictionary = {}

var _state := "idle"
var _timer := 0.0
var _target := Vector3.ZERO
var _wander_wait := 0.0
var _bob := 0.0
var _swing := 0.0
var _attack_cd := 0.0
var _attack_landed := false
var _chop_elapsed := 0.0
var _sleep_slot := Vector3.ZERO
var _lying := false
var _used_spot := Vector3.ZERO
var _avoid_side := 1.0
var _stuck_time := 0.0
var _avoid_dir := Vector3.ZERO
var _avoid_time := 0.0
var _detour := Vector3.ZERO
var _detour_time := 0.0
var _arms: Array[Node3D] = []
var _body_pivot: Node3D
var _head: Node3D
var _cargo_visual: MeshInstance3D
var _medieval_visual: Node3D
var _ui: CanvasLayer
var _dialog: PanelContainer
var _dialog_title: Label
var _dialog_text: Label
var _hire_button: Button
var _reason_label: Label
var _order_row: HBoxContainer
var _order_label: Label
var _dialog_role: Label
var _order_buttons: Dictionary = {}
var _plate_layer: CanvasLayer
var _plate: PanelContainer
var _plate_label: Label
var _zzz: Label
var _blood: CPUParticles3D


func install(at: Vector3, role_id: String, player_node: Node3D, inventory_node: Node,
		props_node: Node) -> Dictionary:
	role = role_id if ROLES.has(role_id) else "woodcutter"
	player = player_node
	inventory = inventory_node
	props = props_node
	home = at
	global_position = at
	collision_layer = 1
	collision_mask = 1
	_build_model()
	add_to_group(GROUP)
	return {"ok": true, "role": role, "pos": str(at)}


## Есть ли уже поселение: без флага территории наём невозможен.
## Сколько свободных мест в кибитках лагеря (null - лагеря нет).
func free_beds() -> int:
	for node: Node in get_tree().get_nodes_in_group("territory60"):
		if is_instance_valid(node) and node.has_method("free_beds"):
			return int(node.call("free_beds"))
	return 0


func settlement_exists() -> bool:
	for node: Node in get_tree().get_nodes_in_group("territory60"):
		if is_instance_valid(node): return true
	return false


func role_title() -> String:
	return str(ROLES.get(role, ROLES["woodcutter"]).get("title", role))


func hire_price() -> int:
	return int(ROLES.get(role, ROLES["woodcutter"]).get("price", 25))


func order_title() -> String:
	match order:
		"follow": return "идти за хозяином"
		"guard": return "охранять флаг"
		_: return "работать"


func set_order(value: String) -> void:
	if not hired: return
	if value in ["work", "follow", "guard"]:
		dialogue_motion = "none"
		order = value


func _dialogue_authority(requester: Node3D) -> String:
	if dead or not is_instance_valid(requester) or requester != player: return "unavailable"
	if not is_inside_tree() or get_tree().current_scene == null or bool(get_tree().current_scene.get("preview_dead")): return "player_unavailable"
	var net := get_node_or_null("/root/Net")
	if net != null and int(net.get("role")) == 2: return "host_only"
	if global_position.distance_to(requester.global_position) > 4.0: return "too_far"
	return ""


func apply_dialogue_movement(action: String, requester: Node3D) -> Dictionary:
	var error := _dialogue_authority(requester)
	if not error.is_empty(): return {"ok": false, "error": error}
	if not action in ["follow", "stop"]: return {"ok": false, "error": "action"}
	if is_instance_valid(_dialogue_enemy): return {"ok": false, "error": "fighting"}
	var next_motion := "follow" if action == "follow" else "hold"
	var changed := dialogue_motion != next_motion
	if changed:
		dialogue_motion = next_motion
		velocity = Vector3.ZERO
	return {"ok": true, "changed": changed, "movement": dialogue_motion, "hired": hired}


func begin_dialogue_fight(requester: Node3D) -> Dictionary:
	var error := _dialogue_authority(requester)
	if not error.is_empty(): return {"ok": false, "error": error}
	var combat: Node = get_tree().current_scene.get("preview_sword_prototype")
	if combat == null or not combat.has_method("_apply_player_damage"):
		return {"ok": false, "error": "combat_unavailable"}
	dialogue_motion = "none"
	_dialogue_enemy = requester
	_dialogue_fight_origin = global_position
	_attack_cd = 0.0
	_attack_landed = false
	return {"ok": true, "target": str(requester.get_path())}


func _dialogue_fight_step(delta: float) -> void:
	if not is_instance_valid(_dialogue_enemy) or bool(get_tree().current_scene.get("preview_dead")):
		_dialogue_enemy = null
		velocity = Vector3.ZERO
		return
	var distance := global_position.distance_to(_dialogue_enemy.global_position)
	if distance > 18.0 or global_position.distance_to(_dialogue_fight_origin) > 25.0:
		_dialogue_enemy = null
		_state = "idle"
		velocity = Vector3.ZERO
		return
	if distance > 2.0:
		_state = "walk"
		_move_towards(_dialogue_enemy.global_position, 2.25, delta)
		return
	_state = "fight"
	velocity = Vector3.ZERO
	_face_towards(_dialogue_enemy.global_position, delta)
	if _attack_cd <= 0.0:
		_attack_cd = 1.1
		_attack_landed = false
	if _attack_landed or _attack_cd > 0.55: return
	_attack_landed = true
	var at := _dialogue_enemy.global_position + Vector3.UP * 1.1
	var origin := global_position + Vector3.UP * 1.1
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(
		PhysicsRayQueryParameters3D.create(origin, at, 1, [get_rid(), _dialogue_enemy.get_rid()]))
	_dialogue_last_strike = {"at_ms": Time.get_ticks_msec(), "distance": distance, "los_clear": hit.is_empty()}
	if not hit.is_empty(): return
	var world := get_tree().current_scene
	var combat: Node = world.get("preview_sword_prototype")
	if combat == null or not combat.has_method("_apply_player_damage"): return
	var vitals: RefCounted = world.get("hero_vitals")
	_dialogue_last_strike["hp_before"] = float(vitals.get("hp")) if vitals != null else -1.0
	combat.call("_apply_player_damage", 8.0, at, (at - origin).normalized(), "blunt", "chest")
	_dialogue_last_strike["hp_after"] = float(vitals.get("hp")) if vitals != null else -1.0


func is_worker() -> bool:
	return role == "woodcutter" or role == "miner"


func resource_kind() -> String:
	return str(ROLES.get(role, {}).get("kind", ""))


# ---------------------------------------------------------------- модель

func _build_model() -> void:
	_medieval_visual = MedievalVisual.new()
	add_child(_medieval_visual)
	if _medieval_visual.build(role):
		_body_pivot = _medieval_visual
		_cargo_visual = _medieval_visual.cargo_visual
		var shape := CollisionShape3D.new()
		var collider := CapsuleShape3D.new()
		collider.radius = 0.30
		collider.height = 1.8
		shape.shape = collider
		shape.position.y = 0.90
		add_child(shape)
		return
	_medieval_visual.queue_free()
	_medieval_visual = null
	var cloth := StandardMaterial3D.new()
	cloth.albedo_color = Color("6b4a2a") if is_worker() else Color("4a5060")
	cloth.roughness = 0.9
	var skin := StandardMaterial3D.new()
	skin.albedo_color = Color("c99a6b")
	skin.roughness = 0.7
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color("2b2320")
	dark.roughness = 0.8
	_body_pivot = Node3D.new()
	add_child(_body_pivot)
	var body := MeshInstance3D.new()
	var capsule := CapsuleMesh.new()
	capsule.radius = 0.26
	capsule.height = 0.88
	body.mesh = capsule
	body.material_override = cloth
	body.position.y = 0.62
	_body_pivot.add_child(body)
	_head = Node3D.new()
	_head.position = Vector3(0.0, 1.18, 0.0)
	_body_pivot.add_child(_head)
	var skull := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.15
	sphere.height = 0.28
	skull.mesh = sphere
	skull.material_override = skin
	_head.add_child(skull)
	var hat := MeshInstance3D.new()
	var cap := CylinderMesh.new()
	cap.top_radius = 0.17
	cap.bottom_radius = 0.19
	cap.height = 0.10
	hat.mesh = cap
	hat.material_override = dark
	hat.position.y = 0.15
	_head.add_child(hat)
	for side in [-1.0, 1.0]:
		var arm := Node3D.new()
		arm.position = Vector3(0.30 * side, 0.92, 0.0)
		_body_pivot.add_child(arm)
		var limb := MeshInstance3D.new()
		var limb_mesh := CapsuleMesh.new()
		limb_mesh.radius = 0.055
		limb_mesh.height = 0.42
		limb.mesh = limb_mesh
		limb.material_override = cloth
		limb.position.y = -0.20
		arm.add_child(limb)
		var hand := MeshInstance3D.new()
		var hand_mesh := SphereMesh.new()
		hand_mesh.radius = 0.065
		hand_mesh.height = 0.11
		hand.mesh = hand_mesh
		hand.material_override = skin
		hand.position.y = -0.42
		arm.add_child(hand)
		_arms.append(arm)
	# Инструмент у работника.
	if is_worker():
		var tool := MeshInstance3D.new()
		var handle := CylinderMesh.new()
		handle.top_radius = 0.03
		handle.bottom_radius = 0.03
		handle.height = 0.55
		tool.mesh = handle
		tool.material_override = dark
		tool.position = Vector3(0.0, -0.55, 0.0)
		tool.rotation.z = 0.35
		_arms[1].add_child(tool)
		var axe := MeshInstance3D.new()
		var head_mesh := BoxMesh.new()
		head_mesh.size = Vector3(0.18, 0.10, 0.05)
		axe.mesh = head_mesh
		var metal := StandardMaterial3D.new()
		metal.albedo_color = Color("b8bcc0")
		metal.metallic = 0.6
		metal.roughness = 0.4
		axe.material_override = metal
		axe.position = Vector3(0.06, -0.75, 0.0)
		_arms[1].add_child(axe)
	# Носимый ресурс: появляется на плече, когда житель что-то несёт.
	_cargo_visual = MeshInstance3D.new()
	var cargo_mesh := BoxMesh.new()
	cargo_mesh.size = Vector3(0.26, 0.26, 0.26)
	_cargo_visual.mesh = cargo_mesh
	var cargo_material := StandardMaterial3D.new()
	cargo_material.albedo_color = Color("6b4a2a")
	cargo_material.roughness = 0.9
	_cargo_visual.material_override = cargo_material
	_cargo_visual.position = Vector3(0.0, 1.5, 0.0)
	_cargo_visual.visible = false
	_body_pivot.add_child(_cargo_visual)
	var shape := CollisionShape3D.new()
	var collider := CapsuleShape3D.new()
	collider.radius = 0.30
	collider.height = 1.3
	shape.shape = collider
	shape.position.y = 0.65
	add_child(shape)


# ---------------------------------------------------------------- поведение

func _process(delta: float) -> void:
	if not is_instance_valid(player) or dead: return
	var conversation := get_node_or_null("NpcConversation01")
	if conversation != null and conversation.call("is_open"):
		velocity = Vector3.ZERO
		_animate(delta)
		return
	_timer += delta
	_bob += delta
	_attack_cd = maxf(0.0, _attack_cd - delta)
	if is_instance_valid(_dialogue_enemy):
		_dialogue_fight_step(delta)
	elif dialogue_motion == "follow":
		if global_position.distance_to(player.global_position) > 3.0:
			_state = "follow"
			_swing = 0.0
			_move_towards(player.global_position, 2.25, delta)
		else:
			_state = "idle"
			velocity = Vector3.ZERO
	elif dialogue_motion == "hold":
		_state = "idle"
		velocity = Vector3.ZERO
	elif not hired:
		_wander(delta)
	elif is_worker():
		_worker_step(delta)
	else:
		_warrior_step(delta)
	_animate(delta)
	_update_plate()


func _wander(delta: float) -> void:
	_wander_wait = maxf(0.0, _wander_wait - delta)
	if _wander_wait <= 0.0:
		var angle := randf() * TAU
		var reach := randf_range(1.0, 4.0)
		_wander_target(angle, reach)
		_wander_wait = randf_range(2.5, 6.0)
	_move_towards(_target, 1.55, delta)


func _wander_target(angle: float, reach: float) -> void:
	_target = home + Vector3(cos(angle) * reach, 0.0, sin(angle) * reach)


## Звери и враги бьют жителей. Смерть - падение, как у игрока.
func take_hit(at: Vector3, damage: float, weapon: String = "beast", speed: float = 0.0) -> Dictionary:
	if dead: return {"ok": false}
	dialogue_motion = "none"
	health = maxf(0.0, health - damage)
	if health <= 0.0:
		_die()
		return {"ok": true, "damage": damage, "dead": true}
	if is_instance_valid(props) and props.has_method("chop_feedback"):
		props.call("chop_feedback", at, "wood")
	return {"ok": true, "damage": damage, "dead": false}


## Кровь при ранении: короткий фонтан капель.
func _bleed(at: Vector3) -> void:
	if not is_instance_valid(_blood):
		_blood = CPUParticles3D.new()
		_blood.emitting = false
		_blood.one_shot = true
		_blood.amount = 14
		_blood.lifetime = 0.7
		_blood.direction = Vector3.UP
		_blood.spread = 55.0
		_blood.initial_velocity_min = 0.8
		_blood.initial_velocity_max = 2.6
		_blood.gravity = Vector3(0, -8, 0)
		_blood.scale_amount_min = 0.035
		_blood.scale_amount_max = 0.08
		var drop := SphereMesh.new()
		drop.radius = 1.0
		drop.height = 2.0
		_blood.mesh = drop
		var red := StandardMaterial3D.new()
		red.albedo_color = Color("8a1a12")
		red.roughness = 0.6
		_blood.material_override = red
		add_child(_blood)
	_blood.position = to_local(at)
	_blood.emitting = true
	_blood.restart()


func _die() -> void:
	if dead: return
	dead = true
	dialogue_motion = "none"
	_dialogue_enemy = null
	# Сообщаем только о своём: нанятом в моём лагере жителе.
	var was_hired := hired
	hired = false
	velocity = Vector3.ZERO
	collision_layer = 0
	collision_mask = 0
	if is_instance_valid(_cargo_visual): _cargo_visual.visible = false
	if is_instance_valid(_plate): _plate.visible = false
	if was_hired and is_instance_valid(inventory) and inventory.has_method("notify"):
		inventory.call("notify", "%s погиб" % role_title(), false)
	var pivot := _body_pivot
	if is_instance_valid(pivot):
		var tween := create_tween()
		tween.tween_property(pivot, "rotation:x", -1.35, 0.65).set_trans(Tween.TRANS_QUAD)
		tween.parallel().tween_property(pivot, "position:y", -0.62, 0.65).set_trans(Tween.TRANS_QUAD)
	set_process(false)


## Ложится на постилку: корпус разворачивается набок, голова на подушке.
func _lie_down(delta: float) -> void:
	if not is_instance_valid(_body_pivot): return
	_lying = true
	_body_pivot.rotation.x = lerp_angle(_body_pivot.rotation.x, -1.45, clampf(delta * 3.0, 0.0, 1.0))
	_body_pivot.position.y = lerp_angle(_body_pivot.position.y, -0.55, clampf(delta * 3.0, 0.0, 1.0))


func _wake_up() -> void:
	if not _lying or not is_instance_valid(_body_pivot): return
	_lying = false
	_body_pivot.rotation.x = 0.0
	_body_pivot.position.y = 0.0


func set_hungry(value: bool) -> void:
	hungry = value


## Ночь и наличие жилья: тогда житель идёт спать.
func _should_rest() -> bool:
	var camp := _flag_node()
	if camp == null or not camp.has_method("is_night"): return false
	if not bool(camp.call("is_night")): return false
	return camp.call("_rest_spot") != Vector3.ZERO


func _worker_step(_delta: float) -> void:
	if order == "follow" and is_instance_valid(player):
		# По приказу идёт за хозяином, работу бросает.
		if global_position.distance_to(player.global_position) > 3.0:
			_state = "follow"
			_swing = 0.0
			_move_towards(player.global_position, 2.25, _delta)
			return
		_state = "idle"
		velocity = Vector3.ZERO
		return
	if _should_rest() and cargo <= 0:
		# Ночь: ложимся на соломенную постилку в кибитке или доме.
		var camp := _flag_node()
		if _sleep_slot == Vector3.ZERO:
			_sleep_slot = camp.call("claim_sleep_slot", self)
			if _sleep_slot == Vector3.ZERO: _sleep_slot = camp.call("_rest_spot")
		if global_position.distance_to(_sleep_slot) > 0.7:
			_state = "rest_walk"
			_move_towards(_sleep_slot, 1.5 if not hungry else 1.1, _delta)
			return
		_state = "sleep"
		velocity = Vector3.ZERO
		_lie_down(_delta)
		return
	_wake_up()
	if _sleep_slot != Vector3.ZERO:
		var camp_now := _flag_node()
		if camp_now != null and camp_now.has_method("release_sleep_slot"):
			camp_now.call("release_sleep_slot", self)
		_sleep_slot = Vector3.ZERO
	if cargo > 0:
		# Несём к флагу поселения, если он есть, иначе к игроку.
		var drop := _deposit_point()
		if global_position.distance_to(drop) > 2.2:
			_state = "carry"
			_move_towards(drop, 1.95, _delta)
			return
		_deposit()
		return
	# Ищем ближайшее дерево/валун.
	if _target == Vector3.ZERO or _state != "chop":
		var spot := _nearest_resource()
		if spot == Vector3.ZERO:
			_state = "idle"
			_move_towards(home, 1.55, _delta)
			return
		_target = spot
		_chop_elapsed = 0.0
	if global_position.distance_to(_target) > 1.9:
		_state = "walk"
		_move_towards(_target, 2.10, _delta)
		return
	if _state != "chop":
		_state = "chop"
		_chop_elapsed = 0.0
		_swing = 0.0
	velocity = Vector3.ZERO
	var previous_swing := _swing
	_swing = fmod(_swing + _delta * TAU / 0.65, TAU)
	if previous_swing < PI and _swing >= PI:
		# Щепки и искры возникают при видимом контакте инструмента.
		if is_instance_valid(props) and props.has_method("chop_feedback"):
			props.call("chop_feedback", _target + Vector3.UP * 1.1, resource_kind())
	# Добыча одного дерева или камня занимает ровно 5 секунд работы,
	# но голодный житель рубит почти вдвое медленнее.
	_chop_elapsed += _delta
	if _chop_elapsed >= chop_seconds():
		_chop_elapsed = 0.0
		cargo = 3 if resource_kind() == "wood" else 2
		cargo_kind = resource_kind()
		_cargo_visual.visible = true
		_used_spot = _target
		_target = Vector3.ZERO


func _warrior_step(delta: float) -> void:
	if hungry: delta *= 0.75
	var foe := _nearest_animal()
	if is_instance_valid(foe):
		var distance := global_position.distance_to((foe as Node3D).global_position)
		if distance <= 2.6:
			_state = "fight"
			velocity = Vector3.ZERO
			_face_towards((foe as Node3D).global_position, delta)
			if _attack_cd <= 0.0:
				_attack_cd = 1.1
				_attack_landed = false
			if not _attack_landed and _attack_cd <= 0.55:
				_attack_landed = true
				if foe.has_method("take_hit"):
					foe.call("take_hit", (foe as Node3D).global_position + Vector3.UP * 0.8, 12.0, "sword", 6.0)
			return
		_state = "fight"
		_move_towards((foe as Node3D).global_position, 2.65, delta)
		return
	# Иначе: «работать» - своё место, «охранять» - лагерь, «за мной» - игрок.
	var guard := home
	if order == "guard": guard = _deposit_point()
	if order == "follow" and is_instance_valid(player):
		guard = player.global_position
	if global_position.distance_to(guard) > 4.0:
		_state = "guard"
		_move_towards(guard, 2.0, delta)
	else:
		_state = "idle"
		velocity = Vector3.ZERO


func _move_towards(point: Vector3, speed: float, delta: float) -> void:
	var offset := point - global_position
	offset.y = 0.0
	if offset.length() < 0.6:
		velocity.x = 0.0
		velocity.z = 0.0
		return
	var desired := offset.normalized()
	# Упёрлись - сначала обходим выбранной стороной, потом пробуем ещё раз.
	if _detour_time > 0.0:
		_detour_time -= delta
		var side := _detour - global_position
		side.y = 0.0
		if side.length() > 0.5: desired = side.normalized()
		else: _detour_time = 0.0
	elif _avoid_time > 0.0:
		_avoid_time -= delta
		desired = _avoid_dir
	var dir := _free_direction(desired)
	if dir.distance_to(desired) > 0.01:
		_avoid_dir = dir
		_avoid_time = 0.5
	if hungry: speed *= 0.75
	velocity.x = dir.x * speed
	velocity.z = dir.z * speed
	velocity.y = -1.0
	_face_towards(global_position + dir, delta)
	move_and_slide()
	# Застревание: если почти не двигаемся - обход по дуге в сторону.
	var moved := Vector2(velocity.x, velocity.z).length() * delta
	if is_on_wall() or moved < 0.002:
		_stuck_time += delta
	else:
		_stuck_time = maxf(0.0, _stuck_time - delta * 2.0)
	if _stuck_time > 0.7:
		_stuck_time = 0.0
		_avoid_side = -_avoid_side
		_detour = global_position + desired.cross(Vector3.UP) * (3.2 * _avoid_side)
		_detour_time = 1.1


## Ищем свободное направление веером лучей на двух высотах.
## Лучи, попавшие в пологий грунт, преградой не считаются.
func _free_direction(desired: Vector3) -> Vector3:
	var space := get_world_3d().direct_space_state
	if space == null: return desired
	var offsets := [0.0, 0.35, -0.35, 0.7, -0.7, 1.1, -1.1, 1.55, -1.55]
	for height: float in [0.55, 1.15]:
		var origin := global_position + Vector3.UP * height
		for offset: float in offsets:
			var dir := desired.rotated(Vector3.UP, float(offset))
			var query := PhysicsRayQueryParameters3D.create(origin, origin + dir * 2.2, 1, [get_rid(), player.get_rid() if is_instance_valid(player) else get_rid()])
			var hit := space.intersect_ray(query)
			if hit.is_empty(): return dir
			var normal: Vector3 = hit.get("normal", Vector3.UP)
			if normal.y < 0.55: return dir
	return desired.rotated(Vector3.UP, _avoid_side * PI * 0.5)

func _face_towards(point: Vector3, delta: float) -> void:
	var offset := point - global_position
	offset.y = 0.0
	if offset.length_squared() < 0.0001: return
	rotation.y = lerp_angle(rotation.y, atan2(-offset.x, -offset.z), clampf(delta * 6.0, 0.0, 1.0))


func _nearest_resource() -> Vector3:
	if not is_instance_valid(props) or not props.has_method("resource_spots"):
		return Vector3.ZERO
	var spots: Array = props.call("resource_spots", resource_kind())
	var best := Vector3.ZERO
	var best_distance := 60.0
	for spot: Vector3 in spots:
		# Только что срубленное дерево пропускаем, если есть другие.
		if _used_spot != Vector3.ZERO and spot.distance_to(_used_spot) < 1.0 and spots.size() > 1:
			continue
		var distance := global_position.distance_to(spot)
		if distance < best_distance:
			best_distance = distance
			best = spot
	return best


## Ближайший живой разбойник в радиусе охраны.
func _nearest_bandit() -> Node3D:
	var best: Node3D = null
	var best_distance := 18.0
	for node: Node in get_tree().get_nodes_in_group("bandit60"):
		if not (node is Node3D) or bool(node.get("dead")): continue
		var distance := global_position.distance_to((node as Node3D).global_position)
		if distance < best_distance:
			best_distance = distance
			best = node as Node3D
	return best


func _nearest_animal() -> Node3D:
	var best: Node3D = null
	var best_distance := 14.0
	for node: Node in get_tree().get_nodes_in_group("animals60"):
		if not (node is Node3D): continue
		if bool(node.get("dead")): continue
		var distance := global_position.distance_to((node as Node3D).global_position)
		if distance < best_distance:
			best_distance = distance
			best = node as Node3D
	return best


func _flag_node() -> Node3D:
	for node: Node in get_tree().get_nodes_in_group("territory60"):
		if node is Node3D:
			return node as Node3D
	return null


func _deposit_point() -> Vector3:
	var flag := _flag_node()
	if is_instance_valid(flag): return flag.global_position
	return home


func _deposit() -> void:
	if cargo <= 0: return
	delivered_total += cargo
	var flag := _flag_node()
	var delivered := false
	if is_instance_valid(flag) and flag.has_method("deposit_from_worker"):
		delivered = bool(flag.call("deposit_from_worker", cargo_kind, cargo))
	if not delivered and is_instance_valid(inventory) and inventory.has_method("add_resource"):
		inventory.call("add_resource", cargo_kind, cargo)
	if is_instance_valid(inventory) and inventory.has_method("notify"):
		inventory.call("notify", "%s принёс %d %s" % [role_title(), cargo,
			"дерева" if cargo_kind == "wood" else "камня"], true)
	cargo = 0
	_cargo_visual.visible = false
	_timer = 0.0
	_target = Vector3.ZERO
	_state = "idle"


## Табличка над головой: чем занят житель. Рисуется в экранных координатах
## рамкой на пергаменте, чтобы текст не мылился TAA.
func plate_text() -> String:
	return "%s · %s" % [role_title().to_upper(), plate_state_word()]


func chop_seconds() -> float:
	return CHOP_SECONDS * (1.8 if hungry else 1.0)


func plate_state_word() -> String:
	if hungry and _state != "sleep": return "ГОЛОДЕН"
	match _state:
		"sleep": return "СПИТ"
		"rest_walk": return "ИДЁТ СПАТЬ"
		"chop", "walk", "carry": return "РАБОТАЕТ"
		"fight": return "В БОЮ"
		"guard": return "ОХРАНЯЕТ"
		"follow": return "ЗА ХОЗЯИНОМ"
	if cargo > 0: return "НЕСЁТ ГРУЗ"
	return "ОТДЫХАЕТ"


func _build_plate() -> void:
	if is_instance_valid(_plate): return
	var layer := CanvasLayer.new()
	layer.layer = 4
	add_child(layer)
	_plate_layer = layer
	_plate = PanelContainer.new()
	_plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.957, 0.898, 0.776, 0.92)
	style.border_color = Color("8d6942")
	style.set_border_width_all(2)
	style.set_corner_radius_all(8)
	style.shadow_color = Color(0.05, 0.04, 0.03, 0.45)
	style.shadow_size = 5
	style.content_margin_left = 8
	style.content_margin_right = 8
	style.content_margin_top = 2
	style.content_margin_bottom = 2
	_plate.add_theme_stylebox_override("panel", style)
	_zzz = Label.new()
	_zzz.text = "z Z z"
	_zzz.add_theme_font_size_override("font_size", 18)
	_zzz.add_theme_color_override("font_color", Color("f4e7c8"))
	_zzz.add_theme_color_override("font_outline_color", Color("2a2118"))
	_zzz.add_theme_constant_override("outline_size", 4)
	_zzz.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_zzz.visible = false
	layer.add_child(_zzz)
	_plate_label = Label.new()
	_plate_label.add_theme_font_size_override("font_size", 12)
	_plate_label.add_theme_color_override("font_color", Color("34281d"))
	_plate_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_plate.add_child(_plate_label)
	layer.add_child(_plate)


func _update_plate() -> void:
	if not is_inside_tree(): return
	if not is_instance_valid(_plate): _build_plate()
	if not is_instance_valid(_plate): return
	var camera := get_viewport().get_camera_3d() if get_viewport() != null else null
	if camera == null:
		_plate.visible = false
		if is_instance_valid(_zzz): _zzz.visible = false
		return
	var anchor := global_position + Vector3.UP * 2.45
	var distance := camera.global_position.distance_to(global_position)
	if not hired or camera.is_position_behind(anchor) or distance > 13.0 \
			or (_dialog != null and _dialog.visible):
		_plate.visible = false
		if is_instance_valid(_zzz): _zzz.visible = false
		return
	var to_player := 999.0
	if is_instance_valid(player):
		to_player = global_position.distance_to(player.global_position)
	var screen := camera.unproject_position(anchor)
	# Вплотную табличку прячем: там висит подсказка «E — поговорить».
	_plate.visible = to_player >= 3.8
	if _plate.visible:
		_plate_label.text = plate_text()
		_plate_label.add_theme_color_override("font_color",
			Color("2c5a2f") if plate_state_word() == "РАБОТАЕТ" else
			Color("7a5a20") if plate_state_word() == "ОТДЫХАЕТ" else
			Color("8a3520") if plate_state_word() == "В БОЮ" else Color("34281d"))
		_plate.reset_size()
		_plate.position = screen - _plate.size * 0.5
	# Спящий пускает «z Z z» вверх, буквы тают.
	if is_instance_valid(_zzz):
		var sleeping := _state == "sleep"
		_zzz.visible = sleeping
		if sleeping:
			var t := fmod(Time.get_ticks_msec() / 1000.0, 1.8) / 1.8
			_zzz.position = screen + Vector2(34.0, -22.0 - t * 36.0)
			_zzz.add_theme_color_override("font_color", Color(0.97, 0.92, 0.78, 1.0 - t))

func _animate(delta: float) -> void:
	if is_instance_valid(_medieval_visual):
		_medieval_visual.update_pose(delta, Vector3(velocity.x, 0, velocity.z),
			_state, _swing, _attack_cd)
		return
	if not is_instance_valid(_body_pivot): return
	var walking := Vector2(velocity.x, velocity.z).length() > 0.2
	if _arms.size() >= 2:
		if _state == "chop" or (_state == "fight" and _swing < 0.9):
			# Замах инструментом: правый локоть вверх, затем резко вниз.
			var swing := sin(_swing * 2.0)
			_arms[1].rotation.x = -1.5 + swing * 1.9
			_arms[0].rotation.x = -0.2 - swing * 0.3
			_swing += delta * 7.0
		else:
			var step := sin(_bob * 6.0) * (0.5 if walking else 0.0)
			_arms[0].rotation.x = lerp_angle(_arms[0].rotation.x, -step, clampf(delta * 8.0, 0.0, 1.0))
			_arms[1].rotation.x = lerp_angle(_arms[1].rotation.x, step, clampf(delta * 8.0, 0.0, 1.0))
	_body_pivot.position.y = absf(sin(_bob * (6.0 if walking else 2.0))) * (0.05 if walking else 0.01)
	if is_instance_valid(_head):
		_head.rotation.x = 0.2 if _state == "chop" else 0.0


# ---------------------------------------------------------------- диалог и наём

func prompt() -> Dictionary:
	if dead: return {}
	if not is_instance_valid(player) or (_dialog != null and _dialog.visible): return {}
	if global_position.distance_to(player.global_position) > 3.0: return {}
	var label := "%s · %s" % [role_title(), "нанят" if hired else "поговорить"]
	return {"owner": "villager60", "key": "E", "label": label,
		"world": global_position + Vector3.UP * 2.0}


func _unhandled_input(event: InputEvent) -> void:
	if not is_instance_valid(player): return
	if not (event is InputEventKey) or not event.pressed or event.echo: return
	var key := (event as InputEventKey).keycode
	if key == KEY_E and not (_dialog != null and _dialog.visible):
		if global_position.distance_to(player.global_position) <= 3.0:
			open_dialog()
			get_viewport().set_input_as_handled()
	elif key == KEY_ESCAPE:
		if _dialog != null and _dialog.visible:
			close_dialog()
			get_viewport().set_input_as_handled()


func open_dialog() -> void:
	var conversation := get_node_or_null("NpcConversation01")
	if conversation != null:
		conversation.call("open")
		return
	_build_dialog()
	var lines: Array[String] = []
	lines.append("%s из поселения." % role_title())
	if is_worker():
		lines.append("Работаю сам: иду к %s, добываю и несу на склад поселения." %
			("деревьям" if resource_kind() == "wood" else "валунам"))
	else:
		lines.append("Держу охрану: бью волков и медведей рядом с поселением.")
	if hired:
		lines.append("Я уже на службе. Приказ: %s." % order_title())
	elif not settlement_exists():
		lines.append("У тебя ещё нет своего поселения. Поставь лагерь, тогда я смогу наняться.")
	elif free_beds() <= 0:
		lines.append("В лагере нет свободных мест. Построй кибитку — в ней живут двое.")
	else:
		lines.append("Наём стоит %d монет. Свободных мест: %d." % [hire_price(), free_beds()])
	_dialog_title.text = role_title()
	_dialog_text.text = "\n".join(lines)
	_hire_button.disabled = hired
	if is_instance_valid(_reason_label):
		var blocker := hire_blocker()
		_reason_label.text = ("НЕЛЬЗЯ: %s" % blocker.to_upper()) if blocker != "" else ""
		_reason_label.visible = blocker != "" and not hired
	_hire_button.text = "НАНЯТ" if hired else "НАНЯТЬ · %d ₡" % hire_price()
	if is_instance_valid(_order_row): _order_row.visible = hired
	if is_instance_valid(_hire_button): _hire_button.visible = not hired
	if is_instance_valid(_order_label):
		_order_label.text = "ПРИКАЗ" if hired else ""
		_order_label.visible = hired
	if is_instance_valid(_dialog_role):
		_dialog_role.text = ("ЖИТЕЛЬ ПОСЕЛЕНИЯ · НАНЯТ" if hired else "ЖИТЕЛЬ ПОСЕЛЕНИЯ · НЕ НАНЯТ")
	for key: String in _order_buttons:
		var button: Button = _order_buttons[key]
		if not is_instance_valid(button): continue
		var chosen := key == order
		button.add_theme_stylebox_override("normal",
			_button_style("f2d79a" if chosen else "e5d3ac", "d99027" if chosen else "b99b6a"))
		button.add_theme_color_override("font_color",
			Color("1f1a12") if chosen else Color("3a2f22"))
	_dialog.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


## Закрытие диалога по ESC/E ловим в _input: если какой-то HUD перехватил
## событие раньше, _unhandled_input до нас не доходит.
func _input(event: InputEvent) -> void:
	if _dialog == null or not _dialog.visible: return
	if not (event is InputEventKey) or not event.pressed or event.echo: return
	var key := (event as InputEventKey).keycode
	if key == KEY_ESCAPE or key == KEY_E:
		close_dialog()
		if is_instance_valid(player) and player.has_method("set_mouse_captured"):
			player.call("set_mouse_captured", true)
		get_viewport().set_input_as_handled()


func is_dialog_open() -> bool:
	return _dialog != null and _dialog.visible


func close_dialog() -> void:
	if _dialog != null: _dialog.visible = false


func _can_afford() -> bool:
	if not is_instance_valid(inventory): return false
	return int(inventory.call("count", "coins")) >= hire_price()


## Почему наняться нельзя прямо сейчас. Пустая строка - можно.
func hire_blocker() -> String:
	if hired: return "уже нанят"
	if not settlement_exists(): return "требуется лагерь"
	if free_beds() <= 0: return "нет свободных мест: построй кибитку (2 места)"
	if not is_instance_valid(inventory): return "нет инвентаря"
	if int(inventory.call("count", "coins")) < hire_price():
		return "не хватает %d монет" % (hire_price() - int(inventory.call("count", "coins")))
	return ""


func hire() -> bool:
	if hired: return false
	var blocker := hire_blocker()
	if blocker != "":
		if is_instance_valid(inventory) and inventory.has_method("notify"):
			inventory.call("notify", "Нельзя нанять: %s" % blocker, false)
		if is_instance_valid(_reason_label):
			_reason_label.text = "НЕЛЬЗЯ: %s" % blocker.to_upper()
			_reason_label.visible = true
		return false
	if not bool(inventory.call("spend_resource", "coins", hire_price())): return false
	hired = true
	if inventory.has_method("notify"):
		inventory.call("notify", "%s нанят за %d монет" % [role_title(), hire_price()], true)
	if _dialog != null: _dialog.visible = false
	return true


func _build_dialog() -> void:
	if is_instance_valid(_dialog): return
	_ui = CanvasLayer.new()
	_ui.layer = 60
	add_child(_ui)
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(root)
	_dialog = PanelContainer.new()
	_dialog.set_anchors_preset(Control.PRESET_CENTER)
	_dialog.position = Vector2(-290, -250)
	_dialog.custom_minimum_size = Vector2(580, 500)
	var style := StyleBoxFlat.new()
	style.bg_color = Color("f3e4c2")
	style.border_color = Color("8d6942")
	style.set_border_width_all(3)
	style.set_corner_radius_all(16)
	style.shadow_color = Color(0.05, 0.04, 0.03, 0.55)
	style.shadow_size = 16
	_dialog.add_theme_stylebox_override("panel", style)
	root.add_child(_dialog)
	var margin := MarginContainer.new()
	for side: String in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		margin.add_theme_constant_override(side, 22)
	_dialog.add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	margin.add_child(column)
	# Шапка: имя роли и подпись.
	_dialog_title = Label.new()
	_dialog_title.add_theme_font_size_override("font_size", 26)
	_dialog_title.add_theme_color_override("font_color", Color("33261a"))
	column.add_child(_dialog_title)
	_dialog_role = Label.new()
	_dialog_role.add_theme_font_size_override("font_size", 12)
	_dialog_role.add_theme_color_override("font_color", Color("8a6a33"))
	column.add_child(_dialog_role)
	column.add_child(_rule())
	# Реплика в рамке.
	var speech := PanelContainer.new()
	var speech_style := StyleBoxFlat.new()
	speech_style.bg_color = Color("fbf1d8")
	speech_style.border_color = Color("dcc79c")
	speech_style.set_border_width_all(1)
	speech_style.set_corner_radius_all(10)
	speech_style.content_margin_left = 12
	speech_style.content_margin_right = 12
	speech_style.content_margin_top = 10
	speech_style.content_margin_bottom = 10
	speech.add_theme_stylebox_override("panel", speech_style)
	column.add_child(speech)
	_dialog_text = Label.new()
	_dialog_text.add_theme_font_size_override("font_size", 14)
	_dialog_text.add_theme_color_override("font_color", Color("4a3b2a"))
	_dialog_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_dialog_text.custom_minimum_size = Vector2(0, 96)
	speech.add_child(_dialog_text)
	_hire_button = Button.new()
	_hire_button.custom_minimum_size = Vector2(0, 46)
	_hire_button.add_theme_font_size_override("font_size", 16)
	_hire_button.add_theme_color_override("font_color", Color("f6ecd6"))
	_hire_button.pressed.connect(func() -> void: hire())
	column.add_child(_hire_button)
	_reason_label = Label.new()
	_reason_label.add_theme_font_size_override("font_size", 12)
	_reason_label.add_theme_color_override("font_color", Color("8a3520"))
	_reason_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_reason_label.visible = false
	column.add_child(_reason_label)
	# Приказы: всегда все три, текущий подсвечен.
	_order_label = Label.new()
	_order_label.add_theme_font_size_override("font_size", 12)
	_order_label.add_theme_color_override("font_color", Color("6b5637"))
	column.add_child(_order_label)
	_order_row = HBoxContainer.new()
	_order_row.add_theme_constant_override("separation", 10)
	column.add_child(_order_row)
	_order_buttons.clear()
	for entry: Array in [["work", "РАБОТАТЬ"], ["follow", "ЗА МНОЙ"], ["guard", "ОХРАНЯТЬ"]]:
		var order_button := Button.new()
		order_button.text = str(entry[1])
		order_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		order_button.custom_minimum_size = Vector2(0, 40)
		order_button.add_theme_font_size_override("font_size", 14)
		order_button.add_theme_stylebox_override("normal", _button_style("e5d3ac", "b99b6a"))
		order_button.add_theme_stylebox_override("hover", _button_style("f6e3b8", "d99027"))
		order_button.add_theme_stylebox_override("pressed", _button_style("f6e3b8", "d99027"))
		order_button.add_theme_color_override("font_color", Color("2c2118"))
		order_button.add_theme_color_override("font_hover_color", Color("1d1710"))
		order_button.add_theme_color_override("font_pressed_color", Color("1d1710"))
		order_button.add_theme_color_override("font_focus_color", Color("1d1710"))
		order_button.pressed.connect(func() -> void:
			set_order(str(entry[0]))
			open_dialog() )
		_order_row.add_child(order_button)
		_order_buttons[str(entry[0])] = order_button
	_order_row.visible = false
	column.add_child(_rule())
	var close := Button.new()
	close.text = "УЙТИ"
	close.custom_minimum_size = Vector2(0, 40)
	close.add_theme_font_size_override("font_size", 14)
	close.add_theme_stylebox_override("normal", _button_style("dcc9a3", "a98a5e"))
	close.add_theme_stylebox_override("hover", _button_style("e8d5ad", "8d6942"))
	close.add_theme_color_override("font_color", Color("2c2118"))
	close.add_theme_color_override("font_hover_color", Color("1d1710"))
	close.add_theme_color_override("font_pressed_color", Color("1d1710"))
	close.pressed.connect(func() -> void: close_dialog())
	column.add_child(close)
	_dialog.visible = false


func _rule() -> ColorRect:
	var rule := ColorRect.new()
	rule.color = Color("c9b088")
	rule.custom_minimum_size = Vector2(0, 1)
	return rule


func _button_style(background: String, border: String) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(background)
	style.border_color = Color(border)
	style.set_border_width_all(2)
	style.set_corner_radius_all(9)
	return style


## Человеческое состояние для панели лагеря.
func status_text() -> String:
	if is_instance_valid(_dialogue_enemy): return "злится и атакует"
	if dialogue_motion == "follow": return "следует за собеседником"
	if dialogue_motion == "hold": return "стоит на месте"
	if not hired: return "не нанят"
	if order == "follow" and is_instance_valid(player) and global_position.distance_to(player.global_position) > 3.0:
		return "идёт за хозяином"
	match _state:
		"sleep": return "спит"
		"rest_walk": return "идёт спать"
		"chop": return "рубит %s" % ("дерево" if resource_kind() == "wood" else "камень")
		"carry": return "несёт %d %s" % [cargo, "дерева" if cargo_kind == "wood" else "камня"]
		"walk": return "идёт к ресурсу"
		"fight": return "бьёт зверя"
		"guard": return "охраняет лагерь"
		"follow": return "идёт за хозяином"
	if cargo > 0: return "несёт %d" % cargo
	return "отдыхает"


func snapshot() -> Dictionary:
	return {"ok": true, "role": role, "hired": hired, "state": _state,
		"cargo": cargo, "cargo_kind": cargo_kind, "position": str(global_position),
		"delivered": delivered_total, "order": order}
