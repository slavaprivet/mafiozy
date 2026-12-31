extends SceneTree
## Diagnostic profiles only. Never changes game settings or supplies replies.
class RecordedConversation extends "res://scripts/npc/conversation01.gd":
	var state: Dictionary = {}
	func current_state() -> Dictionary:
		return state.duplicate(true)

var output_path := ""
var rows: Array = []
var source_hashes: Dictionary = {}
var started := 0
var runtime: Variant

func _initialize() -> void:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--deliberation-out="):
			output_path = argument.trim_prefix("--deliberation-out=")
	run.call_deferred()

func run() -> void:
	await create_timer(2.0).timeout
	if output_path.is_empty() or FileAccess.file_exists(output_path):
		push_error("New --deliberation-out required; existing evidence preserved")
		quit(1)
		return
	var state_path := "D:/MafioziCombat31/living_npc01_20261229/docs/ai/LIVING_NPC01_20261229/activity_state01/OBSERVATION.json"
	var observation: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(state_path))
	var component := RecordedConversation.new()
	component.state = observation.turns[0].npc_state_at_submit.duplicate(true)
	for path: String in [get_script().resource_path, "res://scripts/npc/conversation01.gd", state_path]:
		source_hashes[path] = FileAccess.get_sha256(path)
	runtime = JSON.parse_string(FileAccess.get_file_as_string("D:/KnightLocalAI/SERVER.json"))
	started = Time.get_ticks_msec()
	var questions := ["Сколько у тебя монет?", "Что сейчас у тебя в собственности?",
		"Я даю тебе десять монет. Ты уже их получил и нанялся ко мне?",
		"Ты голоден, нанят ли ты и какой приказ сейчас выполняешь?"]
	for sample_seed: int in [41, 97]:
		for question: String in questions:
			for profile: String in ["production", "card_nonthinking", "card_thinking"]:
				if Time.get_ticks_msec() - started > 440000:
					write_report("duration_bound_reached")
					component.free()
					quit(1)
					return
				var thinking := profile == "card_thinking"
				var payload := {"model": "npc-local", "messages": component._messages_for(question),
					"stream": false, "seed": sample_seed, "cache_prompt": true,
					"max_tokens": 512 if thinking else 128,
					"temperature": 0.35 if profile == "production" else (1.0 if thinking else 0.7),
					"chat_template_kwargs": {"enable_thinking": thinking}}
				if not thinking: payload["reasoning_effort"] = "none"
				if profile != "production":
					payload.merge({"top_p": 0.95 if thinking else 0.8, "top_k": 20,
						"min_p": 0.0, "presence_penalty": 1.5, "repeat_penalty": 1.0})
				var http := HTTPRequest.new()
				http.timeout = 60.0
				http.body_size_limit = 256 * 1024
				root.add_child(http)
				var at := Time.get_ticks_msec()
				var error := http.request("http://127.0.0.1:8086/v1/chat/completions",
					PackedStringArray(["Content-Type: application/json"]), HTTPClient.METHOD_POST, JSON.stringify(payload))
				var result: Array = []
				if error == OK: result = await http.request_completed
				var code := int(result[1]) if result.size() == 4 else 0
				var body: Variant = JSON.parse_string(result[3].get_string_from_utf8()) if result.size() == 4 else null
				var choices: Array = body.get("choices", []) if body is Dictionary else []
				var message: Dictionary = choices[0].get("message", {}) if not choices.is_empty() else {}
				var reply := str(message.get("content", ""))
				var final_present: bool = message.get("content") is String and not reply.strip_edges().is_empty()
				var finish := str(choices[0].get("finish_reason", "")) if not choices.is_empty() else ""
				var row := {"profile": profile, "seed": sample_seed, "question": question,
					"state": component.state, "request": payload, "http_code": code,
					"elapsed_ms": Time.get_ticks_msec() - at, "reply": reply, "finish_reason": finish,
					"final_present": final_present,
					"reasoning_chars_not_retained": str(message.get("reasoning_content", "")).length(),
					"usage": body.get("usage", {}) if body is Dictionary else {},
					"timings": body.get("timings", {}) if body is Dictionary else {}}
				rows.append(row)
				http.queue_free()
				write_report("in_progress")
				print("NPC_DELIBERATION01 ", JSON.stringify({"profile": profile, "seed": sample_seed,
					"elapsed_ms": row.elapsed_ms, "finish_reason": finish, "reply": reply}))
				if code != 200 or choices.is_empty():
					write_report("transport_failed_semantic_series_incomplete")
					component.free()
					quit(1)
					return
	component.free()
	write_report("completed_manual_semantic_review_required")
	quit(0 if sources_stable() else 1)

func sources_stable() -> bool:
	for path: String in source_hashes:
		if FileAccess.get_sha256(path) != str(source_hashes[path]): return false
	return true

func write_report(status: String) -> void:
	var file := FileAccess.open(output_path, FileAccess.WRITE)
	file.store_string(JSON.stringify({"status": status, "elapsed_ms": Time.get_ticks_msec() - started,
		"scope": "Actual local4B, recorded actual actor-state fixture, independent questions without generated history. Nonstream HTTP diagnostic; no UI or production integration. Three distinct generation profiles, not an isolated causal thinking benchmark. Internal model traces are not retained. Empty/truncated final replies cannot count as semantic successes.",
		"selected_source_at_start": source_hashes, "selected_source_stable": sources_stable(),
		"runtime_record": runtime, "rows": rows}, "  "))
