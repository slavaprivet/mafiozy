extends "D:/MafioziCombat31/living_npc01_20261229/tools/godot/test_npc_lifecycle01.gd"
## Independent first-chat trials in one actual world. Transient history reset is
## explicit fixture setup, not persistent memory behavior or user acceptance.
var latency_rows: Array = []

func exercise_dialogue(player: Node3D) -> void:
	conversation.close()
	var actor: CharacterBody3D = conversation.actor
	var field: Node3D = actor.get_parent()
	var at := field.to_local(actor.global_position)
	at.x = -180.0
	at.y = float(field.call("terrain_height", at.x, at.z)) + 0.1
	actor.global_position = field.to_global(at)
	actor.home = actor.global_position
	actor.velocity = Vector3.ZERO
	player.global_position = actor.global_position + Vector3(0, 0.1, 2.1)
	player.velocity = Vector3.ZERO
	var trials := [
		{"warm": false, "typing_delay": 1.0, "reopens": 0},
		{"warm": true, "typing_delay": 1.0, "reopens": 0},
		{"warm": true, "typing_delay": 8.0, "reopens": 0},
		{"warm": false, "typing_delay": 8.0, "reopens": 0},
		{"warm": false, "typing_delay": 0.2, "reopens": 2},
		{"warm": true, "typing_delay": 0.2, "reopens": 2}]
	for trial: Dictionary in trials:
		conversation.close()
		conversation.history.clear()
		conversation.last_stats.clear()
		conversation._prepared_once = not bool(trial.warm)
		var reset := await reset_slot()
		check_case("cold_slot_reset_%d" % latency_rows.size(), bool(reset.ok))
		if not reset.ok: return
		for cycle in int(trial.reopens):
			conversation.open()
			await create_timer(1.0).timeout
			conversation.close()
			await create_timer(0.05).timeout
		conversation.open()
		await create_timer(float(trial.typing_delay)).timeout
		var preparation_at_typing := int(conversation._preparation_id)
		var state: Dictionary = conversation.current_state()
		await begin_message("Представься, пожалуйста.")
		var ok := await wait_reply("Представься, пожалуйста.")
		latency_rows.append({"trial": trial, "reset": reset, "ok": ok,
			"preparation_id_before_typing": preparation_at_typing,
			"npc_state_before_typing": state, "reply": turns[-1].reply,
			"stats": conversation.last_stats.duplicate(true),
			"events": conversation.events.duplicate(true)})
		write_json("LATENCY_CASES.json", {"scope": "Same actual castle and actor; fixture resets transient history/one-time preparation flag for independent first-chat trials. Unrelated noncached one-token reset displaces slot before each trial. Same genuine user text via native InputEvents; preparation enabled/disabled, typing delay and repeated opens recorded. Single sample per case, not broad latency guarantee or human acceptance.", "rows": latency_rows})
		if not ok: return
	check_case("six_first_chat_trials_completed", latency_rows.size() == 6)

func reset_slot() -> Dictionary:
	var payload := {"model": "npc-local", "messages": [{"role": "user", "content": "Count one."}],
		"cache_prompt": false, "stream": false, "max_tokens": 1,
		"chat_template_kwargs": {"enable_thinking": false}, "reasoning_effort": "none"}
	var http := HTTPRequest.new()
	http.timeout = 45.0
	http.body_size_limit = 128 * 1024
	root.add_child(http)
	var error := http.request("http://127.0.0.1:8086/v1/chat/completions", PackedStringArray(["Content-Type: application/json"]), HTTPClient.METHOD_POST, JSON.stringify(payload))
	var result: Array = []
	if error == OK: result = await http.request_completed
	var parser := JSON.new()
	var parsed := parser.parse(result[3].get_string_from_utf8()) if result.size() == 4 else ERR_PARSE_ERROR
	var response: Variant = parser.data if parsed == OK else null
	var code := int(result[1]) if result.size() == 4 else 0
	var ok: bool = error == OK and result.size() == 4 and int(result[0]) == HTTPRequest.RESULT_SUCCESS and code == 200 and response is Dictionary and response.has("choices")
	http.queue_free()
	return {"ok": ok, "request": payload, "response": response, "http_code": code}
