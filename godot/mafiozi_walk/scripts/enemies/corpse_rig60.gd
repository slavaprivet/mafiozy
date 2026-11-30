extends RigidBody3D
## A dead fighter keeps the original skinned model while the body falls and settles.

var _age := 0.0
var _ground_y := 0.0

func install(visual: Node3D, at: Vector3, impulse: Vector3) -> void:
	name = "PhysicalCorpse"
	global_position = at + Vector3.UP * 0.88
	_ground_y = at.y
	mass = 65.0
	linear_damp = 1.4
	angular_damp = 1.8
	collision_layer = 1
	collision_mask = 1
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.30
	capsule.height = 1.65
	shape.shape = capsule
	add_child(shape)
	visual.reparent(self, true)
	apply_central_impulse(impulse.limit_length(85.0) + Vector3.UP * 12.0)
	apply_torque_impulse(Vector3.RIGHT * 24.0 + Vector3.FORWARD * 9.0)

func _physics_process(delta: float) -> void:
	_age += delta
	if global_position.y < _ground_y + 0.32:
		# Some streamed field tiles have a visible surface before their collider is ready.
		global_position.y = _ground_y + 0.32
		rotation.x = -1.42
		linear_velocity = Vector3.ZERO
		angular_velocity = Vector3.ZERO
		freeze = true
		set_physics_process(false)
		return
	if _age >= 4.0 and not freeze:
		freeze = true
		set_physics_process(false)
