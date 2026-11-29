extends Node
const WoodHut = preload("res://scripts/building/player_wood_hut.gd")
const WoodHutPreview3D = preload("res://scripts/building/wood_hut_preview_3d.gd")
const WoodFence = preload("res://scripts/building/player_wood_fence.gd")
const WoodFencePreview3D = preload("res://scripts/building/wood_fence_preview_3d.gd")
const WoodGate = preload("res://scripts/building/player_wood_gate.gd")
const WoodGatePreview3D = preload("res://scripts/building/wood_gate_preview_3d.gd")
const WoodTower = preload("res://scripts/building/player_wood_tower.gd")
const WoodTowerPreview3D = preload("res://scripts/building/wood_tower_preview_3d.gd")
const TallWall = preload("res://scripts/building/player_tall_wall.gd")
const TallWallPreview3D = preload("res://scripts/building/tall_wall_preview_3d.gd")
const Forge = preload("res://scripts/building/player_forge.gd")
const ForgePreview3D = preload("res://scripts/building/forge_preview_3d.gd")
const CozyHouse = preload("res://scripts/building/player_cozy_house.gd")
const CozyHousePreview3D = preload("res://scripts/building/cozy_house_preview_3d.gd")
const TallGate = preload("res://scripts/building/player_tall_gate.gd")
const TallGatePreview3D = preload("res://scripts/building/tall_gate_preview_3d.gd")
const PlanIcon = preload("res://scripts/building/building_plan_icon.gd")
const PLAN_ID := "building_plan"
const HUT_COST := 15
const FENCE_COST := 5
const GATE_COST := 8
const TALL_WALL_COST := 15
const TOWER_COST := 30
const CASTLE_MARGIN := 20.0
const BUILDING_CATALOG := [
	{
		"id":"wood_hut", "title":"КИБИТКА",
		"description":"Готовая кибитка в 3D\nБревенчатые стены\nДверной проём · 2 окна",
		"resource":"wood", "cost":HUT_COST, "preview":"wood_hut", "ready":true,
		"footprint":Vector3(5.4,4.1,6.2)
	},
	{
		"id":"wood_fence", "title":"ЗАБОР",
		"description":"Секция палисада · 2.6 м\nБрёвна или кладка на выбор\nСтавится встык к другим",
		"resource":"wood", "cost":FENCE_COST, "preview":"wood_fence", "ready":true,
		"footprint":Vector3(2.8,1.95,0.62), "snap_width":2.6
	},
	{
		"id":"tall_wall", "title":"ВЫСОКАЯ СТЕНА",
		"description":"Втрое выше забора · 5.2 м\nТолстые брёвна с острыми концами\nОружием не пробить · только снаряды",
		"resource":"wood", "cost":TALL_WALL_COST, "preview":"tall_wall", "ready":true,
		"footprint":Vector3(2.84,6.0,0.9), "snap_width":2.6
	},
	{
		"id":"wood_gate", "title":"ВОРОТА",
		"description":"Створки · 2.6 м\nБрёвна или кладка на выбор\nОткрываются по E",
		"resource":"wood", "cost":GATE_COST, "preview":"wood_gate", "ready":true,
		"footprint":Vector3(2.9,2.5,0.62), "snap_width":2.6
	},
	{
		"id":"wood_tower", "title":"БАШНЯ ЛУЧНИКА",
		"description":"Сруб с площадкой · 5.2 м\nЛестница снаружи: W — залезть\nСтреляй сверху через перила",
		"resource":"wood", "cost":TOWER_COST, "preview":"wood_tower", "ready":true,
		"footprint":Vector3(3.8,5.4,3.8), "snap_width":3.2
	},
	{
		"id":"barn", "title":"АМБАР",
		"description":"Слот свободен\nМодель и фото добавим позже",
		"resource":"wood", "cost":25, "preview":"", "ready":false
	},
	{
		"id":"forge", "title":"КУЗНЯ",
		"description":"Каменная кузница с горном\nПо E — ковать оружие из железа\n100 камня · 55 железа · 20 дерева",
		"resource":"stone", "cost":100, "costs":{"stone":100,"iron":55,"wood":20}, "fixed_material":true,
		"preview":"forge", "ready":true, "footprint":Vector3(4.2,4.6,4.2)
	},
	{
		"id":"house", "title":"ДОМ",
		"description":"Слот свободен\nМодель и фото добавим позже",
		"resource":"wood", "cost":40, "preview":"", "ready":false
	},
	{
		"id":"cozy_house", "title":"УЮТНЫЙ ДОМ",
		"description":"Большой дом с камином и факелами\nДерево или камень на выбор\n+ 20 железа на скобы и гвозди",
		"resource":"wood", "cost":100, "iron_cost":20, "preview":"cozy_house", "ready":true,
		"footprint":Vector3(9.7,6.3,7.9), "snap_width":9.0
	},
	{
		"id":"tall_gate", "title":"ВЫСОКИЕ ВРАТА",
		"description":"Широкие врата в высоту стены · 3.4 м\nТолстые столбы, брёвна или кладка\nПрилипают к стенам и заборам",
		"resource":"wood", "cost":24, "preview":"tall_gate", "ready":true,
		"footprint":Vector3(3.0,6.0,0.7), "snap_width":2.6
	}
]
const RESOURCE_TITLES := {"wood":"ДРЕВЕСИНА", "stone":"КАМЕНЬ", "iron":"ЖЕЛЕЗО"}
const RESOURCE_GENITIVE := {"wood":"ДРЕВЕСИНЫ", "stone":"КАМНЯ", "iron":"ЖЕЛЕЗА"}

var player: CharacterBody3D
var scene: Node3D
var inventory: Node
var castle: Node3D
var selected := false
var placing := false
var selector_open := false
var _held_root: Node3D
var _grip_pose: SkeletonModifier3D
var _grip_pose_samples := 0
var _ghost: MultiMeshInstance3D
var _ghost_mm: MultiMesh
var _ghost_material: StandardMaterial3D
var _candidate := Transform3D.IDENTITY
var _valid := false
var _last_reason := ""
var _placement_clock := 0.0
var _placement_shape := BoxShape3D.new()
var _placement_query := PhysicsShapeQueryParameters3D.new()
var _layer: CanvasLayer
var _selector: PanelContainer
var _status: Label
var _owned_label: Label
var _cost_label: Label
var _action_label: Label
var _build_button: Button
var _carousel_previous: Button
var _carousel_next: Button
var _carousel_counter: Label
var _carousel_preview: PanelContainer
var _carousel_name: Label
var _carousel_description: Label
var _carousel_index := 0
var _placing_item: Dictionary = {}
var _build_material := "wood"
var _placing_material := "wood"
var _material_previous: Button
var _material_label: Label
var _material_next: Button
var _material_row: HBoxContainer
var _snap_owner: Node3D
var _upgrade_target: Node3D
var _hover_building: Node3D
var _upgrade_clock := 0.0
var _upgrade_menu: PanelContainer
var _upgrade_title: Label
var _upgrade_button: Button
var _demolish_button: Button
var _menu_open := false
const SNAP_RADIUS := 1.9
var _building_catalog: Array[Dictionary] = []
var _placement_panel: PanelContainer
var _placement_label: Label
var _rotation_offset := 0.0
var huts: Array[Node3D] = []

class PlanGripPose extends SkeletonModifier3D:
	var plan: WeakRef
	func _process_modification_with_delta(_delta: float) -> void:
		var owner: Variant = plan.get_ref() if plan != null else null
		if is_instance_valid(owner): owner._pose_plan_hands()

