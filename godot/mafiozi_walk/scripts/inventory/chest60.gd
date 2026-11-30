extends StaticBody3D
## DSH_CHEST60: сундук с тремя вкладками как в арсенале — ОРУДИЕ, БРОНЯ,
## РЕСУРСЫ. Слева твоё, справа сундук. Перетаскивание мышью с призраком
## предмета, ПКМ — всё, ЛКМ по ресурсу — ползунок количества.

const ResourceInventoryScript = preload("res://scripts/inventory/resource_inventory.gd")
const ArsenalUiScript = preload("res://scripts/weapons/walk_weapon_ui.gd")
const ResourceIcon = preload("res://scripts/inventory/resource_item_icon.gd")
const ChestCard = preload("res://scripts/inventory/chest_card60.gd")
const WeaponIcon = preload("res://scripts/building/weapon_icon.gd")
const PlanIcon = preload("res://scripts/building/building_plan_icon.gd")
const ARMOR_IDS := ["armor_helm", "armor_body", "armor_pants", "armor_boots"]
const SLOTS := 9

var player: Node3D
var inventory: Node
var props: Node
var res_storage: Dictionary = {}
var item_storage: Dictionary = {}

var _ui: CanvasLayer
var _window: PanelContainer
var _left_grid: GridContainer
var _right_grid: GridContainer
var _left_count: Label
var _right_count: Label
var _tab := "resource"
var is_corpse := false
var prompt_label := "Открыть сундук"
var storage_title := "СУНДУК"
var window_title := "СУНДУК"
var _tab_buttons: Dictionary = {}
var _hint: Label3D
var _open := false
var _lid: Node3D
var _amount_popup: PanelContainer
var _slider_row: VBoxContainer
var _amount_slider: HSlider
var _amount_label: Label
var _amount_value: Label
var _amount_icon: Control
var _amount_id := ""
var _amount_from_left := true
var _amount_amount := 0
var _amount_applying := false
var _drag_id := ""
var _drag_from_left := true
var _drag_amount := 0
var _press_at := Vector2.ZERO
var _dragging := false
var _ghost: PanelContainer
var _ghost_label: Label
var _slot_positions := {"weapon":{"left":{},"right":{}},
	"armor":{"left":{},"right":{}},"resource":{"left":{},"right":{}}}
var _amount_target_slot := -1
var _amount_confirm: Button
var _lid_tween: Tween
var _preview_viewports: Dictionary = {}


## Складской API для поселения: положить/забрать ресурс без окна.
func store_resource(id: String, amount: int) -> bool:
	if amount <= 0 or not ResourceInventoryScript.CATALOG.has(id): return false
	res_storage[id] = int(res_storage.get(id, 0)) + amount
	if _open: refresh()
	return true


func take_resource(id: String, amount: int) -> bool:
	var have := int(res_storage.get(id, 0))
	if amount <= 0 or have < amount: return false
	res_storage[id] = have - amount
	if int(res_storage[id]) <= 0: res_storage.erase(id)
	if _open: refresh()
	return true


func count_stored(id: String) -> int:
	return int(res_storage.get(id, 0))


func install(at: Vector3, player_node: Node3D, inventory_node: Node, props_node: Node) -> Dictionary:
	player = player_node
	inventory = inventory_node
	props = props_node
	global_position = at
	collision_layer = 1
	collision_mask = 0
	_build_model()
	return {"ok": true, "pos": str(at)}


