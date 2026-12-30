extends "res://scripts/tests/test_archer_ballistic61.gd"
## Run the existing production regression after scheduler registration.


func _initialize() -> void:
	delayed.call_deferred()


func delayed() -> void:
	await create_timer(2.0).timeout
	await run()
