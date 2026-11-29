extends SceneTree

var failures := 0

func check(value: bool, message: String) -> void:
	if value: return
	failures += 1
	push_error("ARSENAL_DRAG_WORLD_FAIL " + message)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var scene: Node3D = (load("res://scenes/castle.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	for i in 180: await physics_frame
	var weapons: Node = scene.get("preview_weapons")
	var storage: Node = weapons.castle_storage_owner
	var hatchets: Node = scene.preview_sword_prototype._hatchet32
	var before: int = hatchets.count()
	check(storage._rack.has("sword") and not storage._carried.has("sword"),"sword begins on the rack")
	weapons.set_menu(true)
	check(weapons.throw_arsenal_item("sword"),"dragging rack sword drops that sword")
	check(storage._fallen.has("sword") and not storage._rack.has("sword"),"sword moves from rack to ground")
	check(hatchets.count() == before,"no throwing axe was discarded")
	var dropped: RigidBody3D = storage._fallen_bodies.get("sword")
	check(is_instance_valid(dropped) and dropped.name == "DroppedCastleWeapon_sword","ground body belongs to sword")
	check(is_instance_valid(storage._display_models[0]) and storage._display_models[0].get_parent() == storage._displays[0] and storage._display_models[0].visible,"sword model is visible inside its ground body")
	weapons.set_menu(false)
	var action: Dictionary = scene._current_door_action()
	check(str(action.get("owner","")) == "castle_pickup" and str(action.get("key","")) == "E","sword has E pickup prompt")
	var e := InputEventKey.new(); e.pressed = true; e.physical_keycode = KEY_E; e.keycode = KEY_E
	scene._unhandled_input(e)
	check(storage._carried.has("sword") and not storage._fallen.has("sword"),"E recovers sword")
	check(hatchets.count() == before,"hatchet count remains unchanged after pickup")
	if failures == 0: print("ARSENAL_DRAG_WORLD_PASS")
	quit(0 if failures == 0 else 1)