func _build_model() -> void:
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color("614128")
	wood.roughness = 0.92
	var plank := StandardMaterial3D.new()
	plank.albedo_color = Color("785336")
	plank.roughness = 0.94
	var inner_wood := StandardMaterial3D.new()
	inner_wood.albedo_color = Color("241910")
	var iron := StandardMaterial3D.new()
	iron.albedo_color = Color("3c3935")
	iron.roughness = 0.5
	iron.metallic = 0.65
	var body := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.92, 0.52, 0.62)
	body.mesh = box
	body.material_override = wood
	body.position.y = 0.26
	add_child(body)
	_box_part(self, "DarkInside", Vector3(0.82, 0.025, 0.52),
		Vector3(0, 0.517, 0), inner_wood)
	for row in 3:
		var y := 0.10 + float(row) * 0.15
		_box_part(self, "FrontPlank_%d" % row, Vector3(0.81, 0.135, 0.023),
			Vector3(0, y, 0.323), plank)
		_box_part(self, "BackPlank_%d" % row, Vector3(0.81, 0.135, 0.023),
			Vector3(0, y, -0.323), plank)
		for side in [-1.0, 1.0]:
			_box_part(self, "SidePlank_%d_%s" % [row, side],
				Vector3(0.024, 0.135, 0.52), Vector3(side * 0.463, y, 0), plank)
	_lid = Node3D.new()
	_lid.position = Vector3(0.0, 0.52, -0.30)
	add_child(_lid)
	var lid_mesh := MeshInstance3D.new()
	var lid_box := BoxMesh.new()
	lid_box.size = Vector3(0.96, 0.12, 0.66)
	lid_mesh.mesh = lid_box
	lid_mesh.material_override = wood
	lid_mesh.position = Vector3(0.0, 0.0, 0.31)
	_lid.add_child(lid_mesh)
	for stripe in [-1.0, 1.0]:
		_box_part(_lid, "LidStrap_%s" % stripe, Vector3(0.065, 0.025, 0.66),
			Vector3(stripe * 0.32, 0.078, 0.31), iron)
	for line in [-1, 0, 1]:
		_box_part(_lid, "LidGrain_%d" % line, Vector3(0.79, 0.01, 0.018),
			Vector3(0, 0.067, 0.31 + float(line) * 0.17), plank)
	for side in [-1.0, 1.0]:
		var band := MeshInstance3D.new()
		var band_box := BoxMesh.new()
		band_box.size = Vector3(0.07, 0.56, 0.66)
		band.mesh = band_box
		band.material_override = iron
		band.position = Vector3(0.30 * side, 0.28, 0.0)
		add_child(band)
	var lock := MeshInstance3D.new()
	var lock_box := BoxMesh.new()
	lock_box.size = Vector3(0.14, 0.12, 0.05)
	lock.mesh = lock_box
	lock.material_override = iron
	lock.position = Vector3(0.0, 0.44, 0.335)
	add_child(lock)
	var brass := StandardMaterial3D.new()
	brass.albedo_color = Color("b9934d")
	brass.metallic = 0.65
	_box_part(self, "Latch", Vector3(0.10, 0.09, 0.025),
		Vector3(0, 0.39, 0.368), brass)
	for side in [-1.0, 1.0]:
		for row in 3:
			var rivet := MeshInstance3D.new()
			var sphere := SphereMesh.new()
			sphere.radius = 0.017
			sphere.height = 0.03
			rivet.mesh = sphere
			rivet.material_override = brass
			rivet.position = Vector3(side * 0.30, 0.12 + float(row) * 0.15, 0.365)
			add_child(rivet)
	var shape := CollisionShape3D.new()
	var collider := BoxShape3D.new()
	collider.size = Vector3(0.96, 0.6, 0.66)
	shape.shape = collider
	shape.position.y = 0.3
	add_child(shape)
	set_meta("chest60", true)
	add_to_group("chest60")


func _box_part(parent: Node3D, name: String, size: Vector3, at: Vector3,
		material: Material) -> void:
	var part := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	part.mesh = mesh
	part.name = name
	part.material_override = material
	part.position = at
	parent.add_child(part)


func is_open() -> bool: return _open


## Плашка подсказки — общая с дверями и рычагами (рисует main.gd).
func prompt() -> Dictionary:
	if _open or not is_instance_valid(player): return {}
	if global_position.distance_to(player.global_position) > 2.8: return {}
	return {"owner": "chest60", "key": "E", "label": prompt_label,
		"world": global_position + Vector3.UP * 1.15}


func _process(_delta: float) -> void:
	_update_ghost()
	if not is_instance_valid(player): return
	var near := global_position.distance_to(player.global_position) < 2.8
	if not near and _open:
		close()


func _input(event: InputEvent) -> void:
	if not _open or _drag_id == "": return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT \
			and not event.pressed:
		_finish_drag()


func _unhandled_input(event: InputEvent) -> void:
	if is_corpse: return # The main scene selects one focused body in a pile.
	if not is_instance_valid(player): return
	if not (event is InputEventKey) or not event.pressed or event.echo: return
	var key := (event as InputEventKey).keycode
	if key == KEY_E and not _open:
		if global_position.distance_to(player.global_position) < 2.8:
			open()
			get_viewport().set_input_as_handled()
	elif key == KEY_E or key == KEY_ESCAPE:
		if _open:
			close()
			get_viewport().set_input_as_handled()


func open() -> bool:
	if _open: return false
	for other: Node in get_tree().get_nodes_in_group("chest60"):
		if other != self and other.has_method("is_open") and other.call("is_open"):
			other.call("close")
	_build_ui()
	_open = true
	_window.visible = true
	refresh()
	_animate_lid(true)
	if player.has_method("set_mouse_captured"): player.call("set_mouse_captured", false)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	return true


func close() -> bool:
	if not _open: return false
	_open = false
	_drag_id = ""
	_dragging = false
	_hide_ghost()
	_hide_amount_bar()
	if is_instance_valid(_window): _window.visible = false
	_animate_lid(false)
	if is_instance_valid(player) and player.has_method("set_mouse_captured"):
		player.call("set_mouse_captured", true)
	return true


func _animate_lid(opening: bool) -> void:
	if not is_instance_valid(_lid): return
	if is_instance_valid(_lid_tween) and _lid_tween.is_running(): _lid_tween.kill()
	_lid_tween = create_tween()
	_lid_tween.tween_property(_lid, "rotation:x", -1.12 if opening else 0.0, 0.48) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


# ---------------------------------------------------------------- вкладки

func _select_tab(tab_id: String) -> void:
	if tab_id == _tab:
		_update_tab_buttons()
		return
	_drag_id = ""
	_dragging = false
	_hide_ghost()
	_hide_amount_bar()
	_tab = tab_id
	_update_tab_buttons()
	refresh()


