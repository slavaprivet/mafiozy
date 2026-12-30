extends Node3D
## Стрела разбойника: летит по баллистике, пробивает первую цель с take_hit.

const SPEED := 42.0
const GRAVITY := 9.8
const LIFE := 4.0

var direction := Vector3.FORWARD
var velocity := Vector3.ZERO
var shooter: Node3D
var damage := 12.0
var _life := LIFE
var _stuck := false
var _exclude: Array[RID] = []

var _mesh: MeshInstance3D


func launch(from: Vector3, dir: Vector3, owner_node: Node3D, dmg: float,
		exclude: Array = []) -> void:
	global_position = from
	shooter = owner_node
	damage = dmg
	_exclude.clear()
	for entry: Variant in exclude:
		if entry is RID: _exclude.append(entry)
	direction = dir.normalized()
	velocity = direction * SPEED
	_build()
	look_at(global_position + direction, Vector3.UP)


func _build() -> void:
	if is_instance_valid(_mesh): return
	_mesh = MeshInstance3D.new()
	var shaft := CylinderMesh.new()
	shaft.top_radius = 0.012
	shaft.bottom_radius = 0.012
	shaft.height = 0.72
	_mesh.mesh = shaft
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color("8a6a44")
	wood.roughness = 0.9
	_mesh.material_override = wood
	_mesh.rotation.x = PI * 0.5
	add_child(_mesh)
	var tip := MeshInstance3D.new()
	var cone := CylinderMesh.new()
	cone.top_radius = 0.004
	cone.bottom_radius = 0.022
	cone.height = 0.10
	tip.mesh = cone
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color("b9bcc0")
	steel.metallic = 0.7
	steel.roughness = 0.35
	tip.material_override = steel
	tip.position = Vector3(0, 0, -0.40)
	tip.rotation.x = -PI * 0.5
	add_child(tip)
	for side in [-1.0, 1.0]:
		var feather := MeshInstance3D.new()
		var plane := BoxMesh.new()
		plane.size = Vector3(0.012, 0.09, 0.16)
		feather.mesh = plane
		var cloth := StandardMaterial3D.new()
		cloth.albedo_color = Color("d8d2c0")
		cloth.roughness = 1.0
		feather.material_override = cloth
		feather.position = Vector3(0.012 * float(side), 0.0, 0.30)
		add_child(feather)


func _physics_process(delta: float) -> void:
	if _stuck: return
	_life -= delta
	if _life <= 0.0:
		queue_free()
		return
	velocity.y -= GRAVITY * delta
	var step := velocity * delta
	var from := global_position
	var to := from + step
	var space := get_world_3d().direct_space_state
	# Маска 7: мир (1), игрок (2) и бойцы отряда (4).
	var query := PhysicsRayQueryParameters3D.create(from, to, 7, _exclude)
	var hit := space.intersect_ray(query)
	if not hit.is_empty():
		var collider: Node = hit.get("collider")
		var point: Vector3 = hit.get("position", to)
		global_position = point
		_stuck = true
		var victim: Node = collider
		while is_instance_valid(victim) and not victim.has_method("take_hit") and not victim.has_method("take_arrow_hit"):
			if victim == get_tree().current_scene: break
			victim = victim.get_parent()
		if is_instance_valid(victim) and victim.has_method("take_arrow_hit"):
			# The horse owns an arrow-specific API; its generic take_hit uses a
			# different argument order from villagers and infantry.
			victim.call("take_arrow_hit", point, velocity.length(), velocity.normalized(),
				hit.get("normal", Vector3.UP), shooter)
		elif is_instance_valid(victim) and victim.has_method("take_hit"):
			victim.call("take_hit", point, damage, "arrow", 6.0)
		elif is_instance_valid(shooter):
			var player: Node = shooter.get("player")
			if is_instance_valid(player) and is_instance_valid(collider) \
					and (collider == player or player.is_ancestor_of(collider)):
				var scene := get_tree().current_scene
				var sword: Node = scene.get("preview_sword_prototype") if scene != null else null
				if is_instance_valid(sword) and sword.has_method("_apply_player_damage"):
					sword.call("_apply_player_damage", damage, point, velocity.normalized(), "pierce", "chest")
		_stick(point, collider)
		return
	global_position = to
	look_at(to + velocity.normalized(), Vector3.UP)


func _stick(point: Vector3, collider: Node) -> void:
	# Втыкаемся: древко остаётся торчать из тела, а не исчезает.
	_stuck = true
	set_physics_process(false)
	var scatter := Vector3(randf_range(-0.05, 0.05), randf_range(-0.05, 0.05), randf_range(-0.05, 0.05))
	global_position = point - velocity.normalized() * 0.14 + scatter
	# Герой поворачивает VisualHeading независимо от CharacterBody3D. Если
	# закрепить стрелу на коллайдере, при развороте она окажется с другой
	# стороны видимой модели. Сохраняем точку удара в координатах модели.
	var body: Node3D = null
	if is_instance_valid(shooter):
		var player: Node3D = shooter.get("player") as Node3D
		if is_instance_valid(player) and is_instance_valid(collider) \
				and (collider == player or player.is_ancestor_of(collider)):
			body = player.get("_visual") as Node3D
	var probe: Node = collider
	while body == null and probe != null:
		if probe is Node3D and probe.is_inside_tree() and probe != get_parent():
			body = probe as Node3D
			break
		probe = probe.get_parent()
	if body != null and body.is_inside_tree() and body != get_parent():
		var keep := global_transform
		reparent(body, true)
		global_transform = keep
		# Втыкаем глубже: древко должно торчать из поверхности.
		position -= global_transform.basis.z.normalized() * 0.0
	var timer := get_tree().create_timer(20.0)
	timer.timeout.connect(queue_free)
