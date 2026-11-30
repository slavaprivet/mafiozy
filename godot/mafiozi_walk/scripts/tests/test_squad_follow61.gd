extends SceneTree

const Nav = preload("res://scripts/trade/squad_nav60.gd")
const Archer = preload("res://scripts/trade/squad_archer60.gd")

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var world := Node3D.new()
	root.add_child(world)
	var floor := StaticBody3D.new()
	floor.collision_layer = 1
	var floor_collision := CollisionShape3D.new()
	var floor_box := BoxShape3D.new()
	floor_box.size = Vector3(80, 0.1, 80)
	floor_collision.shape = floor_box
	floor.add_child(floor_collision)
	world.add_child(floor)
	floor.position.y = -0.05
	var wall := StaticBody3D.new()
	wall.collision_layer = 1
	var wall_collision := CollisionShape3D.new()
	var wall_box := BoxShape3D.new()
	wall_box.size = Vector3(9, 2.5, 1.5)
	wall_collision.shape = wall_box
	wall.add_child(wall_collision)
	world.add_child(wall)
	wall.position = Vector3(0, 1.25, -5)
	var player := CharacterBody3D.new()
	world.add_child(player)
	player.position = Vector3(0, 0, -12)
	var nav := Nav.new()
	world.add_child(nav)
	var archer := Archer.new()
	world.add_child(archer)
	archer.position = Vector3(0, 0.05, 2)
	archer.install(archer.global_position, player)
	archer.nav = nav
	await physics_frame
	nav.setup(Vector3.ZERO)
	for frame in 600: await physics_frame
	var success := archer.global_position.z < -8.0 and archer.global_position.distance_to(player.global_position) < 6.0
	print("SQUAD_FOLLOW61_RESULT ", JSON.stringify({"ok": success, "archer": str(archer.global_position),
		"player": str(player.global_position)}))
	quit(0 if success else 1)