func _update_tab_buttons() -> void:
	for key: String in _tab_buttons:
		for tab: Button in _tab_buttons[key]:
			var active := key == _tab
			tab.modulate = Color.WHITE if active else Color(1, 1, 1, 0.8)
			tab.add_theme_stylebox_override("normal",
				_style("fff0ce", "c98631", 7) if active else _style("e6d7b9", "b9a073", 7))


func _item_ids() -> Array:
	var scene := get_tree().current_scene
	var host: Node = scene.get("preview_weapons") if scene != null else null
	var arsenal: Control = host.get("_walk_ui") if is_instance_valid(host) else null
	if _tab == "weapon":
		var weapons: Array = []
		var owned: Array = host.inventory.get_owned_ids() if is_instance_valid(host) \
			and is_instance_valid(host.inventory) else []
		for id: String in ArsenalUiScript.CARD_ORDER:
			if id in ["none", "building_plan"]: continue
			if ArsenalUiScript.MELEE_IDS.has(id) or id == "bow" or owned.has(id):
				weapons.append(id)
		return weapons
	if _tab == "armor":
		var armor: Array = []
		for id: String in ARMOR_IDS:
			if is_instance_valid(arsenal) and arsenal.call("pieces_has_armor", id):
				armor.append(id)
		return armor
	return []


func _ids_for(side_left: bool) -> Array:
	if _tab == "resource":
		var ids: Array = []
		for id: String in ResourceInventoryScript.CATALOG.keys():
			if _resource_amount(id, side_left) > 0:
				ids.append(id)
		return ids
	var result: Array = []
	for id: String in _item_ids():
		if side_left:
			if not _stored_in_any_chest(id): result.append(id)
		elif item_storage.has(id):
			result.append(id)
	return result


func _stored_in_any_chest(id: String) -> bool:
	for chest: Node in get_tree().get_nodes_in_group("chest60"):
		if is_instance_valid(chest) and (chest.get("item_storage") as Dictionary).has(id):
			return true
	return false


func _resource_amount(id: String, side_left: bool) -> int:
	if not side_left: return int(res_storage.get(id, 0))
	if is_instance_valid(inventory) and inventory.has_method("count"):
		return int(inventory.call("count", id))
	return 0


func _amount_of(id: String, side_left: bool) -> int:
	if _tab == "resource": return _resource_amount(id, side_left)
	if side_left: return 0 if _stored_in_any_chest(id) else 1
	return 1 if item_storage.has(id) else 0


# ---------------------------------------------------------------- перенос

func _positions(side_left: bool) -> Dictionary:
	return _slot_positions[_tab]["left" if side_left else "right"]


func _slot_item(side_left: bool, index: int) -> String:
	for id: String in _ids_for(side_left):
		if int(_positions(side_left).get(id, -1)) == index:
			return id
	return ""


func _place_in_slot(id: String, side_left: bool, requested: int = -1) -> bool:
	var positions := _positions(side_left)
	if requested >= 0:
		var occupied := _slot_item(side_left, requested)
		if occupied != "" and occupied != id: return false
		positions[id] = requested
		return true
	if positions.has(id): return true
	var index := 0
	while _slot_item(side_left, index) != "": index += 1
	positions[id] = index
	return true


func _transfer(id: String, amount: int, from_left: bool, target_slot: int = -1) -> bool:
	if amount <= 0: return false
	if not _ids_for(from_left).has(id) or _amount_of(id, from_left) < amount:
		return false
	if target_slot >= 0 and _slot_item(not from_left, target_slot) not in ["", id]:
		return false
	if _tab == "resource":
		if from_left:
			if not is_instance_valid(inventory) or not inventory.call("spend_resource", id, amount):
				return false
			res_storage[id] = int(res_storage.get(id, 0)) + amount
		else:
			var have := int(res_storage.get(id, 0))
			if have <= 0: return false
			amount = mini(amount, have)
			if not inventory.call("add_resource", id, amount): return false
			res_storage[id] = have - amount
			if int(res_storage[id]) <= 0: res_storage.erase(id)
	else:
		if from_left:
			if item_storage.has(id): return false
			if not _prepare_item_storage(id): return false
			item_storage[id] = 1
		else:
			if not item_storage.has(id): return false
			item_storage.erase(id)
		_sync_kept_items()
		_notify_arsenal()
	_place_in_slot(id, not from_left, target_slot)
	# Когда стек исчерпан, в его ячейке видно «ПУСТО».
	if _amount_of(id, from_left) <= 0:
		_positions(from_left).erase(id)
	refresh()
	return true


func _prepare_item_storage(id: String) -> bool:
	var scene := get_tree().current_scene
	if scene == null: return false
	if id.begins_with("armor_"):
		var weapon_host: Node = scene.get("preview_weapons")
		var arsenal: Control = weapon_host.get("_walk_ui") if is_instance_valid(weapon_host) else null
		return is_instance_valid(arsenal) and bool(arsenal.call("stow_armor_for_chest", id))
	var weapon_host: Node = scene.get("preview_weapons")
	if not is_instance_valid(weapon_host): return false
	var state: Dictionary = weapon_host.get("fire_state")
	if str(state.get("weaponId", "none")) == id:
		if not bool(weapon_host.call("equip", "none").get("ok", false)): return false
	return true


