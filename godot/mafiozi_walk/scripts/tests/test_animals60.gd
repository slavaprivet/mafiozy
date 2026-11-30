extends SceneTree
## DSH_ANIMAL60: волк и медведь — модель, урон, полоса HP, смерть и лут.

const Animal = preload("res://scripts/animals/animal_actor.gd")
const Props = preload("res://scripts/city/battlefield_props.gd")
const Inventory = preload("res://scripts/inventory/resource_inventory.gd")

var checks := 0
var failures: Array[String] = []

func check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures.append(label)
		push_error("ANIMAL60 " + label)

func _init() -> void:
	call_deferred("run")

func _install_animal(kind: String, at: Vector3, player: Node3D, props: Node) -> Node3D:
	var animal := Animal.new() as Node3D
	root.add_child(animal)
	animal.call("install", kind, at, player, null, props)
	return animal

func run() -> void:
	var world := Node3D.new(); root.add_child(world)
	var props := Props.new(); world.add_child(props)
	props.install(Node3D.new())
	var player := CharacterBody3D.new(); player.position = Vector3(0, 0, 3)
	world.add_child(player)
	var inventory := Inventory.new(); world.add_child(inventory)
	inventory.install(player)
	props.bind_resource_inventory(inventory)
	props.bind_player(player)

	var wolf := _install_animal("wolf", Vector3(0, 0, 0), player, props)
	var wolf_state: Dictionary = wolf.call("snapshot")
	check(str(wolf_state.kind) == "wolf" and is_equal_approx(float(wolf_state.hp), 110.0), "wolf starts at 110 HP")
	check((wolf.get("legs") as Array).size() == 4, "wolf has four animated legs")
	check(is_instance_valid(wolf.get("head_pivot")), "wolf has an animated head pivot")
	check(not (wolf.get("hud_root") as Control).visible, "health bar is hidden until the first hit")

	# Урон и полоса здоровья.
	var first: Dictionary = wolf.call("take_hit", Vector3(0, 0.8, 1.0), 14.0, "sword", 6.0)
	check(bool(first.get("ok", false)) and is_equal_approx(float(first.hp), 96.0), "a sword blow removes 14 HP")
	for tick in 4:
		wolf.call("_process", 0.25)
	var bar := wolf.get("hp_label") as Label
	var plate := wolf.get("hud_root") as Control
	check(plate != null and plate.visible and str(bar.text).begins_with("Волк") and str(bar.text).ends_with("96 / 110"), "wolf shows its own HP bar with exact numbers")
	var popup := wolf.get("damage_label") as Label
	check(popup.visible and str(popup.text) == "−14", "the damage popup shows the exact dealt damage")
	check((wolf.get("wounds") as Array).size() == 1, "the hit leaves a wound on the body")

	# Смерть и лут.
	var fatal: Dictionary = wolf.call("take_hit", Vector3(0, 0.8, 1.0), 999.0, "sledge", 8.0)
	check(bool(fatal.dead) and bool(wolf.get("dead")), "enough damage kills the wolf")
	check((wolf as CollisionObject3D).collision_layer == 0, "a dead animal stops blocking the player")
	await process_frame
	await process_frame
	var loot: Array = []
	for reference: WeakRef in props.get("_tree_logs"):
		var body := reference.get_ref() as RigidBody3D
		if is_instance_valid(body):
			var resource := str(body.get_meta("pickup_resource", ""))
			if resource in ["wolf_meat", "wolf_pelt"]:
				loot.append(body)
	check(loot.size() == 2, "a wolf drops meat and a pelt as separate bodies")
	var meat_units := 0
	var pelt_units := 0
	for body in loot:
		if str(body.get_meta("pickup_resource", "")) == "wolf_meat":
			meat_units = int(body.get_meta("wood_units", 0))
		else:
			pelt_units = int(body.get_meta("wood_units", 0))
	check(meat_units == 2 and pelt_units == 1, "wolf loot is two meat and one pelt")
	var prompt: Dictionary = props.call("tree_log_action", loot[0].global_position)
	check(str(prompt.get("label", "")).begins_with("Поднять "), "loot shows an E pickup prompt")
	var meat_body: RigidBody3D = null
	var pelt_body: RigidBody3D = null
	for body in loot:
		if str(body.get_meta("pickup_resource", "")) == "wolf_meat": meat_body = body
		else: pelt_body = body
	check(str(props.call("tree_log_action", meat_body.global_position).get("label", "")) == "Поднять мясо волка",
		"meat prompt names the wolf meat")
	check(str(props.call("tree_log_action", pelt_body.global_position).get("label", "")) == "Поднять шкуру волка",
		"pelt prompt names the wolf pelt")
	check(bool(props.call("pickup_tree_log", meat_body.global_position)), "meat is picked up with E")
	check(inventory.count("wolf_meat") == 2, "picked meat reaches the inventory")
	check(bool(props.call("pickup_tree_log", pelt_body.global_position)), "pelt is picked up with E")
	check(inventory.count("wolf_pelt") == 1, "picked pelt reaches the inventory")

	# Медведь: тяжелее и бьёт сильнее.
	var bear := _install_animal("bear", Vector3(4, 0, 0), player, props)
	var bear_state: Dictionary = bear.call("snapshot")
	check(str(bear_state.kind) == "bear" and is_equal_approx(float(bear_state.hp), 260.0), "bear starts at 260 HP")
	bear.call("take_hit", Vector3(4, 1.0, 1.0), 50.0, "axe", 5.0)
	for tick in 4:
		bear.call("_process", 0.25)
	check(str((bear.get("hp_label") as Label).text).begins_with("Медведь") and str((bear.get("hp_label") as Label).text).ends_with("210 / 260"), "bear has its own HP bar")
	check(float(bear.get("config").attack_damage) > float(wolf.get("config").attack_damage),
		"the bear hits harder than the wolf")
	check(float(bear.get("config").attack_range) > float(wolf.get("config").attack_range),
		"the bear reaches farther than the wolf")

	# Раны и кровь: каждый удар оставляет след на теле и брызги.
	var injured := _install_animal("wolf", Vector3(-6, 0, 0), player, props)
	injured.call("take_hit", injured.global_position + Vector3(0.0, 0.5, 0.5), 8.0, "sword", 5.0)
	injured.call("take_hit", injured.global_position + Vector3(0.3, 0.4, 0.4), 8.0, "sword", 5.0)
	check((injured.get("wounds") as Array).size() == 2, "every hit leaves a wound on the body")
	check((injured.get("blood_emitters") as Array).size() >= 2, "every hit throws a blood burst")
	check(not (injured.get("materials") as Array).is_empty(), "the body keeps its own materials")

	# Варианты атаки: сверху, снизу, сбоку.
	var bear_attack := _install_animal("bear", Vector3(8, 0, -4), player, props)
	var seen_variants := {}
	for attempt in 6:
		bear_attack.set("attack_cd", 0.0)
		bear_attack.call("_begin_attack", player.global_position - bear_attack.global_position)
		seen_variants[str(bear_attack.get("attack_variant"))] = true
	check(seen_variants.size() >= 2, "the bear mixes paw directions")
	check(float(Animal.VARIANT_DAMAGE.paw_top) > float(Animal.VARIANT_DAMAGE.paw_low),
		"attack variants carry different damage")
	var top_mult := float((bear_attack.get("config") as Dictionary).variants.size())
	check(top_mult >= 4, "the bear has four directions of paw attacks")
	var wolf_variants: Array = (wolf.get("config") as Dictionary).variants
	var bear_variants: Array = (bear.get("config") as Dictionary).variants
	check("pounce" in wolf_variants and "paw_lunge" in wolf_variants, "the wolf bites, swipes and pounces")
	check("bite" in bear_variants and "pounce" in bear_variants, "the bear bites and pounces too")
	var pouncer := _install_animal("wolf", Vector3(0, 0, -24), player, props)
	pouncer.call("_begin_attack", player.global_position - pouncer.global_position)
	pouncer.set("attack_variant", "pounce")
	pouncer.set("state_time", 0.31)
	pouncer.call("_update_attack", 0.05, player.global_position - pouncer.global_position, 20.0)
	check(bool(pouncer.get("pounce_started")) and float(pouncer.velocity.y) > 1.0, "a pounce lifts the beast off the ground")

	# Потеря цели: без линии видимости зверь возвращается домой.
	var leashed := _install_animal("wolf", Vector3(0, 0, 12), player, props)
	leashed.set("state", "chase")
	leashed.call("_lose_target")
	check(str(leashed.get("state")) == "return", "losing sight sends the beast home")
	check(int(leashed.get("calm_until")) > Time.get_ticks_msec(), "the beast stays calm for a while")

	# Коллизия с игроком: зверь упирается в героя и не проходит сквозь него.
	var blocker := _install_animal("wolf", Vector3(0, 0, 1.2), player, props)
	blocker.set_physics_process(false)
	check((int(blocker.collision_mask) & 2) != 0, "the wolf collides with the player layer")
	blocker.global_position = player.global_position + Vector3(0.0, 0.0, 0.05)
	blocker.call("_separate_from_player")
	var stopped := blocker.global_position.distance_to(player.global_position)
	check(stopped > 0.60, "the wolf is pushed out of the player instead of clipping: %.2f" % stopped)
	var bear_blocker := _install_animal("bear", Vector3(0, 0, 1.2), player, props)
	check((int(bear_blocker.collision_mask) & 2) != 0, "the bear collides with the player layer too")

	# Пасть: челюсть открывается на замахе укуса и закрывается после.
	var biter := _install_animal("wolf", Vector3(-12, 0, 0), player, props)
	biter.set("state", "attack")
	biter.set("attack_variant", "bite_high")
	biter.set("state_time", 0.08)
	for i in 10:
		biter.call("_update_jaw", 0.05)
	check(float((biter.get("jaw_pivot") as Node3D).rotation.x) < -0.25, "the wolf opens its jaw for a bite")
	biter.set("state_time", 1.0)
	for i in 12:
		biter.call("_update_jaw", 0.05)
	check(absf(float((biter.get("jaw_pivot") as Node3D).rotation.x)) < 0.12, "the jaw closes after the bite")

	# Кровотечение после укуса и захват добычи медведем.
	biter.call("_start_bleed")
	check(int(biter.get("bleed_ticks")) == 4, "a bite starts the player bleeding")
	var grabber := _install_animal("bear", Vector3(20, 0, 0), player, props)
	grabber.set_physics_process(false)
	grabber.call("_start_grab")
	check(bool(grabber.get("dragging")), "the bear grabs the player")
	var grab_target: Vector3 = grabber.get("drag_target")
	check(grab_target.distance_to(grabber.global_position) > 10.0, "the bear drags the player far away")
	var before_pos := grabber.global_position
	grabber.call("_update_grab", 0.12)
	check(grabber.global_position.distance_to(before_pos) > 0.05, "the bear keeps moving while dragging")
	check(player.global_position.distance_to(grabber.global_position) < 6.0, "the player is pulled along the ground")
	grabber.call("_end_grab")
	check(not bool(grabber.get("dragging")), "the grab ends after the maul")

	# Смерть: туша остаётся на земле, а не проваливается сквозь неё.
	var corpse := _install_animal("wolf", Vector3(-30, 0, 0), player, props)
	corpse.set_physics_process(false)
	corpse.call("take_hit", corpse.global_position + Vector3(0, 0.5, 0.3), 999.0, "sword", 7.0)
	check(bool(corpse.get("dead")), "a lethal hit kills the wolf")
	check((int(corpse.collision_mask) & 1) != 0, "the corpse keeps colliding with the ground")
	check(int(corpse.collision_layer) == 0, "the corpse stops blocking the player and the blade")
	check(not corpse.is_physics_processing(), "the corpse freezes in place instead of sinking")
	var eyes_closed := true
	for eye in (corpse.get("eye_nodes") as Array):
		if is_instance_valid(eye) and (eye as Node3D).visible: eyes_closed = false
	check(eyes_closed, "the dead animal closes its eyes")

	# Коллайдеры: тело и отдельная голова, чтобы голова не входила в стену.
	var shapes: Array = corpse.find_children("*", "CollisionShape3D", true, false)
	check(shapes.size() >= 2, "the animal has a body and a head collider")
	var has_head_sphere := false
	for node in shapes:
		if (node as CollisionShape3D).shape is SphereShape3D:
			has_head_sphere = true
	check(has_head_sphere, "the head collider is a sphere at the head")

	# Обход препятствий: перед стеной зверь поворачивает в сторону.
	var wall := StaticBody3D.new()
	wall.collision_layer = 1
	wall.collision_mask = 0
	var wall_shape := CollisionShape3D.new()
	var wall_box := BoxShape3D.new()
	wall_box.size = Vector3(6.0, 3.0, 0.6)
	wall_shape.shape = wall_box
	wall.add_child(wall_shape)
	wall.position = Vector3(0, 1.5, -4.0)
	world.add_child(wall)
	var walker := _install_animal("wolf", Vector3(0, 0, 0), player, props)
	walker.set_physics_process(false)
	var steered: Vector3 = walker.call("_steer", Vector3(0, 0, -1))
	check(absf(steered.x) > 0.3, "the wolf steers around a wall instead of pushing into it: %s" % str(steered))

	# Переворот игрока: зверь валит героя и держит беспомощным.
	var mauler := _install_animal("bear", Vector3(-40, 0, 0), player, props)
	mauler.set_physics_process(false)
	mauler.call("_knockdown_player", 2.5)
	check(bool(mauler.get("player_held")), "the bear knocks the player down")
	check(int(mauler.get("player_prone_until")) > Time.get_ticks_msec(), "the player stays helpless for a while")
	mauler.call("_stand_player")
	check(not bool(mauler.get("player_held")), "the player gets back up afterwards")

	# Глаза: краснеют в атаке и снова золотые в покое.
	var angry := _install_animal("wolf", Vector3(-52, 0, 0), player, props)
	angry.set_physics_process(false)
	var eye_mat := angry.get("eye_material") as StandardMaterial3D
	check(eye_mat != null, "the animal has its own eye material")
	angry.call("_set_eyes_red", true)
	check(eye_mat.albedo_color.r > 0.9 and eye_mat.albedo_color.g < 0.3, "eyes turn red when the beast is angry")
	angry.call("_set_eyes_red", false)
	check(eye_mat.albedo_color.r < 0.95 and eye_mat.albedo_color.g > 0.5, "eyes return to gold when it calms down")
	angry.set("blink_until_ms", Time.get_ticks_msec() + 200)
	angry.call("_update_blink")
	check(float((angry.get("eye_nodes") as Array)[0].scale.y) < 0.2, "the beast blinks its eyes")
	angry.set("blink_until_ms", 0)
	angry.set("blink_next_ms", Time.get_ticks_msec() + 5000)
	angry.call("_update_blink")
	check(float((angry.get("eye_nodes") as Array)[0].scale.y) > 0.5, "the eyes open again after a blink")

	# Лапы в приседе не уходят под землю: визуал приподнимается.
	var croucher := _install_animal("bear", Vector3(30, 0, 0), player, props)
	croucher.set_physics_process(false)
	var crouch_visual := croucher.get("visual") as Node3D
	var crouch_body := croucher.get("body_pivot") as Node3D
	crouch_body.position.y = 0.20
	crouch_visual.position.y = 0.0
	for step in 30:
		croucher.call("_keep_feet_on_ground", 0.1)
	check(crouch_visual.position.y > 0.05, "a crouched beast lifts its body instead of sinking into the ground")

	# Анимация по фактическому смещению: упёрся - не бежит на месте.
	var runner := _install_animal("wolf", Vector3(36, 0, 0), player, props)
	runner.set_physics_process(false)
	runner.set("actual_speed", 0.0)
	runner.set("walk_phase", 0.0)
	var start_phase := float(runner.get("walk_phase"))
	for step in 10:
		runner.call("_animate_gait", 0.1)
	check(float(runner.get("walk_phase")) - start_phase < 1.6, "a blocked beast does not run in place")

	# Раны крепятся к корпусу и растут от силы удара.
	var wounded := _install_animal("wolf", Vector3(44, 0, 0), player, props)
	wounded.set_physics_process(false)
	wounded.call("take_hit", wounded.global_position + Vector3(0.0, 0.4, 0.4), 8.0, "sword", 5.0)
	wounded.call("take_hit", wounded.global_position + Vector3(0.0, 0.4, -0.4), 60.0, "axe", 8.0)
	var wound_list: Array = wounded.get("wounds")
	check(wound_list.size() == 2, "two hits leave two separate wounds")
	check((wound_list[0] as Node3D).get_parent() == wounded.get("body_pivot"),
		"wounds are attached to the body so they do not slide")
	check((wound_list[1] as Node3D).scale.x > (wound_list[0] as Node3D).scale.x + 0.1,
		"a stronger hit leaves a bigger, deeper wound")

	# Прыжок не цепляется за игрока: в полёте маска только мир, после - снова все.
	var jumper := _install_animal("wolf", Vector3(52, 0, 0), player, props)
	jumper.set_physics_process(false)
	jumper.call("_begin_attack", player.global_position - jumper.global_position)
	jumper.set("attack_variant", "pounce")
	jumper.set("state_time", 0.36)
	jumper.call("_update_attack", 0.02, player.global_position - jumper.global_position, 3.0)
	check(int(jumper.collision_mask) == 1, "a pouncing beast ignores the player collider so it cannot hang on him")
	jumper.set("state_time", 2.5)
	jumper.call("_update_attack", 0.02, player.global_position - jumper.global_position, 3.0)
	check(int(jumper.collision_mask) == 3, "after the pounce collisions with the player come back")

	# Застрял у стены - уходит в обход по стене, а не толкается в неё.
	var flanker := _install_animal("wolf", Vector3(0, 0, -2.0), player, props)
	flanker.set_physics_process(false)
	flanker.set("state", "chase")
	flanker.set("stuck_ms", 5000)
	flanker.set("last_pos", flanker.global_position)
	flanker.call("_physics_process", 0.05)
	check(str(flanker.get("state")) == "flank", "a beast stuck at a wall switches to flanking")

	# Даже сразу после потери цели зверь вплотную снова бросается.
	var close_wolf := _install_animal("wolf", Vector3(60, 0, 0), player, props)
	close_wolf.set_physics_process(false)
	close_wolf.set("state", "return")
	close_wolf.set("calm_until", Time.get_ticks_msec() + 6000)
	close_wolf.global_position = player.global_position + Vector3(0.0, 0.0, 1.4)
	close_wolf.call("_physics_process", 0.05)
	check(str(close_wolf.get("state")) == "chase", "a beast at point-blank re-aggros even right after calming down")

	# Атака: замах переходит в удар, состояние возвращается в погоню.
	var strike_animal: Node3D = _install_animal("wolf", Vector3(0, 0, -6), player, props)
	strike_animal.call("_begin_attack", player.global_position - strike_animal.global_position)
	check(str(strike_animal.get("state")) == "attack", "an attack starts from the chase")
	var guard := 0
	while not bool(strike_animal.get("strike_done")) and guard < 40:
		strike_animal.call("_update_attack", 0.05, player.global_position - strike_animal.global_position, 2.0)
		strike_animal.set("state_time", float(strike_animal.get("state_time")) + 0.05)
		guard += 1
	check(bool(strike_animal.get("strike_done")), "the wind-up resolves into a bite")
	guard = 0
	while str(strike_animal.get("state")) == "attack" and guard < 80:
		strike_animal.call("_update_attack", 0.05, player.global_position - strike_animal.global_position, 2.0)
		strike_animal.set("state_time", float(strike_animal.get("state_time")) + 0.05)
		guard += 1
	check(str(strike_animal.get("state")) == "chase", "the beast returns to the chase after the bite")

	print("ANIMAL60_RESULT ", JSON.stringify({"checks": checks, "failures": failures,
		"wolf": wolf_state, "bear": bear_state}))
	quit(0 if failures.is_empty() else 1)
