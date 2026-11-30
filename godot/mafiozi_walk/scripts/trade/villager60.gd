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
var cargo_kind := "wood"

var _state := "idle"
var _timer := 0.0
var _target := Vector3.ZERO
var _wander_wait := 0.0
var _bob := 0.0
var _swing := 0.0
var _attack_cd := 0.0
var _attack_landed := false
var _chop_elapsed := 0.0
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
var _order_row: HBoxContainer
var _order_label: Label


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
		order = value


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
	if not is_instance_valid(player): return
	_timer += delta
	_bob += delta
	_attack_cd = maxf(0.0, _attack_cd - delta)
	if not hired:
		_wander(delta)
	elif is_worker():
		_worker_step(delta)
	else:
		_warrior_step(delta)
	_animate(delta)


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
	_chop_elapsed += _delta
	if _chop_elapsed >= CHOP_SECONDS:
		_chop_elapsed = 0.0
		cargo = 3 if resource_kind() == "wood" else 2
		cargo_kind = resource_kind()
		_cargo_visual.visible = true
		_target = Vector3.ZERO


func _warrior_step(delta: float) -> void:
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
	# Иначе держимся рядом с флагом (или с игроком).
	var guard := _deposit_point()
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
	velocity.x = offset.normalized().x * speed
	velocity.z = offset.normalized().z * speed
	_face_towards(point, delta)
	velocity.y = 0.0
	move_and_slide()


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
		var distance := global_position.distance_to(spot)
		if distance < best_distance:
			best_distance = distance
			best = spot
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
		lines.append("У тебя ещё нет своего поселения. Поставь флаг территории, тогда я смогу наняться.")
	else:
		lines.append("Наём стоит %d монет." % hire_price())
	_dialog_title.text = role_title()
	_dialog_text.text = "\n".join(lines)
	_hire_button.disabled = hired or not _can_afford() or not settlement_exists()
	_hire_button.text = "НАНЯТ" if hired else "НАНЯТЬ · %d ₡" % hire_price()
	if is_instance_valid(_order_row): _order_row.visible = hired
	if is_instance_valid(_order_label):
		_order_label.text = "ПРИКАЗ · %s" % order_title()
	_dialog.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func close_dialog() -> void:
	if _dialog != null: _dialog.visible = false


func _can_afford() -> bool:
	if not is_instance_valid(inventory): return false
	return int(inventory.call("count", "coins")) >= hire_price()


func hire() -> bool:
	if hired: return false
	if not settlement_exists():
		if is_instance_valid(inventory) and inventory.has_method("notify"):
			inventory.call("notify", "Сначала поставь флаг территории — без поселения нанимать некуда", false)
		return false
	if not _can_afford(): return false
	if not bool(inventory.call("spend_resource", "coins", hire_price())): return false
	hired = true
	if inventory.has_method("notify"):
		inventory.call("notify", "%s нанят за %d монет" % [role_title(), hire_price()], true)
	if _dialog != null: _dialog.visible = false
	return true


func _build_dialog() -> void:
	if is_instance_valid(_dialog): return
	_ui = CanvasLayer.new()
	_ui.layer = 27
	add_child(_ui)
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(root)
	_dialog = PanelContainer.new()
	_dialog.set_anchors_preset(Control.PRESET_CENTER)
	_dialog.position = Vector2(-250, -170)
	_dialog.custom_minimum_size = Vector2(500, 340)
	var style := StyleBoxFlat.new()
	style.bg_color = Color("efdfbb")
	style.border_color = Color("8d6942")
	style.set_border_width_all(3)
	style.set_corner_radius_all(14)
	style.shadow_color = Color(0.05, 0.04, 0.03, 0.5)
	style.shadow_size = 12
	_dialog.add_theme_stylebox_override("panel", style)
	root.add_child(_dialog)
	var margin := MarginContainer.new()
	for side: String in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		margin.add_theme_constant_override(side, 18)
	_dialog.add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	margin.add_child(column)
	_dialog_title = Label.new()
	_dialog_title.add_theme_font_size_override("font_size", 22)
	_dialog_title.add_theme_color_override("font_color", Color("382b1f"))
	column.add_child(_dialog_title)
	_dialog_text = Label.new()
	_dialog_text.add_theme_font_size_override("font_size", 14)
	_dialog_text.add_theme_color_override("font_color", Color("4a3b2a"))
	_dialog_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_dialog_text.custom_minimum_size = Vector2(0, 120)
	column.add_child(_dialog_text)
	_hire_button = Button.new()
	_hire_button.custom_minimum_size = Vector2(0, 44)
	_hire_button.pressed.connect(func() -> void: hire())
	column.add_child(_hire_button)
	_order_label = Label.new()
	_order_label.add_theme_font_size_override("font_size", 13)
	_order_label.add_theme_color_override("font_color", Color("6b5637"))
	column.add_child(_order_label)
	_order_row = HBoxContainer.new()
	_order_row.add_theme_constant_override("separation", 8)
	column.add_child(_order_row)
	var orders := [["work", "РАБОТАТЬ"], ["follow", "ЗА МНОЙ"], ["guard", "ОХРАНЯТЬ"]]
	if not is_worker():
		orders = [["guard", "ОХРАНЯТЬ"], ["follow", "ЗА МНОЙ"]]
	for entry: Array in orders:
		var order_button := Button.new()
		order_button.text = str(entry[1])
		order_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		order_button.custom_minimum_size = Vector2(0, 34)
		order_button.pressed.connect(func() -> void:
			set_order(str(entry[0]))
			open_dialog() )
		_order_row.add_child(order_button)
	_order_row.visible = false
	var close := Button.new()
	close.text = "УЙТИ"
	close.custom_minimum_size = Vector2(0, 38)
	close.pressed.connect(func() -> void: close_dialog())
	column.add_child(close)
	_dialog.visible = false


func snapshot() -> Dictionary:
	return {"ok": true, "role": role, "hired": hired, "state": _state,
		"cargo": cargo, "cargo_kind": cargo_kind, "position": str(global_position)}
