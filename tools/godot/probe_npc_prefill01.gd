extends SceneTree
## Genuine first-answer latency experiment. No production warmup is installed.
class RecordedConversation extends "res://scripts/npc/conversation01.gd":
	var recorded_state: Dictionary = {}
	func current_state() -> Dictionary:
		return recorded_state.duplicate(true)

var output_path := ""
var rows: Array = []
var checks: Array = []
var started := 0
var messages: Array = []
var service: Node

func _initialize() -> void:
	Engine.max_fps = 60
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--prefill-out="): output_path = argument.trim_prefix("--prefill-out=")
	run.call_deferred()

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
	for index in 6:
		if Time.get_ticks_msec() - started > 300000: break
		# Force an unrelated noncached slot before each same-production request.
		var reset := await buffered([{"role": "user", "content": "Count one."}], false)
		var warm := index in [1, 2, 5]
		var prefill: Dictionary = {}
		# This model's Jinja template requires a user query, even for preparation.
		if warm: prefill = await buffered([messages[0], {"role": "user", "content": "Привет."}], true)
		var accepted: Dictionary = service.start(messages)
		var result: Array = []
		if accepted.get("ok", false): result = await service.finished
		var ok: bool = bool(reset.ok) and (not warm or bool(prefill.get("ok", false))) and result.size() == 4 and str(result[2]).is_empty()
		rows.append({"index": index, "warm_system_only": warm, "reset": reset,
			"prefill": prefill, "accepted": accepted,
			"reply": str(result[1]) if result.size() == 4 else "",
			"failure": str(result[2]) if result.size() == 4 else "request not accepted",
			"stats": result[3] if result.size() == 4 else {}})
		checks.append({"case": "genuine_transport_%d" % index, "passed": ok})
		print("NPC_PREFILL01 ", JSON.stringify(rows[-1]))
		write_report("in_progress")
		if not ok:
			quit(1)
			return
	checks.append({"case": "six_completed", "passed": rows.size() == 6})
	write_report("completed_manual_review_required")
	quit(0 if checks.all(func(check: Dictionary) -> bool: return bool(check.passed)) else 1)

func buffered(input: Array, cache: bool) -> Dictionary:
	var payload := {"model": "npc-local", "messages": input, "stream": false,
		"cache_prompt": cache, "temperature": 0.35, "max_tokens": 1,
		"chat_template_kwargs": {"enable_thinking": false}, "reasoning_effort": "none"}
	var http := HTTPRequest.new()
	http.timeout = 45.0
	http.body_size_limit = 128 * 1024
	root.add_child(http)
	var before := Time.get_ticks_msec()
	var error := http.request("http://127.0.0.1:8086/v1/chat/completions", PackedStringArray(["Content-Type: application/json"]), HTTPClient.METHOD_POST, JSON.stringify(payload))
	var result: Array = []
	if error == OK: result = await http.request_completed
	var parser := JSON.new()
	var parsed := parser.parse(result[3].get_string_from_utf8()) if result.size() == 4 else ERR_PARSE_ERROR
	var response: Variant = parser.data if parsed == OK else null
	var code := int(result[1]) if result.size() == 4 else 0
	var ok: bool = error == OK and result.size() == 4 and int(result[0]) == HTTPRequest.RESULT_SUCCESS and code == 200 and response is Dictionary and response.has("choices")
	http.queue_free()
	return {"ok": ok, "request": payload, "response": response, "http_code": code,
		"request_error": error, "elapsed_ms": Time.get_ticks_msec() - before}

func write_report(status: String) -> void:
	var file := FileAccess.open(output_path, FileAccess.WRITE)
	file.store_string(JSON.stringify({"scope": "Buffered one-token preparation with same system and diagnostic greeting, followed by genuine production SSE first reply, same recorded initial state and user message. Diagnostic greeting/reply never enter conversation history. Controlled slot displacement, not server restart or a played conversation. Preparation cost remains real and is not included in target stats. No production warmup implemented.",
		"status": status, "elapsed_ms": Time.get_ticks_msec() - started,
		"conversation_sha256": FileAccess.get_sha256("res://scripts/npc/conversation01.gd"),
		"service_sha256": FileAccess.get_sha256("res://scripts/npc/local_model01.gd"),
		"runtime_record": JSON.parse_string(FileAccess.get_file_as_string("D:/KnightLocalAI/SERVER.json")),
		"messages": messages, "checks": checks, "rows": rows}, "  "))
