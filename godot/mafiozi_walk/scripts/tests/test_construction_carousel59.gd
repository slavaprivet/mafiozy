extends SceneTree
const ConstructionPlan=preload("res://scripts/building/construction_plan.gd")
var checks:=0

func check(value:bool,message:String)->void:
	checks+=1
	if not value:
		push_error("CONSTRUCTION_CAROUSEL59_FAIL "+message)
		quit(1)

func _initialize()->void:
	check(ConstructionPlan.carousel_step(0,3,1)==1,"right advances")
	check(ConstructionPlan.carousel_step(1,3,1)==2,"right reaches final card")
	check(ConstructionPlan.carousel_step(2,3,1)==0,"right wraps")
	check(ConstructionPlan.carousel_step(0,3,-1)==2,"left wraps")
	check(ConstructionPlan.carousel_step(2,3,-1)==1,"left retreats")
	check(ConstructionPlan.carousel_step(9,0,1)==0,"empty catalogue is bounded")
	check(ConstructionPlan.BUILDING_CATALOG.size()>=2,"catalogue keeps room for future buildings")
	check(str(ConstructionPlan.BUILDING_CATALOG[0].id)=="wood_hut","hut id is stable")
	check(bool(ConstructionPlan.BUILDING_CATALOG[0].get("ready",false)),"hut is the buildable first slot")
	var empty_slots:=0
	for row in ConstructionPlan.BUILDING_CATALOG:
		check(str(row.get("title",""))!="","every slot has a title")
		check(int(row.get("cost",0))>0,"every slot declares its resource cost")
		check(str(row.get("resource",""))!="","every slot declares its resource")
		if not bool(row.get("ready",false)): empty_slots+=1
	check(empty_slots>=2,"future buildings keep empty slots with a cost")
	print("CONSTRUCTION_CAROUSEL59_PASS checks=",checks)
	quit(0)
