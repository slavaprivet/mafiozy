extends CharacterBody3D
## DSH_ANIMAL60: волк, медведь и кабан для открытого мира.

const BoarVisual = preload("res://scripts/animals/boar_visual.gd")
##
## Модель из примитивов, анимация кодом: двухсегментные лапы, покачивание корпуса,
## удары лапой сбоку/сверху/снизу у медведя и укусы под разными углами у волка.
## Клинок оставляет на теле раны и кровь, полоса HP показывает реально снятые HP,
## с туши падает мясо и шкура. Зверь преследует только пока видит игрока; двери
## и постройки он не открывает и не ломает.

const WOLF := {
	"title": "Волк",
	"hp": 110.0,
	"scale": 2.0,
	"walk": 2.2,
	"run": 5.2,
	"attack_range": 1.35,
	"attack_damage": 17.0,
	"cooldown": 1.45,
	"windup": 0.30,
	"strike": 0.18,
	"recover": 0.55,
	"height": 1.05,
	"body": Color("4a4a4f"),
	"belly": Color("74737a"),
	"meat": "wolf_meat",
	"pelt": "wolf_pelt",
	"variants": ["bite_high", "bite_low", "bite_side", "paw_lunge", "pounce"],
}
const BEAR := {
	"title": "Медведь",
	"hp": 260.0,
	"scale": 3.0,
	"walk": 1.7,
	"run": 3.9,
	"attack_range": 1.85,
	"attack_damage": 24.0,
	"cooldown": 2.0,
	"windup": 0.46,
	"strike": 0.22,
	"recover": 0.75,
	"height": 1.55,
	"body": Color("3a2a1d"),
	"belly": Color("57402c"),
	"meat": "bear_meat",
	"pelt": "bear_pelt",
	"variants": ["paw_side_l", "paw_side_r", "paw_top", "paw_low", "bite", "pounce"],
}
const BOAR := {
	"title": "Кабан", "hp": 155.0, "scale": 1.55,
	"walk": 2.7, "run": 6.4, "attack_range": 1.3,
	"attack_damage": 19.0, "cooldown": 1.35,
	"windup": 0.25, "strike": 0.24, "recover": 0.50,
	"height": 1.0, "body": Color("503a2e"), "belly": Color("352b28"),
	"meat": "boar_meat", "pelt": "boar_pelt",
	"variants": ["tusk_left", "tusk_right", "tusk_charge"],
}
const VARIANT_DAMAGE := {
	"bite_high": 1.2, "bite_low": 0.85, "bite_side": 1.0, "paw_lunge": 1.05,
	"paw_side_l": 1.0, "paw_side_r": 1.0, "paw_top": 1.3, "paw_low": 0.8,
	"bite": 1.15, "pounce": 1.4,
	"tusk_left": 0.95, "tusk_right": 1.05, "tusk_charge": 1.3,
}
const WOUND_LIMIT := 8

var kind := "wolf"
var config: Dictionary = WOLF
var player: Node3D
var battlefield: Node3D
var props: Node
var home := Vector3.ZERO

var hp := 110.0
var max_hp := 110.0
var displayed_hp := 110.0
var dead := false
var state := "idle"
var state_time := 0.0
var attack_cd := 0.0
var attack_variant := "bite_side"
var pounce_started := false
var wander_target := Vector3.ZERO
var wander_wait := 0.0
var walk_phase := 0.0
var strike_done := false
var hit_flash := 0.0
var lost_sight := 0.0
var calm_until := 0.0
var body_base_y := 0.62
var model_scale := 1.0
var label_height := 2.0
var leg_reach := 0.0

var visual: Node3D
var body_pivot: Node3D
var head_pivot: Node3D
var tail_pivot: Node3D
var jaw_pivot: Node3D
var dragging := false
var mauling := false
var drag_time := 0.0
var maul_time := 0.0
var drag_target := Vector3.ZERO
var next_grab_damage := 0
var bleed_ticks := 0
var player_held := false
var player_prone_until := 0
var next_bleed_ms := 0
var legs: Array[Node3D] = []
var knees: Array[Node3D] = []
var leg_pairs: Array[int] = []
var materials: Array[StandardMaterial3D] = []
var eye_nodes: Array[Node3D] = []
var eye_material: StandardMaterial3D
var eye_base_scales: Array[Vector3] = []
var actual_speed := 0.0
var prev_pos := Vector3.ZERO
var avoid_side := 1
var flank_dir := Vector3.ZERO
var flank_until := 0
var flank_from := Vector3.ZERO
var stuck_ms := 0
var last_pos := Vector3.ZERO
var blink_next_ms := 0
var blink_until_ms := 0
var eyes_red := false
var base_colors: Array[Color] = []
var wounds: Array[MeshInstance3D] = []
var wound_cursor := 0
var wound_meshes: Array[ArrayMesh] = []
var wound_material: StandardMaterial3D
var blood_emitters: Array[Node3D] = []
var animal_bleed_ticks := 0
var next_animal_bleed_ms := 0
var animal_bleed_point := Vector3.ZERO


func install(animal_kind: String, at: Vector3, player_node: Node3D,
		battlefield_node: Node3D, props_node: Node = null) -> Dictionary:
	kind = animal_kind
	if not kind in ["wolf", "bear", "boar"]:
		return {"ok": false, "reason": "unknown_kind"}
	config = (WOLF if kind == "wolf" else BEAR if kind == "bear" else BOAR).duplicate(true)
	model_scale = float(config.get("scale", 1.0))
	config.attack_range = float(config.attack_range) * sqrt(model_scale)
	config.attack_damage = float(config.attack_damage) * (1.0 + (model_scale - 1.0) * 0.25)
	label_height = float(config.height) * 0.8 * model_scale + 0.35
	player = player_node
	battlefield = battlefield_node
	props = props_node
	home = at
	global_position = at
	hp = float(config.hp)
	max_hp = hp
	displayed_hp = hp
	collision_layer = 1
	# 1 - мир и постройки, 2 - игрок: зверь упирается в героя, а не проходит насквозь.
	collision_mask = 3
	floor_snap_length = 0.5
	set_meta("animal_target", true)
	set_meta("animal_kind", kind)
	_build_wound_assets()
	_build_model()
	_build_health_bars()
	return {"ok": true, "kind": kind, "hp": hp}


# ---------------------------------------------------------------- модель

func _plain_material(color: Color, roughness := 0.9) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	return material


func _decor_material(color: Color, roughness := 0.9) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	materials.append(material)
	base_colors.append(color)
	return material


func _part(parent: Node3D, mesh: Mesh, material: Material,
		at: Vector3, rot := Vector3.ZERO) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	node.position = at
	node.rotation = rot
	parent.add_child(node)
	return node


func _scaled_part(parent: Node3D, mesh: Mesh, material: Material, at: Vector3,
		scale: Vector3, rot := Vector3.ZERO) -> MeshInstance3D:
	var node := _part(parent, mesh, material, at, rot)
	node.scale = scale
	return node


func _box(size: Vector3) -> BoxMesh:
	var mesh := BoxMesh.new()
	mesh.size = size
	return mesh


func _sphere(radius: float, segments := 12, rings := 6) -> SphereMesh:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = segments
	mesh.rings = rings
	return mesh


