extends SceneTree
const Inventory=preload("res://scripts/inventory/resource_inventory.gd")
const Hut=preload("res://scripts/building/player_wood_hut.gd")
var checks:=0

func check(value:bool,message:String)->void:
	checks+=1
	if not value:
		push_error("CONSTRUCTION58_FAIL "+message); quit(1)

func _initialize()->void:
	call_deferred("run")

func run()->void:
	var inventory:=Inventory.new(); root.add_child(inventory)
	check(bool(inventory.install().get("ok",false)),"inventory install")
	check(inventory.add_resource("wood",15),"seed wood")
	check(inventory.count("wood")==15,"seed count")
	check(not inventory.spend_resource("wood",16),"overspend rejected atomically")
	check(inventory.count("wood")==15,"failed spend preserves count")
	check(inventory.spend_resource("wood",15),"exact spend")
	check(inventory.count("wood")==0,"exact spend committed")
	var specs:=Hut.specification()
	check(Hut.target_transform(specs[0]) is Transform3D,"shared production transform available to 3D catalogue preview")
	check(specs.size()>=60,"detailed authored timber count")
	var door_gap:=true
	for piece:Dictionary in specs:
		if str(piece.get("axis",""))=="x" and float(piece.p.z)<-1.9 and float(piece.p.y)<2.0:
			if absf(float(piece.p.x))-float(piece.s.x)*0.5<0.78: door_gap=false
	check(door_gap,"door opening remains clear")
	var floor_visual_only:=true
	for piece:Dictionary in specs:
		if str(piece.get("kind",""))=="plank" and float(piece.p.y)<0.1 and bool(piece.get("collision",true)): floor_visual_only=false
	check(floor_visual_only,"floor boards cannot snag the doorway")
	var left_window_gap:=true; var right_window_gap:=true
	for piece:Dictionary in specs:
		if str(piece.get("kind","log"))=="log" and float(piece.p.y)>0.9 and float(piece.p.y)<1.8 and absf(float(piece.p.z))<0.55:
			if float(piece.p.x)<-2.3 and float(piece.s.z)>0.5: left_window_gap=false
			if float(piece.p.x)>2.3 and float(piece.s.z)>0.5: right_window_gap=false
	check(left_window_gap and right_window_gap,"two side window openings remain clear")
	var hut:=Hut.new(); root.add_child(hut)
	var result:Dictionary=hut.install(Transform3D.IDENTITY)
	check(bool(result.get("ok",false)),"hut install")
	check(int(result.get("pieces",0))==specs.size(),"all pieces instanced")
	check(int(hut.snapshot().draw_batches)==3,"hut remains three bounded visual draw batches")
	for i in 6: hut._physics_process(1.0)
	check(bool(hut.snapshot().complete),"five second build completes")
	var before:int=hut.snapshot().alive
	for i in 2: hut.apply_melee_hit(hut._body,Vector3(-1.55,0.25,-2.0),8.0,Vector3.ZERO,"axe")
	check(int(hut.snapshot().alive)<before,"axe destroys struck timber")
	print("CONSTRUCTION58_PASS checks=",checks," pieces=",specs.size())
	quit(0)
