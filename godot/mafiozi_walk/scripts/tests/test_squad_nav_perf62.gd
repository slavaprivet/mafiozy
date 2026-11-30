extends SceneTree

const Nav = preload("res://scripts/trade/squad_nav60.gd")

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var world := Node3D.new()
	root.add_child(world)
	var floor := StaticBody3D.new()
	floor.collision_layer = 1
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(80, 0.1, 80)
	shape.shape = box
	floor.add_child(shape)
	world.add_child(floor)
	var nav := Nav.new()
	world.add_child(nav)
	await physics_frame
	var start := Time.get_ticks_usec()
	nav.setup(Vector3.ZERO)
	var rebuild_ms := float(Time.get_ticks_usec() - start) / 1000.0
	start = Time.get_ticks_usec()
	var found := 0
	for i in 12:
		var path: Array = nav.find_path(Vector3(-20 + i, 0, 20), Vector3(20 - i, 0, -20))
		if not path.is_empty(): found += 1
	print("SQUAD_NAV_PERF62 ", JSON.stringify({"rebuild_ms": rebuild_ms,
		"twelve_paths_ms": float(Time.get_ticks_usec() - start) / 1000.0, "found": found}))
	quit()
