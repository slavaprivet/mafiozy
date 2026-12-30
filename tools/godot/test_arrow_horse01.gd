extends SceneTree
## Genuine projectile ray -> actual horse collider/API regression.


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	await create_timer(2.0).timeout
	var world := Node3D.new()
	root.add_child(world)
	current_scene = world
	var ground := StaticBody3D.new()
	world.add_child(ground)
	var shape := CollisionShape3D.new()
	var floor_shape := BoxShape3D.new()
	floor_shape.size = Vector3(40, 1, 40)
	shape.shape = floor_shape
	shape.position.y = -0.5
	ground.add_child(shape)
	var horse: CharacterBody3D = load("res://scripts/mount/horse.gd").new()
	world.add_child(horse)
	var built: bool = horse.call("setup", Vector3(0, 0.1, -8), 0.0)
	var shooter: Node3D = load("res://scripts/enemies/bandit60.gd").new()
	world.add_child(shooter)
	await physics_frame
	await physics_frame
	var before := float(horse.get("hp"))
	var arrow: Node3D = load("res://scripts/enemies/arrow60.gd").new()
	world.add_child(arrow)
	arrow.call("launch", horse.global_position + Vector3(0, 1.25, 6), Vector3.FORWARD, shooter, 12.0)
	for i in 45: await physics_frame
	var dealt := before - float(horse.get("hp"))
	var passed: bool = built and dealt > 0.0 and dealt <= 38.0 and int(horse.get("hits_taken")) == 1 \
		and str(horse.get("last_hit_kind")) == "arrow" and bool(arrow.get("_stuck")) \
		and horse.is_ancestor_of(arrow)
	print("ARROW_HORSE01 ", JSON.stringify({"passed": passed, "horse_built": built,
		"dealt": dealt, "hits": horse.get("hits_taken"), "last_kind": horse.get("last_hit_kind"),
		"arrow_stuck": arrow.get("_stuck"), "parent": str(arrow.get_parent().name)}))
	quit(0 if passed else 1)