func install(world: Node3D, actor: CharacterBody3D, resource_inventory: Node) -> Dictionary:
	scene=world; player=actor; inventory=resource_inventory; castle=world.get("preview_castle")
	_building_catalog.assign(BUILDING_CATALOG.duplicate(true))
	_placement_shape.size=Vector3(5.0,3.6,4.2); _placement_query.shape=_placement_shape
	_placement_query.collision_mask=1; _placement_query.exclude=[player.get_rid()]; _placement_query.collide_with_areas=false
	_build_held_model(); _build_selector(); _build_ghost(); set_process(false)
	return {"ok":true,"id":PLAN_ID,"cost":HUT_COST}

func set_selected(value: bool) -> void:
	selected=value
	if is_instance_valid(_held_root): _held_root.visible=value
	if not value: cancel()
	set_process(value or placing)

func cancel(recapture:bool=false) -> void:
	placing=false; selector_open=false; _placing_item={}; _hover_building=null
	if _menu_open: _close_upgrade_menu(false)
	if is_instance_valid(_selector): _selector.visible=false
	if is_instance_valid(_ghost): _ghost.visible=false
	if is_instance_valid(_placement_panel): _placement_panel.visible=false
	if recapture and is_instance_valid(player) and selected: call_deferred("_capture_cursor")

func input_event(event: InputEvent) -> bool:
	if not selected: return false
	if event is InputEventKey and event.pressed and not event.echo:
		var code:int=event.physical_keycode if event.physical_keycode!=0 else event.keycode
		if selector_open and code in [KEY_LEFT,KEY_A]: _move_carousel(-1); return true
		if selector_open and code in [KEY_RIGHT,KEY_D]: _move_carousel(1); return true
		if code==KEY_ESCAPE and (placing or selector_open or _menu_open):
			if _menu_open: _close_upgrade_menu()
			else: cancel(true)
			return true
		if code in [KEY_Q,KEY_1,KEY_2,KEY_3,KEY_4,KEY_5,KEY_6] and (placing or selector_open):
			cancel(false)
			return false
	if event is InputEventMouseButton:
		var mouse:=event as InputEventMouseButton
		if placing and mouse.pressed and mouse.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			_rotation_offset += deg_to_rad(15.0) * (1.0 if mouse.button_index==MOUSE_BUTTON_WHEEL_UP else -1.0)
			_update_candidate(); return true
		if mouse.button_index==MOUSE_BUTTON_RIGHT and mouse.pressed:
			if _menu_open: _close_upgrade_menu(); return true
			var interaction_target: Node3D = _hover_building if placing else _upgrade_target
			if is_instance_valid(interaction_target):
				_open_upgrade_menu(interaction_target)
				return true
			_open_selector()
			return true
		if mouse.button_index==MOUSE_BUTTON_LEFT and mouse.pressed and placing:
			_confirm(); return true
	# Пока идёт расстановка, план не должен съедать посторонние клавиши: иначе
	# E у построенных ворот не доходил бы до обработчика подсказок мира.
	return selector_open

func _open_selector() -> void:
	# ПКМ на пустом месте во время стройки возвращает в каталог: можно выбрать
	# другое здание, не переэкипируя план через Q.
	if placing:
		placing=false; _hover_building=null
		if is_instance_valid(_ghost): _ghost.visible=false
		if is_instance_valid(_placement_panel): _placement_panel.visible=false
	if _menu_open: _close_upgrade_menu(false)
	selector_open=true; _refresh_selector(); _refresh_carousel_card(); _selector.visible=true
	if is_instance_valid(player): player.set_mouse_captured(false)

func _choose_hut() -> void:
	_choose_current_building()

func _choose_current_building() -> void:
	if _building_catalog.is_empty(): return
	var item:=_current_building()
	if not bool(item.get("ready",false)):
		_notice("Эта постройка ещё в разработке",false)
		return
	_placing_item=item
	_placing_material=_build_material
	_placement_shape.size=_active_footprint()
	_rebuild_ghost(item)
	selector_open=false; _selector.visible=false; placing=true; _ghost.visible=true
	_placement_panel.visible=true
	call_deferred("_capture_cursor"); _update_candidate()

## Постройка, которую сейчас ставим. Каталог можно листать только до выбора,
## но держим отдельную копию, чтобы цена и габарит не «переезжали» под курсором.
func _active_item() -> Dictionary:
	if not _placing_item.is_empty(): return _placing_item
	return _current_building()

func _active_footprint() -> Vector3:
	return Vector3(_active_item().get("footprint",Vector3(5.0,3.6,4.2)))

func _capture_cursor() -> void:
	if not selected or selector_open or not is_instance_valid(player) or not player.is_inside_tree(): return
	player.set_mouse_captured(true)
	Input.mouse_mode=Input.MOUSE_MODE_CAPTURED

func _process(delta: float) -> void:
	if not selected: return
	if placing:
		if _menu_open:
			_position_upgrade_menu()
			return
		_placement_clock += delta
		if _placement_clock >= 0.05:
			_placement_clock=fmod(_placement_clock,0.05); _update_candidate()
		return
	# Вне расстановки план ищет рядом готовую постройку, которую можно
	# перестроить в камень, и показывает подсказку.
	_upgrade_clock += delta
	if _upgrade_clock >= 0.15:
		_upgrade_clock = 0.0
		_refresh_target()
	if _menu_open: _position_upgrade_menu()

## Постройка под курсором (только тела наших построек, не земля и не декор).
func _building_under_hit(hit: Dictionary) -> Node3D:
	if hit.is_empty(): return null
	var collider: Variant = hit.get("collider")
	if not is_instance_valid(collider): return null
	if not collider.has_meta("construction_hut_owner"): return null
	var owner_node: Variant = collider.get_meta("construction_hut_owner")
	if not is_instance_valid(owner_node): return null
	var building := owner_node as Node3D
	if not is_instance_valid(building) or not building.is_in_group("player_build_upgradable"): return null
	return building

func _update_candidate() -> void:
	var camera:=player.get_preview_camera() as Camera3D
	if not is_instance_valid(camera): _set_valid(false,"Нет камеры"); return
	var origin:=camera.global_position; var direction:=-camera.global_basis.z
	var query:=PhysicsRayQueryParameters3D.create(origin,origin+direction*22.0,1,[player.get_rid()])
	query.collide_with_areas=false
	var hit:=player.get_world_3d().direct_space_state.intersect_ray(query)
	# Пока ставим новое, наведение на готовую постройку подсвечивает её синим:
	# призрак нового места прячется, а ПКМ открывает меню улучшения/сноса.
	var hover := _building_under_hit(hit)
	if is_instance_valid(hover):
		if _hover_building != hover:
			_hover_building = hover
			_show_highlight(hover)
			_placement_label.text = "ПКМ · УЛУЧШИТЬ ИЛИ СНЕСТИ · %s" % _target_title(hover)
			_placement_label.add_theme_color_override("font_color",Color("a8d4ff"))
			_placement_panel.visible = true
		return
	if is_instance_valid(_hover_building):
		_hover_building = null
		_rebuild_ghost(_active_item())
	var point:Vector3
	if not hit.is_empty() and Vector3(hit.normal).y>0.45: point=hit.position
	else:
		var plane:=Plane(Vector3.UP,0.0); var projected:Variant=plane.intersects_ray(origin,direction)
		if projected==null: _set_valid(false,"Наведите на землю"); return
		point=projected
	if point.distance_to(player.global_position)>18.0: point=player.global_position+(point-player.global_position).normalized()*18.0
	# Большая постройка не должна появляться поверх игрока.
	var half_record := _active_footprint() * 0.5
	var record_offset := point - player.global_position
	if absf(record_offset.x) < half_record.x + 1.0 and absf(record_offset.z) < half_record.z + 1.0:
		point = player.global_position + Vector3(direction.x,0.0,direction.z).normalized() * (maxf(half_record.x,half_record.z) + 1.6)
	var yaw:=atan2(direction.x,direction.z)+_rotation_offset
	# Прилипание: рядом с торцом уже стоящей секции новая встаёт в линию.
	var snapped:=_snap_to_neighbour(Vector3(point.x,point.y,point.z),yaw)
	_snap_owner=snapped.get("owner",null) as Node3D
	if not snapped.is_empty():
		point=Vector3(float(snapped.point.x),point.y,float(snapped.point.z)); yaw=float(snapped.yaw)
	_candidate=Transform3D(Basis(Vector3.UP,yaw),Vector3(point.x,point.y,point.z))
	_ghost.global_transform=_candidate
	var reason:=_placement_reason(_candidate)
	_set_valid(reason.is_empty(),reason)