## Арсенал прячет предметы, лежащие в любом сундуке, а не только в этом.
func _sync_kept_items() -> void:
	var scene := get_tree().current_scene
	if scene == null: return
	var ids: Array = []
	for chest: Node in get_tree().get_nodes_in_group("chest60"):
		if not is_instance_valid(chest): continue
		for id: String in (chest.get("item_storage") as Dictionary).keys():
			if not ids.has(id): ids.append(id)
	scene.set_meta("chest_stored_items", ids)


func _notify_arsenal() -> void:
	for node: Node in get_tree().get_nodes_in_group("arsenal_ui"):
		if node.has_method("refresh_storage_visibility"):
			node.call("refresh_storage_visibility")


# ---------------------------------------------------------------- окно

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
	_ui.layer = 80
	add_child(_ui)
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(root)
	_window = PanelContainer.new()
	_window.set_anchors_preset(Control.PRESET_CENTER)
	_window.position = Vector2(-560, -330)
	_window.custom_minimum_size = Vector2(1120, 660)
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
	title.text = window_title
	title.add_theme_font_size_override("font_size", 26)
	title.add_theme_color_override("font_color", Color("382b1f"))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	var close_button := Button.new()
	close_button.text = "×"
	close_button.custom_minimum_size = Vector2(34, 34)
	close_button.pressed.connect(func() -> void: close())
	head.add_child(close_button)
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 20)
	column.add_child(body)
	var left_panel := PanelContainer.new()
	left_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_panel.add_theme_stylebox_override("panel", _style("efdfbb", "c9a86a", 12))
	body.add_child(left_panel)
	var left := _panel_body(left_panel, "ИНВЕНТАРЬ", "перетащи в сундук · ПКМ — всё · ЛКМ — количество")
	_left_grid = left[0]
	_left_count = left[1]
	var right_panel := PanelContainer.new()
	right_panel.custom_minimum_size = Vector2(440, 0)
	right_panel.add_theme_stylebox_override("panel", _style("efdfbb", "c9a86a", 12))
	body.add_child(right_panel)
	var right := _panel_body(right_panel, storage_title, "перетащи в инвентарь · ПКМ — всё")
	_right_grid = right[0]
	_right_count = right[1]
	_setup_drop_targets()
	_build_amount_bar()
	_update_tab_buttons()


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
	if title_text == "ИНВЕНТАРЬ":
		var tabs := HBoxContainer.new()
		tabs.add_theme_constant_override("separation", 6)
		box.add_child(tabs)
		var labels := {"weapon": "ОРУДИЕ", "armor": "БРОНЯ", "resource": "РЕСУРСЫ"}
		for tab_id: String in ["weapon", "armor", "resource"]:
			var tab := Button.new()
			tab.text = str(labels[tab_id])
			tab.custom_minimum_size = Vector2(112, 30)
			tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			tab.add_theme_font_size_override("font_size", 12)
			var hover_style := _style("fff1d0", "d99027", 7)
			tab.add_theme_stylebox_override("hover", hover_style)
			tab.add_theme_stylebox_override("pressed", hover_style)
			for color_key: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
				tab.add_theme_color_override(color_key, Color("382b1f"))
			tab.pressed.connect(_select_tab.bind(tab_id))
			tabs.add_child(tab)
			if not _tab_buttons.has(tab_id): _tab_buttons[tab_id] = []
			_tab_buttons[tab_id].append(tab)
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


# ---------------------------------------------------------------- сетки

func refresh() -> void:
	if not is_instance_valid(_window) or not _window.visible: return
	_fill(_left_grid, true)
	_fill(_right_grid, false)
	if is_instance_valid(_left_count):
		_left_count.text = "ВСЕГО: %d" % _total_left()
	if is_instance_valid(_right_count):
		var total := 0
		var source: Dictionary = res_storage if _tab == "resource" else item_storage
		for value in source.values(): total += int(value)
		_right_count.text = ("В СУНДУКЕ: %d · МОНЕТЫ: %d ₡" % [total, int(res_storage.get("coins", 0))]) \
			if _tab == "resource" else "В СУНДУКЕ: %d" % total


func _total_left() -> int:
	if _tab != "resource":
		return _ids_for(true).size()
	var total := 0
	for id: String in ResourceInventoryScript.CATALOG.keys():
		if is_instance_valid(inventory): total += int(inventory.call("count", id))
	return total


func _fill(grid: GridContainer, side_left: bool) -> void:
	for child: Node in grid.get_children():
		grid.remove_child(child)
		child.queue_free()
	var ids := _ids_for(side_left)
	for id: String in ids: _place_in_slot(id, side_left)
	var highest := SLOTS - 1
	for id: String in ids: highest = maxi(highest, int(_positions(side_left).get(id, 0)))
	for index in highest + 1:
		var id := _slot_item(side_left, index)
		if id != "": _card(grid, id, _amount_of(id, side_left), side_left, index)
		else: _empty(grid, side_left, index)


