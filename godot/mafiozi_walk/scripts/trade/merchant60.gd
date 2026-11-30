extends CharacterBody3D
## DSH_MERCHANT60: торговец, который ходит по поселению.
## Подошёл, нажал E — окно обмена в стиле кузницы: слева мой инвентарь,
## справа слоты торговца. Клик по моему ресурсу — продать 1, клик по товару
## торговца — купить 1. Shift+клик — всё. Цены динамические: чем больше
## продаёшь, тем дешевле; у торговца свой запас, он растёт от твоих продаж.

const ResourceInventoryScript = preload("res://scripts/inventory/resource_inventory.gd")
const ResourceIcon = preload("res://scripts/inventory/resource_item_icon.gd")
const TradePanel = preload("res://scripts/trade/merchant_trade61.gd")

const GROUP := "merchant60"
## Базовая цена за единицу. Ключа нет - ресурс не покупают.
const BASE_PRICES := {
	"wood": 3, "stone": 5, "iron": 12,
	"wolf_meat": 4, "wolf_pelt": 8,
	"bear_meat": 6, "bear_pelt": 14,
	"boar_meat": 5, "boar_pelt": 9,
}
const FLOOR_MULTIPLIER := 0.40
const DROP_PER_UNIT := 0.03
const REGROW_PER_SECOND := 0.012
const START_STOCK := {"wood": 5, "stone": 5, "iron": 3}
const ITEM_PRICES := {"hatchet": 18, "sword": 38, "axe": 48, "mace": 32,
	"sledge": 44, "spear": 28, "bow": 42, "shield": 34,
	"armor_helm": 35, "armor_body": 75, "armor_pants": 45, "armor_boots": 30}

var player: Node3D
var inventory: Node
var home := Vector3.ZERO
var price_multiplier: Dictionary = {}
var stock: Dictionary = {}
var item_stock: Dictionary = {}
var health := 120.0
var dead := false
var coins_sold := 0
var coins_spent := 0

var _ui: CanvasLayer
var _window: PanelContainer
var _my_grid: GridContainer
var _his_grid: GridContainer
var _balance: Label
var _my_count: Label
var _his_count: Label
var _open := false
var _wander_target := Vector3.ZERO
var _wander_wait := 0.0
var _avoid_side := 1.0
var _avoid_dir := Vector3.ZERO
var _avoid_time := 0.0
var _stuck_time := 0.0
var _bob := 0.0
var _head: Node3D
var _hands: Array[Node3D] = []
var _trade_panel: StaticBody3D


func install(at: Vector3, player_node: Node3D, inventory_node: Node) -> Dictionary:
	player = player_node
	inventory = inventory_node
	home = at
	global_position = at
	collision_layer = 1
	collision_mask = 1
	for id: String in BASE_PRICES.keys():
		price_multiplier[id] = 1.0
		stock[id] = int(START_STOCK.get(id, 0))
	_build_model()
	_trade_panel = TradePanel.new() as StaticBody3D
	_trade_panel.name = "MerchantTradePanel"
	add_child(_trade_panel)
	_trade_panel.call("bind", self, player, inventory)
	add_to_group(GROUP)
	return {"ok": true, "pos": str(at), "prices": BASE_PRICES.size()}


# ---------------------------------------------------------------- модель

func _build_model() -> void:
	var coat := StandardMaterial3D.new()
	coat.albedo_color = Color("4a3a6a")
	coat.roughness = 0.85
	var skin := StandardMaterial3D.new()
	skin.albedo_color = Color("c99a6b")
	skin.roughness = 0.7
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color("2b2320")
	dark.roughness = 0.8
	var body := MeshInstance3D.new()
	var capsule := CapsuleMesh.new()
	capsule.radius = 0.28
	capsule.height = 0.95
	body.mesh = capsule
	body.material_override = coat
	body.position.y = 0.62
	add_child(body)
	var belt := MeshInstance3D.new()
	var belt_mesh := CylinderMesh.new()
	belt_mesh.top_radius = 0.30
	belt_mesh.bottom_radius = 0.30
	belt_mesh.height = 0.10
	belt.mesh = belt_mesh
	belt.material_override = dark
	belt.position.y = 0.62
	add_child(belt)
	_head = Node3D.new()
	_head.position.y = 1.24
	add_child(_head)
	var skull := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.16
	sphere.height = 0.30
	skull.mesh = sphere
	skull.material_override = skin
	_head.add_child(skull)
	var hat := MeshInstance3D.new()
	var brim := CylinderMesh.new()
	brim.top_radius = 0.24
	brim.bottom_radius = 0.26
	brim.height = 0.05
	hat.mesh = brim
	hat.material_override = dark
	hat.position.y = 0.17
	_head.add_child(hat)
	var crown := MeshInstance3D.new()
	var crown_mesh := CylinderMesh.new()
	crown_mesh.top_radius = 0.13
	crown_mesh.bottom_radius = 0.16
	crown_mesh.height = 0.16
	crown.mesh = crown_mesh
	crown.material_override = dark
	crown.position.y = 0.27
	_head.add_child(crown)
	for side in [-1.0, 1.0]:
		var hand := MeshInstance3D.new()
		var hand_mesh := SphereMesh.new()
		hand_mesh.radius = 0.07
		hand_mesh.height = 0.12
		hand.mesh = hand_mesh
		hand.material_override = skin
		hand.position = Vector3(0.34 * side, 0.70, 0.0)
		add_child(hand)
		_hands.append(hand)
	var shape := CollisionShape3D.new()
	var collider := CapsuleShape3D.new()
	collider.radius = 0.32
	collider.height = 1.35
	shape.shape = collider
	shape.position.y = 0.7
	add_child(shape)