## Прилипание секций: если призрак рядом с торцом уже стоящего забора или
## ворот и поворот примерно совпадает, новая секция встаёт торец в торец и
## продолжает линию — без щелей между секциями.
func _snap_to_neighbour(point: Vector3, yaw: float) -> Dictionary:
	if not _active_item().has("snap_width"): return {}
	var half:=float(_active_item().get("snap_width",2.6)) * 0.5
	var best:=SNAP_RADIUS
	var result: Dictionary = {}
	for node: Node in get_tree().get_nodes_in_group("player_build_snap"):
		if not is_instance_valid(node): continue
		var section:=node as Node3D
		var node_yaw:=section.global_rotation.y
		if absf(angle_difference(yaw,node_yaw))>0.7: continue
		var axis:=section.global_basis.x; axis.y=0.0
		if axis.length_squared()<0.0001: continue
		axis=axis.normalized()
		var node_half:=float(section.get_meta("snap_width",2.6)) * 0.5
		for side: float in [-1.0,1.0]:
			var end:=section.global_position + axis * node_half * side
			var distance:=Vector2(point.x-end.x,point.z-end.z).length()
			if distance>=best: continue
			best=distance
			result={"point":end + axis * half * side,"yaw":node_yaw,"owner":section}
	return result

func _nearest_forge(player_position: Vector3) -> Node3D:
	var nearest: Node3D = null
	var best := 4.5
	for node: Node in get_tree().get_nodes_in_group("player_forge"):
		if not is_instance_valid(node): continue
		# Подойти можно с любой стороны: считаем и до стола, и до центра кузни.
		var table_point: Vector3 = (node as Node3D).to_global(Vector3(1.9,1.0,0.9))
		var distance: float = minf(table_point.distance_to(player_position),(node as Node3D).global_position.distance_to(player_position))
		if distance < best: best = distance; nearest = node as Node3D
	return nearest


## Подсказка E у кузницы и открытие горна (крафт оружия).
func forge_action(player_position: Vector3) -> Dictionary:
	var forge := _nearest_forge(player_position)
	if not is_instance_valid(forge) or not forge.has_method("action"): return {}
	return forge.call("action")


func open_forge(player_position: Vector3) -> bool:
	var forge := _nearest_forge(player_position)
	if not is_instance_valid(forge) or not forge.has_method("interact"): return false
	return bool(forge.call("interact"))


func _nearest_upgradable() -> Node3D:
	if not is_instance_valid(player): return null
	var nearest: Node3D = null
	var best := 4.0
	for node: Node in get_tree().get_nodes_in_group("player_build_upgradable"):
		if not is_instance_valid(node): continue
		if bool(node.call("is_upgraded")): continue
		# Расстояние до края постройки, а не до центра: у большого дома центр
		# далеко, и раньше он вообще не попадал в выделение.
		var half_width: float = float(node.get_meta("snap_width",2.6)) * 0.5
		var distance: float = maxf(0.0,(node as Node3D).global_position.distance_to(player.global_position) - half_width)
		if distance < best: best = distance; nearest = node as Node3D
	return nearest


## Каждые 0.15 с ищем рядом готовую постройку: она подсвечивается синим,
## а с планом в руках по ПКМ открывается меню «улучшить / снести».
func _refresh_target() -> void:
	if not is_instance_valid(_placement_panel) or not is_instance_valid(_placement_label): return
	if selector_open or not is_instance_valid(inventory):
		_placement_panel.visible = false
		_hide_highlight()
		if _menu_open: _close_upgrade_menu(false)
		return
	var target := _nearest_upgradable()
	_upgrade_target = target
	if not is_instance_valid(target):
		_placement_panel.visible = false
		_hide_highlight()
		if _menu_open: _close_upgrade_menu()
		return
	_show_highlight(target)
	if _menu_open:
		_placement_panel.visible = false
		_refresh_menu_text()
		return
	var stone_done := bool(target.call("is_upgraded"))
	_placement_label.text = "ПКМ · СНЕСТИ · %s" % _target_title(target) if stone_done \
		else "ПКМ · УЛУЧШИТЬ ИЛИ СНЕСТИ · %s" % _target_title(target)
	_placement_label.add_theme_color_override("font_color",Color("a8d4ff"))
	_placement_panel.visible = true


func _target_title(target: Node3D) -> String:
	var id := str(target.get_meta("build_id",""))
	for item: Dictionary in _building_catalog:
		if str(item.get("id","")) == id: return str(item.get("title","ПОСТРОЙКА"))
	return "ПОСТРОЙКА"


## Синий силуэт выбранной постройки: тот же призрак, но в цвете выделения.
func _show_highlight(target: Node3D) -> void:
	if not is_instance_valid(_ghost_mm) or not is_instance_valid(target): return
	var pieces: Array = target.get("_pieces")
	if pieces.is_empty(): return
	_ghost_mm.instance_count = pieces.size()
	for i in pieces.size():
		var piece: Dictionary = pieces[i]
		_ghost_mm.set_instance_transform(i,Transform3D(Basis.from_euler(piece.get("r",Vector3.ZERO)).scaled_local(piece.s),piece.p))
	_ghost.global_transform = target.global_transform
	_ghost_material.albedo_color = Color(0.32,0.64,1.0,0.42)
	_ghost.visible = true


func _hide_highlight() -> void:
	if placing: return
	if is_instance_valid(_ghost): _ghost.visible = false


func _build_upgrade_menu() -> void:
	_upgrade_menu = PanelContainer.new(); _upgrade_menu.name = "UpgradeMenu"; _upgrade_menu.visible = false
	var style := StyleBoxFlat.new(); style.bg_color = Color("e7d5ad"); style.border_color = Color("8a6a44")
	style.set_border_width_all(2); style.set_corner_radius_all(8)
	style.content_margin_left = 14; style.content_margin_right = 14; style.content_margin_top = 10; style.content_margin_bottom = 10
	style.shadow_color = Color(0.05,0.04,0.03,0.45); style.shadow_size = 6
	_upgrade_menu.add_theme_stylebox_override("panel",style)
	_layer.add_child(_upgrade_menu)
	var column := VBoxContainer.new(); column.add_theme_constant_override("separation",6); _upgrade_menu.add_child(column)
	_upgrade_title = Label.new(); _upgrade_title.add_theme_font_size_override("font_size",16); _upgrade_title.add_theme_color_override("font_color",Color("3a2c1c")); column.add_child(_upgrade_title)
	var caption := Label.new(); caption.text = "УЛУЧШИТЬ В:"; caption.add_theme_font_size_override("font_size",11); caption.add_theme_color_override("font_color",Color("7a6446")); column.add_child(caption)
	_upgrade_button = Button.new(); _upgrade_button.custom_minimum_size = Vector2(268,34); _upgrade_button.add_theme_font_size_override("font_size",13)
	_style_menu_button(_upgrade_button); _upgrade_button.pressed.connect(_do_upgrade); column.add_child(_upgrade_button)
	_demolish_button = Button.new(); _demolish_button.custom_minimum_size = Vector2(268,34); _demolish_button.add_theme_font_size_override("font_size",13)
	_style_menu_button(_demolish_button); _demolish_button.pressed.connect(_do_demolish); column.add_child(_demolish_button)
	var hint := Label.new(); hint.text = "Esc — закрыть"; hint.add_theme_font_size_override("font_size",10); hint.add_theme_color_override("font_color",Color("8a7658")); column.add_child(hint)


