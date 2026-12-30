extends "D:/MafioziCombat31/living_npc01_20261229/tools/godot/probe_npc_prefill01.gd"
## Measure actual early-send cost, not just the successful warmed path.

func run() -> void:
	await create_timer(2.0).timeout
	if output_path.is_empty() or FileAccess.file_exists(output_path):
		push_error("Provide a new --prefill-out path")
		quit(1)
		return
	started = Time.get_ticks_msec()
	var recorded: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("D:/MafioziCombat31/living_npc01_20261229/docs/ai/LIVING_NPC01_20261229/activity_state01/OBSERVATION.json"))
	var component := RecordedConversation.new()
	component.recorded_state = recorded.turns[0].npc_state_at_submit
	messages = component._messages_for(str(recorded.turns[0].message))
	component.free()
	service = load("res://scripts/npc/local_model01.gd").new()
	root.add_child(service)
	for delay: float in [-1.0, 0.1, 0.8, 2.0, 4.0, 8.0, -1.0]:
		var reset := await buffered([{"role": "user", "content": "Count one."}], false)
		var preparation: Dictionary = {}
		if delay >= 0.0:
			preparation = service.prepare([messages[0], {"role": "user", "content": "Привет."}])
			await create_timer(delay).timeout
		var was_preparing := bool(service._preparing)
		var accepted: Dictionary = service.start(messages)
		var result: Array = []
		if accepted.get("ok", false): result = await service.finished
		var ok: bool = bool(reset.ok) and result.size() == 4 and str(result[2]).is_empty()
		rows.append({"delay_after_prepare_seconds": delay, "preparation": preparation,
			"preparing_at_real_send": was_preparing, "reset": reset, "accepted": accepted,
			"reply": str(result[1]) if result.size() == 4 else "",
			"failure": str(result[2]) if result.size() == 4 else "request not accepted",
			"stats": result[3] if result.size() == 4 else {}})
		checks.append({"case": "genuine_transport_%d" % rows.size(), "passed": ok})
		print("NPC_PREPARE_PRIORITY01 ", JSON.stringify(rows[-1]))
		write_report("in_progress")
		if not ok:
			quit(1)
			return
	write_report("completed_manual_review_required")
	quit(0)

func write_report(status: String) -> void:
	var file := FileAccess.open(output_path, FileAccess.WRITE)
	file.store_string(JSON.stringify({"scope": "Actual production prepare/start SSE early-send timing after controlled unrelated noncached slot displacement. Negative delay is no-preparation control. Reset costs excluded. No server restart or graphical scene. Measures whether cancelling preparation actually protects latency; transport PASS alone does not accept performance.",
		"status": status, "elapsed_ms": Time.get_ticks_msec() - started,
		"service_sha256": FileAccess.get_sha256("res://scripts/npc/local_model01.gd"),
		"runtime_record": JSON.parse_string(FileAccess.get_file_as_string("D:/KnightLocalAI/SERVER.json")),
		"checks": checks, "rows": rows}, "  "))
