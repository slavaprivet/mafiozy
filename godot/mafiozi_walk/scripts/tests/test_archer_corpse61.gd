extends SceneTree

const Bandit = preload("res://scripts/enemies/bandit60.gd")
const Squad = preload("res://scripts/trade/squad_archer60.gd")
const Arrow = preload("res://scripts/enemies/arrow60.gd")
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
	var castle: Node3D = game.get("preview_castle")
	check(is_instance_valid(castle) and player.global_position.z >
		castle.global_position.z + float(castle.call("wall_half")) + 2.0,
		"default spawn is beyond the castle gate")
	player.global_position = Vector3(75.0, 0.4, 75.0)
	var at := player.global_position + Vector3(1.5, 0, 0)
	var enemy := Bandit.new()
	game.add_child(enemy)
	enemy.install(at, player, at)
	check(is_instance_valid(enemy.get("_bow_root")), "bandit has bow")
	var grip: Node = (enemy.get("_visual") as Node).find_child("BowGrip", true, false)
	check(is_instance_valid(grip) and (enemy.get("_bow_root") as Node).get_parent() == grip,
		"bow follows the hand")
	check((enemy.get("_bow_root") as Node3D).global_position.distance_to((grip as Node3D).global_position) < 0.25,
		"bandit holds the bow by its grip")
	var bandit_string: MeshInstance3D = (enemy.get("_bow_factory") as Node).get("_string_a")
	var bandit_string_rest := bandit_string.global_position
	var bandit_nock: Node3D = enemy.get("_nocked")
	enemy.call("_set_draw", 1.0)
	check(is_instance_valid(bandit_nock) and bandit_nock.visible
		and bandit_nock.position.z < 0.0, "bandit visibly draws a nocked arrow")
	check(bandit_string.global_position.distance_to(bandit_string_rest) > 0.05,
		"bandit string moves with the draw")
	var hero_visual: Node3D = player.get("_visual")
	var stuck_arrow := Arrow.new() as Node3D
	game.add_child(stuck_arrow)
	var back_hit := hero_visual.to_global(Vector3(0.0, 1.0, 0.25))
	stuck_arrow.launch(back_hit, -hero_visual.global_transform.basis.z, enemy, 11.0)
	stuck_arrow.call("_stick", back_hit, player)
	var wound_local := hero_visual.to_local(stuck_arrow.global_position)
	hero_visual.rotate_y(PI)
	check(stuck_arrow.get_parent() == hero_visual
		and hero_visual.to_local(stuck_arrow.global_position).distance_to(wound_local) < 0.001,
		"arrow stays on the struck side when hero turns")
	hero_visual.rotate_y(-PI)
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
	var ally_grip: Node3D = (ally.get("_visual") as Node).find_child("BowGrip", true, false)
	check(is_instance_valid(ally_grip)
		and (ally.get("_bow_root") as Node3D).global_position.distance_to(ally_grip.global_position) < 0.25,
		"ally holds the bow by its grip")
	var ally_string: MeshInstance3D = (ally.get("_bow_factory") as Node).get("_string_a")
	var ally_string_rest := ally_string.global_position
	ally.call("_set_draw", 1.0)
	var ally_nock: Node3D = ally.get("_nocked_arrow")
	check(is_instance_valid(ally_nock) and ally_nock.visible
		and ally_nock.position.z < 0.0, "ally visibly draws a nocked arrow")
	check(ally_string.global_position.distance_to(ally_string_rest) > 0.05,
		"ally string moves with the draw")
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