func _make_material_arrow(caption: String, step: int) -> Button:
	var arrow := Button.new(); arrow.text = caption
	arrow.custom_minimum_size = Vector2(30,30); arrow.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	arrow.add_theme_font_size_override("font_size",12); arrow.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_menu_button(arrow); arrow.pressed.connect(_cycle_material.bind(step))
	return arrow


func _style_menu_button(button: Button) -> void:
	var normal := StyleBoxFlat.new(); normal.bg_color = Color("f6e9cb"); normal.border_color = Color("c2a273"); normal.set_border_width_all(1); normal.set_corner_radius_all(6)
	var hover := normal.duplicate(); hover.bg_color = Color("fcf3dc"); hover.border_color = Color("b07f36"); hover.set_border_width_all(2)
	var disabled := normal.duplicate(); disabled.bg_color = Color("ded0b2"); disabled.border_color = Color("b9a684")
	button.add_theme_stylebox_override("normal",normal); button.add_theme_stylebox_override("hover",hover)
	button.add_theme_stylebox_override("focus",hover); button.add_theme_stylebox_override("disabled",disabled)
	button.add_theme_color_override("font_color",Color("3a2c1c")); button.add_theme_color_override("font_disabled_color",Color("8b8474"))
	# При наведении текст должен оставаться тёмным, а не пропадать.
	button.add_theme_color_override("font_hover_color",Color("3a2c1c")); button.add_theme_color_override("font_pressed_color",Color("3a2c1c"))
	button.add_theme_color_override("font_focus_color",Color("3a2c1c"))


func _open_upgrade_menu(target: Node3D = null) -> void:
	if is_instance_valid(target): _upgrade_target = target
	if not is_instance_valid(_upgrade_target): return
	# Кузня по ПКМ открывает стол с оружием, а не апгрейд.
	if _upgrade_target.has_method("open_crafting"):
		if bool(_upgrade_target.call("open_crafting")): return
	_menu_open = true
	_refresh_menu_text()
	_upgrade_menu.visible = true
	if is_instance_valid(_placement_panel): _placement_panel.visible = false
	if is_instance_valid(player): player.set_mouse_captured(false)
	_position_upgrade_menu()


func _close_upgrade_menu(recapture: bool = true) -> void:
	_menu_open = false
	if is_instance_valid(_upgrade_menu): _upgrade_menu.visible = false
	if recapture and selected: call_deferred("_capture_cursor")


func _refresh_menu_text() -> void:
	if not is_instance_valid(_upgrade_target) or not is_instance_valid(inventory): return
	var cost := int(_upgrade_target.call("upgrade_cost"))
	var have := int(inventory.call("count","stone"))
	var stone_done := bool(_upgrade_target.call("is_upgraded"))
	_upgrade_title.text = _target_title(_upgrade_target)
	_upgrade_button.text = "УЖЕ КАМЕННЫЙ" if stone_done else "КАМЕНЬ · %d (есть %d)" % [cost,have]
	_upgrade_button.disabled = stone_done or have < cost
	_demolish_button.text = "СНЕСТИ · %d %s НА ЗЕМЛЮ" % [cost,"КАМНЯ" if stone_done else "ДЕРЕВА"]


func _position_upgrade_menu() -> void:
	if not is_instance_valid(_upgrade_menu) or not is_instance_valid(_upgrade_target): return
	var camera := get_viewport().get_camera_3d()
	if camera == null: return
	var world: Vector3 = _upgrade_target.global_position + Vector3.UP * 2.2
	if camera.is_position_behind(world): return
	var screen := camera.unproject_position(world)
	var viewport := get_viewport().get_visible_rect().size
	_upgrade_menu.reset_size()
	_upgrade_menu.position = Vector2(
		clampf(screen.x - _upgrade_menu.size.x * 0.5,12.0,maxf(12.0,viewport.x - _upgrade_menu.size.x - 12.0)),
		clampf(screen.y - _upgrade_menu.size.y,12.0,maxf(12.0,viewport.y - _upgrade_menu.size.y - 12.0)))


func _do_upgrade() -> void:
	var upgraded := _upgrade_target
	_try_upgrade()
	if is_instance_valid(upgraded) and is_instance_valid(_upgrade_target): _show_highlight(_upgrade_target)
	if is_instance_valid(_upgrade_target): _refresh_menu_text()
	else: _close_upgrade_menu()


func _do_demolish() -> void:
	var target := _upgrade_target
	if not is_instance_valid(target): return
	var cost := int(target.call("upgrade_cost"))
	var material := "stone" if bool(target.call("is_upgraded")) else "wood"
	var resource_name := "камня" if material == "stone" else "дерева"
	var props: Variant = scene.get("preview_battlefield_props") if is_instance_valid(scene) else null
	var dropped := false
	if is_instance_valid(props) and props.has_method("drop_building_material"):
		dropped = bool(props.call("drop_building_material",target.global_position,cost,material).get("ok",false))
	if not dropped and is_instance_valid(inventory): inventory.call("add_resource",material,cost)
	huts.erase(target)
	target.queue_free()
	_upgrade_target = null
	_hover_building = null
	_menu_open = false
	if is_instance_valid(_upgrade_menu): _upgrade_menu.visible = false
	_hide_highlight()
	call_deferred("_capture_cursor")
	_notice("Постройка снесена · %d %s на земле" % [cost,resource_name],true)


func _try_upgrade() -> void:
	var target := _upgrade_target
	if not is_instance_valid(target) or not is_instance_valid(inventory): return
	var cost := int(target.call("upgrade_cost"))
	var have := int(inventory.call("count","stone"))
	if have < cost:
		_notice("Не хватает %d камня" % (cost - have),false); return
	if not bool(inventory.call("spend_resource","stone",cost)):
		_notice("Не хватает камня",false); return
	if bool(target.call("upgrade_to","stone")):
		_notice("Постройка стала каменной · −%d камня" % cost,true)
		_upgrade_target = null
		if is_instance_valid(_placement_panel): _placement_panel.visible = false
	else:
		inventory.call("add_resource","stone",cost)
		_notice("Эту постройку нельзя улучшить",false)


func _placement_reason(at: Transform3D) -> String:
	if is_instance_valid(castle):
		var local:=castle.to_local(at.origin); var half:=float(castle.call("wall_half")) if castle.has_method("wall_half") else 64.0
		if absf(local.x)<half+CASTLE_MARGIN and absf(local.z)<half+CASTLE_MARGIN: return "Строительство у замка запрещено"
	if _is_water_footprint(at): return "На воде строить нельзя"
	var support_reason:=_support_reason(at)
	if not support_reason.is_empty(): return support_reason
	# Keep the overlap volume above the support plane. Centering it exactly at
	# half-height made heightfield chunks count as obstacles on ordinary ground.
	_placement_query.transform=at.translated_local(Vector3(0,_active_footprint().y*0.5+0.4,0))
	var hits:=player.get_world_3d().direct_space_state.intersect_shape(_placement_query,8)
	for hit:Dictionary in hits:
		var collider:Variant=hit.get("collider")
		# Прилипание ставит секцию торец в торец: касание соседа не «занято».
		if is_instance_valid(collider) and is_instance_valid(_snap_owner) \
				and collider.has_meta("construction_hut_owner") \
				and collider.get_meta("construction_hut_owner") == _snap_owner: continue
		# The five support rays already validate the terrain under the whole hut.
		# Rolling HeightMap chunks may protrude into the broad building box and are
		# support, not an obstacle. Keep every real prop/body in this overlap path.
		if is_instance_valid(collider) and str(collider.name).begins_with("TerrainCollision_"): continue
		return "Место занято"
	return ""

