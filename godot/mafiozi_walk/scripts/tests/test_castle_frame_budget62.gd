extends SceneTree
## Short bounded live scene sample; quit even if a frame spiral develops.

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	DisplayServer.window_set_size(Vector2i(1280, 720))
	change_scene_to_packed(load("res://scenes/castle.tscn") as PackedScene)
	var started := Time.get_ticks_msec()
	var window_started := started
	var process_sum := 0.0
	var physics_sum := 0.0
	var frames := 0
	for i in 300:
		await process_frame
		frames += 1
		process_sum += Performance.get_monitor(Performance.TIME_PROCESS)
		physics_sum += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)
		if frames % 60 == 0:
			var elapsed := Time.get_ticks_msec() - window_started
			print("CASTLE_FRAME62 ", JSON.stringify({"frame": frames,
				"ms": float(elapsed) / 60.0,
				"process_ms": process_sum * 1000.0 / 60.0,
				"physics_ms": physics_sum * 1000.0 / 60.0,
				"draws": int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
				"bandits": get_nodes_in_group("bandit60").size(),
				"squad": get_nodes_in_group("player_squad_archer60").size()}))
			window_started = Time.get_ticks_msec()
			process_sum = 0.0
			physics_sum = 0.0
		if Time.get_ticks_msec() - started > 90000: break
	quit()