# ---------------------------------------------------------------- поведение

func _process(delta: float) -> void:
	_bob += delta
	for index in _hands.size():
		var hand := _hands[index]
		if not is_instance_valid(hand): continue
		hand.position.y = 0.70 + sin(_bob * 2.0 + float(index) * PI) * 0.02
	if is_instance_valid(_head):
		_head.rotation.y = sin(_bob * 0.6) * 0.25
	for id: String in price_multiplier.keys():
		price_multiplier[id] = minf(1.0, float(price_multiplier[id]) + REGROW_PER_SECOND * delta)
	if _open:
		# Пересборка раз в кадр ломала клики: кнопка исчезала между нажатием и
		# отпусканием. Обновляем только баланс, а сетку - по событиям.
		if is_instance_valid(_balance) and is_instance_valid(inventory):
			_balance.text = "%d ₡" % int(inventory.call("count", "coins"))
		return
	_wander(delta)


func _wander(delta: float) -> void:
	_wander_wait = maxf(0.0, _wander_wait - delta)
	if _wander_wait <= 0.0:
		var angle := randf() * TAU
		var reach := randf_range(1.5, 5.0)
		_wander_target = home + Vector3(cos(angle) * reach, 0.0, sin(angle) * reach)
		_wander_wait = randf_range(3.0, 7.0)
	var offset := _wander_target - global_position
	offset.y = 0.0
	if offset.length() < 0.6:
		velocity.x = 0.0
		velocity.z = 0.0
		return
	var speed := 0.9
	var desired := offset.normalized()
	if _avoid_time > 0.0:
		_avoid_time -= delta
		desired = _avoid_dir
	var dir := _free_direction(desired)
	if dir.distance_to(desired) > 0.01:
		_avoid_dir = dir
		_avoid_time = 0.6
	velocity.x = dir.x * speed
	velocity.z = dir.z * speed
	rotation.y = lerp_angle(rotation.y, atan2(-dir.x, -dir.z), clampf(delta * 4.0, 0.0, 1.0))
	velocity.y -= 9.8 * delta
	move_and_slide()
	if is_on_wall():
		_stuck_time += delta
		if _stuck_time > 0.8:
			_stuck_time = 0.0
			_avoid_side = -_avoid_side
	else:
		_stuck_time = 0.0

## Обход препятствий: лучи вперёд, при преграде - вбок.
func _free_direction(desired: Vector3) -> Vector3:
	var space := get_world_3d().direct_space_state
	if space == null: return desired
	var offsets := [0.0, 0.35, -0.35, 0.7, -0.7, 1.1, -1.1, 1.55, -1.55]
	for height: float in [0.55, 1.15]:
		var origin := global_position + Vector3.UP * height
		for offset: float in offsets:
			var dir := desired.rotated(Vector3.UP, float(offset))
			var query := PhysicsRayQueryParameters3D.create(origin, origin + dir * 2.2, 1, [get_rid()])
			var hit := space.intersect_ray(query)
			if hit.is_empty(): return dir
			var normal: Vector3 = hit.get("normal", Vector3.UP)
			if normal.y < 0.55: return dir
	return desired.rotated(Vector3.UP, _avoid_side * PI * 0.5)


# ---------------------------------------------------------------- цены

