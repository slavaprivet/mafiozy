extends Node3D
## DSH_ANIMAL60: расселение дичи по открытому полю у замка.

const Animal = preload("res://scripts/animals/animal_actor.gd")

var animals: Array[Node3D] = []

## Точки в локальных координатах поля: два волка у леса и медведь дальше.
const SITES := [
	["wolf", -16.0, 126.0],
	["wolf", 19.0, 139.0],
	["bear", -31.0, 152.0],
	["boar", 33.0, 121.0],
]


func install(player: Node3D, battlefield: Node3D, props: Node = null) -> Dictionary:
	if not is_instance_valid(battlefield): return {"ok": false, "reason": "battlefield"}
	for entry: Array in SITES:
		var kind := str(entry[0])
		var x := float(entry[1])
		var z := float(entry[2])
		var ground := 0.0
		if battlefield.has_method("terrain_height"):
			ground = float(battlefield.call("terrain_height", x, z))
		var at: Vector3 = battlefield.to_global(Vector3(x, ground + 0.06, z))
		var animal := Animal.new() as Node3D
		animal.name = "Animal_%s_%d" % [kind, animals.size()]
		add_child(animal)
		animal.call("install", kind, at, player, battlefield, props)
		animals.append(animal)
	return {"ok": true, "animals": animals.size()}


func snapshot() -> Dictionary:
	var result: Array = []
	for animal: Node3D in animals:
		if is_instance_valid(animal):
			result.append(animal.call("snapshot"))
	return {"count": result.size(), "animals": result}
