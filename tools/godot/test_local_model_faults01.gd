extends SceneTree
## Controlled local HTTP failures only. This never establishes model availability.

var service: Node
var records: Array = []
var outcomes: Array = []
var frames := 0


func _initialize() -> void:
	process_frame.connect(func() -> void: frames += 1)
	run.call_deferred()


func run() -> void:
	await create_timer(2.0).timeout
	service = load("res://scripts/npc/local_model01.gd").new()
	root.add_child(service)
	service.finished.connect(func(id: int, reply: String, failure: String, stats: Dictionary) -> void:
		records.append({"id": id, "reply": reply, "failure": failure, "stats": stats}))
	for case: Array in [["badjson", "некорректный"], ["nochoices", "некорректный"],
			["wrongtype", "некорректный"], ["empty", "пуст"], ["oversize", "размер"],
			["status503", "HTTP 503"], ["slow", "вовремя"], ["cancel", "отменён"],
			["badjson", "некорректный"], ["stream_badjson", "некорректный"],
			["stream_abort", "прервался"], ["stream_utf8", "codec_fixture"]]:
		service.timeout_seconds = 1.0 if case[0] == "slow" else 3.0
		var first_frame := frames
		var before := records.size()
		var begin := Time.get_ticks_msec()
		var result: Dictionary = service.start([{"role": "user", "content": case[0]}])
		var busy_result: Dictionary = service.start([{"role": "user", "content": "must-not-send"}])
		if case[0] == "cancel":
			await create_timer(0.1).timeout
			service.cancel(int(result.get("request_id", 0)))
		while records.size() == before and Time.get_ticks_msec() - begin < 6000:
			await process_frame
		var row: Dictionary = records[-1] if records.size() > before else {}
		var passed: bool = bool(result.get("ok", false)) and not bool(busy_result.get("ok", true)) \
			and not service.busy() \
			and int(row.get("id", -1)) == int(result.get("request_id", 0))
		if case[1] == "codec_fixture":
			passed = passed and str(row.get("failure", "")).is_empty() \
				and str(row.get("reply", "")) == "Проверка UTF-8" \
				and str(row.get("stats", {}).get("model", "")) == "protocol-fixture"
		else:
			passed = passed and str(row.get("failure", "")).contains(str(case[1])) \
				and str(row.get("reply", "")).is_empty()
		var outcome := {"case": case[0], "passed": passed, "result": row,
			"elapsed_ms": Time.get_ticks_msec() - begin, "frames": frames - first_frame}
		outcomes.append(outcome)
		print("NPC_FAULT01_CASE ", JSON.stringify(outcome))
	var all_passed := outcomes.size() == 12
	for outcome: Dictionary in outcomes: all_passed = all_passed and bool(outcome.passed)
	print("NPC_FAULT01_FINAL ", JSON.stringify({"passed": all_passed, "cases": outcomes.size(),
		"scope": "Controlled faults and UTF-8 codec fixture only, NOT genuine model inference"}))
	quit(0 if all_passed else 1)