func _build_model() -> void:
	visual = Node3D.new()
	visual.name = "AnimalVisual"
	add_child(visual)
	if kind == "boar":
		visual.scale = Vector3.ONE * model_scale
		var parts: Dictionary = BoarVisual.build(visual)
		body_pivot = parts.body
		head_pivot = parts.head
		jaw_pivot = parts.jaw
		tail_pivot = parts.tail
		legs = parts.legs
		knees = parts.knees
		leg_pairs = parts.pairs
		materials = parts.materials
		base_colors = parts.colors
		body_base_y = parts.body_base_y
		leg_reach = parts.leg_reach
		var torso_shape := CollisionShape3D.new()
		var torso_capsule := CapsuleShape3D.new()
		torso_capsule.radius = 0.48 * model_scale
		torso_capsule.height = 1.40 * model_scale
		torso_shape.shape = torso_capsule
		torso_shape.position.y = 0.70 * model_scale
		add_child(torso_shape)
		var snout_shape := CollisionShape3D.new()
		var snout_sphere := SphereShape3D.new()
		snout_sphere.radius = 0.33 * model_scale
		snout_shape.shape = snout_sphere
		snout_shape.position = Vector3(0, 0.78, -1.13) * model_scale
		add_child(snout_shape)
		return
	var bear := kind == "bear"
	var leg_length := 0.62 if bear else 0.50
	var body_length := 1.46 if bear else 1.02
	var body_radius := 0.40 if bear else 0.23
	leg_reach = leg_length
	body_base_y = leg_length - 0.03
	visual.scale = Vector3.ONE * model_scale
	body_pivot = Node3D.new()
	body_pivot.position.y = body_base_y
	visual.add_child(body_pivot)
	var fur := _decor_material(config.body, 0.95)
	var belly := _decor_material(config.belly, 0.95)
	var dark := _decor_material((config.body as Color).darkened(0.35), 0.95)

	# Туловище: капсула вдоль Z, круглый круп, грудь и брюхо.
	var torso := CapsuleMesh.new()
	torso.radius = body_radius
	torso.height = body_length
	torso.radial_segments = 12
	torso.rings = 5
	_part(body_pivot, torso, fur, Vector3.ZERO, Vector3(PI * 0.5, 0.0, 0.0))
	_scaled_part(body_pivot, _sphere(body_radius * 1.08), fur,
		Vector3(0.0, 0.0, body_length * 0.22), Vector3(1.0, 1.0, 1.05))
	_scaled_part(body_pivot, _sphere(body_radius * 1.12), fur,
		Vector3(0.0, 0.02, -body_length * 0.30), Vector3(1.0, 1.02, 1.0))
	if bear:
		_scaled_part(body_pivot, _sphere(0.30), fur,
			Vector3(0.0, body_radius * 0.50, -body_length * 0.24), Vector3(1.0, 0.85, 1.15))
	_scaled_part(body_pivot, _sphere(body_radius * 0.78), belly,
		Vector3(0.0, -body_radius * 0.42, -0.02), Vector3(1.0, 0.75, 1.35))

	# Шея и голова на шарнире.
	_scaled_part(body_pivot, _sphere(body_radius * 0.62), fur,
		Vector3(0.0, body_radius * 0.55, -body_length * 0.44), Vector3(1.0, 0.9, 1.0))
	head_pivot = Node3D.new()
	head_pivot.position = Vector3(0.0, body_radius * 0.92, -body_length * 0.55)
	body_pivot.add_child(head_pivot)
	_scaled_part(head_pivot, _sphere(0.32 if bear else 0.205), fur,
		Vector3.ZERO, Vector3(1.0, 0.92, 1.05))
	var snout := CapsuleMesh.new()
	snout.radius = 0.135 if bear else 0.075
	snout.height = 0.36 if bear else 0.26
	snout.radial_segments = 9
	snout.rings = 3
	_part(head_pivot, snout, dark, Vector3(0.0, -0.05, -0.28 if bear else -0.21),
		Vector3(PI * 0.5, 0.0, 0.0))
	_scaled_part(head_pivot, _sphere(0.055 if bear else 0.032), dark,
		Vector3(0.0, -0.02, -0.48 if bear else -0.34), Vector3(1.2, 0.9, 1.0))
	# Уши.
	for side in [-1.0, 1.0]:
		if bear:
			_scaled_part(head_pivot, _sphere(0.085, 8, 4), dark,
				Vector3(0.17 * side, 0.22, 0.04), Vector3(1.0, 0.9, 0.7))
		else:
			var ear := CylinderMesh.new()
			ear.top_radius = 0.0
			ear.bottom_radius = 0.075
			ear.height = 0.20
			ear.radial_segments = 5
			_part(head_pivot, ear, dark, Vector3(0.10 * side, 0.19, 0.02),
				Vector3(0.0, 0.0, -0.16 * side))
	# Пасть: тёмная внутренность и нижняя челюсть на шарнире - её видно, когда
	# зверь реально раскрывает пасть для укуса.
	var mouth := BoxMesh.new()
	mouth.size = Vector3(0.16, 0.10, 0.22) if bear else Vector3(0.10, 0.07, 0.16)
	_part(head_pivot, mouth, _decor_material(Color("2a1414"), 0.9),
		Vector3(0.0, -0.075, -0.28 if bear else -0.20))
	jaw_pivot = Node3D.new()
	jaw_pivot.position = Vector3(0.0, -0.105, -0.06)
	head_pivot.add_child(jaw_pivot)
	var jaw := BoxMesh.new()
	jaw.size = Vector3(0.19, 0.075, 0.34) if bear else Vector3(0.10, 0.05, 0.26)
	_part(jaw_pivot, jaw, dark, Vector3(0.0, -0.03, -0.16))
	var guma := BoxMesh.new()
	# Язык: узкий, по центру, ниже клыков - они идут по его бокам.
	guma.size = Vector3(0.105, 0.03, 0.24) if bear else Vector3(0.055, 0.02, 0.17)
	_part(jaw_pivot, guma, _plain_material(Color("7d2a26"), 0.8), Vector3(0.0, 0.004, -0.17))

	# Материал глаз вне банка вспышек: его цвет живёт своей жизнью (краснеет в атаке).
	eye_material = _plain_material(Color("dcae62"), 0.45)
	# Язык узкий и по центру, клыки - по бокам от него: зубы не проходят сквозь
	# язык, а обрамляют его. Позади клыков по паре мелких зубов.
	var tooth_material := _plain_material(Color("f2ead6"), 0.35)
	var fang_x := 0.050 if bear else 0.036
	var fang_z := -0.40 if bear else -0.30
	for side in [-1.0, 1.0]:
		var upper := CylinderMesh.new()
		upper.top_radius = 0.0
		upper.bottom_radius = 0.021 if bear else 0.012
		upper.height = 0.105 if bear else 0.066
		upper.radial_segments = 4
		_part(head_pivot, upper, tooth_material,
			Vector3(fang_x * side, -0.185 if bear else -0.118, fang_z), Vector3(PI, 0.0, 0.0))
		var lower := CylinderMesh.new()
		lower.top_radius = 0.0
		lower.bottom_radius = 0.019 if bear else 0.011
		lower.height = 0.088 if bear else 0.055
		lower.radial_segments = 4
		_part(jaw_pivot, lower, tooth_material,
			Vector3(fang_x * side, 0.022, fang_z + 0.075), Vector3.ZERO)
		for back in 2:
			var small_upper := CylinderMesh.new()
			small_upper.top_radius = 0.0
			small_upper.bottom_radius = 0.013 if bear else 0.008
			small_upper.height = 0.055 if bear else 0.034
			small_upper.radial_segments = 4
			_part(head_pivot, small_upper, tooth_material,
				Vector3(fang_x * side * 1.06, -0.185 if bear else -0.118,
					fang_z + 0.07 * float(back + 1)), Vector3(PI, 0.0, 0.0))
			var small_lower := CylinderMesh.new()
			small_lower.top_radius = 0.0
			small_lower.bottom_radius = 0.012 if bear else 0.007
			small_lower.height = 0.048 if bear else 0.030
			small_lower.radial_segments = 4
			_part(jaw_pivot, small_lower, tooth_material,
				Vector3(fang_x * side * 1.06, 0.020, fang_z + 0.075 + 0.06 * float(back + 1)),
				Vector3.ZERO)
	var eye := eye_material
	eye_nodes.clear()
	for side in [-1.0, 1.0]:
		# У медведя глаза выше и шире - иначе их закрывает горбатая морда.
		var eye_at := Vector3(0.18 * side, 0.13, -0.20) if bear \
			else Vector3(0.13 * side, 0.05, -0.165)
		var eye_radius := 0.042 if bear else 0.024
		if bear: eye_at.z = -0.19
		var eye_node := _scaled_part(head_pivot, _sphere(eye_radius, 7, 4), eye,
			eye_at, Vector3(1.0, 0.85, 0.8) if bear else Vector3.ONE)
		eye_nodes.append(eye_node)
		eye_base_scales.append(eye_node.scale)

	# Лапы: бедро и колено на шарнирах, капсулы и круглые лапы.
	legs.clear()
	knees.clear()
	leg_pairs.clear()
	var upper_length := leg_length * 0.55
	var lower_length := leg_length * 0.45
	for index in 4:
		var side := -1.0 if index % 2 == 0 else 1.0
		var front := index < 2
		var hip := Node3D.new()
		hip.position = Vector3((0.20 if bear else 0.14) * side, 0.02,
			(-0.30 if front else 0.32) if not bear else (-0.44 if front else 0.46))
		body_pivot.add_child(hip)
		var upper := CapsuleMesh.new()
		upper.radius = 0.070 if bear else 0.044
		upper.height = upper_length
		upper.radial_segments = 9
		upper.rings = 3
		_part(hip, upper, fur, Vector3(0.0, -upper_length * 0.5, 0.0))
		var knee := Node3D.new()
		knee.position = Vector3(0.0, -upper_length, 0.0)
		hip.add_child(knee)
		var lower := CapsuleMesh.new()
		lower.radius = 0.058 if bear else 0.036
		lower.height = lower_length
		lower.radial_segments = 9
		lower.rings = 3
		_part(knee, lower, dark, Vector3(0.0, -lower_length * 0.5, 0.0))
		_scaled_part(knee, _sphere(0.5, 9, 5), dark,
			Vector3(0.0, -lower_length + 0.015, -0.02),
			Vector3(0.20, 0.10, 0.27) if bear else Vector3(0.13, 0.07, 0.18))
		# Когти: у медведя крупные на передних лапах, у волка мелкие на всех.
		var claw_material := _plain_material(Color("15110e"), 0.45)
		var claw_count := 4 if (bear and front) else 3
		if bear and not front:
			claw_count = 0
		for claw in claw_count:
			var claw_mesh := CylinderMesh.new()
			claw_mesh.top_radius = 0.0
			claw_mesh.bottom_radius = 0.018 if bear else 0.008
			claw_mesh.height = 0.065 if bear else 0.030
			claw_mesh.radial_segments = 4
			var spread := (float(claw) - float(claw_count - 1) * 0.5) * (0.070 if bear else 0.038)
			# Когти сидят на переднем крае лапы, а не висят в воздухе.
			var claw_z := (-0.150 if bear else -0.105) + spread * 0.12
			var claw_y := -lower_length + (0.012 if bear else 0.008)
			_part(knee, claw_mesh, claw_material,
				Vector3(spread, claw_y, claw_z),
				Vector3(1.35, 0.0, spread * 1.6))
		legs.append(hip)
		knees.append(knee)
		leg_pairs.append(0 if (index == 0 or index == 3) else 1)

	# Хвост.
	tail_pivot = Node3D.new()
	tail_pivot.position = Vector3(0.0, 0.04, body_length * 0.48)
	body_pivot.add_child(tail_pivot)
	if bear:
		_scaled_part(tail_pivot, _sphere(0.07, 8, 4), dark, Vector3(0.0, -0.02, 0.06), Vector3.ONE)
	else:
		var tail := CapsuleMesh.new()
		tail.radius = 0.065
		tail.height = 0.50
		tail.radial_segments = 8
		tail.rings = 3
		_part(tail_pivot, tail, fur, Vector3(0.0, -0.12, 0.16), Vector3(2.05, 0.0, 0.0))

	# Коллайдер туши: по нему бьёт клинок и в него упирается игрок.
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.34 if not bear else 0.56
	capsule.height = 1.0 if not bear else 1.6
	shape.shape = capsule
	shape.scale = Vector3.ONE * model_scale
	shape.position.y = (0.52 if not bear else 0.82) * model_scale
	add_child(shape)
	# Голова отдельным коллайдером: иначе она входит в стену на полкорпуса.
	var head_shape := CollisionShape3D.new()
	var head_sphere := SphereShape3D.new()
	head_sphere.radius = (0.30 if bear else 0.20) * model_scale
	head_shape.shape = head_sphere
	head_shape.position = Vector3(0.0, (body_base_y + body_radius * 0.9) * model_scale,
		-body_length * 0.62 * model_scale)
	add_child(head_shape)
	set_meta("animal_target", true)


