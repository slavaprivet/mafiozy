extends Node3D
## DSH_BANDITS60: отряд из 10 разбойников-лучников. Держится толпой,
## выдвигается к лагерю и стреляет по ближайшей цели.

const Bandit = preload("res://scripts/enemies/bandit60.gd")
const BanditWarrior = preload("res://scripts/enemies/bandit_warrior60.gd")

const COUNT := 10
const FORMATION_RADIUS := 4.5

var player: Node3D
var bandits: Array[Node3D] = []
var rally := Vector3.ZERO


func install(center: Vector3, player_node: Node3D, kind: String = "archer") -> Dictionary:
	player = player_node
	global_position = center
	rally = center
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	var count := COUNT if kind == "archer" else 5
	for index in count:
		var angle := TAU * float(index) / float(float(count))
		var radius := FORMATION_RADIUS * sqrt(rng.randf_range(0.35, 1.0))
		var spot := center + Vector3(cos(angle) * radius, 0.0, sin(angle) * radius)
		var y := 0.0
		var space := get_world_3d().direct_space_state
		var query := PhysicsRayQueryParameters3D.create(spot + Vector3.UP * 8.0, spot - Vector3.UP * 8.0, 1)
		var hit := space.intersect_ray(query)
		if not hit.is_empty(): y = (hit["position"] as Vector3).y
		var bandit: CharacterBody3D
		if kind == "archer": bandit = Bandit.new() as CharacterBody3D
		else: bandit = BanditWarrior.new() as CharacterBody3D
		bandit.name = "Bandit_%d_%s" % [index, kind]
		get_parent().add_child(bandit)
		bandit.global_position = Vector3(spot.x, y + 0.05, spot.z)
		bandit.call("install", bandit.global_position, player, center)
		bandits.append(bandit)
	add_to_group("bandit_squad")
	return {"ok": true, "count": bandits.size(), "kind": kind, "center": str(center)}


## Отряд медленно выдвигается к ближайшей цели: игрок, лагерь или житель.
func _goal() -> Vector3:
	var best := rally
	var best_distance := 1.0e9
	if is_instance_valid(player):
		best = player.global_position
		best_distance = global_position.distance_to(player.global_position)
	for group: String in ["territory60", "villager60"]:
		for node: Node in get_tree().get_nodes_in_group(group):
			if not (node is Node3D): continue
			if bool(node.get("dead")): continue
			var distance := global_position.distance_to((node as Node3D).global_position)
			if distance < best_distance:
				best_distance = distance
				best = (node as Node3D).global_position
	return best


func _process(delta: float) -> void:
	var goal := _goal()
	for bandit: Node3D in bandits:
		if not is_instance_valid(bandit) or bool(bandit.get("dead")): continue
		bandit.set("squad_center", goal)


func alive_count() -> int:
	var alive := 0
	for bandit: Node3D in bandits:
		if is_instance_valid(bandit) and not bool(bandit.get("dead")): alive += 1
	return alive


func average_position() -> Vector3:
	var sum := Vector3.ZERO
	var count := 0
	for bandit: Node3D in bandits:
		if not is_instance_valid(bandit) or bool(bandit.get("dead")): continue
		sum += bandit.global_position
		count += 1
	if count == 0: return rally
	return sum / float(count)


func snapshot() -> Dictionary:
	return {"ok": true, "alive": alive_count(), "center": str(average_position())}