func price_of(id: String) -> int:
	if not BASE_PRICES.has(id): return 0
	var base := float(BASE_PRICES[id])
	return maxi(1, roundi(base * float(price_multiplier.get(id, 1.0))))


func buy_price(id: String) -> int:
	if not BASE_PRICES.has(id): return 0
	return maxi(2, roundi(float(BASE_PRICES[id]) * 1.8))


func item_sell_price(id: String) -> int:
	if id in ["none", "building_plan"]: return 0
	return int(ITEM_PRICES.get(id, 45))


func item_buy_price(id: String) -> int:
	return roundi(float(item_sell_price(id)) * 1.8)


func quote(id: String, amount: int) -> int:
	if not BASE_PRICES.has(id) or amount <= 0: return 0
	var multiplier := float(price_multiplier.get(id, 1.0))
	var base := float(BASE_PRICES[id])
	var total := 0.0
	for index in amount:
		total += base * multiplier
		multiplier = maxf(FLOOR_MULTIPLIER, multiplier - DROP_PER_UNIT)
	return roundi(total)


func sell(id: String, amount: int) -> Dictionary:
	if not BASE_PRICES.has(id) or amount <= 0: return {"ok": false, "reason": "bad_item"}
	if not is_instance_valid(inventory): return {"ok": false, "reason": "no_inventory"}
	var have := int(inventory.call("count", id))
	amount = mini(amount, have)
	if amount <= 0: return {"ok": false, "reason": "empty"}
	var total := quote(id, amount)
	if not bool(inventory.call("spend_resource", id, amount)):
		return {"ok": false, "reason": "spend"}
	inventory.call("add_resource", "coins", total)
	stock[id] = int(stock.get(id, 0)) + amount
	var multiplier := float(price_multiplier.get(id, 1.0))
	for index in amount:
		multiplier = maxf(FLOOR_MULTIPLIER, multiplier - DROP_PER_UNIT)
	price_multiplier[id] = multiplier
	coins_sold += total
	if is_instance_valid(inventory) and inventory.has_method("notify"):
		inventory.call("notify", "Продано %d %s · +%d монет" % [amount,
			str(ResourceInventoryScript.CATALOG.get(id, {}).get("title", id)), total], true)
	if _open: _refresh_rows()
	return {"ok": true, "amount": amount, "coins": total}


func buy(id: String, amount: int) -> Dictionary:
	if not BASE_PRICES.has(id) or amount <= 0: return {"ok": false, "reason": "bad_item"}
	if not is_instance_valid(inventory): return {"ok": false, "reason": "no_inventory"}
	amount = mini(amount, int(stock.get(id, 0)))
	if amount <= 0:
		if inventory.has_method("notify"):
			inventory.call("notify", "У торговца нет %s" % str(ResourceInventoryScript.CATALOG.get(id, {}).get("title", id)), false)
		return {"ok": false, "reason": "no_stock"}
	var price := buy_price(id)
	var total := price * amount
	if int(inventory.call("count", "coins")) < total:
		if inventory.has_method("notify"):
			inventory.call("notify", "Не хватает %d монет" % (total - int(inventory.call("count", "coins"))), false)
		return {"ok": false, "reason": "no_coins"}
	if not bool(inventory.call("spend_resource", "coins", total)):
		return {"ok": false, "reason": "spend"}
	inventory.call("add_resource", id, amount)
	stock[id] = int(stock.get(id, 0)) - amount
	coins_spent += total
	if inventory.has_method("notify"):
		inventory.call("notify", "Куплено %d %s · −%d монет" % [amount,
			str(ResourceInventoryScript.CATALOG.get(id, {}).get("title", id)), total], true)
	if _open: _refresh_rows()
	return {"ok": true, "amount": amount, "coins": total}


func multiplier_text(id: String) -> String:
	var multiplier := float(price_multiplier.get(id, 1.0))
	if multiplier >= 0.95: return "цена обычная"
	return "цена %d%%" % roundi(multiplier * 100.0)


# ---------------------------------------------------------------- окно

## Торговца тоже могут загрызть.
func take_hit(at: Vector3, damage: float, weapon: String = "beast", speed: float = 0.0) -> Dictionary:
	if dead: return {"ok": false}
	health = maxf(0.0, health - damage)

	if health <= 0.0:
		dead = true
		collision_layer = 0
		collision_mask = 0
		set_process(false)
		if is_instance_valid(_window): _window.visible = false
		var tween := create_tween()
		tween.tween_property(self, "rotation:x", -1.4, 0.7)
		tween.parallel().tween_property(self, "position:y", -0.5, 0.7)
		return {"ok": true, "damage": damage, "dead": true}
	return {"ok": true, "damage": damage}


