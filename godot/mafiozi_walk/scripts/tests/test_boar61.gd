extends SceneTree

const Animal = preload("res://scripts/animals/animal_actor.gd")
const Props = preload("res://scripts/city/battlefield_props.gd")
const Inventory = preload("res://scripts/inventory/resource_inventory.gd")

var checks := 0
var failures: Array[String] = []

func check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures.append(label)
		push_error("BOAR61 " + label)

func _init() -> void:
	call_deferred("run")

func run() -> void:
	var world := Node3D.new()
	root.add_child(world)
	var props := Props.new()
	world.add_child(props)
	props.install(Node3D.new())
	var player := CharacterBody3D.new()
	player.position = Vector3(0, 0, 4)
	world.add_child(player)
	var inventory := Inventory.new()
	world.add_child(inventory)
	inventory.install(player)
	props.bind_resource_inventory(inventory)
	props.bind_player(player)
	var boar := Animal.new()
	world.add_child(boar)
	var result: Dictionary = boar.install("boar", Vector3.ZERO, player, null, props)
	check(bool(result.get("ok", false)), "boar installs")
	check((boar.legs as Array).size() == 4 and (boar.knees as Array).size() == 4,
		"boar has animated legs and hooves")
	check(float(boar.config.run) > float(Animal.WOLF.run), "boar outruns wolf")
	check(float(boar.config.run) > float(Animal.BEAR.run), "boar outruns bear")
	check(boar.config.variants.has("tusk_charge"), "boar has tusk charge")
	check(boar.body_pivot.get_node_or_null("Bristle_0_0") != null,
		"bristles attach to body")
	var ear_count := 0
	var tusk_count := 0
	for part in boar.head_pivot.get_children():
		if part.name.begins_with("Ear_"): ear_count += 1
		if part.name.begins_with("Tusk"): tusk_count += 1
	check(ear_count == 2, "ears attach to head")
	check(tusk_count == 4, "tusks attach to head")
	var body_hit: Dictionary = boar.take_hit(Vector3(0, 0.7, 0.7), 10.0)
	check(is_equal_approx(float(body_hit.damage), 10.0), "body takes base damage")
	check((boar.wounds as Array).size() == 1, "hit leaves a wound")
	check(int(boar.animal_bleed_ticks) >= 4 and int(boar.animal_bleed_ticks) <= 10,
		"hit starts bounded bleeding")
	boar.next_animal_bleed_ms = 0
	boar._update_animal_bleed()
	check(is_equal_approx(float(boar.hp), 144.0), "bleeding removes one HP")
	check((boar.blood_emitters as Array).size() >= 2, "hit and bleed emit blood")
	var face_hit: Dictionary = boar.take_hit(boar.head_pivot.global_position, 10.0)
	check(float(face_hit.damage) > float(body_hit.damage), "muzzle takes extra damage")
	check(str(boar.hp_label.text).begins_with("Кабан"), "boar uses animal HP plate")
	boar.attack_variant = "tusk_charge"
	boar.state = "attack"
	boar.state_time = float(boar.config.windup) + float(boar.config.strike) * 0.5
	boar._animate_attack()
	check(absf(boar.head_pivot.rotation.x) > 0.05, "tusk strike moves head")
	var fatal: Dictionary = boar.take_hit(Vector3(0, 0.7, 0.7), 999.0)
	check(bool(fatal.dead), "boar dies from lethal hit")
	await process_frame
	await process_frame
	var loot: Dictionary = {}
	for reference: WeakRef in props.get("_tree_logs"):
		var body := reference.get_ref() as RigidBody3D
		if is_instance_valid(body):
			loot[str(body.get_meta("pickup_resource", ""))] = body
	check(loot.has("boar_meat") and loot.has("boar_pelt"), "meat and pelt drop separately")
	if loot.has("boar_meat"):
		check(props.pickup_tree_log(loot.boar_meat.global_position), "E picks up boar meat")
		check(inventory.count("boar_meat") == 2, "boar meat reaches inventory")
	if loot.has("boar_pelt"):
		check(props.pickup_tree_log(loot.boar_pelt.global_position), "E picks up boar pelt")
		check(inventory.count("boar_pelt") == 1, "boar pelt reaches inventory")
	for other_kind in ["wolf", "bear"]:
		var other := Animal.new()
		world.add_child(other)
		other.install(other_kind, Vector3(8, 0, 0), player, null, props)
		other.take_hit(other.global_position + Vector3.UP, 8.0)
		check(int(other.animal_bleed_ticks) > 0, "%s bleeds after injury" % other_kind)
		var hp_before := float(other.hp)
		other.next_animal_bleed_ms = 0
		other._update_animal_bleed()
		check(is_equal_approx(float(other.hp), hp_before - 1.0),
			"%s loses one HP per bleed tick" % other_kind)
	var obstacle := StaticBody3D.new()
	world.add_child(obstacle)
	obstacle.position = Vector3(0, 0.8, -1.6)
	var collider := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.1, 1.6, 0.6)
	collider.shape = box
	obstacle.add_child(collider)
	var path_boar := Animal.new()
	world.add_child(path_boar)
	path_boar.install("boar", Vector3.ZERO, player, null, props)
	await physics_frame
	var direct := Vector3.FORWARD
	check(path_boar._path_blocked(direct, 2.2), "boar detects a wall")
	var steered: Vector3 = path_boar._steer(direct)
	check(absf(steered.x) > 0.1, "boar steers around the wall")
	print("BOAR61_RESULT ", JSON.stringify({"checks": checks, "failures": failures}))
	quit(0 if failures.is_empty() else 1)
