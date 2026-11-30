extends Node3D
## The villagers share the player's rig and canonical gait, with medieval role clothing.

const HERO = preload("res://assets/hero.glb")
const Locomotion = preload("res://scripts/preview_locomotion.gd")

var role := "woodcutter"
var skeleton: Skeleton3D
var motion: Node3D
var locomotion: RefCounted
var cargo_visual: MeshInstance3D
var _right_arm := -1
var _right_forearm := -1
var _left_arm := -1
var _left_forearm := -1
var _chest_bone := -1
var _work_phase := 0.0
var _closed_face: Node3D


func build(role_id: String) -> bool:
	role = role_id
	name = "MedievalVillagerVisual"
	rotation.y = PI # The imported hero faces +Z, while the villager faces -Z.
	motion = Node3D.new()
	motion.name = "LocomotionOffset"
	add_child(motion)
	var normalized := Node3D.new()
	normalized.name = "UniformModelScale"
	motion.add_child(normalized)
	var hero: Node3D = HERO.instantiate() as Node3D
	if hero == null: return false
	normalized.add_child(hero)
	var bounds := AABB()
	var found := false
	var meshes: Array[Node] = hero.find_children("*", "MeshInstance3D", true, false)
	for child: Node in meshes:
		var part := child as MeshInstance3D
		if part.mesh == null: continue
		var transformed := (normalized.global_transform.affine_inverse() * part.global_transform) * part.get_aabb()
		bounds = bounds.merge(transformed) if found else transformed
		found = true
	if not found or bounds.size.y < 0.01: return false
	var scale_factor := 1.86 / bounds.size.y
	normalized.scale = Vector3.ONE * scale_factor
	normalized.position = Vector3(-bounds.get_center().x, -bounds.position.y, -bounds.get_center().z) * scale_factor
	for child: Node in meshes:
		var part := child as MeshInstance3D
		if "headwear" in str(part.name):
			part.visible = false # Hide the hero's modern bowler hat.
			continue
		var original := part.get_active_material(0) as BaseMaterial3D
		if original == null: continue
		var material := original.duplicate() as BaseMaterial3D
		match original.resource_name:
			"FABRIC":
				material.vertex_color_use_as_albedo = false
				material.albedo_color = Color("69573d") if role == "woodcutter" else Color("656578") if role == "miner" else Color("26221f") if role == "bandit" else Color("394e5a")
			"TRIM":
				material.vertex_color_use_as_albedo = false
				material.albedo_color = Color("4a3a2a") if role == "bandit" else (Color("8a6540") if role != "warrior" else Color("a4a9aa"))
			"HAIR", "SKIN":
				material.vertex_color_use_as_albedo = true
				material.vertex_color_is_srgb = false
				if original.resource_name == "SKIN":
					material.albedo_color = Color("fff1e1") if role == "woodcutter" else Color("ead4c4") if role == "miner" else Color("c8a888") if role == "bandit" else Color("d5b49d")
				else:
					material.albedo_color = Color("493b30") if role == "woodcutter" else Color("383234") if role == "miner" else Color("1e1a18") if role == "bandit" else Color("292b32")
		part.set_surface_override_material(0, material)
	for node: Node in hero.find_children("*", "AnimationPlayer", true, false):
		(node as AnimationPlayer).stop()
	var rigs := hero.find_children("*", "Skeleton3D", true, false)
	if rigs.size() != 1: return false
	skeleton = rigs[0] as Skeleton3D
	locomotion = Locomotion.new()
	if not locomotion.bind(hero, motion): return false
	_right_arm = skeleton.find_bone("upperarm_r")
	_right_forearm = skeleton.find_bone("forearm_r")
	_left_arm = skeleton.find_bone("upperarm_l")
	_left_forearm = skeleton.find_bone("forearm_l")
	_chest_bone = skeleton.find_bone("chest")
	_add_medieval_clothes()
	_add_face_details()
	_add_hand_tool()
	_add_cargo(normalized)
	return true