# ---------------------------------------------------------------- раны и кровь

func _build_wound_assets() -> void:
	wound_meshes.clear()
	# Три размера ран: царапина, разрез, глубокая рваная. Чем сильнее удар,
	# тем крупнее и «глубже» след.
	wound_meshes.append(_make_wound_mesh(3, 0.055, 0.010, 11))
	wound_meshes.append(_make_wound_mesh(4, 0.085, 0.016, 23))
	wound_meshes.append(_make_wound_mesh(6, 0.125, 0.024, 37))
	wound_material = StandardMaterial3D.new()
	wound_material.albedo_color = Color("4b0b0b")
	wound_material.roughness = 0.32
	wound_material.metallic_specular = 0.7


func _make_wound_mesh(slashes: int, length: float, thickness: float, seed_value: int) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	for i in slashes:
		var angle := float(i) * TAU / float(slashes) + rng.randf_range(-0.6, 0.6)
		var direction := Vector2(cos(angle), sin(angle))
		var side := Vector2(-direction.y, direction.x)
		var reach := length * rng.randf_range(0.7, 1.15)
		var half := thickness * rng.randf_range(0.7, 1.2)
		var mid := direction * (reach * 0.5) + side * rng.randf_range(-0.02, 0.02)
		var tip := direction * reach
		for triangle: Array in [[Vector2.ZERO - side * half * 1.7, Vector2.ZERO + side * half * 1.7, mid],
				[mid - side * half, mid + side * half, tip]]:
			for point: Vector2 in triangle:
				tool.add_vertex(Vector3(point.x, point.y, -0.004))
	# Тёмное ядро раны: маленький треугольник глубже остальных.
	for point: Vector2 in [Vector2(-thickness, -thickness * 0.6), Vector2(thickness, -thickness * 0.6),
			Vector2(0.0, thickness * 1.4)]:
		tool.add_vertex(Vector3(point.x, point.y, -0.001))
	tool.generate_normals()
	var mesh := tool.commit()
	mesh.surface_set_material(0, wound_material)
	return mesh

func _body_surface(local_point: Vector3) -> Dictionary:
	var centre := Vector3.ZERO
	var direction := local_point - centre
	if direction.length_squared() < 0.0004: direction = Vector3.UP
	direction = direction.normalized()
	var radius := 0.36 if kind == "bear" else 0.25
	return {"point": centre + direction * radius, "normal": direction}


func _add_wound(world_point: Vector3, damage := 10.0) -> void:
	# Рана крепится к корпусу (body_pivot), поэтому она едет и покачивается
	# вместе с телом, а не плавает по нему.
	if not is_instance_valid(body_pivot): return
	var local_hit := body_pivot.to_local(world_point)
	var surface := _body_surface(local_hit)
	var normal: Vector3 = surface.normal
	var tangent := normal.cross(Vector3.UP)
	if tangent.length_squared() < 0.001: tangent = normal.cross(Vector3.RIGHT)
	tangent = tangent.normalized()
	var binormal := normal.cross(tangent).normalized()
	var angle := float(wound_cursor) * 2.1
	var tier := 0
	if damage >= 26.0: tier = 2
	elif damage >= 11.0: tier = 1
	var mesh: ArrayMesh = wound_meshes[tier]
	var node: MeshInstance3D
	if wounds.size() < WOUND_LIMIT:
		node = MeshInstance3D.new()
		node.material_override = wound_material
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		body_pivot.add_child(node)
		wounds.append(node)
	else:
		node = wounds[wound_cursor % WOUND_LIMIT]
	node.mesh = mesh
	node.transform = Transform3D(Basis(tangent, binormal, normal).rotated(normal, angle),
		Vector3(surface.point))
	var size := clampf(0.75 + damage / 45.0, 0.8, 1.7)
	node.scale = Vector3.ONE * size
	wound_cursor += 1

func _blood(world_point: Vector3, direction: Vector3, strong: bool) -> void:
	var particles := CPUParticles3D.new()
	particles.name = "AnimalBlood"
	particles.local_coords = false
	particles.one_shot = true
	particles.amount = 14 if strong else 8
	particles.lifetime = 0.9
	particles.explosiveness = 0.85
	particles.direction = (Vector3.DOWN * 0.6 - direction * 0.8).normalized()
	particles.spread = 32.0
	particles.initial_velocity_min = 0.7
	particles.initial_velocity_max = 2.6 if strong else 1.8
	particles.gravity = Vector3(0.0, -7.5, 0.0)
	particles.scale_amount_min = 0.6
	particles.scale_amount_max = 1.4
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color("6d0d0d")
	var droplet := SphereMesh.new()
	droplet.radius = 0.022
	droplet.height = 0.03
	droplet.radial_segments = 5
	droplet.rings = 3
	droplet.material = material
	particles.mesh = droplet
	particles.position = to_local(world_point)
	add_child(particles)
	particles.emitting = true
	blood_emitters.append(particles)
	get_tree().create_timer(1.6).timeout.connect(particles.queue_free)


# ---------------------------------------------------------------- полоса HP

## Плашка здоровья в экранном пространстве: CanvasLayer + Control, поэтому
## текст не мылится TAA при беге зверя и всегда резкий.
const PLATE_PX := Vector2(220.0, 54.0)
const TRACK_LEFT := 18.0
const TRACK_TOP := 32.0
const TRACK_WIDTH := 184.0
const TRACK_HEIGHT := 12.0