func prompt() -> Dictionary:
	if not is_instance_valid(player) or _open: return {}
	if global_position.distance_to(player.global_position) > 3.0: return {}
	return {"owner": "merchant60", "key": "E", "label": "Торговец · обмен",
		"world": global_position + Vector3.UP * 2.0}


func _unhandled_input(event: InputEvent) -> void:
	if not is_instance_valid(player): return
	if not (event is InputEventKey) or not event.pressed or event.echo: return
	var key := (event as InputEventKey).keycode
	if key == KEY_E and not _open:
		if global_position.distance_to(player.global_position) <= 3.0:
			open()
			get_viewport().set_input_as_handled()
	elif key == KEY_E or key == KEY_ESCAPE:
		if _open:
			close()
			get_viewport().set_input_as_handled()


func is_open() -> bool: return _open


func open() -> bool:
	if _open: return false
	if not is_instance_valid(_trade_panel) or not bool(_trade_panel.call("open")): return false
	_open = true
	return true


## Закрытие окна по ESC/E через _input: HUD не должен перехватывать.
func _input(event: InputEvent) -> void:
	if not _open: return
	if not (event is InputEventKey) or not event.pressed or event.echo: return
	var key := (event as InputEventKey).keycode
	if key == KEY_ESCAPE or key == KEY_E:
		close()
		get_viewport().set_input_as_handled()


func close() -> bool:
	if not _open: return false
	_open = false
	if is_instance_valid(_trade_panel): _trade_panel.call("close")
	return true


func _style(background: String, border: String, radius: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(background)
	style.border_color = Color(border)
	style.set_border_width_all(2)
	style.set_corner_radius_all(radius)
	return style


func _build_ui() -> void:
	if is_instance_valid(_window): return
	_ui = CanvasLayer.new()
	_ui.layer = 60
	add_child(_ui)
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(root)
	_window = PanelContainer.new()
	_window.set_anchors_preset(Control.PRESET_CENTER)
	_window.position = Vector2(-540, -350)
	_window.custom_minimum_size = Vector2(1080, 700)
	_window.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	_window.visible = false
	root.add_child(_window)
	var margin := MarginContainer.new()
	for side: String in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		margin.add_theme_constant_override(side, 8)
	_window.add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	margin.add_child(column)
	var head := HBoxContainer.new()
	column.add_child(head)
	var title := Label.new()
	title.text = "ТОРГОВЕЦ"
	title.add_theme_font_size_override("font_size", 26)
	title.add_theme_color_override("font_color", Color("382b1f"))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	_balance = Label.new()
	_balance.add_theme_font_size_override("font_size", 20)
	_balance.add_theme_color_override("font_color", Color("8a6a33"))
	head.add_child(_balance)
	var close := Button.new()
	close.text = "×"
	close.custom_minimum_size = Vector2(36, 36)
	close.pressed.connect(func() -> void: close())
	head.add_child(close)
	var hint := Label.new()
	hint.text = "Клик по моему ресурсу — продать 1 · клик по товару торговца — купить 1 · Shift — всё"
	hint.add_theme_font_size_override("font_size", 12)
	hint.add_theme_color_override("font_color", Color("5e4a2f"))
	column.add_child(hint)
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 18)
	column.add_child(body)
	var my_panel := PanelContainer.new()
	my_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	my_panel.add_theme_stylebox_override("panel", _style("efdfbb", "c9a86a", 12))
	body.add_child(my_panel)
	var mine := _panel_body(my_panel, "МОЙ ИНВЕНТАРЬ", "клик — продать 1 · Shift — всё")
	_my_grid = mine[0]
	_my_count = mine[1]
	var his_panel := PanelContainer.new()
	his_panel.custom_minimum_size = Vector2(440, 0)
	his_panel.add_theme_stylebox_override("panel", _style("efdfbb", "c9a86a", 12))
	body.add_child(his_panel)
	var his := _panel_body(his_panel, "ТОВАР ТОРГОВЦА", "клик — купить 1 · Shift — всё")
	_his_grid = his[0]
	_his_count = his[1]
	var footer := Label.new()
	footer.text = "Цена падает, если много продаёшь, и восстанавливается со временем. Покупка дороже продажи на 80%."
	footer.add_theme_font_size_override("font_size", 12)
	footer.add_theme_color_override("font_color", Color("6b563d"))
	column.add_child(footer)


