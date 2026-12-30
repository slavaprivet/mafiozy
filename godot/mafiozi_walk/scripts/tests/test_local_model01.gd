extends SceneTree
## Genuine local API smoke and asynchronous engine-loop evidence, not live NPC acceptance.

var frames := 0
var started := 0
var completed := false


func _initialize() -> void:
	process_frame.connect(func() -> void: frames += 1)
	run.call_deferred()


func run() -> void:
	await create_timer(2.0).timeout # Keep child live during scheduler registration.
	var script = load("res://scripts/npc/local_model01.gd")
	var conversation_script = load("res://scripts/npc/conversation01.gd")
	if script == null or conversation_script == null:
		print("LOCAL_MODEL01 ", JSON.stringify({"passed": false, "error": "load failed"}))
		quit(1)
		return
	var service: Node = script.new()
	root.add_child(service)
	service.finished.connect(finish)
	started = Time.get_ticks_msec()
	var result: Dictionary = service.start([
		{"role": "system", "content": "Ты Мирослав, спокойный лесоруб в средневековой деревне. Отвечай кратко по-русски."},
		{"role": "user", "content": "Привет! Как тебя зовут и что тебе нравится в лесу?"}])
	print("LOCAL_MODEL01_START ", JSON.stringify(result))
	if not result.get("ok", false): quit(1)
	await create_timer(70.0).timeout
	if not completed:
		print("LOCAL_MODEL01 ", JSON.stringify({"passed": false, "error": "watchdog"}))
		quit(1)


func finish(id: int, reply: String, failure: String, stats: Dictionary) -> void:
	completed = true
	var passed := failure.is_empty() and not reply.is_empty()
	print("LOCAL_MODEL01 ", JSON.stringify({"passed": passed, "request_id": id,
		"reply": reply, "failure": failure, "stats": stats,
		"elapsed_ms": Time.get_ticks_msec() - started, "process_frames": frames}))
	quit(0 if passed else 1)