var hud_layer: CanvasLayer
var hud_root: Control
var plate_rect: TextureRect
var hp_label: Label
var damage_label: Label
var hp_frame_image: Image
var hp_frame_base: Image
var hp_frame_texture: ImageTexture
var hp_shown_until := 0
var damage_tween: Tween


func _build_health_bars() -> void:
	hud_layer = CanvasLayer.new()
	hud_layer.layer = 3
	add_child(hud_layer)
	hud_root = Control.new()
	hud_root.size = PLATE_PX
	hud_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_root.visible = false
	hud_layer.add_child(hud_root)
	hp_frame_image = _make_frame_image()
	hp_frame_base = hp_frame_image.duplicate()
	hp_frame_texture = ImageTexture.create_from_image(hp_frame_image)
	plate_rect = TextureRect.new()
	plate_rect.texture = hp_frame_texture
	plate_rect.size = PLATE_PX
	plate_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_root.add_child(plate_rect)
	hp_label = Label.new()
	hp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hp_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hp_label.position = Vector2(8.0, 3.0)
	hp_label.size = Vector2(PLATE_PX.x - 16.0, 24.0)
	hp_label.add_theme_font_size_override("font_size", 18)
	hp_label.add_theme_color_override("font_color", Color("f2e2bd"))
	hp_label.add_theme_color_override("font_outline_color", Color("12100c"))
	hp_label.add_theme_constant_override("outline_size", 4)
	hud_root.add_child(hp_label)
	damage_label = Label.new()
	damage_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	damage_label.size = Vector2(140.0, 34.0)
	damage_label.add_theme_font_size_override("font_size", 26)
	damage_label.add_theme_color_override("font_color", Color("ff4a3c"))
	damage_label.add_theme_color_override("font_outline_color", Color("1a0c08"))
	damage_label.add_theme_constant_override("outline_size", 5)
	damage_label.visible = false
	hud_root.add_child(damage_label)


## Панель: золотая рамка, тёмное полотно с мягким затемнением, дорожка полосы.
func _make_frame_image() -> Image:
	var width := int(PLATE_PX.x)
	var height := int(PLATE_PX.y)
	var image := Image.create_empty(width, height, false, Image.FORMAT_RGBA8)
	image.fill(Color(0.0, 0.0, 0.0, 0.0))
	for y in height:
		var t := float(y) / float(height - 1)
		var shade := Color(0.075, 0.098, 0.092, 0.94).lerp(Color(0.034, 0.048, 0.046, 0.96), t)
		for x in width:
			image.set_pixel(x, y, shade)
	var gold := Color("c9a15c")
	var gold_dark := Color("8a6a33")
	for x in width:
		image.set_pixel(x, 0, gold)
		image.set_pixel(x, 1, gold_dark)
		image.set_pixel(x, height - 1, gold_dark)
		image.set_pixel(x, height - 2, gold)
	for y in height:
		image.set_pixel(0, y, gold)
		image.set_pixel(1, y, gold_dark)
		image.set_pixel(width - 1, y, gold_dark)
		image.set_pixel(width - 2, y, gold)
	for corner in [Vector2i(0, 0), Vector2i(width - 1, 0), Vector2i(0, height - 1),
			Vector2i(width - 1, height - 1)]:
		image.set_pixel(corner.x, corner.y, Color(0, 0, 0, 0))
		image.set_pixel(clampi(corner.x + (1 if corner.x == 0 else -1), 0, width - 1), corner.y,
			Color(0.0, 0.0, 0.0, 0.0))
	for x in range(3, width - 3):
		image.set_pixel(x, 2, Color(0.62, 0.70, 0.63, 0.20))
	var track_border := Color("4a3d27")
	for y in range(int(TRACK_TOP) - 1, int(TRACK_TOP + TRACK_HEIGHT) + 1):
		for x in range(int(TRACK_LEFT) - 1, int(TRACK_LEFT + TRACK_WIDTH) + 1):
			var edge := y == int(TRACK_TOP) - 1 or y == int(TRACK_TOP + TRACK_HEIGHT) \
				or x == int(TRACK_LEFT) - 1 or x == int(TRACK_LEFT + TRACK_WIDTH)
			image.set_pixel(x, y, track_border if edge else Color(0.028, 0.038, 0.036, 1.0))
	return image


func _refresh_health_bar() -> void:
	if not is_instance_valid(hud_root): return
	_draw_health_bar()
	hp_shown_until = Time.get_ticks_msec() + 3600
	hud_root.visible = true


func _draw_health_bar() -> void:
	var ratio := clampf(displayed_hp / maxf(max_hp, 1.0), 0.0, 1.0)
	hp_label.text = "%s   %d / %d" % [str(config.title), roundi(maxf(0.0, displayed_hp)), roundi(max_hp)]
	var tint := Color("8fbf62") if ratio > 0.55 else (Color("dcae5a") if ratio > 0.25 else Color("c95a4a"))
	if ratio <= 0.25:
		tint = tint.lerp(Color("a33d31"), 0.5)
	var image := hp_frame_base.duplicate()
	var filled := int(round(TRACK_WIDTH * ratio))
	for y in int(TRACK_HEIGHT):
		var shade := lerpf(1.0, 0.62, float(y) / maxf(1.0, TRACK_HEIGHT - 1.0))
		var row := Color(tint.r * shade, tint.g * shade, tint.b * shade, 1.0)
		for x in filled:
			image.set_pixel(int(TRACK_LEFT) + x, int(TRACK_TOP) + y, row)
	hp_frame_texture.update(image)
	hp_frame_image = image


## Плашка приклеена к точке над зверем через экранную проекцию.
func _update_hud() -> void:
	if not is_instance_valid(hud_root): return
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		# Без камеры (тесты, headless) плашку не трогаем.
		return
	var anchor := global_position + Vector3.UP * label_height
	if camera.is_position_behind(anchor):
		hud_root.visible = false
		return
	var screen := camera.unproject_position(anchor)
	var distance := camera.global_position.distance_to(anchor)
	var zoom := clampf(6.5 / maxf(distance, 1.0), 0.62, 1.25)
	hud_root.scale = Vector2(zoom, zoom)
	hud_root.position = screen - Vector2(PLATE_PX.x * 0.5, PLATE_PX.y) * zoom
	if not dead and Time.get_ticks_msec() >= hp_shown_until:
		hud_root.visible = false

# ---------------------------------------------------------------- урон

func take_hit(at: Vector3, damage: float, weapon: String = "sword", speed: float = 0.0) -> Dictionary:
	if dead or damage <= 0.0:
		return {"ok": false, "reason": "dead"}
	# Попадание в морду заметно опаснее удара по корпусу.
	if is_instance_valid(head_pivot):
		var face_distance := at.distance_to(head_pivot.global_position)
		if face_distance <= 0.42 * model_scale:
			damage *= 1.45 if kind == "boar" else 1.30
	var before := hp
	hp = maxf(0.0, hp - damage)
	var dealt := before - hp
	hit_flash = 0.0
	_apply_flash()
	_add_wound(at, dealt)
	_blood_for_hit(at, dealt)
	if dealt >= 4.0:
		animal_bleed_ticks = mini(10, maxi(animal_bleed_ticks, randi_range(4, 10)))
		next_animal_bleed_ms = Time.get_ticks_msec() + 1000
		animal_bleed_point = at
	state = "hurt"
	state_time = 0.0
	lost_sight = 0.0
	var away := global_position - at
	away.y = 0.0
	if away.length_squared() > 0.0004:
		velocity += away.normalized() * clampf(damage * 0.10, 0.6, 3.2)
	velocity.y = maxf(velocity.y, 0.4)
	_show_damage(dealt)
	_refresh_health_bar()
	if hp <= 0.0:
		_die(at)
	return {"ok": true, "damage": dealt, "hp": hp, "dead": dead, "wounds": wounds.size()}


func _update_animal_bleed() -> void:
	if dead or animal_bleed_ticks <= 0 or Time.get_ticks_msec() < next_animal_bleed_ms:
		return
	animal_bleed_ticks -= 1
	next_animal_bleed_ms = Time.get_ticks_msec() + 1000
	hp = maxf(0.0, hp - 1.0)
	_blood(global_position + Vector3.UP * 0.55 * model_scale, Vector3.DOWN, false)
	_refresh_health_bar()
	if hp <= 0.0:
		_die(animal_bleed_point)


func _blood_for_hit(at: Vector3, dealt: float) -> void:
	var direction := (at - global_position)
	direction.y = 0.0
	if direction.length_squared() > 0.0004: direction = direction.normalized()
	else: direction = Vector3.FORWARD
	_blood(at, direction, dealt > 20.0)


