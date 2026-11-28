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
	check(bool(weapons.equip("building_plan").get("ok",false)),"plan equips")
	check(str(weapons.fire_state.weaponId)=="building_plan","plan is active non-weapon state")
	check(not weapons.armed(),"plan does not arm firearm pipeline")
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
	plan.cancel(); await process_frame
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
	print("CONSTRUCTION_CASTLE58_PASS checks=",checks," at=",chosen.origin," hut=",hut.snapshot())
	quit(0)
