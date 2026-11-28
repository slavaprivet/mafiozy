extends SceneTree
const Hut=preload("res://scripts/building/player_wood_hut.gd")
var checks:=0

func check(value:bool,message:String)->void:
	checks+=1
	if not value:
		push_error("HUT_DESTRUCTION59_FAIL "+message)
		quit(1)

func _initialize()->void:call_deferred("run")

func make_hut(offset:Vector3)->Node3D:
	var hut:=Hut.new() as Node3D;root.add_child(hut)
	check(bool(hut.install(Transform3D(Basis.IDENTITY,offset)).get("ok",false)),"hut installs")
	for i in 6:hut._physics_process(1.0)
	check(bool(hut.snapshot().complete),"hut construction completes")
	return hut

func settle(hut:Node3D,seconds:float=5.0)->void:
	var steps:=int(ceil(seconds/0.05))
	for i in steps:hut._physics_process(0.05)

func run()->void:
	var sword_hut:=make_hut(Vector3.ZERO)
	var sword_before:int=sword_hut.snapshot().alive
	for i in 5:sword_hut.apply_melee_hit(sword_hut._body,Vector3(-1.55,0.25,-2.0),12.0,Vector3.ZERO,"sword")
	check(int(sword_hut.snapshot().alive)==sword_before,"five sword hits do not dismantle structural log")
	var axe_before:int=sword_hut.snapshot().alive
	for i in 3:sword_hut.apply_melee_hit(sword_hut._body,Vector3(-1.55,0.25,-2.0),8.0,Vector3.ZERO,"axe")
	check(int(sword_hut.snapshot().alive)<axe_before,"axe remains effective for deliberate local chopping")

	var cannon_hut:=make_hut(Vector3(12.0,0.0,0.0))
	var cannon_before:int=cannon_hut.snapshot().alive
	var cannon:Dictionary=cannon_hut.apply_explosion({"position":Vector3(12.0,1.2,-2.0),"radius":1.45,"power":95.0,"direction":Vector3.FORWARD,"event_id":"test-cannon"})
	check(bool(cannon.get("ok",false)),"cannonball opens a local breach")
	check(int(cannon.get("detached",0))>=2,"cannonball detaches multiple impacted timbers")
	settle(cannon_hut)
	check(int(cannon_hut.snapshot().alive)<cannon_before-int(cannon.get("detached",0)),"unsupported cannon breach cascades after direct impact")

	var catapult_hut:=make_hut(Vector3(24.0,0.0,0.0))
	var catapult:Dictionary=catapult_hut.apply_explosion({"position":Vector3(24.0,1.2,-2.0),"radius":0.85,"power":240.0,"direction":Vector3.FORWARD,"event_id":"test-catapult"})
	check(bool(catapult.get("ok",false)) and int(catapult.get("detached",0))>=2,"catapult stone breaks concentrated structural section")
	settle(catapult_hut)
	check(int(catapult_hut.snapshot().alive)<Hut.specification().size()-int(catapult.get("detached",0)),"catapult loss triggers support collapse")

	var powder_hut:=make_hut(Vector3(36.0,0.0,0.0))
	var powder:Dictionary=powder_hut.apply_explosion({"position":Vector3(36.0,1.5,0.0),"radius":5.2,"power":3200.0,"direction":Vector3.UP,"event_id":"test-powder"})
	check(bool(powder.get("ok",false)),"powder barrel damages hut")
	check(int(powder.get("detached",0))>=50,"powder barrel tears apart most of the hut directly")
	settle(powder_hut)
	check(int(powder_hut.snapshot().alive)==0,"powder blast and support loss fully collapse hut")
	print("HUT_DESTRUCTION59_PASS checks=",checks," cannon=",cannon," catapult=",catapult," powder=",powder)
	quit(0)
