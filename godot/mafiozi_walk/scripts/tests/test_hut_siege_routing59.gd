extends SceneTree
const Hut=preload("res://scripts/building/player_wood_hut.gd")
const Powder=preload("res://scripts/siege/powder_barrel_host.gd")
const Cannonball=preload("res://scripts/ship/ship_cannonball.gd")
var checks:=0

func check(value:bool,message:String)->void:
	checks+=1
	if not value:push_error("HUT_SIEGE_ROUTING59_FAIL "+message);quit(1)

func _initialize()->void:call_deferred("run")

func make_hut(parent:Node3D,at:Vector3)->Node3D:
	var hut:=Hut.new() as Node3D;parent.add_child(hut);hut.install(Transform3D(Basis.IDENTITY,at))
	for i in 6:hut._physics_process(1.0)
	return hut

func run()->void:
	var world:=Node3D.new();root.add_child(world)
	var powder_hut:=make_hut(world,Vector3.ZERO)
	var powder:=Powder.new();root.add_child(powder);powder.world=world
	var powder_result:Dictionary=powder.explode_at(Vector3(0.0,1.4,0.0))
	check(bool(powder_result.get("ok",false)),"powder host reports hut destruction")
	check(int(powder_result.get("hut_detached",0))>0,"powder host forwards detached timber count")
	check(int(powder_hut.snapshot().alive)<79,"powder host changes real hut state")

	var cannon_hut:=make_hut(world,Vector3(15.0,0.0,0.0))
	var ball:=Cannonball.new();root.add_child(ball);ball.velocity=Vector3(0.0,0.0,40.0)
	var cannon_result:Dictionary=ball._react({"position":Vector3(15.0,1.2,-2.0),"normal":Vector3.BACK,"collider":cannon_hut._body})
	check(str(cannon_result.get("type",""))=="hut","ship cannonball selects hut route")
	check(int(cannon_result.get("detached",0))>0,"ship cannonball forwards structural damage")

	print("HUT_SIEGE_ROUTING59_PASS checks=",checks," powder=",powder_result," cannon=",cannon_result)
	quit(0)