func _is_water_footprint(at:Transform3D)->bool:
	var ship:Variant=scene.get("preview_ship") if is_instance_valid(scene) else null
	var basin:Variant=ship.get("basin") if is_instance_valid(ship) else null
	if not is_instance_valid(basin) or not basin.has_method("depth_at"): return false
	var half:=_active_footprint()*0.42
	for offset:Vector3 in [Vector3.ZERO,Vector3(-half.x,0,-half.z),Vector3(half.x,0,-half.z),Vector3(-half.x,0,half.z),Vector3(half.x,0,half.z)]:
		var point:Vector3=at*offset
		if float(basin.call("depth_at",point.x,point.z))>0.08: return true
	return false

func _support_reason(at: Transform3D) -> String:
	var half:=_active_footprint()*0.42
	var samples:=[Vector3.ZERO,Vector3(-half.x,0,-half.z),Vector3(half.x,0,-half.z),Vector3(-half.x,0,half.z),Vector3(half.x,0,half.z)]
	var min_y:=INF; var max_y:=-INF
	for offset:Vector3 in samples:
		var world:=at*offset
		var ray:=PhysicsRayQueryParameters3D.create(world+Vector3.UP*2.0,world-Vector3.UP*3.0,1,[player.get_rid()])
		ray.collide_with_areas=false
		var hit:=player.get_world_3d().direct_space_state.intersect_ray(ray)
		if hit.is_empty() or Vector3(hit.normal).y<0.58: return "Нужна ровная твёрдая земля"
		var y:=float(Vector3(hit.position).y)
		if y < -0.2: return "На воде строить нельзя"
		min_y=minf(min_y,y); max_y=maxf(max_y,y)
	# A log hut can settle on the ordinary rolling meadow. Reject actual banks and
	# ledges, but do not require an unnaturally billiard-flat 5 x 4 metre patch.
	var tolerance := 0.85 * maxf(1.0,_active_footprint().x / 5.0)
	if max_y-min_y > tolerance: return "Слишком неровная поверхность"
	return ""

func _set_valid(value: bool, reason: String) -> void:
	_valid=value; _last_reason=reason
	var costs:=_active_costs()
	var affordable:=_can_afford(costs)
	if is_instance_valid(_ghost_material):
		_ghost_material.albedo_color=Color(0.18,0.88,0.32,0.34) if value and affordable else Color(0.95,0.64,0.12,0.4) if value else Color(0.95,0.16,0.12,0.38)
	if is_instance_valid(_placement_label):
		if value and affordable: _placement_label.text="ЛКМ · строить · %s   ПКМ · другая постройка   Колесо · повернуть"%_costs_text(costs)
		elif value: _placement_label.text="Не хватает %s   Q · сменить предмет"%_missing_text(costs)
		else: _placement_label.text=reason+"   ·   Q — оружие"
		_placement_label.add_theme_color_override("font_color",Color("b9efb4") if value and affordable else Color("f2c46f") if value else Color("ffaaa0"))

func _confirm() -> void:
	var reason:=_placement_reason(_candidate)
	if not reason.is_empty(): _set_valid(false,reason); _notice(reason,false); return
	var item:=_active_item()
	var costs:=_active_costs(item)
	if not _can_afford(costs):
		_set_valid(true,""); _notice("Не хватает %s · Q — сменить предмет"%_missing_text(costs),false); return
	var paid: Array[String] = []
	for id: String in costs:
		if bool(inventory.call("spend_resource",id,int(costs[id]))):
			paid.append(id)
		else:
			# Частичная оплата откатывается: ни ресурсов, ни постройки.
			for back: String in paid: inventory.call("add_resource",back,int(costs[back]))
			_set_valid(true,""); _notice("Не хватает %s · Q — сменить предмет"%_missing_text(costs),false); return
	var listing_material:="stone" if item.has("costs") else _placing_material
	var building:=_make_building(str(item.get("id","")))
	if building.has_method("bind_player"): building.call("bind_player",player)
	if building.has_method("bind_resources"): building.call("bind_resources",inventory,scene.get("preview_weapons"))
	building.name="PlayerBuild_%d"%huts.size(); building.set_meta("build_id",str(item.get("id",""))); scene.add_child(building)
	var result:Dictionary=building.install(_candidate)
	if not bool(result.get("ok",false)):
		building.queue_free()
		for id: String in costs: inventory.call("add_resource",id,int(costs[id]))
		_notice("Не удалось начать строительство",false); return
	# Сразу из камня: постройка ставится деревянной и тут же перестраивается
	# в кладку, пока идёт анимация стройки. Кузня строится своей моделью.
	if listing_material == "stone" and not item.get("fixed_material",false) and building.has_method("upgrade_to"):
		building.set("_complete", true)
		building.call("upgrade_to","stone")
	huts.append(building)
	var chain:=selected and _can_afford(costs)
	if chain:
		placing=true; _ghost.visible=true; _placement_panel.visible=true
		_notice("Строительство началось · −%s · можно ставить ещё"%_costs_text(costs),true)
		_update_candidate()
	else:
		placing=false; _placing_item={}; _ghost.visible=false; _placement_panel.visible=false
		_notice("Строительство началось · −%s"%_costs_text(costs),true)
		call_deferred("_capture_cursor")
	_refresh_selector()

func _make_building(id: String) -> Node3D:
	if id=="wood_fence": return WoodFence.new() as Node3D
	if id=="tall_wall": return TallWall.new() as Node3D
	if id=="wood_gate": return WoodGate.new() as Node3D
	if id=="wood_tower": return WoodTower.new() as Node3D
	if id=="forge": return Forge.new() as Node3D
	if id=="cozy_house": return CozyHouse.new() as Node3D
	if id=="tall_gate": return TallGate.new() as Node3D
	return WoodHut.new() as Node3D

func _notice(value:String,positive:bool)->void:
	if is_instance_valid(inventory) and inventory.has_method("notify"): inventory.call("notify",value,positive)

func _build_ghost() -> void:
	_ghost_material=StandardMaterial3D.new(); _ghost_material.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	_ghost_material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED; _ghost_material.no_depth_test=true
	var mesh:=BoxMesh.new(); mesh.size=Vector3.ONE; mesh.material=_ghost_material
	_ghost_mm=MultiMesh.new(); _ghost_mm.transform_format=MultiMesh.TRANSFORM_3D; _ghost_mm.mesh=mesh
	_ghost=MultiMeshInstance3D.new(); _ghost.name="BuildingGhost"; _ghost.multimesh=_ghost_mm; _ghost.visible=false; scene.add_child(_ghost)
	_rebuild_ghost(_current_building())

## Призрак собирается из коробок той же постройки: у кибитки — сруб, у забора —
## ряд брёвен. Габарит, цвет и поворот при этом остаются общими.
func _rebuild_ghost(item: Dictionary) -> void:
	if not is_instance_valid(_ghost_mm): return
	var specs:Array=_ghost_specs(item,_placing_material)
	_ghost_mm.instance_count=specs.size()
	for i in specs.size():
		var piece:Dictionary=specs[i]
		_ghost_mm.set_instance_transform(i,Transform3D(Basis.from_euler(piece.get("r",Vector3.ZERO)).scaled_local(piece.s),piece.p))

## Призрак показывает выбранный материал: для камня берём кладочную модель.
func _ghost_specs(item: Dictionary, material: String) -> Array:
	var id := str(item.get("id",""))
	if material == "stone":
		match id:
			"wood_fence": return _box_specs(WoodFence.stone_specification())
			"tall_wall": return _box_specs(TallWall.stone_specification())
			"wood_gate": return _box_specs(WoodGate.stone_specification())
			"wood_tower": return _box_specs(WoodTower.stone_specification())
			"wood_hut": return _box_specs(WoodHut.stone_specification())
	match id:
		"wood_fence": return WoodFence.ghost_specification()
		"tall_wall": return TallWall.ghost_specification()
		"wood_gate": return WoodGate.ghost_specification()
		"wood_tower": return WoodTower.ghost_specification()
		"forge": return Forge.ghost_specification()
		"cozy_house": return CozyHouse.ghost_specification()
		"tall_gate": return TallGate.ghost_specification()
	return WoodHut.specification()

