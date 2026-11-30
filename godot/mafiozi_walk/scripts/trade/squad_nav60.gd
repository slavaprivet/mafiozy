extends Node3D
## DSH_SQUAD_NAV60: простой навигационный грид для отряда.
## Строит сетку проходимости лучами вокруг отряда и ищет путь A*.

const CELL := 1.5
const HALF_CELLS := 16          # 16 клеток в каждую сторону -> 48 м
const REBUILD_SECONDS := 3.0

var origin := Vector3.ZERO
var size := 0
var blocked := PackedByteArray()
var heights := PackedFloat32Array()
var _timer := 0.0
var _centre := Vector3.ZERO
var follow_target: Node3D


func setup(center: Vector3) -> void:
	_centre = center
	size = HALF_CELLS * 2
	blocked.resize(size * size)
	heights.resize(size * size)
	rebuild(center)


func rebuild(center: Vector3) -> void:
	_centre = center
	origin = center - Vector3(size * CELL * 0.5, 0.0, size * CELL * 0.5)
	var space := get_world_3d().direct_space_state
	if space == null: return
	for gx in size:
		for gz in size:
			var index := gz * size + gx
			var world := origin + Vector3((float(gx) + 0.5) * CELL, 0.0, (float(gz) + 0.5) * CELL)
			# Высота грунта.
			var down := PhysicsRayQueryParameters3D.create(world + Vector3.UP * 30.0, world - Vector3.UP * 30.0, 1)
			var ground_hit := space.intersect_ray(down)
			var ground := world.y
			if not ground_hit.is_empty(): ground = (ground_hit["position"] as Vector3).y
			heights[index] = ground
			# Стена над клеткой.
			var up := PhysicsRayQueryParameters3D.create(Vector3(world.x, ground + 0.45, world.z),
				Vector3(world.x, ground + 2.0, world.z), 1)
			var wall_hit := space.intersect_ray(up)
			var is_wall := false
			if not wall_hit.is_empty():
				var collider: Node = wall_hit.get("collider")
				# Живые бойцы - не стена: иначе сетка считает толпу препятствием.
				is_wall = not (collider is CharacterBody3D)
			# A roof can be the first downward hit. It is an obstacle, not new ground.
			blocked[index] = 1 if is_wall or ground > center.y + 0.9 else 0


func _process(delta: float) -> void:
	_timer += delta
	if _timer >= REBUILD_SECONDS:
		_timer = 0.0
		if is_instance_valid(follow_target):
			var centre_now := follow_target.global_position
			if _centre.distance_to(centre_now) > 10.0:
				global_position = centre_now
				rebuild(centre_now)


func cell_of(point: Vector3) -> Vector2i:
	var local := point - origin
	return Vector2i(int(floor(local.x / CELL)), int(floor(local.z / CELL)))


func inside(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < size and cell.y < size


func walkable(cell: Vector2i) -> bool:
	if not inside(cell): return false
	return blocked[cell.y * size + cell.x] == 0


func world_of(cell: Vector2i) -> Vector3:
	var index := cell.y * size + cell.x
	var ground := heights[index] if index < heights.size() else origin.y
	return origin + Vector3((float(cell.x) + 0.5) * CELL, ground, (float(cell.y) + 0.5) * CELL)


## A* по 8 направлениям. Возвращает мировые точки пути (без стартовой).
func find_path(from: Vector3, to: Vector3) -> Array:
	var start := cell_of(from)
	var goal := cell_of(to)
	if not walkable(goal):
		goal = _nearest_walkable(goal)
	if not inside(start) or not inside(goal): return []
	if not walkable(start):
		start = _nearest_walkable(start)
	if start == goal: return []
	var count := size * size
	var open: Array[Vector2i] = [start]
	var came := {}
	var cost := {start: 0.0}
	var heuristic := func(cell: Vector2i) -> float:
		return Vector2(float(cell.x - goal.x), float(cell.y - goal.y)).length() as float
	var steps := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
		Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]
	var guard := 0
	while not open.is_empty() and guard < count * 2:
		guard += 1
		var best_index := 0
		var best_score := 1.0e9
		for index in open.size():
			var cell := open[index]
			var score: float = float(cost.get(cell, 1.0e9)) + float(heuristic.call(cell))
			if score < best_score:
				best_score = score
				best_index = index
		var current: Vector2i = open[best_index]
		if current == goal:
			var path: Array = []
			var cursor: Vector2i = goal
			while came.has(cursor):
				path.push_front(world_of(cursor))
				cursor = came[cursor]
			return path
		open.remove_at(best_index)
		for step: Vector2i in steps:
			var next: Vector2i = current + step
			if not walkable(next): continue
			if step.x != 0 and step.y != 0:
				if not walkable(current + Vector2i(step.x, 0)) or not walkable(current + Vector2i(0, step.y)):
					continue
			var next_cost: float = float(cost.get(current, 1.0e9)) + (1.41 if step.x != 0 and step.y != 0 else 1.0)
			if next_cost < float(cost.get(next, 1.0e9)):
				came[next] = current
				cost[next] = next_cost
				if not open.has(next): open.append(next)
	return []


func _nearest_walkable(cell: Vector2i) -> Vector2i:
	for radius in 6:
		for dx in range(-radius, radius + 1):
			for dz in range(-radius, radius + 1):
				var probe := cell + Vector2i(dx, dz)
				if walkable(probe): return probe
	return cell