func _show_damage(dealt: float) -> void:
	if not is_instance_valid(damage_label): return
	damage_label.text = "−%d" % maxi(1, roundi(dealt))
	damage_label.modulate = Color.WHITE
	damage_label.position = Vector2((PLATE_PX.x - 140.0) * 0.5, -18.0)
	damage_label.visible = true
	damage_label.scale = Vector2.ONE
	if damage_tween != null and damage_tween.is_valid(): damage_tween.kill()
	# Быстро уходит вверх и гаснет, чтобы последняя цифра не висела.
	damage_tween = create_tween().set_parallel(true)
	damage_tween.tween_property(damage_label, "position:y", -52.0, 0.55) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	damage_tween.tween_property(damage_label, "modulate:a", 0.0, 0.30).set_delay(0.25)
	damage_tween.chain().tween_callback(func() -> void:
		if is_instance_valid(damage_label): damage_label.visible = false)

func _die(at: Vector3) -> void:
	if dead: return
	dead = true
	state = "dead"
	state_time = 0.0
	hit_flash = 0.0
	_apply_flash()
	collision_layer = 0
	# Мир оставляем в маске: иначе туша проваливается сквозь землю.
	collision_mask = 1
	velocity = Vector3.ZERO
	if is_instance_valid(hud_root): hud_root.visible = false
	if is_instance_valid(damage_label): damage_label.visible = false
	# Глаза закрываются, тело замирает на месте и больше не считается физикой:
	# так туша гарантированно не проваливается сквозь землю.
	for eye in eye_nodes:
		if is_instance_valid(eye): eye.visible = false
	set_physics_process(false)
	var away := global_position - at
	away.y = 0.0
	if away.length_squared() < 0.0004: away = Vector3.FORWARD
	var side := 1.0 if away.normalized().x >= 0.0 else -1.0
	var fall := create_tween()
	fall.set_parallel(true)
	fall.tween_property(visual, "rotation:z", 1.40 * side, 0.50) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	fall.tween_property(visual, "rotation:x", 0.18, 0.50)
	# Подъём, а не провал: туша ложится на бок и не уходит в землю.
	fall.tween_property(visual, "position:y", 0.10, 0.50)
	drop_loot.call_deferred()
	get_tree().create_timer(6.0).timeout.connect(queue_free)


func drop_loot() -> Array:
	var spawned: Array = []
	if not is_instance_valid(props) or not props.has_method("spawn_animal_loot"):
		return spawned
	var base := global_position
	for entry: Array in [[config.meat, 2, Vector3(0.55, 0.0, 1.25)],
			[config.pelt, 1, Vector3(-0.65, 0.0, 1.55)]]:
		# Лут кладём на фактическую поверхность: иначе кусок рождается внутри
		# склона и проваливается сквозь землю.
		var spot := base + Vector3(entry[2]) * model_scale
		spot.y = _ground_height(spot) + 0.18
		var result: Dictionary = props.call("spawn_animal_loot",
			spot, str(entry[0]), int(entry[1]), model_scale * 0.7)
		spawned.append(result)
	return spawned


# ---------------------------------------------------------------- поведение

func _physics_process(delta: float) -> void:
	if not is_instance_valid(player):
		return
	if dead:
		velocity.x = 0.0
		velocity.z = 0.0
		if is_on_floor():
			velocity.y = 0.0
		else:
			velocity.y -= 9.8 * delta
		move_and_slide()
		return
	attack_cd = maxf(0.0, attack_cd - delta)
	state_time += delta
	hit_flash = maxf(0.0, hit_flash - delta)
	_apply_flash()
	var to_player := player.global_position - global_position
	to_player.y = 0.0
	var distance := to_player.length()
	# Вплотную зверь чует цель и без прямой линии видимости: иначе он стоял
	# рядом и «тупил», потому что луч упирался в камень или другого зверя.
	var sees := _sees_player() or distance < float(config.attack_range) * 1.15
	if sees:
		lost_sight = 0.0
	else:
		lost_sight += delta
	if player_held and not dragging and not mauling \
			and Time.get_ticks_msec() >= player_prone_until:
		_stand_player()
	if dragging or mauling:
		_update_jaw(delta)
		_update_grab(delta)
		return
	_update_bleed()
	_update_animal_bleed()
	if dead: return
	_update_jaw(delta)
	_set_eyes_red(state in ["chase", "attack", "hurt"] or dragging or mauling)
	_update_blink()
	match state:
		"hurt":
			velocity.x *= 0.82
			velocity.z *= 0.82
			if state_time >= 0.26:
				state = "chase" if sees else "return"
		"attack":
			_update_attack(delta, to_player, distance)
		"chase":
			_face(to_player, delta)
			# Застрял (почти не двигается, хотя идёт) - разворачиваем в сторону.
			var moved := (global_position - last_pos).length()
			last_pos = global_position
			if moved < 0.02 and distance > float(config.attack_range):
				stuck_ms += int(delta * 1000.0)
			else:
				stuck_ms = 0
			if stuck_ms > 1200 and Time.get_ticks_msec() > flank_until:
				# Застрял у стены: не толкаться в неё, а обойти по стене сбоку.
				stuck_ms = 0
				avoid_side = -avoid_side
				flank_dir = to_player.normalized().rotated(Vector3.UP, PI * 0.5 * float(avoid_side))
				flank_from = global_position
				flank_until = Time.get_ticks_msec() + 1300
				state = "flank"
			if not sees and lost_sight > 2.2:
				_lose_target()
			elif distance > 26.0:
				_lose_target()
			elif distance <= float(config.attack_range) and attack_cd <= 0.0:
				_begin_attack(to_player)
			else:
				var speed := float(config.run) if distance > float(config.attack_range) * 1.4 else float(config.walk)
				var move_dir := _steer(to_player)
				velocity.x = move_dir.x * speed
				velocity.z = move_dir.z * speed
		"return":
			var back := home - global_position
			back.y = 0.0
			if back.length() < 1.4:
				state = "idle"
				velocity.x = 0.0
				velocity.z = 0.0
			else:
				var back_dir := _steer(back)
				_face(back_dir, delta)
				var speed := float(config.walk) * 0.9
				velocity.x = back_dir.x * speed
				velocity.z = back_dir.z * speed
			if sees and distance < float(config.attack_range) * 1.4 \
					and (Time.get_ticks_msec() > calm_until or distance < float(config.attack_range) * 1.1):
				state = "chase"
		"flank":
			# Обход вдоль стены: идём вбок, пока не обойдём угол.
			var side_step := _steer(flank_dir)
			_face(side_step, delta)
			var flank_speed := float(config.run) * 0.85
			velocity.x = side_step.x * flank_speed
			velocity.z = side_step.z * flank_speed
			if Time.get_ticks_msec() > flank_until \
					or (global_position - flank_from).length() > 3.5:
				state = "chase"
		_:
			_wander(delta, distance, sees)
	velocity.y -= 9.8 * delta
	move_and_slide()
	_separate_from_player()
	# Анимация считается по фактическому смещению: если зверь упёрся в камень,
	# он не «бежит на месте».
	actual_speed = (global_position - prev_pos).length() / maxf(delta, 0.0001)
	prev_pos = global_position
	_animate(delta)


## Страховка поверх физики: зверь не может оказаться внутри героя даже после
## прыжка или рывка - его выталкивает на минимальный зазор.
func _separate_from_player() -> void:
	if not is_instance_valid(player): return
	var gap := (0.82 if kind == "bear" else 0.62) * model_scale + 0.30
	var offset := Vector2(global_position.x - player.global_position.x,
		global_position.z - player.global_position.z)
	if offset.length() >= gap: return
	if absf(global_position.y - player.global_position.y) > 2.4 * model_scale: return
	var direction := offset.normalized() if offset.length() > 0.001 else Vector2(0.0, 1.0)
	global_position.x = player.global_position.x + direction.x * gap
	global_position.z = player.global_position.z + direction.y * gap
	# Если зверь оказался сверху, стряхиваем его вниз и в сторону.
	if global_position.y - player.global_position.y > 0.9:
		velocity.y = minf(velocity.y, -1.5)


## Высота грунта под точкой: по лучу вниз с маской мира.
func _ground_height(at: Vector3) -> float:
	var query := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 4.0, at - Vector3.UP * 8.0)
	query.collision_mask = 1
	query.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty(): return at.y
	return (hit["position"] as Vector3).y


