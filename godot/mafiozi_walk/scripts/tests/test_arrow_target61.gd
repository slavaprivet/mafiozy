extends StaticBody3D

var hits := 0
var health := 100.0

func _ready() -> void:
	collision_layer = 1
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.height = 1.8
	capsule.radius = 0.42
	shape.shape = capsule
	add_child(shape)

func take_hit(_at: Vector3, damage: float, _weapon: String = "arrow", _speed: float = 0.0) -> Dictionary:
	hits += 1
	health -= damage
	return {"ok": true, "damage": damage}
