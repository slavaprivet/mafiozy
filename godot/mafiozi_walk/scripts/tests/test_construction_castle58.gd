extends SceneTree
var checks:=0
func check(value:bool,message:String)->void:
	checks+=1
	if not value: push_error("CONSTRUCTION_CASTLE58_FAIL "+message); quit(1)

func _initialize()->void: call_deferred("run")
func run()->void:
	var packed:=load("res://scenes/castle.tscn") as PackedScene
	var scene:=packed.instantiate(); root.add_child(scene)
	for i in 180: await physics_frame
	var weapons:Node=scene.get("preview_weapons")
	var resources:Node=scene.get("preview_resource_inventory")
	check(is_instance_valid(weapons),"weapon host")
	check(is_instance_valid(resources),"resource inventory")
	check(is_instance_valid(weapons.construction_plan),"construction controller bound")
	check(str(weapons._walk_ui.grid.get_child(0).name)=="building_plan","plan is first Q card")
	check(bool(weapons._walk_ui.choices.building_plan.button.visible),"plan card visible in castle")
	weapons._walk_ui._refresh_armor()
	check(weapons._walk_ui.armor_grid.get_child_count()>=4,"starter armor available in Q without crafting")
	check(bool(weapons.equip("building_plan").get("ok",false)),"plan equips")
	check(str(weapons.fire_state.weaponId)=="building_plan","plan is active non-weapon state")
	check(not weapons.armed(),"plan does not arm firearm pipeline")
	check(not scene.preview_sword_prototype._selected,"plan disables melee and unarmed attacks")
	var plan_pose_before:int=weapons.construction_plan._grip_pose_samples
	for pose_frame in 4: await process_frame
	check(weapons.construction_plan._grip_pose_samples>plan_pose_before,"live skeleton modifier holds the plan")
	weapons.construction_plan._pose_plan_hands()
	var plan_rig:Skeleton3D=scene._player._pose_skeleton
	for side:String in ["l","r"]:
		var hand_bone:=plan_rig.find_bone("hand_"+side)
		var held_edge:Vector3=weapons.construction_plan._held_root.to_global(Vector3(-0.31 if side=="l" else 0.31,-0.025,0.07))
		var hand_world:=plan_rig.to_global(plan_rig.get_bone_global_pose(hand_bone).origin)
		check(hand_world.distance_to(held_edge)<0.22,"plan "+side+" hand holds the paper edge")
	var plan:Node=weapons.construction_plan
	var castle:Node3D=scene.get("preview_castle")
	check(not str(plan._placement_reason(Transform3D(Basis.IDENTITY,castle.global_position))).is_empty(),"castle footprint denied")
	var ship:Node=scene.get("preview_ship")
	check(is_instance_valid(ship) and is_instance_valid(ship.get("basin")),"water basin available")
	var basin:Node=ship.get("basin")
	var water_point:=Vector3(115.0,float(basin.call("water_level")),975.0)
	check(float(basin.call("depth_at",water_point.x,water_point.z))>0.08,"water sample is wet")
	check(str(plan._placement_reason(Transform3D(Basis.IDENTITY,water_point)))=="На воде строить нельзя","water placement explicitly denied")
	plan._choose_hut(); await process_frame
	check(bool(scene.get("_player").get("_free_mouse_look")),"placement recaptures gameplay mouse")
	var player:Node=scene.get("_player"); var zoom_before:float=float(player.camera_distance); var rotation_before:float=plan._rotation_offset
	var wheel:=InputEventMouseButton.new(); wheel.pressed=true; wheel.button_index=MOUSE_BUTTON_WHEEL_UP; wheel.factor=1.0
	player._unhandled_input(wheel)
	check(not is_equal_approx(plan._rotation_offset,rotation_before),"placement wheel rotates hut")
	check(is_equal_approx(float(player.camera_distance),zoom_before),"placement wheel does not zoom camera")
	var no_resource_candidate:=Transform3D(Basis.IDENTITY,Vector3(0.0,0.05,720.0))
	check(str(plan._placement_reason(no_resource_candidate)).is_empty(),"resource failure fixture is buildable")
	plan._candidate=no_resource_candidate; plan.placing=true; plan._confirm()
	check(plan.placing and resources.count("wood")==0,"failed resource spend keeps placement active")
	var q_event:=InputEventKey.new(); q_event.pressed=true; q_event.physical_keycode=KEY_Q
	check(bool(weapons.input_event(q_event)),"weapon host accepts Q from placement")
	check(not plan.placing,"Q cancels active placement")
	check(weapons.menu_open,"Q opens weapon menu after failed build")
	await process_frame
	check(Input.mouse_mode==Input.MOUSE_MODE_VISIBLE,"Q arsenal exposes a clickable cursor after placement")
	weapons.set_menu(false)
	var zoom_after_placement:float=float(player.camera_distance); player._unhandled_input(wheel)
	check(not is_equal_approx(float(player.camera_distance),zoom_after_placement),"wheel zoom returns after placement closes")
	check(is_instance_valid(plan._selector.find_child("ExactHut3DPreview",true,false)),"selector contains exact 3D hut preview")
	check(is_instance_valid(plan._selector.find_child("ConstructionCarousel",true,false)),"selector exposes buildings carousel")
	check(is_instance_valid(plan._selector.find_child("CarouselPrevious",true,false)),"carousel exposes previous control")
	check(is_instance_valid(plan._selector.find_child("CarouselNext",true,false)),"carousel exposes next control")
	check(str(plan._selector.find_child("CarouselCounter",true,false).text)=="1  /  %d"%plan._building_catalog.size(),"carousel reports selected card")
	check(is_instance_valid(plan._selector.find_child("FutureConstructionSections",true,false)),"future categories have a stable insertion point")
	# Каталог листается по кругу: кибитка, забор, затем пустые слоты с ценой.
	plan._move_carousel(1); await process_frame
	check(str(plan._selector.find_child("CarouselCounter",true,false).text)=="2  /  %d"%plan._building_catalog.size(),"carousel advances to the next slot")
	check(str(plan._carousel_name.text)=="ЗАБОР","second slot is the wooden fence")
	check(bool(plan._current_building().get("ready",false)),"fence is buildable")
	check(str(plan._cost_label.text).contains("5 ДРЕВЕСИНЫ"),"fence costs five wood")
	check(is_instance_valid(plan._selector.find_child("ExactFence3DPreview",true,false)),"fence slot shows its own 3D preview")
	plan._move_carousel(1); await process_frame
	check(str(plan._carousel_name.text)=="ВЫСОКАЯ СТЕНА","third slot is the tall wall")
	check(bool(plan._current_building().get("ready",false)),"tall wall is buildable")
	check(str(plan._cost_label.text).contains("15 ДРЕВЕСИНЫ"),"tall wall costs three fence sections")
	check(is_instance_valid(plan._selector.find_child("ExactTallWall3DPreview",true,false)),"tall wall slot shows its own 3D preview")
	plan._move_carousel(1); await process_frame
	check(str(plan._carousel_name.text)=="ВОРОТА","fourth slot is the gate")
	check(bool(plan._current_building().get("ready",false)),"gate is buildable")
	check(str(plan._cost_label.text).contains("8 ДРЕВЕСИНЫ"),"gate costs eight wood")
	check(is_instance_valid(plan._selector.find_child("ExactGate3DPreview",true,false)),"gate slot shows its own 3D preview")
	plan._move_carousel(1); await process_frame
	check(str(plan._carousel_name.text)=="БАШНЯ ЛУЧНИКА","fifth slot is the archer tower")
	check(bool(plan._current_building().get("ready",false)),"tower is buildable")
	check(str(plan._cost_label.text).contains("30 ДРЕВЕСИНЫ"),"tower costs thirty wood")
	check(is_instance_valid(plan._selector.find_child("ExactTower3DPreview",true,false)),"tower slot shows its own 3D preview")
	plan._move_carousel(1); await process_frame
	check(str(plan._carousel_name.text)=="АМБАР","sixth slot keeps a future name")
	check(not bool(plan._current_building().get("ready",false)),"empty slot is not buildable")
	plan._choose_current_building(); await process_frame
	check(not plan.placing,"empty slot does not start placement")
	plan._move_carousel(-1); plan._move_carousel(-1); plan._move_carousel(-1); plan._move_carousel(-1); plan._move_carousel(-1); await process_frame
	check(plan._carousel_index==0 and str(plan._carousel_name.text)=="КИБИТКА","carousel returns to the hut")
	plan._move_carousel(-1); await process_frame
	check(plan._carousel_index==plan._building_catalog.size()-1,"left arrow wraps to the last slot")
	plan._move_carousel(1); await process_frame
	check(plan._carousel_index==0,"right arrow wraps back to the hut")
	check(str(plan._placement_reason(Transform3D(Basis.IDENTITY,Vector3(0.0,0.05,1035.0))))!="Место занято","terrain chunks do not count as obstacles")
	var meadow_samples:=0; var meadow_buildable:=0
	for z in range(1000,1081,10):
		for x in range(-80,81,20):
			meadow_samples+=1
			if str(plan._placement_reason(Transform3D(Basis.IDENTITY,Vector3(x,0.05,z)))).is_empty(): meadow_buildable+=1
	check(meadow_buildable*3>=meadow_samples,"ordinary meadow is broadly buildable")
	check(resources.add_resource("wood",15),"seed construction wood")
	var candidates:=[]
	for z in range(995,1081,10):
		for x in range(-80,81,20): candidates.append(Vector3(x,0.05,z))
	for z in range(720,806,10):
		for x in range(-80,81,20): candidates.append(Vector3(x,0.05,z))
	var chosen:=Transform3D.IDENTITY
	for point:Vector3 in candidates:
		var candidate:=Transform3D(Basis.IDENTITY,point)
		if str(plan._placement_reason(candidate)).is_empty(): chosen=candidate; break
	check(chosen!=Transform3D.IDENTITY,"outside placement found")
	plan._candidate=chosen; plan.placing=true; plan._confirm()
	check(resources.count("wood")==0,"15 wood spent once")
	check(plan.huts.size()==1,"one hut spawned")
	var hut:Node=plan.huts[0]
	for i in 6: hut._physics_process(1.0)
	check(bool(hut.snapshot().complete),"hut completes in bounded build")
	# Кибитка тоже перестраивается в кладку, деревянными остаются крыша и пол.
	check(resources.add_resource("stone",15),"seed hut stone")
	plan.set("_upgrade_target",hut)
	plan.call("_try_upgrade")
	for i in 6: hut._physics_process(1.0)
	check(bool(hut.call("is_upgraded")) and bool(hut.snapshot().complete),"hut rebuilds into masonry")
	await physics_frame; await physics_frame
	var passage_shape:=BoxShape3D.new(); passage_shape.size=Vector3(1.1,1.75,0.55)
	var passage_query:=PhysicsShapeQueryParameters3D.new(); passage_query.shape=passage_shape; passage_query.collision_mask=1; passage_query.collide_with_areas=false
	var passage_clear:=true
	for local_z in [-2.35,-2.0,-1.65,-1.2]:
		passage_query.transform=Transform3D(chosen.basis,chosen*Vector3(0.0,0.93,float(local_z)))
		var passage_hits:Array[Dictionary]=scene.get_world_3d().direct_space_state.intersect_shape(passage_query,16)
		for passage_hit:Dictionary in passage_hits:
			if passage_hit.get("collider")==hut._body: passage_clear=false
	check(passage_clear,"door corridor remains physically clear")
	check(str(plan._placement_reason(chosen))=="Место занято","finished hut remains a real placement obstacle")
	var catapult:Node=scene.get("preview_catapult")
	check(is_instance_valid(catapult),"live castle catapult available for hut routing")
	catapult._fly_velocity=Vector3(0.0,0.0,22.0)
	catapult._impact({"position":hut.to_global(Vector3(0.0,1.2,-2.0)),"normal":Vector3.BACK,"collider":hut._body})
	check(bool(catapult._last_impact.get("hut",false)) and bool(catapult._last_impact.get("ok",false)),"live catapult impact routes into built hut structure")
	# Второй готовый слот — забор: своя цена, свой призрак, свои запреты.
	plan._move_carousel(1); await process_frame
	check(str(plan._carousel_name.text)=="ЗАБОР","catalogue is on the fence")
	plan._choose_current_building(); await process_frame
	check(plan.placing,"fence starts placement")
	check(plan._placement_shape.size==Vector3(2.8,1.95,0.62),"fence uses its own placement volume")
	check(plan._ghost_mm.instance_count>0,"fence ghost is rebuilt from its own parts")
	check(str(plan._placement_reason(Transform3D(Basis.IDENTITY,castle.global_position)))=="Строительство у замка запрещено","castle denied for the fence")
	check(str(plan._placement_reason(Transform3D(Basis.IDENTITY,water_point)))=="На воде строить нельзя","water denied for the fence")
	var fence_at:=Transform3D.IDENTITY
	for offset:Vector3 in [Vector3(-6.0,0.0,0.0),Vector3(6.0,0.0,0.0),Vector3(0.0,0.0,-6.0),Vector3(0.0,0.0,6.0),Vector3(-8.0,0.0,3.0)]:
		var spot:=Transform3D(Basis.IDENTITY,chosen.origin+offset)
		if str(plan._placement_reason(spot)).is_empty(): fence_at=spot; break
	check(fence_at!=Transform3D.IDENTITY,"free spot for the fence found")
	check(resources.add_resource("wood",5),"seed fence wood")
	plan._candidate=fence_at; plan._confirm(); await process_frame
	check(resources.count("wood")==0,"fence costs five wood once")
	check(plan.huts.size()==2,"fence is appended to the build list")
	var fence:Node=plan.huts[1]
	# Прилипание: следующая секция встаёт торец в торец с уже стоящей.
	var first_fence:Node3D=fence
	var fence_axis:=first_fence.global_basis.x.normalized()
	var fence_end:=first_fence.global_position + fence_axis * 1.3
	var snap:Dictionary=plan.call("_snap_to_neighbour",fence_end + Vector3(0.4,0.0,0.3),first_fence.global_rotation.y)
	check(not snap.is_empty(),"fence snaps next to the previous section")
	check((Vector3(snap.get("point",Vector3.ZERO)) - (fence_end + fence_axis * 1.3)).length() < 0.01,"snapped section continues the fence line")
	check(int(fence.snapshot().pieces)>20,"fence is a full palisade section")
	# Апгрейд в камень: ПКМ рядом с постройкой, цена как у дерева.
	check(resources.add_resource("stone",5),"seed stone for the upgrade")
	plan.set("_upgrade_target",fence)
	var stone_before:=int(resources.count("stone"))
	plan.call("_try_upgrade")
	check(bool(fence.call("is_upgraded")),"fence rebuilds into stone")
	check(stone_before-int(resources.count("stone"))==5,"stone upgrade costs five blocks")
	for i in 3: fence.call("_physics_process",1.0)
	check(bool(fence.snapshot().complete),"stone rebuild completes")
	check(float(fence.snapshot().hp)>100.0,"stone fence is tougher than wood")
	check(not bool(fence.call("apply_melee_hit",fence.get("_body"),fence.global_position+Vector3(0.0,1.0,0.0),12.0,Vector3.ZERO,"axe").get("ok",true)),"stone ignores melee weapons")
	check(fence.has_method("apply_explosion") and fence.has_method("apply_melee_hit"),"fence answers the same damage contract as the hut")
	check(not plan.placing,"with no wood left the placement closes after one section")
	# Сразу из камня: материал выбирается в каталоге, а не только апгрейдом.
	check(resources.add_resource("stone",5),"seed stone for a direct masonry build")
	plan.call("_select_material","stone")
	plan.call("_choose_current_building"); await process_frame
	check(plan.placing,"stone material starts placement")
	var stone_spot:=Transform3D.IDENTITY
	for offset:Vector3 in [Vector3(0.0,0.0,-5.0),Vector3(5.0,0.0,0.0),Vector3(-5.0,0.0,0.0),Vector3(0.0,0.0,5.0)]:
		var spot:=Transform3D(Basis.IDENTITY,chosen.origin+offset)
		if str(plan._placement_reason(spot)).is_empty(): stone_spot=spot; break
	check(stone_spot!=Transform3D.IDENTITY,"free spot for the stone fence")
	plan._candidate=stone_spot; plan._confirm(); await process_frame
	var stone_fence:Node=plan.huts[plan.huts.size()-1]
	for i in 3: stone_fence._physics_process(1.0)
	check(bool(stone_fence.call("is_upgraded")),"direct stone build is masonry")
	check(resources.count("stone")==0,"direct stone build spends stone")
	plan.call("_select_material","wood")
	# Цепочка: 10 дерева — две секции подряд, без повторного открытия каталога.
	check(resources.add_resource("wood",10),"seed ten wood for a fence chain")
	plan._choose_current_building(); await process_frame
	check(plan.placing,"catalogue reopens fence placement")
	var chain_spots:Array[Transform3D]=[]
	for offset:Vector3 in [Vector3(-6.0,0.0,4.0),Vector3(6.0,0.0,4.0),Vector3(-6.0,0.0,-4.0),Vector3(6.0,0.0,-4.0),Vector3(0.0,0.0,8.0),Vector3(12.0,0.0,0.0)]:
		var spot:=Transform3D(Basis.IDENTITY,chosen.origin+offset)
		if str(plan._placement_reason(spot)).is_empty(): chain_spots.append(spot)
		if chain_spots.size()>=2: break
	check(chain_spots.size()>=2,"two free spots for a fence chain")
	plan._candidate=chain_spots[0]; plan._confirm(); await process_frame
	check(plan.placing,"chain keeps placement after the first of two")
	check(bool(plan._placement_panel.visible),"chain keeps the placement hint")
	check(plan.huts.size()==4,"first chained section is built")
	check(resources.count("wood")==5,"five of ten wood spent")
	plan._candidate=chain_spots[1]; plan._confirm(); await process_frame
	check(not plan.placing,"chain closes when the wood runs out")
	check(plan.huts.size()==5,"second chained section is built")
	check(resources.count("wood")==0,"all ten wood spent")
	# Ворота: третий слот, 8 дерева, створки открываются по E.
	check(resources.add_resource("wood",8),"seed gate wood")
	plan._carousel_index=3; plan._refresh_carousel_card(); plan._refresh_selector()
	var e_key:=InputEventKey.new(); e_key.pressed=true; e_key.physical_keycode=KEY_E; e_key.keycode=KEY_E
	plan._choose_current_building(); await process_frame
	check(plan.placing,"gate starts placement")
	check(plan._placement_shape.size==Vector3(2.9,2.5,0.62),"gate uses its own placement volume")
	check(int(plan._placement_shape.size.y*100.0)>=240,"gate clearance keeps the 1.9 m hero passing")
	check(not bool(plan.input_event(e_key)),"plan does not swallow E while placing")
	var gate_at:=Transform3D.IDENTITY
	for offset:Vector3 in [Vector3(0.0,0.0,-10.0),Vector3(10.0,0.0,0.0),Vector3(-10.0,0.0,0.0),Vector3(0.0,0.0,12.0)]:
		var spot:=Transform3D(Basis.IDENTITY,chosen.origin+offset)
		if str(plan._placement_reason(spot)).is_empty(): gate_at=spot; break
	check(gate_at!=Transform3D.IDENTITY,"free spot for the gate found")
	plan._candidate=gate_at; plan._confirm(); await process_frame
	check(resources.count("wood")==0,"gate costs eight wood once")
	check(plan.huts.size()==6,"gate is appended to the build list")
	var gate:Node=plan.huts[5]
	for i in 4: gate._physics_process(1.0)
	check(bool(gate.snapshot().complete),"gate completes in bounded build")
	check(int(gate.snapshot().pieces)>18,"gate is a full two-leaf assembly")
	check(gate.has_method("action") and gate.has_method("toggle"),"gate exposes the E interaction")
	# Проём: капсула героя (1.9 м) проходит под перекладиной между столбами.
	var hero_shape:=CapsuleShape3D.new(); hero_shape.height=1.88; hero_shape.radius=0.34
	var clearance:=PhysicsShapeQueryParameters3D.new(); clearance.shape=hero_shape; clearance.collision_mask=1
	clearance.transform=Transform3D(gate.global_basis,gate.global_position+Vector3(0.0,0.94,0.0))
	var blocked:=0
	for clearance_hit:Dictionary in scene.get_world_3d().direct_space_state.intersect_shape(clearance,8):
		if clearance_hit.get("collider")==gate.get("_body"): blocked+=1
	check(blocked==0,"hero capsule fits through the gate opening")
	player._free_mouse_look=true
	player.global_position=gate.global_position+Vector3(0.0,0.1,2.4)
	await process_frame
	var gate_prompt:Dictionary=scene._current_door_action()
	check(str(gate_prompt.get("owner",""))=="gate","world prompt points at the player gate")
	check(str(gate_prompt.get("key",""))=="E","gate prompt uses E")
	var e_key2:=InputEventKey.new(); e_key2.pressed=true; e_key2.physical_keycode=KEY_E; e_key2.keycode=KEY_E
	player._free_mouse_look=true
	scene._unhandled_input(e_key2)
	await process_frame
	check(bool(gate.is_open()),"E opens the gate")
	gate._process(1.0)
	check(bool(gate.snapshot().open),"gate reports the open state")
	player._free_mouse_look=true
	scene._unhandled_input(e_key2); await process_frame
	check(not bool(gate.is_open()),"E closes the gate again")
	# Прочность как у дерева: меч почти не берёт, топор 3–5, взрыв выносит сразу.
	var gate_hp:=float(gate.snapshot().hp)
	gate.call("apply_melee_hit",gate.get("_body"),gate.global_position+Vector3(0.0,1.0,0.0),8.0,Vector3.ZERO,"sword")
	var after_sword:=float(gate.snapshot().hp)
	check(gate_hp-after_sword>0.0 and gate_hp-after_sword<2.0,"sword barely scratches the gate")
	gate.call("apply_melee_hit",gate.get("_body"),gate.global_position+Vector3(0.0,1.0,0.0),8.0,Vector3.ZERO,"axe")
	var after_axe:=float(gate.snapshot().hp)
	check(after_sword-after_axe>=3.0 and after_sword-after_axe<=5.0,"axe takes three to five hit points")
	check(not bool(gate.snapshot().destroyed),"gate survives a few hits")
	gate.call("apply_explosion",{"position":gate.global_position+Vector3(0.0,1.0,0.0),"power":40.0,"radius":3.0,"event_id":"castletest"})
	check(bool(gate.snapshot().destroyed),"explosion destroys the gate at once")
	check((gate.call("action") as Dictionary).is_empty(),"broken gate offers no E prompt")
	var fence_built:Node=plan.huts[1]
	var fence_hp:=float(fence_built.snapshot().hp)
	fence_built.call("apply_melee_hit",fence_built.get("_body"),fence_built.global_position+Vector3(0.0,1.0,0.0),8.0,Vector3.ZERO,"sword")
	check(fence_hp-float(fence_built.snapshot().hp)<2.0,"fence also resists the sword")
	fence_built.call("apply_explosion",{"position":fence_built.global_position+Vector3(0.0,1.0,0.0),"power":40.0,"radius":3.0,"event_id":"castletest"})
	check(bool(fence_built.snapshot().destroyed),"explosion destroys the fence at once")
	# Сторожевая башня: 30 дерева, сруб с площадкой и подъём по наружной лестнице.
	check(resources.add_resource("wood",30),"seed tower wood")
	plan._carousel_index=4; plan._refresh_carousel_card(); plan._refresh_selector()
	plan._choose_current_building(); await process_frame
	check(plan.placing,"tower starts placement")
	check(plan._placement_shape.size==Vector3(3.8,5.4,3.8),"tower uses its own placement volume")
	var tower_at:=Transform3D.IDENTITY
	for offset:Vector3 in [Vector3(0.0,0.0,-12.0),Vector3(12.0,0.0,0.0),Vector3(-12.0,0.0,0.0),Vector3(0.0,0.0,14.0)]:
		var spot:=Transform3D(Basis.IDENTITY,chosen.origin+offset)
		if str(plan._placement_reason(spot)).is_empty(): tower_at=spot; break
	check(tower_at!=Transform3D.IDENTITY,"free spot for the tower found")
	plan._candidate=tower_at; plan._confirm(); await process_frame
	check(resources.count("wood")==0,"tower costs thirty wood once")
	var tower:Node=plan.huts[plan.huts.size()-1]
	for i in 6: tower._physics_process(1.0)
	check(bool(tower.snapshot().complete),"tower completes in bounded build")
	check(int(tower.snapshot().pieces)>50,"tower is a full log structure")
	# Лестница поднимает героя на площадку.
	player.global_position=tower.to_global(Vector3(1.85,0.1,0.0))
	tower.set("_climbing",true)
	Input.action_press("preview_move_forward")
	for i in 12: tower.call("climb_assist",player,0.1)
	Input.action_release("preview_move_forward")
	check(player.global_position.y>2.0,"tower ladder lifts the hero")
	# Снос: постройка исчезает, дерево ложится на землю и подбирается.
	var tower_position: Vector3 = tower.global_position
	plan.set("_upgrade_target",tower)
	plan.call("_do_demolish")
	check(not plan.huts.has(tower),"demolished building leaves the build list")
	var props:Node=scene.get("preview_battlefield_props")
	var log_prompt: Dictionary = props.call("tree_log_action",tower_position) if is_instance_valid(props) else {}
	check(is_instance_valid(props) and not log_prompt.is_empty(),"demolished wood lies on the ground")
	# Каменная постройка даёт при сносе камень, а не дерево.
	var stone_position: Vector3 = stone_fence.global_position
	plan.set("_upgrade_target",stone_fence)
	plan.call("_do_demolish")
	var stone_prompt: Dictionary = props.call("tree_log_action",stone_position) if is_instance_valid(props) else {}
	check(str(stone_prompt.get("label","")).contains("камень"),"stone demolition drops stone")
	# Высокая стена: 15 дерева, втрое выше забора, оружием не берётся.
	check(resources.add_resource("wood",15),"seed tall wall wood")
	plan._carousel_index=2; plan._refresh_carousel_card(); plan._refresh_selector()
	plan._choose_current_building(); await process_frame
	check(plan.placing,"tall wall starts placement")
	check(plan._placement_shape.size.y>=5.9,"tall wall is three times the fence height")
	var wall_at:=Transform3D.IDENTITY
	for offset:Vector3 in [Vector3(0.0,0.0,16.0),Vector3(18.0,0.0,0.0),Vector3(-18.0,0.0,0.0)]:
		var wall_spot:=Transform3D(Basis.IDENTITY,chosen.origin+offset)
		if str(plan._placement_reason(wall_spot)).is_empty(): wall_at=wall_spot; break
	check(wall_at!=Transform3D.IDENTITY,"free spot for the tall wall")
	plan._candidate=wall_at; plan._confirm(); await process_frame
	var tall_wall:Node=plan.huts[plan.huts.size()-1]
	for i in 5: tall_wall._physics_process(1.0)
	check(bool(tall_wall.snapshot().complete),"tall wall completes in bounded build")
	check(not bool(tall_wall.call("apply_melee_hit",tall_wall.get("_body"),tall_wall.global_position+Vector3(0.0,2.0,0.0),12.0,Vector3.ZERO,"axe").get("ok",true)),"tall wall ignores melee weapons")
	check(bool(tall_wall.call("apply_explosion",{"position":tall_wall.global_position+Vector3(0.0,2.0,0.0),"radius":4.0,"power":60.0,"direction":Vector3.UP,"event_id":"tall"}).get("ok",true)),"tall wall falls to a siege hit")
	check(plan._placement_shape.size==Vector3(2.84,6.0,0.9),"tall wall keeps its tall placement volume")
	# Кузня: 100 камня + 55 железа + 20 дерева, по E куёт оружие.
	resources.add_resource("stone",100); resources.add_resource("iron",55); resources.add_resource("wood",20)
	plan._carousel_index=6; plan._refresh_carousel_card(); plan._refresh_selector()
	check(str(plan._cost_label.text).contains("100 КАМНЯ") and str(plan._cost_label.text).contains("55 ЖЕЛЕЗА") and str(plan._cost_label.text).contains("20 ДРЕВЕСИНЫ"),"forge costs three resources")
	plan._choose_current_building(); await process_frame
	check(plan.placing,"forge starts placement")
	var forge_at:=Transform3D.IDENTITY
	for offset:Vector3 in [Vector3(0.0,0.0,22.0),Vector3(22.0,0.0,0.0),Vector3(-22.0,0.0,0.0)]:
		var forge_spot:=Transform3D(Basis.IDENTITY,chosen.origin+offset)
		if str(plan._placement_reason(forge_spot)).is_empty(): forge_at=forge_spot; break
	check(forge_at!=Transform3D.IDENTITY,"free spot for the forge")
	plan._candidate=forge_at; plan._confirm(); await process_frame
	var forge:Node=plan.huts[plan.huts.size()-1]
	for i in 5: forge._physics_process(1.0)
	check(bool(forge.snapshot().complete),"forge completes in bounded build")
	player.global_position=forge.to_global(Vector3(1.9,0.0,2.2))
	scene.call("_update_door_hint")
	check(str(scene.get("_door_hint_owner"))=="forge","forge owns the E prompt near its workbench")
	check((scene.get("_door_hint_world") as Vector3).distance_to(forge.to_global(Vector3(1.9,1.5,0.9)))<0.01,"E forge prompt stays above the workbench")
	check(int(resources.count("stone"))==0 and int(resources.count("iron"))==0 and int(resources.count("wood"))==0,"forge spends stone, iron and wood")
	check(bool(forge.call("open_crafting")),"forge opens the crafting menu")
	forge.call("_select_recipe","axe")
	resources.add_resource("wood",2); resources.add_resource("iron",5)
	forge.call("_on_drop","wood",2)
	forge.call("_on_drop","iron",5)
	forge.call("_craft","axe")
	check(int(resources.count("iron"))==0,"axe craft spends five iron")
	check(int(resources.count("wood"))==0,"axe craft spends two wood")
	check(str(forge.snapshot()["crafting"])=="axe" and str(forge.snapshot()["table"])=="","axe remains unfinished")
	check(is_instance_valid(forge.get("_hammer")),"forge hammer attaches to hero hand")
	check(is_instance_valid(forge.get("_progress")),"five second progress appears above workbench")
	forge.call("_advance_craft",4.0)
	check(str(forge.snapshot()["table"])=="","axe cannot be taken early")
	forge.call("_advance_craft",1.0)
	check(str(forge.snapshot()["table"])=="axe","forged axe lies on the table")
	forge.call("interact")
	check(str(forge.snapshot()["table"])=="","E takes the forged axe from the table")
	check(Array(forge.snapshot()["crafted"]).has("axe"),"axe is forged")
	forge.call("close_crafting")
	# Дюпы: лишний дроп не копится, повторная ковка снова платит, двойное закрытие не возвращает.
	resources.add_resource("wood",4); resources.add_resource("iron",6)
	forge.call("open_crafting")
	forge.call("_select_recipe","sword")
	forge.call("_on_drop","wood",2); forge.call("_on_drop","iron",3)
	forge.call("_on_drop","wood",10)
	check(int(forge.get("_pending").get("wood",0))==2,"extra drop is clamped to the recipe")
	forge.call("_craft","sword")
	check(int(resources.count("wood"))==2 and int(resources.count("iron"))==3,"first sword spent the recipe")
	forge.call("_advance_craft",5.0)
	check(str(forge.snapshot()["table"])=="sword","first sword lies on the table")
	forge.call("take_weapon")
	forge.call("_on_drop","wood",2); forge.call("_on_drop","iron",3)
	forge.call("_craft","sword")
	forge.call("_advance_craft",5.0)
	check(int(resources.count("wood"))==0 and int(resources.count("iron"))==0,"second sword pays again")
	check(str(forge.snapshot()["table"])=="sword","second sword lies on the table")
	forge.call("close_crafting")
	forge.call("close_crafting")
	check(int(resources.count("wood"))==0 and int(resources.count("iron"))==0,"double close refunds nothing")
	forge.call("take_weapon")
	# Доспехи: вкладка ДОСПЕХИ, тяжёлый нагрудник 2 дерева + 18 железа.
	resources.add_resource("wood",2); resources.add_resource("iron",18)
	forge.call("open_crafting")
	forge.call("_select_category","armor")
	forge.call("_select_recipe","armor_body")
	forge.call("_on_drop","wood",2); forge.call("_on_drop","iron",18)
	forge.call("_craft","armor_body")
	var armor_model:Node=forge._table_item.find_child("ArmorPickupPreview_heavy_torso",true,false)
	check(is_instance_valid(armor_model),"forge uses the real heavy torso display model")
	check(forge._armor_stages.size()==12,"armor model is revealed in twelve stages")
	check(is_instance_valid(forge._hammer_pose) and is_instance_valid(forge._hammer),"hammer is attached to a posed arm")
	check(bool(player._station_hold) and player.global_position.distance_to(forge.to_global(Vector3(1.9,0.05,1.4)))<0.01,"hero stands at the workbench during forging")
	var forge_pose_before:int=forge._forge_pose_samples
	for i in 3: await process_frame
	check(forge._forge_pose_samples>forge_pose_before,"live skeleton modifier poses the forging arm")
	var forge_rig:Skeleton3D=player._pose_skeleton
	var forge_hand:=forge_rig.find_bone("hand_r")
	forge._craft_elapsed=0.1; forge._pose_forge_arm()
	var raised_hand:Vector3=forge_rig.global_transform*forge_rig.get_bone_global_pose(forge_hand).origin
	forge._craft_elapsed=0.27; forge._pose_forge_arm()
	var striking_hand:Vector3=forge_rig.global_transform*forge_rig.get_bone_global_pose(forge_hand).origin
	var hammer_head:Node3D=forge._hammer.get_child(1) as Node3D
	var head_world:Vector3=forge_rig.global_transform*forge_rig.get_bone_global_pose(forge_hand)*forge._hammer.transform*hammer_head.transform*Vector3.ZERO
	check(head_world.distance_to(forge.to_global(Vector3(1.9,1.07,0.9)))<0.16,"hammer head reaches the workbench on the downstroke")
	check(raised_hand.y>striking_hand.y+0.05,"forging arm lifts and strikes toward the workbench")
	forge._craft_elapsed=0.0
	forge.call("_advance_craft",2.5)
	check(forge._armor_reveal.visible and forge._armor_reveal.mesh!=forge._armor_full_mesh,"armor shape emerges during the five second forging")
	forge.call("_advance_craft",2.5)
	check(str(forge.snapshot()["table"])=="armor_body","heavy chestplate lies on the table")
	check(not bool(player._station_hold),"hero can move again after forging")
	check((armor_model.find_child("ArmorDisplay",true,false) as MeshInstance3D).mesh.get_surface_count()>0,"finished armor keeps its detailed display mesh")
	for armor_entry:Dictionary in [{"item":"armor_helm","slot":"head"},{"item":"armor_pants","slot":"legs"},{"item":"armor_boots","slot":"feet"}]:
		var table_preview:=Node3D.new(); forge.add_child(table_preview)
		forge._build_armor_model(table_preview,str(armor_entry.item))
		check(is_instance_valid(table_preview.find_child("ArmorPickupPreview_heavy_"+str(armor_entry.slot),true,false)),"forge uses the matching detailed "+str(armor_entry.slot)+" model")
		table_preview.queue_free()
	forge.call("interact")
	check(Array(forge.snapshot()["armor"]).has("armor_body"),"heavy chestplate taken")
	check(int(resources.count("iron"))==0,"heavy chestplate paid 18 iron")
	forge.call("close_crafting")
	# Полученный урон отменяет даже частично готовый доспех и возвращает цену.
	check(resources.add_resource("iron",9),"seed interrupted helmet recipe")
	forge.call("open_crafting")
	forge.call("_select_recipe","armor_helm")
	forge.call("_on_drop","iron",9)
	forge.call("_craft","armor_helm")
	check(int(resources.count("iron"))==0 and bool(player._station_hold),"interrupted recipe has spent iron and holds hero")
	forge.call("_advance_craft",2.0)
	var vitals:Object=scene.get("hero_vitals") as Object
	var hp_before:float=float(vitals.get("hp"))
	vitals.call("apply_damage",5.0,"chest")
	forge.call("_advance_craft",0.1)
	check(float(vitals.get("hp"))<hp_before and str(forge.snapshot()["crafting"]).is_empty(),"real hero damage stops forging")
	check(int(resources.count("iron"))==9 and not bool(player._station_hold),"damage refunds iron and restores movement")
	check(not is_instance_valid(forge._table_item) and not is_instance_valid(forge._hammer) and not is_instance_valid(forge._progress),"damage clears unfinished armor and forging visuals")
	forge.call("_advance_craft",5.0)
	check(not Array(forge.snapshot()["armor"]).has("armor_helm") and str(forge.snapshot()["table"]).is_empty(),"cancelled helmet cannot finish or enter inventory")
	check(resources.add_resource("wood",2),"seed interrupted sword wood")
	var sword_wood_before:int=resources.count("wood")
	var sword_iron_before:int=resources.count("iron")
	forge.call("open_crafting"); forge.call("_select_category","weapon"); forge.call("_select_recipe","sword")
	forge.call("_on_drop","wood",2); forge.call("_on_drop","iron",3)
	forge.call("_craft","sword")
	check(int(resources.count("wood"))==sword_wood_before-2 and int(resources.count("iron"))==sword_iron_before-3,"sword spends both resources before damage")
	forge.call("_advance_craft",1.0)
	vitals.call("apply_damage",1.0,"arm_r")
	forge.call("_advance_craft",0.1)
	check(int(resources.count("wood"))==sword_wood_before and int(resources.count("iron"))==sword_iron_before,"interrupted weapon refunds wood and iron exactly once")
	check(str(forge.snapshot()["table"]).is_empty() and not bool(player._station_hold),"weapon cancellation leaves no pickup and restores movement")
	var equipment:Node=scene.get_node_or_null("CastleArmorEquipment")
	if not is_instance_valid(equipment):
		scene._install_castle_armor31()
		equipment=scene.get_node_or_null("CastleArmorEquipment")
	check(is_instance_valid(equipment),"shared armor equipment available")
	for id:String in ["armor_helm","armor_pants","armor_boots"]:
		forge._armor_pieces.append(id)
	weapons.set_menu(true)
	var armor_ui:Node=weapons._walk_ui
	for entry:Dictionary in [{"item":"armor_helm","slot":"head"},{"item":"armor_body","slot":"torso"},{"item":"armor_pants","slot":"legs"},{"item":"armor_boots","slot":"feet"}]:
		armor_ui._toggle_armor(str(entry.item))
		check(str(equipment.get_equipped_armor(str(entry.slot))).ends_with("_forged"),"forged armor occupies "+str(entry.slot))
		check(str(equipment.visual.snapshot().equipped.get(str(entry.slot),""))==str(equipment.get_equipped_armor(str(entry.slot))),"rig visual matches "+str(entry.slot))
	weapons.set_menu(false)
	check(str(equipment.equip_ground("heavy_legs").get("reason",""))=="occupied_slot","display armor cannot stack over forged greaves")
	equipment._focus=""; equipment._process(0.2)
	check(not str(equipment._hint.text).contains("U") and not str(equipment._hint.text).contains("снять броню"),"obsolete U armor prompt is hidden")
	var u_event:=InputEventKey.new(); u_event.pressed=true; u_event.physical_keycode=KEY_U
	equipment._input(u_event)
	check(not bool(equipment._menu_open),"U no longer opens armor removal menu")
	weapons.set_menu(true)
	armor_ui._toggle_armor("armor_pants")
	check(str(equipment.get_equipped_armor("legs")).is_empty(),"Q removes forged leg armor")
	armor_ui._show_drop_popup("armor_helm")
	check(is_instance_valid(armor_ui._drop_popup),"armor RMB opens drop popup")
	armor_ui._confirm_drop("armor_helm")
	check(str(equipment.get_equipped_armor("head")).is_empty(),"dropping worn helmet unequips it")
	check(equipment.ground_items.has("heavy_head_forged"),"dropped helmet exists on ground")
	check(is_instance_valid(equipment.ground_items["heavy_head_forged"].get_node_or_null("ArmorPickupPreview_heavy_head_forged")),"forged helmet keeps its 3D ground model")
	check(not armor_ui._owned_armor.has("armor_helm"),"dropped helmet leaves Q")
	armor_ui._armor_dragged_out("armor_pants")
	check(equipment.ground_items.has("heavy_legs_forged"),"stowed greaves can be dropped")
	check(not armor_ui._owned_armor.has("armor_pants"),"stowed greaves leave Q")
	weapons.set_menu(false)
	var armor_prompt:Dictionary=scene._current_door_action()
	check(str(armor_prompt.get("owner",""))=="armor_pickup" and str(armor_prompt.get("key",""))=="E","dropped armor offers E even beside the forge")
	var armor_e:=InputEventKey.new(); armor_e.pressed=true; armor_e.physical_keycode=KEY_E; armor_e.keycode=KEY_E
	scene._unhandled_input(armor_e)
	check(not equipment.ground_items.has(str(armor_prompt.get("item_id",""))),"E removes the selected armor piece from the ground")
	# Two pieces lie nearby; the second one must also be independently recoverable.
	armor_prompt=scene._current_door_action()
	check(str(armor_prompt.get("owner",""))=="armor_pickup","second dropped armor still offers E")
	scene._unhandled_input(armor_e)
	check(not equipment.ground_items.has("heavy_head_forged") and not equipment.ground_items.has("heavy_legs_forged"),"E recovers helmet and greaves one by one")
	weapons.set_menu(true)
	armor_ui._refresh_armor()
	check(armor_ui._owned_armor.has("armor_helm") and armor_ui._owned_armor.has("armor_pants"),"recovered armor returns to Q")
	var storage:Node=weapons.castle_storage_owner
	check(is_instance_valid(storage),"castle weapon storage available")
	storage._carried["mace"] = true
	var prior_hand:String=str(storage._hand_weapon)
	armor_ui._show_drop_popup("mace")
	check(is_instance_valid(armor_ui._drop_popup),"weapon RMB opens drop popup")
	armor_ui._confirm_drop("mace")
	check(storage._fallen.has("mace") and not storage._carried.has("mace"),"mace moves from Q to ground")
	check(str(storage._hand_weapon)==prior_hand,"throwing stowed mace preserves active weapon")
	weapons.set_menu(false)
	var mace_prompt:Dictionary=scene._current_door_action()
	check(str(mace_prompt.get("owner",""))=="castle_pickup" and str(mace_prompt.get("key",""))=="E","dropped mace has an E pickup prompt")
	var mace_e:=InputEventKey.new(); mace_e.pressed=true; mace_e.physical_keycode=KEY_E; mace_e.keycode=KEY_E
	scene._unhandled_input(mace_e)
	check(storage._carried.has("mace") and not storage._fallen.has("mace"),"E recovers the selected dropped mace")
	storage._carried["sword"] = true
	check(weapons.throw_arsenal_item("sword"),"dragging the sword dispatches the sword, not a hatchet")
	check(storage._fallen.has("sword") and storage._carried.has("mace"),"sword alone leaves Q while mace stays carried")
	var sword_prompt:Dictionary=scene._current_door_action()
	check(str(sword_prompt.get("owner",""))=="castle_pickup","dropped sword has an E pickup prompt")
	scene._unhandled_input(mace_e)
	check(storage._carried.has("sword") and not storage._fallen.has("sword"),"E recovers the dropped sword")
	weapons.set_menu(true)
	var hatchets:Node=scene.preview_sword_prototype._hatchet32
	var hatchets_before:int=hatchets.count()
	check(hatchets_before>0 and weapons.throw_arsenal_item("hatchet"),"Q can drop a reserved throwing axe")
	check(hatchets.count()==hatchets_before-1,"one hatchet leaves Q and lies on the ground")
	var owned_guns:Array=weapons.inventory.get_owned_ids()
	if not owned_guns.is_empty():
		var gun_id:String=str(owned_guns[0])
		var gun_uid:Variant=weapons.inventory.get_item_uid(gun_id)
		var gun_drop:Dictionary=weapons.inventory.drop_item(gun_id,{"position":{"x":0.0,"y":0.0,"z":0.0},"yaw":0.0})
		check(bool(gun_drop.get("ok",false)),"stowed firearm can leave Q inventory")
		check(not weapons.inventory.get_owned_ids().has(gun_id) and weapons.inventory.get_dropped().size()>0,"firearm has one ground drop")
		check(bool(weapons.inventory.pickup(gun_drop.drop.uid).get("ok",false)),"dropped firearm can be recovered")
		check(weapons.inventory.get_item_uid(gun_id)==gun_uid,"firearm keeps item identity after pickup")
	weapons.set_menu(false)
	check(bool(weapons.equip("none").get("ok",false)),"putting away the plan succeeds")
	check(not plan.selected and not plan._held_root.visible,"plan and two-hand grip leave the character when unequipped")
	print("CONSTRUCTION_CASTLE58_PASS checks=",checks," at=",chosen.origin," hut=",hut.snapshot())
	quit(0)