## Глаза наливаются красным, когда зверь гонится или бьёт, и снова золотые,
## когда успокоился и уходит домой.
## Моргание: раз в 2.5-7 с глаза схлопываются по высоте на ~0.13 с.
func _update_blink() -> void:
	if dead or eye_nodes.is_empty(): return
	var now := Time.get_ticks_msec()
	if blink_next_ms == 0:
		blink_next_ms = now + randi_range(2500, 6000)
	if now >= blink_next_ms and now >= blink_until_ms:
		blink_until_ms = now + 130
		blink_next_ms = now + randi_range(2600, 7000)
	var closed := now < blink_until_ms
	var squeeze := 0.12 if closed else 1.0
	for index in eye_nodes.size():
		var eye := eye_nodes[index]
		if not is_instance_valid(eye): continue
		var base := eye_base_scales[index] if index < eye_base_scales.size() else Vector3.ONE
		eye.scale = Vector3(base.x, base.y * squeeze, base.z)


func _set_eyes_red(active: bool) -> void:
	if active == eyes_red: return
	eyes_red = active
	if not is_instance_valid(eye_material): return
	eye_material.albedo_color = Color("ff2a18") if active else Color("dcae62")
	eye_material.emission_enabled = active
	eye_material.emission = Color("ff1a0e")
	eye_material.emission_energy_multiplier = 2.4 if active else 0.0


func _update_jaw(delta: float) -> void:
	if not is_instance_valid(jaw_pivot): return
	var target := 0.0
	var biting := attack_variant.begins_with("bite")
	# В захвате пасть держится открытой: медведь тащит добычу в зубах.
	if dragging or mauling:
		jaw_pivot.rotation.x = lerp_angle(jaw_pivot.rotation.x, -0.62, clampf(delta * 12.0, 0.0, 1.0))
		return
	if state == "attack" and biting:
		var open_window := float(config.windup) + float(config.strike) * 0.35
		# Отрицательный угол опускает челюсть вниз: положительный её поднимал
		# и пасть фактически не раскрывалась.
		target = -0.72 if state_time < open_window else -0.03
	elif state == "attack" and attack_variant == "pounce" and kind == "bear":
		target = -0.45
	jaw_pivot.rotation.x = lerp_angle(jaw_pivot.rotation.x, target, clampf(delta * 18.0, 0.0, 1.0))


func _update_bleed() -> void:
	if bleed_ticks <= 0 or Time.get_ticks_msec() < next_bleed_ms: return
	bleed_ticks -= 1
	next_bleed_ms = Time.get_ticks_msec() + 900
	_damage_player_flat(2.0)
	if is_instance_valid(player):
		_blood(player.global_position + Vector3.UP * 1.0, Vector3.DOWN, false)


## Реальный переворот игрока: движение выключается (vehicle+station hold),
## модель укладывается на землю, камера опускается к грунту. Через время
## зверь отпускает, и герой встаёт.
func _knockdown_player(seconds: float) -> void:
	if not is_instance_valid(player): return
	if player.has_method("set_vehicle_hold"): player.call("set_vehicle_hold", true)
	if player.has_method("set_station_hold"): player.call("set_station_hold", true)
	if player.has_method("set_preview_pose_authority"):
		player.call("set_preview_pose_authority", &"bear_maul", true)
	if player.has_method("set_posture_eye_height"):
		player.call("set_posture_eye_height", 0.85)
	var visual := player.get("_visual") as Node3D
	if visual != null:
		var fall := create_tween().set_parallel(true)
		fall.tween_property(visual, "rotation:x", -1.32, 0.34) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		fall.tween_property(visual, "position:y", -0.88, 0.34)
	player_held = true
	player_prone_until = Time.get_ticks_msec() + int(seconds * 1000.0)


func _stand_player() -> void:
	if not is_instance_valid(player) or not player_held: return
	player_held = false
	var visual := player.get("_visual") as Node3D
	if visual != null:
		var rise := create_tween().set_parallel(true)
		rise.tween_property(visual, "rotation:x", 0.0, 0.30)
		rise.tween_property(visual, "position:y", 0.0, 0.30)
	if player.has_method("set_posture_eye_height"):
		player.call("set_posture_eye_height", 1.64)
	if player.has_method("set_preview_pose_authority"):
		player.call("set_preview_pose_authority", &"on_foot", false)
	if player.has_method("set_station_hold"): player.call("set_station_hold", false)
	if player.has_method("set_vehicle_hold"): player.call("set_vehicle_hold", false)


func _start_bleed() -> void:
	bleed_ticks = 4
	next_bleed_ms = Time.get_ticks_msec() + 700


func _damage_player_flat(amount: float) -> void:
	if not is_instance_valid(player): return
	var host: Node = null
	var scene := get_tree().current_scene
	if scene != null:
		host = scene.get("preview_sword_prototype")
	if not is_instance_valid(host) or not host.has_method("_apply_player_damage"): return
	var direction := (player.global_position - global_position)
	direction.y = 0.0
	if direction.length_squared() < 0.0004: direction = Vector3.FORWARD
	host.call("_apply_player_damage", amount, player.global_position + Vector3.UP * 1.0,
		direction.normalized(), "blunt", "chest")


func _start_grab() -> void:
	dragging = true
	mauling = false
	drag_time = 0.0
	maul_time = 0.0
	next_grab_damage = Time.get_ticks_msec() + 500
	var away := global_position - player.global_position
	away.y = 0.0
	if away.length_squared() < 0.01: away = -global_basis.z
	# Медведь тащит добычу в сторону от места схватки до ~14 м.
	drag_target = global_position + away.normalized() * 18.0
	state = "grab"
	# Пока тащит - герой лежит, встанет только когда отпустит.
	_knockdown_player(10.0)
	# Обрабатывать захват после игрока, чтобы перетаскивание не перебивалось.
	process_physics_priority = -20


func _end_grab() -> void:
	dragging = false
	mauling = false
	state = "chase"
	state_time = 0.0
	process_physics_priority = 0
	calm_until = Time.get_ticks_msec() + 1500


func _update_grab(delta: float) -> void:
	drag_time += delta
	if not is_instance_valid(player):
		_end_grab()
		return
	var now := Time.get_ticks_msec()
	if dragging:
		var to_target := drag_target - global_position
		to_target.y = 0.0
		if to_target.length() < 1.6 or drag_time > 8.0:
			dragging = false
			mauling = true
			maul_time = 0.0
			velocity = Vector3.ZERO
		else:
			var direction := to_target.normalized()
			velocity.x = direction.x * 3.2
			velocity.z = direction.z * 3.2
			velocity.y -= 9.8 * delta
			move_and_slide()
			_face(direction, delta)
			# Игрок волочится перед зверем: морда с открытой пастью у его ноги.
			var anchor := global_position + direction * (1.25 * model_scale)
			anchor.y = _ground_height(anchor) + 0.14
			player.global_position = anchor
	if mauling:
		maul_time += delta
		velocity.x = 0.0
		velocity.z = 0.0
		velocity.y -= 9.8 * delta
		move_and_slide()
		if maul_time > 3.0:
			_end_grab()
	if now >= next_grab_damage:
		next_grab_damage = now + 850
		_damage_player_flat(5.0)
		if is_instance_valid(player):
			_blood(player.global_position + Vector3.UP * 0.7, Vector3.DOWN, true)
	_animate(delta)


func _lose_target() -> void:
	state = "return"
	state_time = 0.0
	lost_sight = 0.0
	calm_until = Time.get_ticks_msec() + 1500


