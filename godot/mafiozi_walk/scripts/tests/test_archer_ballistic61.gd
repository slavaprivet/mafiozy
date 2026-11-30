extends SceneTree

const Bandit = preload("res://scripts/enemies/bandit60.gd")
const Squad = preload("res://scripts/trade/squad_archer60.gd")
const Arrow = preload("res://scripts/enemies/arrow60.gd")
const Target = preload("res://scripts/tests/test_arrow_target61.gd")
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
	var target := Target.new()
	target.position = Vector3(0, 1, -30)
	world.add_child(target)
	var bandit := Bandit.new()
	world.add_child(bandit)
	var ally := Squad.new()
	world.add_child(ally)
	var from := Vector3(0, 1.3, 0)
	var to := target.global_position
	for shooter: Node in [bandit, ally]:
		var dir: Vector3 = shooter.call("_ballistic_direction", from, to, Arrow.SPEED, Arrow.GRAVITY)
		var horizontal_speed := Vector2(dir.x, dir.z).length() * Arrow.SPEED
		var travel := 30.0 / horizontal_speed
		var height := from.y + dir.y * Arrow.SPEED * travel - Arrow.GRAVITY * travel * travel * 0.5
		check(absf(height - to.y) < 0.06, "30 m ballistic arc reaches target height")
	var arrow := Arrow.new()
	world.add_child(arrow)
	arrow.launch(from, bandit.call("_ballistic_direction", from, to, Arrow.SPEED, Arrow.GRAVITY),
		bandit, 12.0)
	for frame in 75: await physics_frame
	check(target.hits == 1 and target.health == 88.0, "arrow damages distant target once")
	check(bool(arrow.get("_stuck")) and arrow.get_parent() == target,
		"arrow stays embedded in target")
	print("ARCHER_BALLISTIC61_RESULT ", JSON.stringify({"checks": checks, "failures": failures}))
	quit(0 if failures.is_empty() else 1)
