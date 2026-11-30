extends SceneTree

const Bandit = preload("res://scripts/enemies/bandit60.gd")
const Squad = preload("res://scripts/trade/squad_archer60.gd")
var checks := 0
var failures: Array[String] = []

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures.append(label)
		push_error(label)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	change_scene_to_packed(load("res://scenes/castle.tscn") as PackedScene)
	for frame in 8: await process_frame
	var game := current_scene
	var player: Node3D = game.get("_player")
	var inv: Node = game.get("preview_resource_inventory")
	check(is_instance_valid(player) and is_instance_valid(inv), "scene has player and inventory")
	player.global_position = Vector3(75.0, 0.4, 75.0)
	var at := player.global_position + Vector3(1.5, 0, 0)
	var enemy := Bandit.new()
	game.add_child(enemy)
	enemy.install(at, player, at)
	check(is_instance_valid(enemy.get("_bow_root")), "bandit has bow")
	var grip: Node = (enemy.get("_visual") as Node).find_child("BowGrip", true, false)
	check(is_instance_valid(grip) and (enemy.get("_bow_root") as Node).get_parent() == grip,
		"bow follows the hand")
	enemy.take_hit(at + Vector3.UP, 100, "sword", 5)
	check(enemy.dead and enemy.is_in_group("corpse60"), "dead bandit joins lootable bodies")
	check(is_instance_valid(enemy.get("_corpse_rig")), "dead bandit has a physical body")
	var eyes: Node3D = (enemy.get("_visual") as Node).find_child("ClosedEyes", true, false)
	check(is_instance_valid(eyes) and eyes.visible, "bandit closes eyes on death")
	check((enemy.get("_corpse_chest") as Node).res_storage.has("coins"), "corpse stores coins")
	check((enemy.get("_corpse_chest") as Node).item_storage.has("bow"), "corpse stores bow by item id")
	check(not enemy.prompt().is_empty(), "bandit corpse offers E prompt")
	check(enemy.open_loot(), "E opens corpse inventory")
	var corpse_box: Node = enemy.get("_corpse_chest")
	corpse_box.call("_select_tab", "resource")
	var coins: int = int(corpse_box.res_storage.get("coins", 0))
	var before_coins: int = int(inv.call("count", "coins"))
	check(corpse_box.call("_transfer", "coins", coins, false), "loot all corpse coins")
	check(int(inv.call("count", "coins")) == before_coins + coins
		and not corpse_box.res_storage.has("coins"), "looting conserves coins")
	(enemy.get("_corpse_chest") as Node).close()
	var ally := Squad.new()
	game.add_child(ally)
	ally.global_position = at + Vector3(2.0, 0, 0)
	ally.install(ally.global_position, player)
	check(is_instance_valid(ally.get("_bow_root")), "squad archer has bow")
	ally.take_hit(ally.global_position + Vector3.UP, 100, "arrow", 6)
	check(ally.dead and ally.is_in_group("corpse60"), "dead ally becomes lootable body")
	check(is_instance_valid(ally.get("_corpse_rig")), "dead ally has a physical body")
	check((ally.get("_corpse_chest") as Node).item_storage.has("bow"), "ally bow can be looted")
	for frame in 90: await physics_frame
	var rig: RigidBody3D = enemy.get("_corpse_rig")
	check(is_instance_valid(rig) and rig.global_position.y > enemy.global_position.y + 0.1
		and rig.global_position.y < enemy.global_position.y + 2.0,
		"physical body settles above ground")
	var ally_rig: RigidBody3D = ally.get("_corpse_rig")
	check(is_instance_valid(ally_rig) and ally_rig.global_position.y > ally.global_position.y + 0.1,
		"ally body also stays above ground")
	var camera := root.get_camera_3d()
	if is_instance_valid(camera):
		player.global_position = enemy.global_position + Vector3(-1.5, 0.0, 0.0)
		camera.global_position = rig.global_position + Vector3(0.0, 1.1, 3.0)
		camera.look_at(rig.global_position)
		var action: Dictionary = game.call("_current_door_action")
		check(str(action.get("owner", "")) == "corpse60"
			and action.get("target_node") == enemy,
			"gaze selects the intended body from a pile")
	print("ARCHER_CORPSE61_RESULT ", JSON.stringify({"checks": checks, "failures": failures}))
	quit(0 if failures.is_empty() else 1)
