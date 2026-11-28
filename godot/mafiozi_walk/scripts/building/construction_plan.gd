extends Node
const WoodHut = preload("res://scripts/building/player_wood_hut.gd")
const WoodHutPreview3D = preload("res://scripts/building/wood_hut_preview_3d.gd")
const PLAN_ID := "building_plan"
const HUT_COST := 15
const CASTLE_MARGIN := 20.0
const BUILDING_CATALOG := [
	{
		"id":"wood_hut", "title":"КИБИТКА",
		"description":"Готовая кибитка в 3D\nБревенчатые стены\nДверной проём · 2 окна",
		"resource":"wood", "cost":HUT_COST, "preview":"wood_hut", "ready":true
	},
	{
		"id":"barn", "title":"АМБАР",
		"description":"Слот свободен\nМодель и фото добавим позже",
		"resource":"wood", "cost":25, "preview":"", "ready":false
	},
	{
		"id":"forge", "title":"КУЗНЯ",
		"description":"Слот свободен\nМодель и фото добавим позже",
		"resource":"wood", "cost":35, "preview":"", "ready":false
	},
	{
		"id":"house", "title":"ДОМ",
		"description":"Слот свободен\nМодель и фото добавим позже",
		"resource":"wood", "cost":40, "preview":"", "ready":false
	},
	{
		"id":"watchtower", "title":"СТОРОЖЕВАЯ БАШНЯ",
		"description":"Слот свободен\nМодель и фото добавим позже",
		"resource":"wood", "cost":50, "preview":"", "ready":false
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
var _building_catalog: Array[Dictionary] = []
var _placement_panel: PanelContainer
var _placement_label: Label
var _rotation_offset := 0.0
var huts: Array[Node3D] = []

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
	placing=false; selector_open=false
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
		if code==KEY_ESCAPE and (placing or selector_open): cancel(true); return true
		if code in [KEY_Q,KEY_1,KEY_2,KEY_3,KEY_4,KEY_5,KEY_6] and (placing or selector_open):
			cancel(false)
			return false
	if event is InputEventMouseButton:
		var mouse:=event as InputEventMouseButton
		if placing and mouse.pressed and mouse.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			_rotation_offset += deg_to_rad(15.0) * (1.0 if mouse.button_index==MOUSE_BUTTON_WHEEL_UP else -1.0)
			_update_candidate(); return true
		if mouse.button_index==MOUSE_BUTTON_RIGHT and mouse.pressed and not placing:
			_open_selector(); return true
		if mouse.button_index==MOUSE_BUTTON_LEFT and mouse.pressed and placing:
			_confirm(); return true
	return selector_open or placing

func _open_selector() -> void:
	selector_open=true; _refresh_selector(); _selector.visible=true; player.set_mouse_captured(false)

func _choose_hut() -> void:
	_choose_current_building()

func _choose_current_building() -> void:
	if _building_catalog.is_empty(): return
	var item:=_current_building()
	if not bool(item.get("ready",false)):
		_notice("Эта постройка ещё в разработке",false)
		return
	selector_open=false; _selector.visible=false; placing=true; _ghost.visible=true
	_placement_panel.visible=true
	call_deferred("_capture_cursor"); _update_candidate()

func _capture_cursor() -> void:
	if not selected or selector_open or not is_instance_valid(player) or not player.is_inside_tree(): return
	player.set_mouse_captured(true)
	Input.mouse_mode=Input.MOUSE_MODE_CAPTURED

func _process(delta: float) -> void:
	if not selected or not placing: return
	_placement_clock += delta
	if _placement_clock >= 0.05:
		_placement_clock=fmod(_placement_clock,0.05); _update_candidate()

func _update_candidate() -> void:
	var camera:=player.get_preview_camera() as Camera3D
	if not is_instance_valid(camera): _set_valid(false,"Нет камеры"); return
	var origin:=camera.global_position; var direction:=-camera.global_basis.z
	var query:=PhysicsRayQueryParameters3D.create(origin,origin+direction*22.0,1,[player.get_rid()])
	query.collide_with_areas=false
	var hit:=player.get_world_3d().direct_space_state.intersect_ray(query)
	var point:Vector3
	if not hit.is_empty() and Vector3(hit.normal).y>0.45: point=hit.position
	else:
		var plane:=Plane(Vector3.UP,0.0); var projected:Variant=plane.intersects_ray(origin,direction)
		if projected==null: _set_valid(false,"Наведите на землю"); return
		point=projected
	if point.distance_to(player.global_position)>18.0: point=player.global_position+(point-player.global_position).normalized()*18.0
	var yaw:=atan2(direction.x,direction.z)+_rotation_offset
	_candidate=Transform3D(Basis(Vector3.UP,yaw),Vector3(point.x,point.y,point.z))
	_ghost.global_transform=_candidate
	var reason:=_placement_reason(_candidate)
	_set_valid(reason.is_empty(),reason)

func _placement_reason(at: Transform3D) -> String:
	if is_instance_valid(castle):
		var local:=castle.to_local(at.origin); var half:=float(castle.call("wall_half")) if castle.has_method("wall_half") else 64.0
		if absf(local.x)<half+CASTLE_MARGIN and absf(local.z)<half+CASTLE_MARGIN: return "Строительство у замка запрещено"
	if _is_water_footprint(at): return "На воде строить нельзя"
	var support_reason:=_support_reason(at)
	if not support_reason.is_empty(): return support_reason
	# Keep the overlap volume above the support plane. Centering it exactly at
	# half-height made heightfield chunks count as obstacles on ordinary ground.
	_placement_query.transform=at.translated_local(Vector3(0,2.2,0))
	var hits:=player.get_world_3d().direct_space_state.intersect_shape(_placement_query,8)
	for hit:Dictionary in hits:
		var collider:Variant=hit.get("collider")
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
	for offset:Vector3 in [Vector3.ZERO,Vector3(-2.1,0,-1.7),Vector3(2.1,0,-1.7),Vector3(-2.1,0,1.7),Vector3(2.1,0,1.7)]:
		var point:Vector3=at*offset
		if float(basin.call("depth_at",point.x,point.z))>0.08: return true
	return false

func _support_reason(at: Transform3D) -> String:
	var samples:=[Vector3.ZERO,Vector3(-2.1,0,-1.7),Vector3(2.1,0,-1.7),Vector3(-2.1,0,1.7),Vector3(2.1,0,1.7)]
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
	if max_y-min_y>0.85: return "Слишком неровная поверхность"
	return ""

func _set_valid(value: bool, reason: String) -> void:
	_valid=value; _last_reason=reason
	var have:=int(inventory.call("count","wood")) if is_instance_valid(inventory) else 0
	var affordable:=have>=HUT_COST
	if is_instance_valid(_ghost_material):
		_ghost_material.albedo_color=Color(0.18,0.88,0.32,0.34) if value and affordable else Color(0.95,0.64,0.12,0.4) if value else Color(0.95,0.16,0.12,0.38)
	if is_instance_valid(_placement_label):
		if value and affordable: _placement_label.text="ЛКМ · строить за 15 древесины   Колесо · повернуть   Q · оружие"
		elif value: _placement_label.text="Не хватает %d древесины   Q · сменить предмет"%(HUT_COST-have)
		else: _placement_label.text=reason+"   ·   Q — оружие"
		_placement_label.add_theme_color_override("font_color",Color("b9efb4") if value and affordable else Color("f2c46f") if value else Color("ffaaa0"))

func _confirm() -> void:
	var reason:=_placement_reason(_candidate)
	if not reason.is_empty(): _set_valid(false,reason); _notice(reason,false); return
	var have:=int(inventory.call("count","wood"))
	if have<HUT_COST:
		_set_valid(true,""); _notice("Не хватает %d древесины · Q — сменить предмет" % (HUT_COST-have),false); return
	if not bool(inventory.call("spend_resource","wood",HUT_COST)):
		_notice("Не хватает древесины",false); return
	var hut:=WoodHut.new() as Node3D; hut.name="PlayerWoodHut_%d"%huts.size(); scene.add_child(hut)
	var result:Dictionary=hut.install(_candidate)
	if not bool(result.get("ok",false)):
		hut.queue_free(); inventory.call("add_resource","wood",HUT_COST); _notice("Не удалось начать строительство",false); return
	huts.append(hut); _notice("Строительство началось · −15 древесины",true)
	placing=false; _ghost.visible=false; _placement_panel.visible=false
	call_deferred("_capture_cursor")
	_refresh_selector()

func _notice(value:String,positive:bool)->void:
	if is_instance_valid(inventory) and inventory.has_method("notify"): inventory.call("notify",value,positive)

func _build_ghost() -> void:
	_ghost_material=StandardMaterial3D.new(); _ghost_material.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	_ghost_material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED; _ghost_material.no_depth_test=true
	var mesh:=BoxMesh.new(); mesh.size=Vector3.ONE; mesh.material=_ghost_material
	var specs:=WoodHut.specification(); _ghost_mm=MultiMesh.new(); _ghost_mm.transform_format=MultiMesh.TRANSFORM_3D
	_ghost_mm.instance_count=specs.size(); _ghost_mm.mesh=mesh
	for i in specs.size():
		var p:Dictionary=specs[i]; _ghost_mm.set_instance_transform(i,Transform3D(Basis.from_euler(p.get("r",Vector3.ZERO)).scaled_local(p.s),p.p))
	_ghost=MultiMeshInstance3D.new(); _ghost.name="KibitkaGhost"; _ghost.multimesh=_ghost_mm; _ghost.visible=false; scene.add_child(_ghost)

func _build_held_model() -> void:
	_held_root=Node3D.new(); _held_root.name="BuildingPlanHeld"; player._visual.add_child(_held_root)
	_held_root.position=Vector3(0.26,1.08,0.42); _held_root.rotation=Vector3(0.0,0.0,-0.12); _held_root.visible=false
	var paper:=MeshInstance3D.new(); var page:=BoxMesh.new(); page.size=Vector3(0.55,0.42,0.025)
	var paper_mat:=StandardMaterial3D.new(); paper_mat.albedo_color=Color("d9c487"); page.material=paper_mat; paper.mesh=page; _held_root.add_child(paper)
	for x in [-0.29,0.29]:
		var roll:=MeshInstance3D.new(); var cylinder:=CylinderMesh.new(); cylinder.height=0.48; cylinder.top_radius=0.045; cylinder.bottom_radius=0.045
		var wood:=StandardMaterial3D.new(); wood.albedo_color=Color("704127"); cylinder.material=wood; roll.mesh=cylinder; roll.position=Vector3(x,0,0); _held_root.add_child(roll)

func _build_selector() -> void:
	_layer=CanvasLayer.new(); _layer.layer=29; add_child(_layer)
	_selector=PanelContainer.new(); _selector.name="ConstructionCatalogue"; _selector.visible=false; _selector.position=Vector2(42,92); _selector.custom_minimum_size=Vector2(650,520); _layer.add_child(_selector)
	var style:=StyleBoxFlat.new(); style.bg_color=Color("111718f5"); style.border_color=Color("c79a4c"); style.set_border_width_all(2); style.set_corner_radius_all(12); style.content_margin_left=18; style.content_margin_right=18; style.content_margin_top=16; style.content_margin_bottom=16; _selector.add_theme_stylebox_override("panel",style)
	var column:=VBoxContainer.new(); column.add_theme_constant_override("separation",10); _selector.add_child(column)
	var title:=Label.new(); title.text="ПЛАН ПОСТРОЙКИ"; title.add_theme_font_size_override("font_size",26); title.add_theme_color_override("font_color",Color("f1d282")); column.add_child(title)
	var subtitle:=Label.new(); subtitle.text="ПОСТРОЙКИ"; subtitle.add_theme_font_size_override("font_size",13); subtitle.add_theme_color_override("font_color",Color("9eaaa6")); column.add_child(subtitle)
	column.add_child(HSeparator.new())
	var carousel:=HBoxContainer.new(); carousel.name="ConstructionCarousel"; carousel.custom_minimum_size=Vector2(610,230); carousel.add_theme_constant_override("separation",9); column.add_child(carousel)
	_carousel_previous=_build_carousel_arrow("CarouselPrevious","◀"); _carousel_previous.pressed.connect(_move_carousel.bind(-1)); carousel.add_child(_carousel_previous)
	_build_button=Button.new(); _build_button.name="CarouselBuildingCard"; _build_button.custom_minimum_size=Vector2(510,230); _build_button.size_flags_horizontal=Control.SIZE_EXPAND_FILL; _build_button.pressed.connect(_choose_current_building); carousel.add_child(_build_button)
	_carousel_next=_build_carousel_arrow("CarouselNext","▶"); _carousel_next.pressed.connect(_move_carousel.bind(1)); carousel.add_child(_carousel_next)
	var card_style:=StyleBoxFlat.new(); card_style.bg_color=Color("202829"); card_style.border_color=Color("56625e"); card_style.set_border_width_all(1); card_style.set_corner_radius_all(9); _build_button.add_theme_stylebox_override("normal",card_style)
	var hover:=card_style.duplicate(); hover.bg_color=Color("283332"); hover.border_color=Color("dfb45f"); hover.set_border_width_all(2); _build_button.add_theme_stylebox_override("hover",hover); _build_button.add_theme_stylebox_override("focus",hover)
	var card:=HBoxContainer.new(); card.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); card.offset_left=15; card.offset_right=-15; card.offset_top=13; card.offset_bottom=-13; card.mouse_filter=Control.MOUSE_FILTER_IGNORE; card.add_theme_constant_override("separation",15); _build_button.add_child(card)
	_carousel_preview=PanelContainer.new(); _carousel_preview.name="CarouselPreview"; _carousel_preview.custom_minimum_size=Vector2(205,184); _carousel_preview.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var preview_style:=StyleBoxFlat.new(); preview_style.bg_color=Color("182021"); preview_style.border_color=Color("8f7243"); preview_style.set_border_width_all(1); preview_style.set_corner_radius_all(7); preview_style.content_margin_left=7; preview_style.content_margin_right=7; preview_style.content_margin_top=7; preview_style.content_margin_bottom=7
	_carousel_preview.add_theme_stylebox_override("panel",preview_style); card.add_child(_carousel_preview)
	var info:=VBoxContainer.new(); info.size_flags_horizontal=Control.SIZE_EXPAND_FILL; info.mouse_filter=Control.MOUSE_FILTER_IGNORE; card.add_child(info)
	_carousel_name=Label.new(); _carousel_name.add_theme_font_size_override("font_size",21); _carousel_name.add_theme_color_override("font_color",Color("f0d28a")); info.add_child(_carousel_name)
	_carousel_description=Label.new(); _carousel_description.add_theme_font_size_override("font_size",14); _carousel_description.add_theme_color_override("font_color",Color("bdc7c3")); info.add_child(_carousel_description)
	_cost_label=Label.new(); _cost_label.text="СТОИМОСТЬ  ·  15 ДРЕВЕСИНЫ"; _cost_label.add_theme_font_size_override("font_size",14); _cost_label.add_theme_color_override("font_color",Color("d9b668")); info.add_child(_cost_label)
	_carousel_counter=Label.new(); _carousel_counter.name="CarouselCounter"; _carousel_counter.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER; _carousel_counter.add_theme_font_size_override("font_size",12); _carousel_counter.add_theme_color_override("font_color",Color("9eaaa6")); column.add_child(_carousel_counter)
	var resource_row:=PanelContainer.new(); resource_row.custom_minimum_size=Vector2(0,45); var row_style:=StyleBoxFlat.new(); row_style.bg_color=Color("1b2324"); row_style.set_corner_radius_all(7); row_style.content_margin_left=12; row_style.content_margin_right=12; resource_row.add_theme_stylebox_override("panel",row_style); column.add_child(resource_row)
	_owned_label=Label.new(); _owned_label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER; _owned_label.add_theme_font_size_override("font_size",14); resource_row.add_child(_owned_label)
	_status=Label.new(); _status.add_theme_font_size_override("font_size",15); column.add_child(_status)
	var action_center:=CenterContainer.new(); action_center.custom_minimum_size=Vector2(0,30); column.add_child(action_center)
	var action:=Label.new(); action.name="BuildActionText"; action.text="ЛКМ  ·  ВЫБРАТЬ МЕСТО ДЛЯ ПОСТРОЙКИ"; action.add_theme_font_size_override("font_size",14); action.add_theme_color_override("font_color",Color("e7cf9b")); action_center.add_child(action)
	_action_label=action
	var future_sections:=VBoxContainer.new(); future_sections.name="FutureConstructionSections"; future_sections.set_meta("section_insertion_point",true); column.add_child(future_sections)
	var hint:=Label.new(); hint.text="ЛКМ · выбрать    Q · оружие    Esc · закрыть"; hint.add_theme_font_size_override("font_size",13); hint.add_theme_color_override("font_color",Color("889692")); column.add_child(hint)
	_refresh_carousel_card()
	_refresh_selector()
	_placement_panel=PanelContainer.new(); _placement_panel.visible=false; _placement_panel.set_anchors_preset(Control.PRESET_CENTER_TOP); _placement_panel.position=Vector2(-235,24); _placement_panel.custom_minimum_size=Vector2(470,42); _layer.add_child(_placement_panel)
	var placement_style:=StyleBoxFlat.new(); placement_style.bg_color=Color("111719dc"); placement_style.border_color=Color("9b7a43"); placement_style.set_border_width_all(1); placement_style.set_corner_radius_all(7); _placement_panel.add_theme_stylebox_override("panel",placement_style)
	_placement_label=Label.new(); _placement_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER; _placement_label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER; _placement_label.add_theme_font_size_override("font_size",14); _placement_panel.add_child(_placement_label)

func snapshot()->Dictionary:
	return {"selected":selected,"placing":placing,"selector_open":selector_open,"valid":_valid,"reason":_last_reason,"huts":huts.size(),"cost":HUT_COST,"wood":int(inventory.call("count","wood")) if is_instance_valid(inventory) else 0}

func _refresh_selector()->void:
	if not is_instance_valid(inventory): return
	var item:=_current_building(); var cost:=int(item.get("cost",HUT_COST)); var resource:=str(item.get("resource","wood"))
	var ready:=bool(item.get("ready",false))
	var have:=int(inventory.call("count",resource)); var missing:=maxi(0,cost-have); var affordable:=missing==0
	if is_instance_valid(_owned_label):
		_owned_label.text="%s В НАЛИЧИИ  ·  %d"%[str(RESOURCE_TITLES.get(resource,"РЕСУРС")),have]
		_owned_label.add_theme_color_override("font_color",Color("b9e3b0") if affordable else Color("e7c27a"))
	if is_instance_valid(_status):
		if not ready:
			_status.text="●  СЛОТ СВОБОДЕН  ·  СКОРО"
			_status.add_theme_color_override("font_color",Color("9eaaa6"))
		else:
			_status.text="●  ДОСТУПНО ДЛЯ СТРОИТЕЛЬСТВА" if affordable else "●  НЕ ХВАТАЕТ %d %s"%[missing,str(RESOURCE_GENITIVE.get(resource,"РЕСУРСА"))]
			_status.add_theme_color_override("font_color",Color("7fd28a") if affordable else Color("ec9b87"))
	if is_instance_valid(_action_label):
		_action_label.text="ЛКМ  ·  ВЫБРАТЬ МЕСТО ДЛЯ ПОСТРОЙКИ" if ready else "СКОРО  ·  МОДЕЛЬ И ФОТО ПОЗЖЕ"
		_action_label.add_theme_color_override("font_color",Color("e7cf9b") if ready else Color("8b9793"))

func _build_carousel_arrow(node_name:String,caption:String)->Button:
	var button:=Button.new(); button.name=node_name; button.text=caption; button.custom_minimum_size=Vector2(40,230)
	button.add_theme_font_size_override("font_size",22); button.add_theme_color_override("font_color",Color("e8cd91"))
	var normal:=StyleBoxFlat.new(); normal.bg_color=Color("192122"); normal.border_color=Color("4c5855"); normal.set_border_width_all(1); normal.set_corner_radius_all(8)
	var hover:=normal.duplicate(); hover.bg_color=Color("2b3534"); hover.border_color=Color("d7ad5b")
	button.add_theme_stylebox_override("normal",normal); button.add_theme_stylebox_override("hover",hover); button.add_theme_stylebox_override("focus",hover)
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
	var resource:=str(item.get("resource","wood"))
	_carousel_name.text=str(item.get("title","ПОСТРОЙКА"))
	_carousel_description.text=str(item.get("description",""))
	_cost_label.text="СТОИМОСТЬ  ·  %d %s"%[int(item.get("cost",0)),str(RESOURCE_GENITIVE.get(resource,"РЕСУРСА"))]
	_carousel_counter.text="%d  /  %d"%[_carousel_index+1,_building_catalog.size()]
	_carousel_previous.disabled=_building_catalog.size()<=1; _carousel_next.disabled=_building_catalog.size()<=1
	for child in _carousel_preview.get_children(): child.queue_free()
	if str(item.get("preview",""))=="wood_hut":
		var preview:=WoodHutPreview3D.new(); preview.name="ExactHut3DPreview"; _carousel_preview.add_child(preview)
	else:
		# Пустой слот: фото и модель появятся, когда постройка будет придумана.
		var column:=VBoxContainer.new(); column.alignment=BoxContainer.ALIGNMENT_CENTER
		column.mouse_filter=Control.MOUSE_FILTER_IGNORE; _carousel_preview.add_child(column)
		var mark:=Label.new(); mark.text="?"; mark.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		mark.add_theme_font_size_override("font_size",64); mark.add_theme_color_override("font_color",Color("6f6450")); column.add_child(mark)
		var hint:=Label.new(); hint.text="НЕТ ФОТО"; hint.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		hint.add_theme_font_size_override("font_size",11); hint.add_theme_color_override("font_color",Color("8b8474")); column.add_child(hint)
