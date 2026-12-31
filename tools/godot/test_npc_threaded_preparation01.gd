extends SceneTree
## HTTP/UTF8/failure fixture on18086, explicitly NOT a language model/NPC.
var service: Node
var records: Array = []
var checks: Array = []
var output := ""
var source_hash := ""
var blocked_start_unix_ms := 0
var blocked_end_unix_ms := 0

func _initialize() -> void:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--thread-protocol-out="): output = argument.trim_prefix("--thread-protocol-out=")
	run.call_deferred()

func run() -> void:
	await create_timer(2.0).timeout
	if output.is_empty() or FileAccess.file_exists(output):
		push_error("New protocol output path required")
		quit(1)
		return
	var source := FileAccess.get_file_as_string("res://scripts/npc/local_model01.gd")
	source_hash = FileAccess.get_sha256("res://scripts/npc/local_model01.gd")
	if source.count("8086") != 2:
		push_error("Expected exactly two endpoint literals for controlled port substitution")
		quit(1)
		return
	var script := GDScript.new()
	script.source_code = source.replace("8086", "18086")
	if script.reload() != OK:
		quit(1)
		return
	service = script.new()
	root.add_child(service)
	service.finished.connect(func(id: int, reply: String, failure: String, stats: Dictionary) -> void:
		records.append({"id": id, "reply": reply, "failure": failure, "stats": stats.duplicate(true)}))
	var cases: Array = []
	for prep: bool in [false, true]:
		for mode: String in ["badjson", "nochoices", "wrongtype", "empty", "oversize", "status503", "slow", "cancel"]:
			cases.append({"prep": prep, "mode": mode})
	cases.append({"prep": true, "mode": "cancel_now"})
	cases.append({"prep": true, "mode": "buffered_utf8"})
	cases.append({"prep": false, "mode": "stream_utf8"})
	for item: Dictionary in cases:
		var retire_deadline := Time.get_ticks_msec() + 1000
		while service._preparation_thread != null and Time.get_ticks_msec() < retire_deadline: await process_frame
		service.timeout_seconds = 1.0 if item.mode == "slow" else 3.0
		var count := records.size()
		var messages := [{"role": "user", "content": "cancel" if item.mode == "cancel_now" else item.mode}]
		var sent: Dictionary = service.prepare(messages) if item.prep else service.start(messages)
		var busy: Dictionary = service.prepare(messages)
		var threaded: bool = bool(item.prep) and service._preparation_thread != null and service._preparation_thread.is_started()
		var cancel_ms := 0.0
		if item.mode in ["cancel", "cancel_now"]:
			if item.mode == "cancel": await create_timer(0.1).timeout
			var at := Time.get_ticks_usec()
			service.cancel(int(sent.get("request_id", 0)))
			cancel_ms = float(Time.get_ticks_usec() - at) / 1000.0
		if item.mode == "buffered_utf8":
			blocked_start_unix_ms = int(Time.get_unix_time_from_system() * 1000.0)
			OS.delay_msec(1500) # Deliberate fixture-only scene-construction gap.
			blocked_end_unix_ms = int(Time.get_unix_time_from_system() * 1000.0)
		var deadline := Time.get_ticks_msec() + 6000
		while records.size() == count and Time.get_ticks_msec() < deadline: await process_frame
		var row: Dictionary = records[-1] if records.size() > count else {}
		var ok: bool = bool(sent.get("ok", false)) and not bool(busy.get("ok", true)) \
			and int(row.get("id", -1)) == int(sent.get("request_id", 0)) and not service.busy()
		if item.mode in ["buffered_utf8", "stream_utf8"]:
			ok = ok and str(row.get("failure", "")).is_empty() and str(row.get("reply", "")) == "Проверка UTF-8"
		else:
			var needle := "некорректный"
			if item.mode == "empty": needle = "пуст"
			if item.mode == "oversize": needle = "размер"
			if item.mode == "status503": needle = "HTTP 503"
			if item.mode == "slow": needle = "вовремя"
			if item.mode in ["cancel", "cancel_now"]: needle = "отменён"
			ok = ok and str(row.get("failure", "")).contains(needle) and str(row.get("reply", "")).is_empty()
		if item.prep: ok = ok and threaded
		if item.mode in ["cancel", "cancel_now"]: ok = ok and cancel_ms < 200.0
		if item.mode == "buffered_utf8": ok = ok and int(row.get("stats", {}).get("elapsed_ms", 0)) >= 1500
		checks.append({"case": item, "passed": ok, "cancel_ms": cancel_ms, "result": row})
		write_report("in_progress")
	# Real player-style request preempts a slow threaded preparation.
	service.timeout_seconds = 3.0
	var before := records.size()
	var pending: Dictionary = service.prepare([{"role": "user", "content": "cancel"}])
	await create_timer(0.1).timeout
	var at := Time.get_ticks_usec()
	var actual: Dictionary = service.start([{"role": "user", "content": "stream_utf8"}])
	var start_ms := float(Time.get_ticks_usec() - at) / 1000.0
	var deadline := Time.get_ticks_msec() + 5000
	while records.size() < before + 2 and Time.get_ticks_msec() < deadline: await process_frame
	var priority_ok: bool = records.size() == before + 2 and start_ms < 200.0 \
		and records[before].id == pending.get("request_id") and records[before + 1].id == actual.get("request_id") \
		and records[before + 1].failure.is_empty() and records[before + 1].reply == "Проверка UTF-8"
	checks.append({"case": "real_start_preempts_threaded_preparation", "passed": priority_ok, "start_call_ms": start_ms})
	var completed_count := records.size()
	await create_timer(8.2).timeout
	checks.append({"case": "late_cancelled_response_cannot_finish_new_request", "passed": records.size() == completed_count and not service.busy()})
	var dying: Node = script.new()
	root.add_child(dying)
	dying.prepare([{"role": "user", "content": "cancel"}])
	await create_timer(0.1).timeout
	at = Time.get_ticks_usec()
	dying.free()
	var exit_ms := float(Time.get_ticks_usec() - at) / 1000.0
	checks.append({"case": "exit_during_preparation_is_bounded", "passed": exit_ms < 200.0, "exit_ms": exit_ms})
	write_report("completed")
	quit(0 if checks.size() == 22 and checks.all(func(row: Dictionary) -> bool: return bool(row.passed)) else 1)

func write_report(status: String) -> void:
	var file := FileAccess.open(output, FileAccess.WRITE)
	file.store_string(JSON.stringify({"scope": "Controlled HTTP faults/UTF8 on18086; actual product source with only two port literals replaced in-memory. NOT model/NPC inference.1.5s main-thread blocking is fixture-only. Server request timestamps independently prove worker I/O during that interval.",
		"status": status, "production_source_sha256": source_hash,
		"blocked_start_unix_ms": blocked_start_unix_ms, "blocked_end_unix_ms": blocked_end_unix_ms, "checks": checks}, "  "))
