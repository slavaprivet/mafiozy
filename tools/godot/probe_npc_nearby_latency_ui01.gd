extends "D:/MafioziCombat31/living_npc01_20261229/tools/godot/probe_npc_prepare_latency_ui01.gd"
## Actual castle; fixed natural-generation request, early preparation on/off.
var nearby_rows: Array = []

func exercise_dialogue(player: Node3D) -> void:
	conversation.nearby_preparation_enabled = false
	conversation.close()
	var actor: CharacterBody3D = conversation.actor
	var field: Node3D = actor.get_parent()
	var at := field.to_local(actor.global_position)
	at.x = -180.0
	at.y = float(field.call("terrain_height", at.x, at.z)) + 0.1
	actor.global_position = field.to_global(at)
	actor.home = actor.global_position
	actor.velocity = Vector3.ZERO
	var trials := [{"nearby": false, "wait": 8.0}, {"nearby": true, "wait": 8.0},
		{"nearby": true, "wait": 8.0}, {"nearby": true, "wait": 0.0}, {"nearby": false, "wait": 0.0},
		{"nearby": false, "wait": 0.0}, {"nearby": true, "wait": 0.0}]
	for trial: Dictionary in trials:
		conversation.nearby_preparation_enabled = false
		conversation.close()
		conversation.history.clear()
		conversation.last_stats.clear()
		conversation._prepared_once = false
		conversation._nearby_attempted = false
		var reset := await reset_slot()
		check_case("slot_reset_%d" % nearby_rows.size(), bool(reset.ok))
		if not reset.ok: return
		player.global_position = actor.global_position + Vector3(0, 0.1, 12.0)
		player.velocity = Vector3.ZERO
		conversation.nearby_preparation_enabled = bool(trial.nearby)
		var waiting_started := Time.get_ticks_msec()
		await create_timer(float(trial.wait)).timeout
		var before_open := {"prepared_once": conversation._prepared_once,
			"preparation_id": conversation._preparation_id, "history_size": conversation.history.size(),
			"last_stats_empty": conversation.last_stats.is_empty(), "events": conversation.events.duplicate(true),
			"actual_wait_ms": Time.get_ticks_msec() - waiting_started}
		check_case("no_forecast_in_history_%d" % nearby_rows.size(), before_open.history_size == 0 and before_open.last_stats_empty)
		await reopen(player)
		await create_timer(0.1).timeout
		var state: Dictionary = conversation.current_state().duplicate(true)
		await begin_message("Представься, пожалуйста.")
		var ok := await wait_reply("Представься, пожалуйста.")
		nearby_rows.append({"trial": trial, "reset": reset, "before_open": before_open, "state_before_typing": state,
			"ok": ok, "reply": turns[-1].reply, "stats": conversation.last_stats.duplicate(true)})
		write_json("NEARBY_LATENCY.json", {"scope": "Same actual castle and actor. Explicit transient-history resets and actual server slot-cache erasure per trial; model started with test-only maintenance endpoint. NPC/player moved to far clearing; no health/AI/answer injection.8s closed-window wait at12m models preparation opportunity; not an elimination of that work. Immediate-open cases included. Native InputEvents; no human/semantic/FPS acceptance.", "rows": nearby_rows})
		if not ok: return
	check_case("seven_latency_trials", nearby_rows.size() == 7)
	# Range cancellation while the window has not opened.
	conversation.nearby_preparation_enabled = false
	conversation.close()
	conversation.history.clear()
	conversation.last_stats.clear()
	conversation._prepared_once = false
	conversation._nearby_attempted = false
	await reset_slot()
	player.global_position = actor.global_position + Vector3(0, 0.1, 12.0)
	player.velocity = Vector3.ZERO
	conversation.nearby_preparation_enabled = true
	await create_timer(1.1).timeout
	var active := int(conversation._preparation_id)
	check_case("closed_nearby_preparation_started", active != 0 and not conversation.is_open())
	player.global_position = actor.global_position + Vector3(0, 0.1, 30.0)
	await create_timer(0.4).timeout
	check_case("leaving_range_cancels_forecast", conversation._preparation_id == 0 and not conversation.service.busy()
		and conversation.history.is_empty() and conversation.last_stats.is_empty())
	write_json("NEARBY_EVENTS.json", {"events": conversation.events.duplicate(true), "history": conversation.history.duplicate(true)})

func reset_slot() -> Dictionary:
	var http := HTTPRequest.new()
	http.timeout = 10.0
	http.body_size_limit = 8192
	root.add_child(http)
	var error := http.request("http://127.0.0.1:8086/slots/0?action=erase",
		PackedStringArray(["Content-Type: application/json"]), HTTPClient.METHOD_POST, "{}")
	var result: Array = []
	if error == OK: result = await http.request_completed
	var body: Variant = JSON.parse_string(result[3].get_string_from_utf8()) if result.size() == 4 else null
	var code := int(result[1]) if result.size() == 4 else 0
	var ok: bool = error == OK and code == 200 and body is Dictionary and body.get("id_slot") == 0 and body.has("n_erased")
	http.queue_free()
	return {"ok": ok, "http_code": code, "response": body, "scope": "Actual slot erasure; no model restart or injected answer"}