func _mat(color: String, metallic := 0.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(color)
	material.roughness = 0.88 if metallic == 0.0 else 0.48
	material.metallic = metallic
	return material


func _box(parent: Node3D, label: String, size: Vector3, at: Vector3,
		material: Material) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = label
	var mesh := BoxMesh.new()
	mesh.size = size
	part.mesh = mesh
	part.material_override = material
	part.position = at
	parent.add_child(part)
	return part


func _cylinder(parent: Node3D, label: String, top: float, bottom: float,
		height: float, at: Vector3, material: Material) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = label
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = height
	part.mesh = mesh
	part.material_override = material
	part.position = at
	parent.add_child(part)
	return part


func _attachment(bone: String) -> BoneAttachment3D:
	var attach := BoneAttachment3D.new()
	attach.name = bone.capitalize() + "Equipment"
	attach.bone_name = bone
	skeleton.add_child(attach)
	return attach


func _add_medieval_clothes() -> void:
	# Separate silhouettes keep the same player proportions while distinguishing jobs.
	var leather := _mat("3f2b22")
	var brass := _mat("b69356", 0.55)
	var cloth := _mat("766041") if role == "woodcutter" else _mat("586476") if role == "miner" else _mat("2b2723") if role == "bandit" else _mat("344655")
	var chest_attach := _attachment("chest")
	var chest := Node3D.new()
	chest.name = "TailoredChestOffset"
	chest.position.y = 0.5
	chest_attach.add_child(chest)
	_cylinder(chest, "LongWoolTunic", 0.64, 0.77, 1.48, Vector3(0, -0.29, 0), cloth)
	_cylinder(chest, "LeatherBelt", 0.79, 0.79, 0.13, Vector3(0, -0.83, 0), leather)
	_box(chest, "BeltBuckle", Vector3(0.22, 0.18, 0.06), Vector3(0, -0.82, 0.79), brass)
	for side in [-1.0, 1.0]:
		_box(chest, "SideSeam", Vector3(0.06, 0.62, 0.04), Vector3(side * 0.60, 0.02, -0.15), leather)
	if role == "warrior":
		var iron := _mat("74838a", 0.72)
		_box(chest, "Breastplate", Vector3(1.35, 1.10, 0.38), Vector3(0, 0.03, 0.51), iron)
		for side in [-1.0, 1.0]:
			_box(chest, "ShoulderPlate", Vector3(0.49, 0.27, 0.72), Vector3(side * 0.75, 0.55, 0.05), iron)
			_box(chest, "ChestRivet", Vector3(0.11, 0.11, 0.05), Vector3(side * 0.52, 0.35, 0.73), brass)
	else:
		var apron := _mat("45352b") if role == "woodcutter" else _mat("77726b")
		_box(chest, "WorkApron", Vector3(0.86, 1.18, 0.08), Vector3(0, -0.31, 0.76), apron)
		for side in [-1.0, 1.0]:
			_box(chest, "ApronStrap", Vector3(0.10, 0.40, 0.07), Vector3(side * 0.38, 0.17, 0.71), leather)
	var head_attach := _attachment("head")
	var head := Node3D.new()
	head.name = "HeadwearFit"
	head.position.y = 0.6
	head_attach.add_child(head)
	if role == "warrior":
		var helmet := _mat("727f86", 0.72)
		_cylinder(head, "IronHelmet", 0.46, 0.72, 0.54, Vector3(0, 0.52, 0), helmet)
		_cylinder(head, "HelmetBrim", 0.77, 0.77, 0.10, Vector3(0, 0.29, 0), helmet)
		_box(head, "NoseGuard", Vector3(0.12, 0.49, 0.12), Vector3(0, 0.03, 0.68), helmet)
	elif role == "bandit":
		# Капюшон разбойника: глубокий колпак и низкие поля, лица почти не видно.
		var hood := _mat("241f1c")
		_cylinder(head, "BanditHood", 0.18, 0.88, 0.98, Vector3(0, 0.40, -0.04), hood)
		_cylinder(head, "BanditHoodRim", 0.86, 0.90, 0.12, Vector3(0, 0.18, 0.03), hood)
		_box(head, "HoodShadow", Vector3(0.62, 0.34, 0.10), Vector3(0, 0.20, 0.34), _mat("141110"))
	elif role == "miner":
		var hood := _mat("57525a")
		_cylinder(head, "StonecutterHood", 0.28, 0.74, 0.63, Vector3(0, 0.58, -0.06), hood)
		_cylinder(head, "HoodRim", 0.76, 0.76, 0.08, Vector3(0, 0.29, 0), leather)
	else:
		var cap := _mat("74603d")
		_cylinder(head, "WoodcutterCap", 0.34, 0.69, 0.50, Vector3(0, 0.54, 0), cap)
		_cylinder(head, "CapBrim", 0.71, 0.71, 0.08, Vector3(0, 0.31, 0), leather)
	# A small shoulder pack follows the body's motion, rather than floating in space.
	if role != "warrior" and role != "bandit":
		_box(chest, "CanvasSatchel", Vector3(0.56, 0.55, 0.33), Vector3(-0.73, -0.63, -0.34), leather)
		_box(chest, "SatchelStrap", Vector3(0.09, 1.35, 0.07), Vector3(-0.13, 0.06, -0.59), brass)
	# Footwear remains part of the skinned player model and follows the gait.


func _add_hand_tool() -> void:
	# Разбойники носят своё оружие (лук или меч), встроенный инструмент им не нужен.
	if role == "bandit" or role == "squad": return
	var hand := _attachment("hand_r")
	var grip := Node3D.new()
	grip.name = "HeldTool"
	grip.position = Vector3.ZERO
	grip.rotation.z = PI # Hand bone local -Y points upward in this imported rig.
	hand.add_child(grip)
	var wood := _mat("6a4327")
	var iron := _mat("8b969a", 0.72)
	if role == "warrior":
		_cylinder(grip, "SwordGrip", 0.055, 0.055, 0.47, Vector3(0, -0.22, 0), wood)
		_box(grip, "SwordGuard", Vector3(0.49, 0.09, 0.12), Vector3(0, -0.51, 0), iron)
		var blade := _box(grip, "SwordBlade", Vector3(0.15, 1.55, 0.055), Vector3(0, -1.31, 0), iron)
		blade.rotation.z = 0.04
	else:
		_cylinder(grip, "ToolHandle", 0.055, 0.065, 1.45, Vector3(0, -0.77, 0), wood)
		if role == "woodcutter":
			var axe := _box(grip, "ForgedAxeHead", Vector3(0.56, 0.31, 0.14), Vector3(0.20, -1.40, 0), iron)
			axe.rotation.z = -0.14
		else:
			_box(grip, "StoneMasonHammer", Vector3(0.72, 0.28, 0.28), Vector3(0, -1.40, 0), iron)


func _add_face_details() -> void:
	# The source hero already has an expressive face; these bone-owned pieces give
	# each occupation a distinct, stable identity without a static replacement head.
	var head := _attachment("head")
	var face := Node3D.new()
	face.name = "FaceVariant"
	face.position.y = 0.6
	head.add_child(face)
	_closed_face = Node3D.new()
	_closed_face.name = "ClosedEyes"
	_closed_face.visible = false
	face.add_child(_closed_face)
	var eyelid := _mat("412f27")
	for side in [-1.0, 1.0]:
		var lid := _box(_closed_face, "Eyelid", Vector3(0.19, 0.045, 0.055),
			Vector3(side * 0.17, -0.13, 0.62), eyelid)
		lid.rotation.z = side * 0.07
	var hair := _mat("493b30") if role == "woodcutter" else _mat("5b493d") if role == "miner" else _mat("292b32")
	if role == "woodcutter":
		for side in [-1.0, 1.0]:
			var moustache := _box(face, "WoodcutterMoustache", Vector3(0.19, 0.065, 0.10),
				Vector3(side * 0.12, -0.34, 0.59), hair)
			moustache.rotation.z = side * 0.40
	elif role == "miner":
		_cylinder(face, "StonecutterBeard", 0.20, 0.12, 0.20,
			Vector3(0, -0.65, 0.35), hair)
		for side in [-1.0, 1.0]:
			_box(face, "StonecutterMoustache", Vector3(0.19, 0.065, 0.10),
				Vector3(side * 0.12, -0.34, 0.59), hair)
	else:
		_box(face, "WarriorCheekScar", Vector3(0.035, 0.25, 0.025),
			Vector3(0.34, -0.10, 0.42), _mat("8b675a"))


func close_eyes() -> void:
	if is_instance_valid(_closed_face): _closed_face.visible = true


func _add_cargo(_normalized: Node3D) -> void:
	var shoulder := _attachment("chest")
	cargo_visual = MeshInstance3D.new()
	cargo_visual.name = "CarriedResources"
	cargo_visual.mesh = SphereMesh.new() if role == "miner" else CylinderMesh.new()
	if role == "miner":
		(cargo_visual.mesh as SphereMesh).radius = 0.53
		(cargo_visual.mesh as SphereMesh).height = 0.88
	else:
		(cargo_visual.mesh as CylinderMesh).top_radius = 0.21
		(cargo_visual.mesh as CylinderMesh).bottom_radius = 0.23
		(cargo_visual.mesh as CylinderMesh).height = 1.30
		cargo_visual.rotation.z = PI * 0.5
	cargo_visual.material_override = _mat("777773") if role == "miner" else _mat("80512e")
	cargo_visual.position = Vector3(-0.66, 0.67, 0.30) if role == "miner" else Vector3(-0.90, 0.83, 0.18)
	if role == "woodcutter":
		for offset in [Vector3(0, 0.33, 0.11), Vector3(0, -0.12, 0.32)]:
			var log := MeshInstance3D.new()
			log.name = "ShoulderLog"
			log.mesh = cargo_visual.mesh
			log.material_override = cargo_visual.material_override
			log.position = offset
			cargo_visual.add_child(log)
	cargo_visual.visible = false
	shoulder.add_child(cargo_visual)


func update_pose(delta: float, horizontal_velocity: Vector3, state: String,
		work_phase: float, attack_cooldown: float) -> void:
	if locomotion == null or not is_instance_valid(skeleton): return
	var sample: Dictionary = locomotion.sample(delta, horizontal_velocity, true)
	if not bool(sample.get("valid", false)): return
	var poses: Array[Transform3D] = sample["poses"]
	if state == "chop":
		_work_phase = work_phase
		var strike := 0.5 - 0.5 * cos(_work_phase)
		_pose_arm(poses, _right_arm, -2.40 + strike * 2.15)
		_pose_arm(poses, _right_forearm, -0.55 + strike * 0.40)
		_pose_arm(poses, _left_arm, -0.55 - strike * 0.25)
		_pose_arm(poses, _left_forearm, -0.55)
		_pose_arm(poses, _chest_bone, -0.10 + strike * 0.22)
	elif state == "carry" and cargo_visual.visible:
		_pose_arm(poses, _left_arm, -1.15)
		_pose_arm(poses, _left_forearm, -0.80)
	elif state == "fight" and attack_cooldown > 0.25:
		var progress := clampf((1.1 - attack_cooldown) / 0.85, 0.0, 1.0)
		var strike := 0.5 - 0.5 * cos(progress * TAU)
		_pose_arm(poses, _right_arm, -1.65 + strike * 1.45)
		_pose_arm(poses, _right_forearm, -0.35 - strike * 0.30)
		_pose_arm(poses, _left_arm, -0.35)
		_pose_arm(poses, _chest_bone, -0.06 + strike * 0.15)
	for bone in range(poses.size()): skeleton.set_bone_pose(bone, poses[bone])
	motion.position = sample["visual_offset"]


func _pose_arm(poses: Array[Transform3D], index: int, angle: float) -> void:
	if index < 0: return
	var original := poses[index]
	poses[index] = Transform3D(original.basis * Basis(Vector3.RIGHT, angle), original.origin)