func _panel_body(panel: PanelContainer, title_text: String, hint_text: String) -> Array:
	var margin := MarginContainer.new()
	for side: String in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		margin.add_theme_constant_override(side, 14)
	panel.add_child(margin)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	margin.add_child(box)
	var title := Label.new()
	title.text = title_text
	title.add_theme_font_size_override("font_size", 18)
	title.add_theme_color_override("font_color", Color("382b1f"))
	box.add_child(title)
	var hint := Label.new()
	hint.text = hint_text
	hint.add_theme_font_size_override("font_size", 12)
	hint.add_theme_color_override("font_color", Color("8a6a33"))
	box.add_child(hint)
	var count := Label.new()
	count.add_theme_font_size_override("font_size", 12)
	count.add_theme_color_override("font_color", Color("6b563d"))
	box.add_child(count)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	scroll.add_child(grid)
	return [grid, count]


# ---------------------------------------------------------------- карточки

func _refresh_rows() -> void:
	if not is_instance_valid(_my_grid) or not is_instance_valid(_his_grid): return
	if is_instance_valid(_balance) and is_instance_valid(inventory):
		_balance.text = "%d ₡" % int(inventory.call("count", "coins"))
	var my_total := 0
	for id: String in BASE_PRICES.keys():
		my_total += int(inventory.call("count", id)) if is_instance_valid(inventory) else 0
	if is_instance_valid(_my_count): _my_count.text = "РЕСУРСОВ: %d" % my_total
	var his_total := 0
	for id: String in stock.keys(): his_total += int(stock[id])
	if is_instance_valid(_his_count): _his_count.text = "ТОВАРОВ: %d" % his_total
	_fill(_my_grid, true)
	_fill(_his_grid, false)


func _fill(grid: GridContainer, mine: bool) -> void:
	for child: Node in grid.get_children():
		grid.remove_child(child)
		child.queue_free()
	if not is_instance_valid(inventory): return
	for id: String in BASE_PRICES.keys():
		var amount := int(inventory.call("count", id)) if mine else int(stock.get(id, 0))
		if mine and amount <= 0: continue
		if not mine and amount <= 0: continue
		grid.add_child(_card(id, amount, mine))


func _card(id: String, amount: int, mine: bool) -> Control:
	var item: Dictionary = ResourceInventoryScript.CATALOG.get(id, {"title": id, "icon": "wood"})
	var button := Button.new()
	button.custom_minimum_size = Vector2(140, 128)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_stylebox_override("normal", _style("f7ecd2", "d8c39a", 9))
	var hover := _style("fff1cb", "d99027", 9)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", hover)
	button.add_theme_stylebox_override("focus", hover)
	button.tooltip_text = ("Продать %s по %d ₡" % [str(item.get("title", id)), price_of(id)]) if mine \
		else ("Купить %s за %d ₡" % [str(item.get("title", id)), buy_price(id)])
	button.pressed.connect(func() -> void:
		_press_pulse(button)
		var everything := Input.is_key_pressed(KEY_SHIFT)
		if mine:
			sell(id, amount if everything else 1)
		else:
			buy(id, amount if everything else 1) )
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side: String in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		margin.add_theme_constant_override(side, 8)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(margin)
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", 2)
	margin.add_child(box)
	var icon := ResourceIcon.new() as Control
	icon.custom_minimum_size = Vector2(0, 56)
	icon.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.call("set_kind", str(item.get("icon", "wood")))
	box.add_child(icon)
	var name_label := Label.new()
	name_label.text = str(item.get("title", id))
	name_label.add_theme_font_size_override("font_size", 13)
	name_label.add_theme_color_override("font_color", Color("34281d"))
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(name_label)
	var info := Label.new()
	info.text = "× %d · %d ₡" % [amount, price_of(id) if mine else buy_price(id)]
	info.add_theme_font_size_override("font_size", 12)
	info.add_theme_color_override("font_color", Color("8a6a33"))
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(info)
	return button


## Мягкий отклик кнопки: короткое сжатие и возврат.
func _press_pulse(control: Control) -> void:
	if not is_instance_valid(control): return
	control.pivot_offset = control.size * 0.5
	var tween := create_tween()
	tween.tween_property(control, "scale", Vector2(0.94, 0.94), 0.06)
	tween.tween_property(control, "scale", Vector2.ONE, 0.12).set_trans(Tween.TRANS_BACK)


func snapshot() -> Dictionary:
	return {"ok": true, "open": _open, "coins_sold": coins_sold, "coins_spent": coins_spent,
		"multipliers": price_multiplier.duplicate(), "stock": stock.duplicate()}
