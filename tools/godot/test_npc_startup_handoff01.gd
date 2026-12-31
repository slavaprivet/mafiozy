extends SceneTree
## Protocol-only fixture on18086. No generated NPC replies or world acceptance.
var checks: Array = []
var output := ""
var service: Node
var records: Array = []

func _initialize() -> void:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--handoff-out="): output = argument.trim_prefix("--handoff-out=")
	run.call_deferred()

func check_case(label: String, passed: bool) -> void:
	checks.append({"case": label, "passed": passed})

func settle() -> void:
	var deadline := Time.get_ticks_msec() + 5000
	while (service.busy() or service._preparation_thread != null) and Time.get_ticks_msec() < deadline:
		await process_frame

func run() -> void:
	if output.is_empty() or FileAccess.file_exists(output):
		quit(1)
		return
	var source := FileAccess.get_file_as_string("res://scripts/npc/local_model01.gd")
	if source.count("8086") != 2:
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
		records.append({"id": id, "reply": reply, "failure": failure, "stats": stats}))
	var messages := [{"role": "user", "content": "buffered_utf8"}]
	var wrong := [{"role": "user", "content": "different_context"}]
	var submitted: Dictionary = service.prepare_startup(messages)
	var serial: int = service._serial
	check_case("startup_submitted", bool(submitted.get("ok", false)))
	check_case("duplicate_startup_rejected", not service.prepare_startup(messages).get("ok", true) and service._serial == serial)
	check_case("mismatch_not_claimed", service.claim_startup_preparation(wrong).is_empty())
	var pending: Dictionary = service.claim_startup_preparation(messages)
	check_case("pending_claim_same_id", pending.get("request_id", 0) == submitted.get("request_id", -1) and not pending.get("finished", true))
	check_case("pending_claim_only_once", service.claim_startup_preparation(messages).is_empty())
	await settle()
	check_case("claimed_job_completes_once", records.size() == 1 and records[0].failure.is_empty() and service._serial == serial)
	submitted = service.prepare_startup(messages)
	await settle()
	check_case("completed_mismatch_not_claimed", service.claim_startup_preparation(wrong).is_empty())
	var completed: Dictionary = service.claim_startup_preparation(messages)
	check_case("completed_claim_has_actual_stats", completed.get("finished", false) and completed.get("failure", "missing").is_empty() and completed.get("stats", {}).get("http_code", 0) == 200)
	check_case("completed_claim_only_once", service.claim_startup_preparation(messages).is_empty())
	service.prepare_startup([{"role": "user", "content": "status503"}])
	await settle()
	var failed: Dictionary = service.claim_startup_preparation([{"role": "user", "content": "status503"}])
	check_case("failed_startup_claim_keeps_failure", failed.get("finished", false) and str(failed.get("failure", "")).contains("HTTP 503"))
	service.prepare_startup([{"role": "user", "content": "cancel"}])
	await create_timer(0.1).timeout
	var at := Time.get_ticks_usec()
	var foreground: Dictionary = service.start([{"role": "user", "content": "stream_utf8"}])
	var start_ms := float(Time.get_ticks_usec() - at) / 1000.0
	check_case("foreground_invalidates_unclaimed_startup_without_wait", foreground.get("ok", false) and start_ms < 200.0 and service.claim_startup_preparation([{"role": "user", "content": "cancel"}]).is_empty())
	await settle()
	check_case("foreground_reply_survives_old_job", not records.is_empty() and records[-1].id == foreground.get("request_id", 0) and records[-1].failure.is_empty())
	var all_pass := true
	for row: Dictionary in checks: all_pass = all_pass and bool(row.passed)
	var report := {"scope": "Protocol fixture only, NOT model/NPC acceptance", "checks": checks, "passed": all_pass, "foreground_start_ms": start_ms,
		"source_sha256": FileAccess.get_sha256("res://scripts/npc/local_model01.gd")}
	var file := FileAccess.open(output, FileAccess.WRITE)
	file.store_string(JSON.stringify(report, "  "))
	file.close()
	service.free()
	quit(0 if all_pass else 1)
