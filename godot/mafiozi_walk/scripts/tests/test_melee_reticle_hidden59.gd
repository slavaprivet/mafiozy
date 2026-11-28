extends SceneTree
const WalkUI=preload("res://scripts/weapons/walk_weapon_ui.gd")
var checks:=0

func check(value:bool,message:String)->void:
	checks+=1
	if not value:push_error("MELEE_RETICLE59_FAIL "+message);quit(1)

func _initialize()->void:
	for id:String in ["sword","mace","axe","sledge","spear","hatchet","shield"]:
		check(not WalkUI.firearm_reticle_allowed(id,true,true,true,true,false),id+" never shows firearm sight")
	check(not WalkUI.firearm_reticle_allowed("bow",true,true,true,true,false),"bow keeps its own aiming presentation")
	check(not WalkUI.firearm_reticle_allowed("building_plan",true,false,true,true,false),"building plan has no sight")
	check(WalkUI.firearm_reticle_allowed("revolver",true,true,true,false,false),"aimed firearm shows sight")
	check(WalkUI.firearm_reticle_allowed("tommy_gun",true,true,false,true,false),"firing firearm shows sight")
	check(not WalkUI.firearm_reticle_allowed("revolver",true,true,true,false,true),"scope suppresses ordinary sight")
	print("MELEE_RETICLE59_PASS checks=",checks)
	quit(0)