func _box_specs(specs: Array) -> Array:
	var result: Array = []
	for piece: Dictionary in specs:
		result.append({"p":piece.p,"s":piece.s,"r":Vector3.ZERO})
	return result

func _build_held_model() -> void:
	_held_root=Node3D.new(); _held_root.name="BuildingPlanHeld"; player._visual.add_child(_held_root)
	_held_root.position=Vector3(0.0,1.08,0.22); _held_root.rotation=Vector3(0.52,0.0,0.0); _held_root.visible=false
	var paper:=MeshInstance3D.new(); var page:=PlaneMesh.new(); page.size=Vector2(0.72,0.45)
	var paper_mat:=StandardMaterial3D.new(); paper_mat.albedo_texture=_plan_texture(); paper_mat.roughness=0.9
	paper_mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	# Плоскость рисует текстуру снизу вверх: разворачиваем, чтобы домик стоял ровно.
	paper_mat.uv1_scale=Vector3(1.0,-1.0,1.0); paper_mat.uv1_offset=Vector3(0.0,1.0,0.0)
	page.material=paper_mat; paper.mesh=page; _held_root.add_child(paper)
	var rig: Skeleton3D=player.get("_pose_skeleton") as Skeleton3D
	if is_instance_valid(rig):
		_grip_pose=PlanGripPose.new(); _grip_pose.name="BuildingPlanTwoHandGrip"
		(_grip_pose as PlanGripPose).plan=weakref(self)
		_grip_pose.influence=1.0; rig.add_child(_grip_pose)

func _pose_plan_hands() -> void:
	if not selected or not is_instance_valid(player) or not is_instance_valid(_held_root): return
	if player.get("_pose_authority") != &"on_foot": return
	_grip_pose_samples += 1
	var rig: Skeleton3D=player.get("_pose_skeleton") as Skeleton3D
	if not is_instance_valid(rig): return
	for side: String in ["l", "r"]:
		var upper:=rig.find_bone("upperarm_"+side)
		var fore:=rig.find_bone("forearm_"+side)
		var hand:=rig.find_bone("hand_"+side)
		if mini(upper,mini(fore,hand))<0: continue
		var sign_x: float=-1.0 if side=="l" else 1.0
		var target_world:=_held_root.to_global(Vector3(sign_x*0.31,-0.025,0.07))
		var target:Vector3=rig.global_transform.affine_inverse()*target_world
		var shoulder:Vector3=rig.get_bone_global_pose(upper).origin
		var elbow:Vector3=rig.get_bone_global_pose(fore).origin
		var wrist:Vector3=rig.get_bone_global_pose(hand).origin
		var a:=shoulder.distance_to(elbow); var b:=elbow.distance_to(wrist)
		var direction:=target-shoulder
		if a<0.001 or b<0.001 or direction.length_squared()<0.0001: continue
		var distance:=clampf(direction.length(),absf(a-b)+0.001,a+b-0.001)
		direction=direction.normalized()
		var pole:=elbow-shoulder-direction*(elbow-shoulder).dot(direction)
		if pole.length_squared()<0.0001: pole=Vector3(sign_x,0.0,0.0)-direction*direction.x*sign_x
		pole=pole.normalized()
		var along:float=(a*a-b*b+distance*distance)/(2.0*distance)
		var wanted_elbow:=shoulder+direction*along+pole*sqrt(maxf(0.0,a*a-along*along))
		_point_plan_bone(rig,upper,fore,wanted_elbow)
		_point_plan_bone(rig,fore,hand,shoulder+direction*distance)

func _point_plan_bone(rig:Skeleton3D,bone:int,child:int,target:Vector3)->void:
	var current:Transform3D=rig.get_bone_global_pose(bone)
	var from:Vector3=rig.get_bone_global_pose(child).origin-current.origin
	var to:Vector3=target-current.origin
	if from.length_squared()<0.000001 or to.length_squared()<0.000001: return
	var rotated:=Basis(Quaternion(from.normalized(),to.normalized()))*current.basis
	var parent_index:=rig.get_bone_parent(bone)
	var parent_basis:=rig.get_bone_global_pose(parent_index).basis if parent_index>=0 else Basis.IDENTITY
	var local:Transform3D=rig.get_bone_pose(bone)
	local.basis=parent_basis.inverse()*rotated
	rig.set_bone_pose(bone,local)

## Текстура листа в руках — та же пергаментная иконка плана, отрендеренная
## в SubViewport: бумага, скотч и карандашный домик, как на карточке.
func _plan_texture() -> Texture2D:
	var viewport:=SubViewport.new(); viewport.size=Vector2i(512,320)
	viewport.transparent_bg=false; viewport.disable_3d=true
	viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	_held_root.add_child(viewport)
	var back:=ColorRect.new(); back.color=Color("e7d5ad"); back.size=Vector2(512,320); viewport.add_child(back)
	var icon: Control=PlanIcon.new(); icon.size=Vector2(512,320); viewport.add_child(icon)
	return viewport.get_texture()