func _card_data(id: String) -> Dictionary:
	if _tab == "resource":
		return ResourceInventoryScript.CATALOG.get(id, {"title": id, "icon": "wood"})
	var title := str(ArsenalUiScript.CARD_NAMES.get(id, id))
	if _tab == "armor":
		title = str(ArsenalUiScript.ARMOR_NAMES.get(id, title))
	return {"title": title, "icon": "iron"}


func _make_item_icon(id: String) -> Control:
	var model_icon := _model_icon(id)
	if is_instance_valid(model_icon): return model_icon
	if _tab == "resource":
		var resource_icon := ResourceIcon.new() as Control
		resource_icon.call("set_kind", str(_card_data(id).get("icon", "wood")))
		return resource_icon
	if id == "building_plan": return PlanIcon.new() as Control
	if _tab == "weapon":
		var scene := get_tree().current_scene
		var host: Node = scene.get("preview_weapons") if scene != null else null
		var arsenal: Control = host.get("_walk_ui") if is_instance_valid(host) else null
		if is_instance_valid(arsenal):
			var textures: Dictionary = arsenal.get("textures")
			var texture: Texture2D = textures.get(id)
			if is_instance_valid(texture):
				var picture := TextureRect.new()
				picture.texture = texture
				picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				return picture
	var weapon_icon := WeaponIcon.new() as Control
	weapon_icon.call("set_weapon", id)
	return weapon_icon


## Настоящие игровые меши рендерятся один раз в прозрачную миниатюру.
## Карточки и призрак переноса используют одну текстуру, без рендера каждый кадр.
func _model_icon(id: String) -> Control:
	if not is_instance_valid(_ui): return null
	var viewport: SubViewport = _preview_viewports.get(id)
	if not is_instance_valid(viewport):
		viewport = SubViewport.new()
		viewport.size = Vector2i(256, 160)
		viewport.transparent_bg = true
		viewport.own_world_3d = true
		viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
		_ui.add_child(viewport)
		var stage := Node3D.new()
		viewport.add_child(stage)
		if not _build_icon_model(stage, id):
			viewport.queue_free()
			return null
		var camera := Camera3D.new()
		camera.projection = Camera3D.PROJECTION_ORTHOGONAL
		camera.current = true
		var bounds := _icon_bounds(stage)
		var center := bounds.get_center()
		camera.size = maxf(maxf(0.75, bounds.size.y * 1.5),
			maxf(bounds.size.x / 1.6 * 1.4, bounds.size.z * 1.35))
		if _tab == "weapon" and ArsenalUiScript.MELEE_IDS.has(id) and id != "shield":
			camera.size *= 0.85
		camera.position = center + Vector3(0.7, 0.9, 1.8).normalized() * maxf(3.0, bounds.size.length() * 2.0)
		stage.add_child(camera)
		camera.look_at(center)
		var light := DirectionalLight3D.new()
		light.rotation = Vector3(-0.8, 0.6, -0.4)
		light.light_energy = 1.5
		stage.add_child(light)
		var environment := Environment.new()
		environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		environment.ambient_light_color = Color("e8dfd2")
		environment.ambient_light_energy = 0.8
		var world_environment := WorldEnvironment.new()
		world_environment.environment = environment
		viewport.add_child(world_environment)
		_preview_viewports[id] = viewport
		viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	var picture := TextureRect.new()
	picture.texture = viewport.get_texture()
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	return picture


func _build_icon_model(stage: Node3D, id: String) -> bool:
	if _tab == "resource":
		if id == "coins":
			var gold := StandardMaterial3D.new()
			gold.albedo_color = Color("e2ac42")
			gold.metallic = 0.78
			gold.roughness = 0.26
			var rim := StandardMaterial3D.new()
			rim.albedo_color = Color("8b5b21")
			rim.metallic = 0.65
			for index in 3:
				var coin := MeshInstance3D.new()
				var disk := CylinderMesh.new()
				disk.top_radius = 0.34
				disk.bottom_radius = 0.34
				disk.height = 0.055
				coin.mesh = disk
				coin.material_override = gold
				coin.position = Vector3((float(index) - 1.0) * 0.29, float(index) * 0.035, float(index % 2) * 0.13)
				coin.rotation = Vector3(0.12, float(index) * 0.35, 0.14)
				stage.add_child(coin)
				var edge := MeshInstance3D.new()
				var ring := TorusMesh.new()
				ring.inner_radius = 0.318
				ring.outer_radius = 0.35
				edge.mesh = ring
				edge.material_override = rim
				edge.position = coin.position + Vector3.UP * 0.03
				edge.rotation = coin.rotation
				stage.add_child(edge)
			return true
		if not is_instance_valid(props): return false
		if id == "wood":
			var log_mesh: Mesh = (props.get("_meshes") as Dictionary).get("pickup_log")
			if not is_instance_valid(log_mesh): return false
			for index in 3:
				var log_piece := MeshInstance3D.new()
				log_piece.mesh = log_mesh
				log_piece.rotation.z = PI * 0.5
				log_piece.position = Vector3(0.0, float(index / 2) * 0.22, (float(index % 2) - 0.5) * 0.25)
				stage.add_child(log_piece)
			return true
		var chunk: Mesh = props.call("_pickup_chunk_mesh", id)
		if not is_instance_valid(chunk): return false
		var pieces := 3 if id in ["stone", "iron"] else 1
		for index in pieces:
			var resource_piece := MeshInstance3D.new()
			resource_piece.mesh = chunk
			if pieces > 1:
				resource_piece.position = Vector3((float(index % 2) - 0.5) * 0.34,
					float(index / 2) * 0.16, float(index % 3 - 1) * 0.10)
				resource_piece.rotation.y = float(index) * 0.34
			elif id.ends_with("_pelt") or id.ends_with("_meat"):
				resource_piece.scale = Vector3.ONE * 1.25
			stage.add_child(resource_piece)
		return true
	if id.begins_with("armor_"):
		var slot := str({"armor_helm":"head", "armor_body":"torso",
			"armor_pants":"legs", "armor_boots":"feet"}.get(id, ""))
		var armor_visual: Node = player.get_node_or_null("CastleArmorVisual") if is_instance_valid(player) else null
		if slot.is_empty() or not is_instance_valid(armor_visual): return false
		var armor_model: Node3D = armor_visual.call("make_ground_preview", "heavy_" + slot)
		if not is_instance_valid(armor_model): return false
		stage.add_child(armor_model)
		return true
	if not ArsenalUiScript.MELEE_IDS.has(id): return false
	var scene := get_tree().current_scene
	var prototype: Node = scene.get("preview_sword_prototype") if scene != null else null
	if not is_instance_valid(prototype): return false
	var weapon_model: Node3D
	if id == "shield": weapon_model = prototype.call("_build_shield_model", stage)
	else: weapon_model = prototype.call("_build_weapon_model", stage, id)
	return is_instance_valid(weapon_model)


