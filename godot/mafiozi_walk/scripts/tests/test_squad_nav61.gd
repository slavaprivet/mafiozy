extends SceneTree

const Nav = preload("res://scripts/trade/squad_nav60.gd")
var failures: Array[String] = []
var checks := 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures.append(label)
		push_error(label)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var world := Node3D.new()
	root.add_child(world)
	var floor := StaticBody3D.new()
	floor.collision_layer = 1
	var floor_shape := CollisionShape3D.new()
	var floor_box := BoxShape3D.new()
	floor_box.size = Vector3(80, 0.1, 80)
	floor_shape.shape = floor_box
	floor.add_child(floor_shape)
	world.add_child(floor)
	floor.position.y = -0.05
	var wall := StaticBody3D.new()
	wall.collision_layer = 1
	var wall_shape := CollisionShape3D.new()
	var wall_box := BoxShape3D.new()
	wall_box.size = Vector3(9, 2.5, 1.5)
	wall_shape.shape = wall_box
	wall.add_child(wall_shape)
	world.add_child(wall)
	wall.position = Vector3(0, 1.25, -5)
	var nav := Nav.new()
	world.add_child(nav)
	await physics_frame
	nav.setup(Vector3.ZERO)
	check(not nav.walkable(nav.cell_of(Vector3(0, 0, -5))), "wall roof is blocked")
	var path: Array = nav.find_path(Vector3(0, 0, 2), Vector3(0, 0, -12))
	check(not path.is_empty(), "path around wall exists")
	var went_around := false
	for point: Vector3 in path:
		if point.z < -3 and point.z > -7 and absf(point.x) > 4.5: went_around = true
		check(nav.walkable(nav.cell_of(point)), "path stays in open cells")
	check(went_around, "route goes around the wall")
	print("SQUAD_NAV61_RESULT ", JSON.stringify({"checks": checks, "failures": failures}))
	quit(0 if failures.is_empty() else 1)
