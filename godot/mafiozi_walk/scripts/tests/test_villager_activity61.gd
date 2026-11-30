extends SceneTree

const Villager = preload("res://scripts/trade/villager60.gd")
var checks := 0
var failures: Array[String] = []

class ResourceFixture extends Node3D:
	var impacts := 0
	func resource_spots(_kind: String) -> Array[Vector3]:
		return [Vector3(1.0, 0.0, 0.0)]
	func chop_feedback(_position: Vector3, _kind: String) -> void:
		impacts += 1

class AnimalFixture extends Node3D:
	var dead := false
	var hits := 0
	func take_hit(_position: Vector3, _damage: float, _kind: String, _force: float) -> void:
		hits += 1

func check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures.append(label)
		push_error(label)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var stage := Node3D.new()
	root.add_child(stage)
	var player := Node3D.new()
	stage.add_child(player)
	var props := ResourceFixture.new()
	stage.add_child(props)
	var worker := Villager.new() as CharacterBody3D
	stage.add_child(worker)
	worker.install(Vector3.ZERO, "woodcutter", player, null, props)
	worker.hired = true
	worker.home = Vector3(10.0, 0.0, 0.0)
	worker._wander_wait = 10.0
	worker._target = Vector3(3.0, 0.0, 0.0)
	worker._wander(0.016)
	check(Vector2(worker.velocity.x, worker.velocity.z).length() >= 1.5,
		"patrol walks at a natural speed")
	worker.global_position = Vector3.ZERO
	worker.velocity = Vector3.ZERO
	worker._target = Vector3.ZERO
	worker._state = "idle"
	for frame in 320:
		worker._worker_step(0.016)
		worker._animate(0.016)
	check(props.impacts >= 6, "work impacts follow repeated swings")
	check(worker.cargo == 3, "five seconds of chopping produce a load")
	check(worker._cargo_visual.visible, "the harvested load appears on the shoulder")
	check(worker._cargo_visual.get_parent() is BoneAttachment3D,
		"the load follows the moving skeleton")
	var warrior := Villager.new() as CharacterBody3D
	stage.add_child(warrior)
	warrior.install(Vector3(5.0, 0.0, 0.0), "warrior", player, null, props)
	warrior.hired = true
	var animal := AnimalFixture.new()
	stage.add_child(animal)
	animal.global_position = Vector3(5.0, 0.0, -1.5)
	animal.add_to_group("animals60")
	warrior._warrior_step(0.016)
	check(animal.hits == 0, "sword has no damage before the visible strike")
	warrior._attack_cd = 0.54
	warrior._warrior_step(0.016)
	check(animal.hits == 1, "sword deals damage at the visible strike")
	warrior._warrior_step(0.016)
	check(animal.hits == 1, "one swing cannot hit twice")
	print("VILLAGER_ACTIVITY61_RESULT ", JSON.stringify({"checks": checks, "failures": failures}))
	quit(0 if failures.is_empty() else 1)