func _icon_bounds(stage: Node3D) -> AABB:
	var found := false
	var bounds := AABB(Vector3.ZERO, Vector3.ONE)
	for child: Node in stage.find_children("*", "VisualInstance3D", true, false):
		if not (child is MeshInstance3D or child is MultiMeshInstance3D): continue
		var part := child as Node3D
		var local_bounds: AABB = part.call("get_aabb")
		var transformed: AABB = (stage.global_transform.affine_inverse() * part.global_transform) * local_bounds
		bounds = bounds.merge(transformed) if found else transformed
		found = true
	return bounds


func _card(grid: GridContainer, id: String, amount: int, side_left: bool, index: int) -> void:
	var data := _card_data(id)
	var card := ChestCard.new()
	card.item_id = id
	card.from_left = side_left
	card.amount = amount
	card.slot_index = index
	card.chest = self
	card.title_text = str(data.get("title", id))
	card.custom_minimum_size = Vector2(150, 124)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	card.add_theme_stylebox_override("normal", _style("f7ecd2", "d8c39a", 8))
	var hover := _style("fff1cb", "d99027", 8)
	card.add_theme_stylebox_override("hover", hover)
	card.add_theme_stylebox_override("pressed", hover)
	card.tooltip_text = "перетащи · ПКМ — всё"
	card.gui_input.connect(func(event: InputEvent) -> void:
		_card_input(event, id, side_left, amount) )
	grid.add_child(card)
	var inner := MarginContainer.new()
	inner.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side: String in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		inner.add_theme_constant_override(side, 8)
	inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(inner)
	var content := VBoxContainer.new()
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.add_child(content)
	var icon := _make_item_icon(id)
	icon.custom_minimum_size = Vector2(0, 62)
	icon.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(icon)
	var name_label := Label.new()
	name_label.text = str(data.get("title", id))
	name_label.add_theme_font_size_override("font_size", 13)
	name_label.add_theme_color_override("font_color", Color("34281d"))
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(name_label)
	var amount_label := Label.new()
	amount_label.text = "× %d" % amount
	amount_label.add_theme_font_size_override("font_size", 12)
	amount_label.add_theme_color_override("font_color", Color("8a6a33"))
	amount_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	amount_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(amount_label)


func _empty(grid: GridContainer, side_left: bool, index: int) -> void:
	var slot := PanelContainer.new()
	slot.set_meta("slot_index", index)
	slot.set_meta("side_left", side_left)
	slot.mouse_filter = Control.MOUSE_FILTER_PASS
	slot.custom_minimum_size = Vector2(150, 124)
	slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slot.add_theme_stylebox_override("panel", _style("e3d3b2", "c2ae87", 8))
	grid.add_child(slot)
	var text := Label.new()
	text.text = "ПУСТО"
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	text.add_theme_color_override("font_color", Color("9b8a6c"))
	slot.add_child(text)


# ---------------------------------------------------------------- перетаскивание мышью

## Куда наведена мышь: «chest», «inventory» или пусто.
func _grid_under_mouse() -> String:
	return _grid_at(get_viewport().get_mouse_position())


func _grid_at(mouse: Vector2) -> String:
	if not is_instance_valid(_right_grid) or not is_instance_valid(_left_grid): return ""
	if _right_grid.get_global_rect().has_point(mouse): return "chest"
	if _left_grid.get_global_rect().has_point(mouse): return "inventory"
	return ""