func _sees_player() -> bool:
	var from := global_position + Vector3.UP * maxf(0.8, label_height * 0.45)
	var to := player.global_position + Vector3.UP * 1.0
	var query := PhysicsRayQueryParameters3D.create(from, to)
	query.collision_mask = 1
	query.exclude = [get_rid(), player.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	return hit.is_empty()


func _wander(delta: float, distance: float, sees: bool) -> void:
	if sees and distance < 13.0 \
			and (Time.get_ticks_msec() > calm_until or distance < float(config.attack_range) * 1.3):
		state = "chase"
		return
	wander_wait = maxf(0.0, wander_wait - delta)
	if wander_wait <= 0.0:
		var angle := randf() * TAU
		var reach := randf_range(3.0, 9.0)
		wander_target = home + Vector3(cos(angle) * reach, 0.0, sin(angle) * reach)
		wander_wait = randf_range(2.5, 6.0)
	var offset := wander_target - global_position
	offset.y = 0.0
	if offset.length() < 0.8:
		velocity.x = 0.0
		velocity.z = 0.0
		return
	var wander_dir := _steer(offset)
	_face(wander_dir, delta)
	var speed := float(config.walk) * 0.55
	velocity.x = wander_dir.x * speed
	velocity.z = wander_dir.z * speed


## Обход препятствий: три луча вперёд, при упоре зверь поворачивает в свободную
## сторону, а не скребёт стену грудью.
func _steer(desired: Vector3) -> Vector3:
	var flat := Vector3(desired.x, 0.0, desired.z)
	if flat.length_squared() < 0.0001: return desired
	flat = flat.normalized()
	var ahead := 1.6 + 1.0 * model_scale
	if not _path_blocked(flat, ahead): return flat
	# Пробуем всё более широкие углы, начиная со стороны прошлого обхода:
	# так зверь не дёргается влево-вправо каждый кадр.
	var side := float(avoid_side)
	var order := [side, -side]
	var both: Array[float] = [side, -side]
	for entry in both:
		var angles: Array[float] = [0.55, 1.0, 1.5, 2.1]
		for angle in angles:
			var candidate := flat.rotated(Vector3.UP, float(angle) * float(entry))
			if not _path_blocked(candidate, ahead):
				avoid_side = int(signf(float(entry)))
				return candidate
	# Совсем зажало: отходим назад и в сторону, чтобы выпутаться.
	avoid_side = -avoid_side
	return -flat.rotated(Vector3.UP, 0.5 * float(avoid_side))


## Проверяет путь тремя лучами по высоте: низкие камни, высокие стены и заборы.
func _path_blocked(direction: Vector3, distance: float) -> bool:
	var heights: Array[float] = [0.35, 0.75, 1.15]
	for height in heights:
		var origin: Vector3 = global_position + Vector3.UP * (float(height) * model_scale)
		if _blocked(origin, direction * distance):
			return true
	return false

func _blocked(origin: Vector3, offset: Vector3) -> bool:
	var query := PhysicsRayQueryParameters3D.create(origin, origin + offset)
	query.collision_mask = 1
	query.exclude = [get_rid()]
	return not get_world_3d().direct_space_state.intersect_ray(query).is_empty()


func _face(direction: Vector3, delta: float) -> void:
	if direction.length_squared() < 0.0004: return
	var target_yaw := atan2(-direction.x, -direction.z)
	rotation.y = lerp_angle(rotation.y, target_yaw, clampf(delta * 6.0, 0.0, 1.0))


func _begin_attack(to_player: Vector3) -> void:
	state = "attack"
	state_time = 0.0
	strike_done = false
	attack_cd = float(config.cooldown)
	pounce_started = false
	var variants: Array = config.get("variants", ["bite_side"])
	attack_variant = str(variants[randi() % variants.size()])
	_face(to_player, 0.4)


func _attack_multiplier() -> float:
	return float(VARIANT_DAMAGE.get(attack_variant, 1.0))


func _update_attack(delta: float, to_player: Vector3, distance: float) -> void:
	var windup := float(config.windup)
	var strike := float(config.strike)
	var recover := float(config.recover)
	if state_time < windup:
		velocity.x *= 0.7
		velocity.z *= 0.7
		return
	if state_time < windup + strike:
		var direction := to_player.normalized()
		if kind == "boar":
			var charge_speed := float(config.run) * (1.42 if attack_variant == "tusk_charge" else 0.92)
			var charge_dir := _steer(direction)
			velocity.x = charge_dir.x * charge_speed
			velocity.z = charge_dir.z * charge_speed
			_face(charge_dir, delta)
		if attack_variant == "pounce":
			# Прыжок: сначала подъём, потом полёт вперёд на игрока.
			if not pounce_started:
				pounce_started = true
				# В полёте игнорируем коллизию с игроком, иначе зверь цепляется
				# за него и висит сверху.
				collision_mask = 1
				velocity.y = 5.4 if kind == "wolf" else 6.2
			velocity.x = direction.x * float(config.run) * 1.35
			velocity.z = direction.z * float(config.run) * 1.35
		elif kind != "boar":
			var lunge := float(config.run) * (1.15 if kind == "wolf" else 0.65)
			velocity.x = direction.x * lunge
			velocity.z = direction.z * lunge
		if not strike_done and state_time >= windup + strike * 0.7:
			# Урон только в момент, когда лапа/пасть реально дошла, и только если
			# цель перед зверем: никаких ударов «издалека».
			strike_done = true
			var extra := 1.2 if attack_variant == "pounce" else 0.0
			var forward := -global_transform.basis.z
			var facing := forward.dot(to_player.normalized()) if distance > 0.01 else 1.0
			if distance <= float(config.attack_range) + extra and facing > 0.25 \
					and not _path_blocked(to_player.normalized(), maxf(0.15, distance - 0.5)):
				_bite_player()
		return
	if state_time < windup + strike + recover:
		velocity.x *= 0.55
		velocity.z *= 0.55
		return
	collision_mask = 3
	state = "chase"


func _bite_player() -> void:
	var host: Node = null
	var scene := get_tree().current_scene
	if scene != null:
		host = scene.get("preview_sword_prototype")
	if not is_instance_valid(host) or not host.has_method("_apply_player_damage"):
		return
	# Зверь бьёт только игрока: по постройкам и дверям урона нет.
	var at := player.global_position + Vector3.UP * 1.05
	var direction := player.global_position - global_position
	direction.y = 0.0
	if direction.length_squared() < 0.0004: direction = Vector3.FORWARD
	var damage := float(config.attack_damage) * _attack_multiplier()
	host.call("_apply_player_damage", damage, at, direction.normalized(), "blunt", "chest")
	# Укус оставляет кровотечение, медведь может ещё и утащить добычу.
	_start_bleed()
	if kind == "bear" and not dragging and not mauling:
		# Тяжёлый удар сбивает с ног, лёгкий иногда тоже.
		if attack_variant in ["paw_top", "pounce"]:
			_knockdown_player(2.8)
		elif randf() < 0.35:
			_knockdown_player(2.0)
		if attack_variant in ["paw_top", "pounce", "bite"] and randf() < 0.55:
			_start_grab()


# ---------------------------------------------------------------- анимация

func _animate(delta: float) -> void:
	if state == "attack":
		_animate_attack()
	else:
		_animate_gait(delta)
	_keep_feet_on_ground(delta)


## Лапы не уходят в грунт: считаем самую низкую точку лап и, если она ниже
## поверхности, приподнимаем весь визуал. Работает и в замахе, и в приседе.
func _keep_feet_on_ground(delta: float) -> void:
	if not is_instance_valid(visual) or legs.is_empty(): return
	var ground := _ground_height(global_position)
	var lowest := 1.0e9
	for index in legs.size():
		var hip := legs[index]
		var knee := knees[index]
		if not is_instance_valid(hip) or not is_instance_valid(knee): continue
		knee.force_update_transform()
		var bend := float(hip.rotation.x) + float(knee.rotation.x)
		var drop := leg_reach * 0.45 * model_scale * cos(bend)
		var foot_y := knee.global_position.y - drop
		if foot_y < lowest: lowest = foot_y
	if lowest > 1.0e8: return
	var target := 0.0
	var gap := ground + 0.015 - lowest
	if gap > 0.0:
		target = clampf(gap / maxf(model_scale, 0.01), 0.0, 0.45)
	visual.position.y = lerpf(visual.position.y, target, clampf(delta * 14.0, 0.0, 1.0))


func _animate_attack() -> void:
	var windup := float(config.windup)
	var strike := float(config.strike)
	var recover := float(config.recover)
	var progress := clampf((state_time - windup) / maxf(strike, 0.01), 0.0, 1.0)
	var settle := clampf((state_time - windup - strike) / maxf(recover, 0.01), 0.0, 1.0)
	var bear := kind == "bear"
	var left_leg: Node3D = legs[1]
	var left_knee: Node3D = knees[1]
	var right_leg: Node3D = legs[0]
	var right_knee: Node3D = knees[0]
	body_pivot.rotation.z = 0.0
	body_pivot.rotation.y = 0.0
	if kind == "boar":
		var wind := clampf(state_time / maxf(windup, 0.01), 0.0, 1.0)
		var side := -1.0 if attack_variant == "tusk_left" else 1.0
		var charge := 1.0 if attack_variant == "tusk_charge" else 0.0
		body_pivot.position.y = body_base_y - 0.07 * wind + 0.10 * progress - 0.03 * settle
		body_pivot.rotation.x = 0.16 * wind - 0.34 * progress + 0.18 * settle
		body_pivot.rotation.y = side * (0.15 * wind - 0.36 * progress + 0.21 * settle) * (1.0 - charge)
		head_pivot.rotation.x = -0.23 * wind + 0.56 * progress - 0.33 * settle
		head_pivot.rotation.y = side * (0.25 * wind - 0.50 * progress + 0.25 * settle) * (1.0 - charge)
		for index in legs.size():
			var phase := walk_phase * 2.0 + (0.0 if leg_pairs[index] == 0 else PI)
			legs[index].rotation.x = lerp_angle(legs[index].rotation.x, sin(phase) * 0.52, 0.24)
			knees[index].rotation.x = lerp_angle(knees[index].rotation.x, 0.22, 0.20)
		return
	match attack_variant:
		"pounce":
			# Присед, прыжок и полёт с вытянутыми вперёд лапами.
			var crouch := clampf(state_time / maxf(windup, 0.01), 0.0, 1.0)
			var air := clampf((state_time - windup) / maxf(strike, 0.01), 0.0, 1.0)
			body_pivot.position.y = body_base_y - 0.11 * crouch + 0.10 * air - 0.06 * settle
			body_pivot.rotation.x = 0.30 * crouch - 0.55 * air + 0.25 * settle
			head_pivot.rotation.x = -0.30 * air
			for index in legs.size():
				var front := index < 2
				legs[index].rotation.x = lerp_angle(legs[index].rotation.x,
					(-1.0 if front else 0.55) * air, 0.28)
				knees[index].rotation.x = lerp_angle(knees[index].rotation.x,
					(0.12 if front else 0.95) * air, 0.28)
			return
		"bite":
			body_pivot.rotation.x = 0.12 - progress * 0.38
			head_pivot.rotation.x = 0.55 - progress * 1.30
			head_pivot.rotation.y = 0.0
			return
		"paw_lunge":
			body_pivot.rotation.x = -0.05
			body_pivot.rotation.z = 0.16 - progress * 0.36
			right_leg.rotation.x = -1.05 + progress * 1.55
			right_leg.rotation.z = 0.75 - progress * 1.25
			right_knee.rotation.x = 0.45
			head_pivot.rotation.x = 0.10
			return
	if bear:
		match attack_variant:
			"paw_top":
				body_pivot.rotation.x = -0.55 + progress * 0.85 - settle * 0.30
				left_leg.rotation.x = -2.0 + progress * 2.9
				left_leg.rotation.z = 0.0
				left_knee.rotation.x = 0.9 - progress * 0.8
			"paw_low":
				body_pivot.rotation.x = 0.30 - progress * 0.15
				right_leg.rotation.x = 0.55 - progress * 1.45
				right_leg.rotation.z = 0.0
				right_knee.rotation.x = 0.15 + progress * 0.25
			_:
				# Боковой замах: сначала корпус закручивается и лапа уходит
				# назад-вверх (замах), затем резкий хлёсткий проход по дуге.
				var dir := -1.0 if attack_variant.ends_with("_l") else 1.0
				var swing_leg: Node3D = left_leg if dir < 0.0 else right_leg
				var swing_knee: Node3D = left_knee if dir < 0.0 else right_knee
				var wind := clampf(state_time / maxf(windup, 0.01), 0.0, 1.0)
				var whip := clampf((state_time - windup) / maxf(strike, 0.01), 0.0, 1.0)
				var back := clampf((state_time - windup - strike) / maxf(recover, 0.01), 0.0, 1.0)
				var twist := dir * (0.62 * wind - 1.45 * whip + 0.55 * back)
				body_pivot.rotation.y = twist
				body_pivot.rotation.z = dir * (0.22 * wind - 0.34 * whip + 0.12 * back)
				body_pivot.rotation.x = -0.16 * wind + 0.30 * whip - 0.14 * back
				# Замах: лапа поднимается наружу и назад. Удар: дуга вниз-вперёд.
				swing_leg.rotation.z = dir * (1.55 * wind - 2.75 * whip + 0.55 * back)
				swing_leg.rotation.x = -1.15 * wind + 1.05 * whip - 0.25 * back
				swing_knee.rotation.x = 0.85 * wind - 0.55 * whip + 0.10 * back
				swing_knee.rotation.z = dir * (0.35 * wind - 0.30 * whip)
		head_pivot.rotation.x = 0.10
		return
	match attack_variant:
		"bite_high":
			body_pivot.rotation.x = 0.10 - progress * 0.30
			head_pivot.rotation.x = 0.60 - progress * 1.35
			head_pivot.rotation.y = 0.0
		"bite_low":
			body_pivot.rotation.x = 0.28 - progress * 0.10
			head_pivot.rotation.x = -0.35 + progress * 0.55
			head_pivot.rotation.y = 0.0
		_:
			body_pivot.rotation.x = 0.05
			body_pivot.rotation.y = 0.22 - progress * 0.40
			head_pivot.rotation.y = 0.30 - progress * 0.55
			head_pivot.rotation.x = 0.30 - progress * 0.65
	for index in legs.size():
		var phase := walk_phase * 2.0 + (0.0 if leg_pairs[index] == 0 else PI)
		legs[index].rotation.x = lerp_angle(legs[index].rotation.x, sin(phase) * 0.10, 0.15)
		knees[index].rotation.x = lerp_angle(knees[index].rotation.x, 0.12, 0.15)

func _animate_gait(delta: float) -> void:
	var speed := clampf(actual_speed, 0.0, float(config.run) * 1.6)
	var moving := speed > 0.25
	var brisk := clampf(speed / float(config.run), 0.0, 1.0)
	walk_phase += delta * (2.2 + speed * 1.3) if moving else delta * 0.95
	var stride := (0.62 if kind == "wolf" else 0.44) * (0.6 + brisk * 0.55)
	for index in legs.size():
		var hip := legs[index]
		var knee := knees[index]
		var phase := walk_phase * 2.0 + (0.0 if leg_pairs[index] == 0 else PI)
		var swing := sin(phase) * (stride if moving else 0.04)
		hip.rotation.x = lerp_angle(hip.rotation.x, swing, clampf(delta * 12.0, 0.0, 1.0))
		hip.rotation.z = lerp_angle(hip.rotation.z, 0.0, clampf(delta * 12.0, 0.0, 1.0))
		var lift := maxf(0.0, sin(phase + 1.15))
		var bend := (0.15 + lift * (0.95 if kind == "wolf" else 0.7)) if moving else 0.06
		knee.rotation.x = lerp_angle(knee.rotation.x, bend, clampf(delta * 12.0, 0.0, 1.0))
	head_pivot.rotation.x = lerp_angle(head_pivot.rotation.x, 0.0, clampf(delta * 6.0, 0.0, 1.0))
	head_pivot.rotation.y = lerp_angle(head_pivot.rotation.y, 0.0, clampf(delta * 6.0, 0.0, 1.0))
	body_pivot.rotation.x = lerp_angle(body_pivot.rotation.x, 0.0, clampf(delta * 6.0, 0.0, 1.0))
	body_pivot.rotation.y = lerp_angle(body_pivot.rotation.y,
		sin(walk_phase * 0.5) * (0.05 if moving else 0.015), clampf(delta * 6.0, 0.0, 1.0))
	body_pivot.rotation.z = sin(walk_phase) * (0.045 if moving else 0.012)
	var bob := body_base_y + absf(sin(walk_phase)) * ((0.025 if kind == "wolf" else 0.018) if moving else 0.008)
	body_pivot.position.y = lerpf(body_pivot.position.y, bob, clampf(delta * 9.0, 0.0, 1.0))
	head_pivot.rotation.y = -body_pivot.rotation.y * 0.8 + sin(walk_phase * 0.7) * 0.04
	head_pivot.rotation.x += sin(walk_phase * 2.0 + 0.6) * 0.035
	tail_pivot.rotation.x = sin(walk_phase * 0.9 - 0.5) * (0.10 if moving else 0.03)
	tail_pivot.rotation.y = sin(walk_phase * 0.8) * 0.35


func _apply_flash() -> void:
	# Розовой вспышки больше нет: удар читается раной, кровью и числом урона.
	for index in materials.size():
		if materials[index].albedo_color != base_colors[index]:
			materials[index].albedo_color = base_colors[index]


func _process(delta: float) -> void:
	if not dead:
		displayed_hp = lerpf(displayed_hp, hp, clampf(delta * 9.0, 0.0, 1.0))
		if is_instance_valid(hud_root) and hud_root.visible:
			_draw_health_bar()
	_update_hud()


func snapshot() -> Dictionary:
	return {"kind": kind, "hp": hp, "max_hp": max_hp, "dead": dead, "state": state,
		"wounds": wounds.size(), "position": str(global_position)}
