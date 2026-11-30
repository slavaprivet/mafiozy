extends RefCounted
## Low-poly wild boar assembled from a small number of reusable primitive meshes.
## Faces -Z, matching the wolf and bear actor; hip and jaw pivots are animatable.

static func _mat(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.96
	return material

static func _sphere(parent: Node3D, name: String, at: Vector3, size: Vector3,
		material: Material, segments: int = 10) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = 0.5
	mesh.height = 1.0
	mesh.radial_segments = segments
	mesh.rings = 5
	var part := MeshInstance3D.new()
	part.name = name
	part.mesh = mesh
	part.material_override = material
	part.position = at
	part.scale = size
	parent.add_child(part)
	return part

static func _cone(parent: Node3D, name: String, at: Vector3, height: float,
		bottom_radius: float, material: Material, rotation := Vector3.ZERO) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.0
	mesh.bottom_radius = bottom_radius
	mesh.height = height
	mesh.radial_segments = 6
	var part := MeshInstance3D.new()
	part.name = name
	part.mesh = mesh
	part.material_override = material
	part.position = at
	part.rotation = rotation
	parent.add_child(part)
	return part

static func build(parent: Node3D) -> Dictionary:
	var coat := _mat(Color("503a2e"))
	var flank := _mat(Color("654b37"))
	var shadow := _mat(Color("352b28"))
	var muzzle := _mat(Color("80665a"))
	var nose := _mat(Color("a28277"))
	var bristle := _mat(Color("766049"))
	var ivory := _mat(Color("dfd1ac"))
	var eye := _mat(Color("171716"))
	var materials: Array[StandardMaterial3D] = [coat, flank, shadow, muzzle, nose, bristle]
	var colors: Array[Color] = []
	for material in materials: colors.append(material.albedo_color)

	var body := Node3D.new()
	body.name = "BoarBody"
	body.position.y = 0.67
	parent.add_child(body)
	_sphere(body, "BarrelBody", Vector3(0, 0, 0.04), Vector3(0.86, 0.70, 1.66), coat, 12)
	_sphere(body, "HeavyShoulders", Vector3(0, 0.17, -0.37), Vector3(0.93, 0.98, 0.95), flank, 12)
	_sphere(body, "RoundedRump", Vector3(0, -0.04, 0.57), Vector3(0.81, 0.69, 0.80), coat)
	_sphere(body, "Underbelly", Vector3(0, -0.25, 0.02), Vector3(0.65, 0.32, 1.28), shadow)
	# Short irregular bristle ridge follows the shoulder hump instead of forming a crest.
	for row in 2:
		for index in 13:
			var z := -0.69 + float(index) * 0.112
			var height := 0.11 + 0.11 * (1.0 - absf(z + 0.27))
			var x := (-0.085 if row == 0 else 0.085) + sin(float(index * 7 + row)) * 0.018
			var y := 0.47 if z < 0.04 else 0.39
			_cone(body, "Bristle_%d_%d" % [row, index], Vector3(x, y, z), height,
				0.018, bristle, Vector3(-0.22, 0, 0.10 if row == 0 else -0.10))

	var head := Node3D.new()
	head.name = "BoarHead"
	head.position = Vector3(0, 0.17, -0.77)
	body.add_child(head)
	_sphere(head, "BroadCheeks", Vector3(0, -0.04, -0.08), Vector3(0.65, 0.55, 0.67), flank)
	_sphere(head, "LongSnout", Vector3(0, -0.17, -0.43), Vector3(0.38, 0.31, 0.66), muzzle)
	_sphere(head, "NoseDisc", Vector3(0, -0.17, -0.77), Vector3(0.39, 0.30, 0.12), nose, 12)
	for side in [-1.0, 1.0]:
		_sphere(head, "Nostril_%s" % side, Vector3(side * 0.115, -0.13, -0.834),
			Vector3(0.055, 0.075, 0.018), shadow, 7)
		_sphere(head, "Eye_%s" % side, Vector3(side * 0.276, 0.115, -0.19),
			Vector3(0.055, 0.052, 0.038), eye, 7)
		var ear := _cone(head, "Ear_%s" % side, Vector3(side * 0.28, 0.32, 0.04),
			0.23, 0.105, coat, Vector3(0.42, 0, side * -0.52))
		ear.scale.z = 0.62
		# Curved ivory is two short tapered sections, rising beside the muzzle.
		_cone(head, "TuskBase_%s" % side, Vector3(side * 0.215, -0.265, -0.57),
			0.14, 0.043, ivory, Vector3(-0.25, 0, side * -0.45))
		_cone(head, "TuskTip_%s" % side, Vector3(side * 0.255, -0.18, -0.59),
			0.12, 0.029, ivory, Vector3(-0.22, 0, side * -0.50))
	var jaw := Node3D.new()
	jaw.name = "BoarJaw"
	jaw.position = Vector3(0, -0.27, -0.31)
	head.add_child(jaw)
	_sphere(jaw, "LowerLip", Vector3(0, -0.025, -0.20), Vector3(0.33, 0.12, 0.43), shadow)

	var legs: Array[Node3D] = []
	var knees: Array[Node3D] = []
	var pairs: Array[int] = []
	for index in 4:
		var side := -1.0 if index % 2 == 0 else 1.0
		var front := index < 2
		var hip := Node3D.new()
		hip.name = "BoarHip_%d" % index
		hip.position = Vector3(side * 0.30, -0.23, -0.48 if front else 0.55)
		body.add_child(hip)
		_sphere(hip, "UpperLeg", Vector3(0, -0.15, 0), Vector3(0.20, 0.39, 0.24), coat)
		var knee := Node3D.new()
		knee.name = "BoarKnee_%d" % index
		knee.position.y = -0.30
		hip.add_child(knee)
		_sphere(knee, "Shin", Vector3(0, -0.10, 0), Vector3(0.14, 0.27, 0.17), shadow, 8)
		for cleft in [-1.0, 1.0]:
			_sphere(knee, "ClovenHoof", Vector3(cleft * 0.055, -0.25, -0.035),
				Vector3(0.11, 0.085, 0.20), shadow, 7)
		legs.append(hip)
		knees.append(knee)
		pairs.append(0 if index in [0, 3] else 1)
	var tail := Node3D.new()
	tail.name = "BoarTail"
	tail.position = Vector3(0, 0.02, 0.84)
	body.add_child(tail)
	_sphere(tail, "TailStem", Vector3(0, -0.02, 0.13), Vector3(0.10, 0.09, 0.30), coat, 8)
	_sphere(tail, "TailTassel", Vector3(0, -0.055, 0.29), Vector3(0.12, 0.11, 0.14), shadow, 7)
	return {"body":body, "head":head, "jaw":jaw, "tail":tail,
		"legs":legs, "knees":knees, "pairs":pairs, "materials":materials, "colors":colors,
		"body_base_y":0.67, "leg_reach":0.50, "body_length":1.66, "body_radius":0.43}