func _slot_under_mouse() -> int:
	return _slot_at(get_viewport().get_mouse_position())


func _slot_at(mouse: Vector2) -> int:
	var target := _grid_at(mouse)
	var grid: GridContainer = _right_grid if target == "chest" else _left_grid if target == "inventory" else null
	if not is_instance_valid(grid): return -1
	for node: Control in grid.get_children():
		if node.get_global_rect().has_point(mouse):
			return int(node.get_meta("slot_index", -1))
	return -1


func _card_input(event: InputEvent, id: String, side_left: bool, amount: int) -> void:
	if not (event is InputEventMouseButton): return
	var button := event as InputEventMouseButton
	if button.button_index == MOUSE_BUTTON_RIGHT:
		if button.pressed and amount > 0:
			_transfer(id, amount, side_left)
		return
	if button.button_index != MOUSE_BUTTON_LEFT: return
	if not button.pressed or amount <= 0: return
	_press_at = get_viewport().get_mouse_position()
	_drag_id = id
	_drag_from_left = side_left
	_drag_amount = amount
	_dragging = false
	_show_ghost()
	_update_ghost()


func _finish_drag() -> void:
	_finish_drag_at(get_viewport().get_mouse_position())


func _finish_drag_at(mouse: Vector2) -> void:
	var id := _drag_id
	var from_left := _drag_from_left
	var amount := _drag_amount
	var target := _grid_at(mouse)
	var slot := _slot_at(mouse)
	var dragged := _dragging or mouse.distance_to(_press_at) > 6.0
	_drag_id = ""
	_dragging = false
	_hide_ghost()
	if dragged:
		if slot < 0 or target != ("chest" if from_left else "inventory"):
			return
		if _slot_item(not from_left, slot) not in ["", id]: return
		if _tab == "resource": _select_for_slider(id, from_left, slot)
		else: _transfer(id, 1, from_left, slot)
		return
	if Input.is_key_pressed(KEY_CTRL): _transfer(id, amount, from_left)
	elif _tab == "resource": _select_for_slider(id, from_left)
	else: _transfer(id, 1, from_left)


func _update_ghost() -> void:
	if _drag_id == "": return
	var mouse := get_viewport().get_mouse_position()
	if not _dragging and mouse.distance_to(_press_at) > 6.0:
		_dragging = true
	if is_instance_valid(_ghost):
		_ghost.position = mouse + Vector2(14.0, 14.0)
		var target := _grid_under_mouse()
		var allowed := target == ("chest" if _drag_from_left else "inventory")
		_ghost.modulate = Color(1, 1, 1, 0.95) if allowed else Color(1, 1, 1, 0.55)


func _show_ghost() -> void:
	if is_instance_valid(_ghost): return
	_ghost = PanelContainer.new()
	_ghost.custom_minimum_size = Vector2(142, 112)
	var style := StyleBoxFlat.new()
	style.bg_color = Color("f7ecd2")
	style.border_color = Color("d99027")
	style.set_border_width_all(2)
	style.set_corner_radius_all(8)
	_ghost.add_theme_stylebox_override("panel", style)
	var content := VBoxContainer.new()
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ghost.add_child(content)
	var icon := _make_item_icon(_drag_id)
	icon.custom_minimum_size = Vector2(126, 70)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(icon)
	_ghost_label = Label.new()
	_ghost_label.add_theme_color_override("font_color", Color("34281d"))
	_ghost_label.add_theme_font_size_override("font_size", 14)
	_ghost_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_ghost_label.clip_text = true
	content.add_child(_ghost_label)
	_ui.add_child(_ghost)
	_ghost_label.text = "%s × %d" % [str(_card_data(_drag_id).get("title", _drag_id)), _drag_amount]
	_ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ghost.z_index = 50
	_ghost.reset_size()


func _hide_ghost() -> void:
	if is_instance_valid(_ghost):
		_ghost.queue_free()
		_ghost = null


# ---------------------------------------------------------------- drag & drop нативный (выключен)


func _setup_drop_targets() -> void:
	if is_instance_valid(_left_grid):
		_left_grid.set_drag_forwarding(Callable(), Callable(self, "_can_drop").bind(true),
			Callable(self, "_drop").bind(true))
	if is_instance_valid(_right_grid):
		_right_grid.set_drag_forwarding(Callable(), Callable(self, "_can_drop").bind(false),
			Callable(self, "_drop").bind(false))


func _can_drop(_at: Vector2, data: Variant, to_left: bool) -> bool:
	if not (data is Dictionary): return false
	if not bool((data as Dictionary).get("chest_transfer", false)): return false
	return bool((data as Dictionary).get("from_left", false)) != to_left


func _drop(_at: Vector2, data: Variant, to_left: bool) -> void:
	if not (data is Dictionary): return
	var payload := data as Dictionary
	_transfer(str(payload.get("id", "")), int(payload.get("amount", 1)),
		bool(payload.get("from_left", false)))


# ---------------------------------------------------------------- ползунок

