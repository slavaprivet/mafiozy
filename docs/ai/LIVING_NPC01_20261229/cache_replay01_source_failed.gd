extends SceneTree
## Buffered diagnostic of actual recorded messages, not a played conversation.
## A full primer precedes every target. Different outputs alone are not a bug.
class RecordedConversation extends "res://scripts/npc/conversation01.gd":
	var recorded_state: Dictionary = {}
	func current_state() -> Dictionary:
		return recorded_state.duplicate(true)

var output_path := ""
var rows: Array = []
var checks: Array = []
var started := 0
var runtime_record: Variant
var primer_messages: Array = []
var target_messages: Array = []
var expected_tokens := 0

func _initialize() -> void:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--cache-replay-out="): output_path = argument.trim_prefix("--cache-replay-out=")
	run.call_deferred()

func run() -> void:
	await create_timer(2.0).timeout
	if output_path.is_empty() or FileAccess.file_exists(output_path):
		push_error("Provide a new --cache-replay-out path; previous evidence is preserved")
		quit(1)
		return
	started = Time.get_ticks_msec()
	runtime_record = JSON.parse_string(FileAccess.get_file_as_string("D:/KnightLocalAI/SERVER.json"))
	var recorded: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("D:/MafioziCombat31/living_npc01_20261229/docs/ai/LIVING_NPC01_20261229/activity_state01/OBSERVATION.json"))
	var pins: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("D:/MafioziCombat31/living_npc01_20261229/docs/ai/LIVING_NPC01_20261229/activity_state01/SOURCE_BEFORE.json"))
	if FileAccess.get_sha256("res://scripts/npc/conversation01.gd") != pins.selected_source_files["res://scripts/npc/conversation01.gd"]:
		push_error("Recorded prompt source changed; exact reconstruction is unproven")
		quit(1)
		return
	var component := RecordedConversation.new()
	for index in 8:
		var turn: Dictionary = recorded.turns[index]
		component.recorded_state = turn.npc_state_at_submit
		if index == 6: primer_messages = component._messages_for(str(turn.message))
		if index == 7:
			target_messages = component._messages_for(str(turn.message))
			expected_tokens = int(turn.stats.usage.prompt_tokens)
		component.remember_turn(str(turn.message), str(turn.reply))
	component.free()
	for sample_seed: int in [41, 97, 208]:
		var modes: Array[bool] = [true, false] if sample_seed == 97 else [false, true]
		for reuse: bool in modes:
			if Time.get_ticks_msec() - started > 360000:
				write_report("duration_bound_reached")
				quit(1)
				return
			var primer: Dictionary = await request(primer_messages, false, sample_seed)
			var target: Dictionary = {}
			if primer.ok: target = await request(target_messages, reuse, sample_seed)
			var ok: bool = bool(primer.ok) and bool(target.get("ok", false))
			rows.append({"seed": sample_seed, "cache_prompt": reuse, "primer": primer, "target": target})
			checks.append({"case": "genuine_transport_%d_%s" % [sample_seed, str(reuse)], "passed": ok})
			if ok:
				var usage: Dictionary = target.response.usage
				checks.append({"case": "recorded_token_count_%d_%s" % [sample_seed, str(reuse)],
					"passed": int(usage.prompt_tokens) == expected_tokens})
				var cached := int(usage.get("prompt_tokens_details", {}).get("cached_tokens", -1))
				checks.append({"case": "cache_control_%d_%s" % [sample_seed, str(reuse)],
					"passed": cached > 0 if reuse else cached == 0, "cached_tokens": cached})
			print("NPC_CACHE_REPLAY01 ", JSON.stringify(rows[-1]))
			write_report("in_progress")
			if not ok:
				quit(1)
				return
	write_report("completed_manual_review_required")
	quit(0 if checks.all(func(check: Dictionary) -> bool: return bool(check.passed)) else 1)

func request(messages: Array, reuse: bool, sample_seed: int) -> Dictionary:
	var payload := {"model": "npc-local", "messages": messages, "stream": false,
		"cache_prompt": reuse, "temperature": 0.35, "seed": sample_seed, "max_tokens": 128,
		"chat_template_kwargs": {"enable_thinking": false}, "reasoning_effort": "none"}
	var http := HTTPRequest.new()
	http.timeout = 60.0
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
	file.store_string(JSON.stringify({"scope": "Same-process buffered replay of actual activity_state01 turn7 after a full noncached primer from turn6. Recorded assistant history is input, not a new played conversation. Controlled seeds differ from original UI; no fresh-process reference. Numerical nondeterminism is documented; output differences alone do not prove a cache bug.",
		"status": status, "elapsed_ms": Time.get_ticks_msec() - started,
		"runtime_record": runtime_record, "expected_target_tokens": expected_tokens,
		"checks": checks, "rows": rows}, "  "))