func _build_selector() -> void:
	_layer=CanvasLayer.new(); _layer.layer=29; add_child(_layer)
	_selector=PanelContainer.new(); _selector.name="ConstructionCatalogue"; _selector.visible=false; _selector.position=Vector2(42,92); _selector.custom_minimum_size=Vector2(650,520); _layer.add_child(_selector)
	# Каталог — тот же пергамент, что и карточка плана в Q: тёмные чернила,
	# коричневая рамка, лист лежит поверх мира с мягкой тенью.
	var style:=StyleBoxFlat.new(); style.bg_color=Color("e7d5ad"); style.border_color=Color("8a6a44"); style.set_border_width_all(2); style.set_corner_radius_all(10)
	style.content_margin_left=18; style.content_margin_right=18; style.content_margin_top=16; style.content_margin_bottom=16
	style.shadow_color=Color(0.05,0.04,0.03,0.45); style.shadow_size=8; style.shadow_offset=Vector2(0,4)
	_selector.add_theme_stylebox_override("panel",style)
	var column:=VBoxContainer.new(); column.add_theme_constant_override("separation",10); _selector.add_child(column)
	var title:=Label.new(); title.text="ПЛАН ПОСТРОЙКИ"; title.add_theme_font_size_override("font_size",26); title.add_theme_color_override("font_color",Color("3a2c1c")); column.add_child(title)
	var subtitle:=Label.new(); subtitle.text="КАТАЛОГ ПОСТРОЕК"; subtitle.add_theme_font_size_override("font_size",13); subtitle.add_theme_color_override("font_color",Color("7a6446")); column.add_child(subtitle)
	var rule:=ColorRect.new(); rule.color=Color("c3ab84"); rule.custom_minimum_size=Vector2(0,1); rule.mouse_filter=Control.MOUSE_FILTER_IGNORE; column.add_child(rule)
	var carousel:=HBoxContainer.new(); carousel.name="ConstructionCarousel"; carousel.custom_minimum_size=Vector2(610,230); carousel.add_theme_constant_override("separation",9); column.add_child(carousel)
	_carousel_previous=_build_carousel_arrow("CarouselPrevious","◀"); _carousel_previous.pressed.connect(_move_carousel.bind(-1)); carousel.add_child(_carousel_previous)
	_build_button=Button.new(); _build_button.name="CarouselBuildingCard"; _build_button.custom_minimum_size=Vector2(510,230); _build_button.size_flags_horizontal=Control.SIZE_EXPAND_FILL; _build_button.pressed.connect(_choose_current_building); carousel.add_child(_build_button)
	_carousel_next=_build_carousel_arrow("CarouselNext","▶"); _carousel_next.pressed.connect(_move_carousel.bind(1)); carousel.add_child(_carousel_next)
	var card_style:=StyleBoxFlat.new(); card_style.bg_color=Color("f6e9cb"); card_style.border_color=Color("c2a273"); card_style.set_border_width_all(1); card_style.set_corner_radius_all(8); _build_button.add_theme_stylebox_override("normal",card_style)
	var hover:=card_style.duplicate(); hover.bg_color=Color("fcf3dc"); hover.border_color=Color("b07f36"); hover.set_border_width_all(2); _build_button.add_theme_stylebox_override("hover",hover); _build_button.add_theme_stylebox_override("focus",hover)
	var card:=HBoxContainer.new(); card.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); card.offset_left=15; card.offset_right=-15; card.offset_top=13; card.offset_bottom=-13; card.mouse_filter=Control.MOUSE_FILTER_IGNORE; card.add_theme_constant_override("separation",15); _build_button.add_child(card)
	_carousel_preview=PanelContainer.new(); _carousel_preview.name="CarouselPreview"; _carousel_preview.custom_minimum_size=Vector2(205,184); _carousel_preview.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var preview_style:=StyleBoxFlat.new(); preview_style.bg_color=Color("d6bf95"); preview_style.border_color=Color("a4845a"); preview_style.set_border_width_all(1); preview_style.set_corner_radius_all(7); preview_style.content_margin_left=7; preview_style.content_margin_right=7; preview_style.content_margin_top=7; preview_style.content_margin_bottom=7
	_carousel_preview.add_theme_stylebox_override("panel",preview_style); card.add_child(_carousel_preview)
	var info:=VBoxContainer.new(); info.size_flags_horizontal=Control.SIZE_EXPAND_FILL; info.mouse_filter=Control.MOUSE_FILTER_IGNORE; card.add_child(info)
	_carousel_name=Label.new(); _carousel_name.add_theme_font_size_override("font_size",21); _carousel_name.add_theme_color_override("font_color",Color("3a2c1c")); info.add_child(_carousel_name)
	_carousel_description=Label.new(); _carousel_description.add_theme_font_size_override("font_size",14); _carousel_description.add_theme_color_override("font_color",Color("5e4a2f")); _carousel_description.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART; _carousel_description.custom_minimum_size=Vector2(278,0); _carousel_description.size_flags_horizontal=Control.SIZE_EXPAND_FILL; info.add_child(_carousel_description)
	_cost_label=Label.new(); _cost_label.text="СТОИМОСТЬ  ·  15 ДРЕВЕСИНЫ"; _cost_label.add_theme_font_size_override("font_size",14); _cost_label.add_theme_color_override("font_color",Color("8a5a1f")); _cost_label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART; _cost_label.custom_minimum_size=Vector2(278,0); _cost_label.size_flags_horizontal=Control.SIZE_EXPAND_FILL; info.add_child(_cost_label)
	# Выбор материала каруселью: стрелки листают дерево/камень (и будущие ресурсы).
	var material_row:=HBoxContainer.new(); material_row.add_theme_constant_override("separation",6); info.add_child(material_row)
	_material_row=material_row
	var material_caption:=Label.new(); material_caption.text="СТРОИТЬ ИЗ:"; material_caption.add_theme_font_size_override("font_size",11); material_caption.add_theme_color_override("font_color",Color("7a6446")); material_caption.vertical_alignment=VERTICAL_ALIGNMENT_CENTER; material_caption.size_flags_vertical=Control.SIZE_SHRINK_CENTER; material_row.add_child(material_caption)
	_material_previous=_make_material_arrow("◀",-1); material_row.add_child(_material_previous)
	_material_label=Label.new(); _material_label.custom_minimum_size=Vector2(126,28); _material_label.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	_material_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER; _material_label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	_material_label.add_theme_font_size_override("font_size",13); _material_label.add_theme_color_override("font_color",Color("3a2c1c")); material_row.add_child(_material_label)
	_material_next=_make_material_arrow("▶",1); material_row.add_child(_material_next)
	_carousel_counter=Label.new(); _carousel_counter.name="CarouselCounter"; _carousel_counter.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER; _carousel_counter.add_theme_font_size_override("font_size",12); _carousel_counter.add_theme_color_override("font_color",Color("7a6446")); column.add_child(_carousel_counter)
	var resource_row:=PanelContainer.new(); resource_row.custom_minimum_size=Vector2(0,45); var row_style:=StyleBoxFlat.new(); row_style.bg_color=Color("ddc9a1"); row_style.set_corner_radius_all(6); row_style.content_margin_left=12; row_style.content_margin_right=12; resource_row.add_theme_stylebox_override("panel",row_style); column.add_child(resource_row)
	_owned_label=Label.new(); _owned_label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER; _owned_label.add_theme_font_size_override("font_size",14); resource_row.add_child(_owned_label)
	_status=Label.new(); _status.add_theme_font_size_override("font_size",15); column.add_child(_status)
	var action_center:=CenterContainer.new(); action_center.custom_minimum_size=Vector2(0,30); column.add_child(action_center)
	var action:=Label.new(); action.name="BuildActionText"; action.text="ЛКМ  ·  ВЫБРАТЬ МЕСТО ДЛЯ ПОСТРОЙКИ"; action.add_theme_font_size_override("font_size",14); action.add_theme_color_override("font_color",Color("6a4a22")); action_center.add_child(action)
	_action_label=action
	var future_sections:=VBoxContainer.new(); future_sections.name="FutureConstructionSections"; future_sections.set_meta("section_insertion_point",true); column.add_child(future_sections)
	var hint:=Label.new(); hint.text="ЛКМ · выбрать    Q · оружие    Esc · закрыть"; hint.add_theme_font_size_override("font_size",13); hint.add_theme_color_override("font_color",Color("8a7658")); column.add_child(hint)
	_refresh_carousel_card()
	_refresh_selector()
	_placement_panel=PanelContainer.new(); _placement_panel.visible=false; _placement_panel.set_anchors_preset(Control.PRESET_CENTER_TOP); _placement_panel.position=Vector2(-235,24); _placement_panel.custom_minimum_size=Vector2(470,42); _layer.add_child(_placement_panel)
	var placement_style:=StyleBoxFlat.new(); placement_style.bg_color=Color("111719dc"); placement_style.border_color=Color("9b7a43"); placement_style.set_border_width_all(1); placement_style.set_corner_radius_all(7); _placement_panel.add_theme_stylebox_override("panel",placement_style)
	_placement_label=Label.new(); _placement_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER; _placement_label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER; _placement_label.add_theme_font_size_override("font_size",14); _placement_panel.add_child(_placement_label)
	_build_upgrade_menu()

func snapshot()->Dictionary:
	return {"selected":selected,"placing":placing,"selector_open":selector_open,"valid":_valid,"reason":_last_reason,"huts":huts.size(),"cost":HUT_COST,"wood":int(inventory.call("count","wood")) if is_instance_valid(inventory) else 0}

## Цена постройки: либо один материал (wood/stone), либо фиксированный набор
## ресурсов, как у кузницы (100 камня + 55 железа + 20 дерева).
func _active_costs(item: Dictionary = {}) -> Dictionary:
	if item.is_empty(): item = _active_item()
	if item.has("costs"): return item["costs"]
	if item.has("iron_cost"):
		return {(_placing_material if placing else _build_material): int(item.get("cost",HUT_COST)), "iron": int(item.get("iron_cost",0))}
	return {_placing_material if placing else _build_material: int(item.get("cost",HUT_COST))}


func _can_afford(costs: Dictionary) -> bool:
	if not is_instance_valid(inventory): return false
	for id: String in costs:
		if int(inventory.call("count",id)) < int(costs[id]): return false
	return true