## Компактная плашка появляется над исходной карточкой, а не под всем окном.
func _build_amount_bar() -> void:
	_amount_popup = PanelContainer.new()
	_amount_popup.visible = false
	_amount_popup.z_index = 60
	_amount_popup.custom_minimum_size = Vector2(304, 0)
	var popup_style := _style("f7ecd2", "d99027", 9)
	popup_style.set_content_margin_all(10)
	_amount_popup.add_theme_stylebox_override("panel", popup_style)
	_ui.add_child(_amount_popup)
	_slider_row = VBoxContainer.new()
	_slider_row.add_theme_constant_override("separation", 7)
	_amount_popup.add_child(_slider_row)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 7)
	_slider_row.add_child(header)
	_amount_icon = TextureRect.new()
	(_amount_icon as TextureRect).expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	(_amount_icon as TextureRect).stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_amount_icon.custom_minimum_size = Vector2(38, 30)
	header.add_child(_amount_icon)
	_amount_label = Label.new()
	_amount_label.add_theme_font_size_override("font_size", 14)
	_amount_label.add_theme_color_override("font_color", Color("382b1f"))
	_amount_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(_amount_label)
	_amount_value = Label.new()
	_amount_value.add_theme_font_size_override("font_size", 13)
	_amount_value.add_theme_color_override("font_color", Color("6b563d"))
	header.add_child(_amount_value)
	var close_popup := Button.new()
	close_popup.text = "×"
	close_popup.flat = true
	close_popup.pressed.connect(_hide_amount_bar)
	header.add_child(close_popup)
	_amount_slider = HSlider.new()
	_amount_slider.min_value = 0
	_amount_slider.step = 1
	_amount_slider.custom_minimum_size = Vector2(282, 24)
	_amount_slider.value_changed.connect(_on_amount_changed)
	_slider_row.add_child(_amount_slider)
	_amount_confirm = Button.new()
	_amount_confirm.text = "ПЕРЕНЕСТИ"
	_amount_confirm.custom_minimum_size = Vector2(0, 30)
	_amount_confirm.add_theme_stylebox_override("normal", _style("e6bd70", "9c6a28", 6))
	_amount_confirm.add_theme_color_override("font_color", Color("34281d"))
	_amount_confirm.pressed.connect(_confirm_amount)
	_slider_row.add_child(_amount_confirm)


func _select_for_slider(id: String, from_left: bool, target_slot: int = -1) -> void:
	if not is_instance_valid(_amount_popup): return
	_amount_id = id
	_amount_from_left = from_left
	_amount_target_slot = target_slot
	_amount_amount = _resource_amount(id, from_left)
	if _amount_amount <= 0:
		_hide_amount_bar()
		return
	_amount_applying = true
	_amount_slider.max_value = maxi(_amount_amount, 1)
	_amount_slider.value = mini(1, _amount_amount)
	_amount_applying = false
	var resource_preview := _model_icon(id) as TextureRect
	if is_instance_valid(resource_preview):
		(_amount_icon as TextureRect).texture = resource_preview.texture
	_amount_popup.visible = true
	_update_amount_text(int(_amount_slider.value))
	_position_amount_popup(id, from_left)
	_position_amount_popup.call_deferred(id, from_left)


func _position_amount_popup(id: String, from_left: bool) -> void:
	if _amount_id != id or not is_instance_valid(_amount_popup): return
	var grid: GridContainer = _left_grid if from_left else _right_grid
	if not is_instance_valid(grid): return
	var source_card: Control
	for child: Control in grid.get_children():
		if str(child.get("item_id")) == id:
			source_card = child
			break
	if not is_instance_valid(source_card): return
	_amount_popup.reset_size()
	var card_rect := source_card.get_global_rect()
	var viewport_size := get_viewport().get_visible_rect().size
	var x := clampf(card_rect.get_center().x - _amount_popup.size.x * 0.5,
		8.0, maxf(8.0, viewport_size.x - _amount_popup.size.x - 8.0))
	var y := card_rect.position.y - _amount_popup.size.y - 8.0
	if y < 8.0: y = minf(card_rect.end.y + 8.0,
		viewport_size.y - _amount_popup.size.y - 8.0)
	_amount_popup.position = Vector2(x, y)


func _update_amount_text(value: int) -> void:
	if is_instance_valid(_amount_label):
		_amount_label.text = str(_card_data(_amount_id).get("title", _amount_id))
	if is_instance_valid(_amount_value):
		_amount_value.text = "%d / %d" % [value, _amount_amount]
	if is_instance_valid(_amount_confirm): _amount_confirm.disabled = value <= 0


func _on_amount_changed(value: float) -> void:
	if _amount_applying: return
	_update_amount_text(int(value))


func _confirm_amount() -> void:
	if _amount_id == "": return
	var id := _amount_id
	var from_left := _amount_from_left
	var slot := _amount_target_slot
	var amount := int(_amount_slider.value)
	if amount > 0 and _transfer(id, amount, from_left, slot):
		_hide_amount_bar()


func _hide_amount_bar() -> void:
	if is_instance_valid(_amount_popup): _amount_popup.visible = false
	_amount_id = ""
	_amount_target_slot = -1

func snapshot() -> Dictionary:
	return {"ok": true, "open": _open, "resources": res_storage.duplicate(),
		"items": item_storage.duplicate()}