func _missing_text(costs: Dictionary) -> String:
	var parts: Array[String] = []
	for id: String in costs:
		var lack := int(costs[id]) - int(inventory.call("count",id))
		if lack > 0: parts.append("%d %s" % [lack,str(RESOURCE_GENITIVE.get(id,"РЕСУРСА"))])
	return " и ".join(parts)


func _costs_text(costs: Dictionary) -> String:
	var parts: Array[String] = []
	for id: String in costs:
		parts.append("%d %s" % [int(costs[id]),str(RESOURCE_GENITIVE.get(id,"РЕСУРСА"))])
	return " + ".join(parts)


func _cycle_material(step: int) -> void:
	var order: Array[String] = ["wood","stone"]
	var index := order.find(_build_material)
	if index < 0: index = 0
	_select_material(order[(index + step + order.size()) % order.size()])


func _select_material(material: String) -> void:
	if not material in ["wood","stone"]: return
	_build_material = material
	_refresh_carousel_card()
	_refresh_selector()


func _refresh_selector()->void:
	if not is_instance_valid(inventory): return
	var item:=_current_building(); var cost:=int(item.get("cost",HUT_COST)); var resource:=_build_material
	var ready:=bool(item.get("ready",false))
	var costs:=_active_costs(item)
	var affordable:=_can_afford(costs)
	if is_instance_valid(_owned_label):
		if item.has("costs"):
			var stock: Array[String] = []
			for id: String in costs:
				stock.append("%s · %d" % [str(RESOURCE_TITLES.get(id,"РЕСУРС")),int(inventory.call("count",id))])
			_owned_label.text = "  ·  ".join(stock)
		else:
			var have:=int(inventory.call("count",resource))
			_owned_label.text="%s В НАЛИЧИИ  ·  %d"%[str(RESOURCE_TITLES.get(resource,"РЕСУРС")),have]
		_owned_label.add_theme_color_override("font_color",Color("2f6b3a") if affordable else Color("8a5a1f"))
	if is_instance_valid(_status):
		if not ready:
			_status.text="●  СЛОТ СВОБОДЕН  ·  СКОРО"
			_status.add_theme_color_override("font_color",Color("7a6446"))
		else:
			_status.text="●  ДОСТУПНО ДЛЯ СТРОИТЕЛЬСТВА" if affordable else "●  НЕ ХВАТАЕТ %s"%_missing_text(costs)
			_status.add_theme_color_override("font_color",Color("2f6b3a") if affordable else Color("9c3a22"))
	if is_instance_valid(_action_label):
		_action_label.text="ЛКМ  ·  ВЫБРАТЬ МЕСТО ДЛЯ ПОСТРОЙКИ" if ready else "СКОРО  ·  МОДЕЛЬ И ФОТО ПОЗЖЕ"
		_action_label.add_theme_color_override("font_color",Color("6a4a22") if ready else Color("8b8474"))

func _build_carousel_arrow(node_name:String,caption:String)->Button:
	var button:=Button.new(); button.name=node_name; button.text=caption; button.custom_minimum_size=Vector2(40,230)
	button.add_theme_font_size_override("font_size",22); button.add_theme_color_override("font_color",Color("6a4a22"))
	var normal:=StyleBoxFlat.new(); normal.bg_color=Color("f6e9cb"); normal.border_color=Color("c2a273"); normal.set_border_width_all(1); normal.set_corner_radius_all(8)
	var hover:=normal.duplicate(); hover.bg_color=Color("fcf3dc"); hover.border_color=Color("b07f36"); hover.set_border_width_all(2)
	button.add_theme_stylebox_override("normal",normal); button.add_theme_stylebox_override("hover",hover); button.add_theme_stylebox_override("focus",hover); button.add_theme_stylebox_override("pressed",hover)
	return button

static func carousel_step(index:int,count:int,direction:int)->int:
	if count<=0: return 0
	return posmod(index+direction,count)

func _move_carousel(direction:int)->void:
	if _building_catalog.size()<=1: return
	_carousel_index=carousel_step(_carousel_index,_building_catalog.size(),direction)
	_refresh_carousel_card(); _refresh_selector()

func _current_building()->Dictionary:
	if _building_catalog.is_empty(): return {"resource":"wood","cost":HUT_COST}
	_carousel_index=clampi(_carousel_index,0,_building_catalog.size()-1)
	return _building_catalog[_carousel_index]

func _refresh_carousel_card()->void:
	if not is_instance_valid(_carousel_preview): return
	var item:=_current_building()
	var cost:=int(item.get("cost",0))
	var costs:=_active_costs(item)
	_carousel_name.text=str(item.get("title","ПОСТРОЙКА"))
	_carousel_description.text=str(item.get("description",""))
	_cost_label.text="СТОИМОСТЬ  ·  %s"%_costs_text(costs)
	if is_instance_valid(_material_row): _material_row.visible=not item.has("costs")
	if is_instance_valid(_material_label):
		var have:=int(inventory.call("count",_build_material)) if is_instance_valid(inventory) else 0
		_material_label.text="%s · %d"%["ДЕРЕВО" if _build_material=="wood" else "КАМЕНЬ",cost]
		_material_label.add_theme_color_override("font_color",Color("3a2c1c") if have>=cost else Color("a3543a"))
	_carousel_counter.text="%d  /  %d"%[_carousel_index+1,_building_catalog.size()]
	_carousel_previous.disabled=_building_catalog.size()<=1; _carousel_next.disabled=_building_catalog.size()<=1
	for child in _carousel_preview.get_children(): child.queue_free()
	if str(item.get("preview",""))=="wood_hut":
		var preview:=WoodHutPreview3D.new(); preview.name="ExactHut3DPreview"; _carousel_preview.add_child(preview)
	elif str(item.get("preview",""))=="wood_fence":
		var fence_preview:=WoodFencePreview3D.new(); fence_preview.name="ExactFence3DPreview"; _carousel_preview.add_child(fence_preview)
	elif str(item.get("preview",""))=="wood_gate":
		var gate_preview:=WoodGatePreview3D.new(); gate_preview.name="ExactGate3DPreview"; _carousel_preview.add_child(gate_preview)
	elif str(item.get("preview",""))=="tall_wall":
		var wall_preview:=TallWallPreview3D.new(); wall_preview.name="ExactTallWall3DPreview"; _carousel_preview.add_child(wall_preview)
	elif str(item.get("preview",""))=="forge":
		var forge_preview:=ForgePreview3D.new(); forge_preview.name="ExactForge3DPreview"; _carousel_preview.add_child(forge_preview)
	elif str(item.get("preview",""))=="cozy_house":
		var cozy_preview:=CozyHousePreview3D.new(); cozy_preview.name="ExactCozyHouse3DPreview"; _carousel_preview.add_child(cozy_preview)
	elif str(item.get("preview",""))=="tall_gate":
		var tall_gate_preview:=TallGatePreview3D.new(); tall_gate_preview.name="ExactTallGate3DPreview"; _carousel_preview.add_child(tall_gate_preview)
	elif str(item.get("preview",""))=="wood_tower":
		var tower_preview:=WoodTowerPreview3D.new(); tower_preview.name="ExactTower3DPreview"; _carousel_preview.add_child(tower_preview)
	else:
		# Пустой слот: фото и модель появятся, когда постройка будет придумана.
		var column:=VBoxContainer.new(); column.alignment=BoxContainer.ALIGNMENT_CENTER
		column.mouse_filter=Control.MOUSE_FILTER_IGNORE; _carousel_preview.add_child(column)
		var mark:=Label.new(); mark.text="?"; mark.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		mark.add_theme_font_size_override("font_size",64); mark.add_theme_color_override("font_color",Color("b19a72")); column.add_child(mark)
		var hint:=Label.new(); hint.text="НЕТ ФОТО"; hint.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		hint.add_theme_font_size_override("font_size",11); hint.add_theme_color_override("font_color",Color("a08a64")); column.add_child(hint)
