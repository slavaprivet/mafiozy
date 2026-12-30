extends "D:/MafioziCombat31/living_npc01_20261229/tools/godot/test_npc_lifecycle01.gd"
## Actual castle + genuine4B stream, interrupted externally by an owned controller.
## No simulated model replies or injected damage; native InputEvents, not human QA.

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
	conversation.open()
	await create_timer(0.2).timeout
	var before_history := int(conversation.history.size())
	var service_id := int(conversation.service.get_instance_id())
	var question := "Расскажи тремя предложениями, как ты выбираешь и валишь дерево, обрабатываешь ветки и заботишься об инструменте."
	await begin_message(question)
	var deadline := Time.get_ticks_msec() + 65000
	while conversation._pending_id != 0 and Time.get_ticks_msec() < deadline:
		if int(conversation.service._first_token_ms) >= 0 and str(conversation.service._reply).strip_edges().length() >= 3: break
		await process_frame
	var streaming: bool = conversation._pending_id != 0 and int(conversation.service._first_token_ms) >= 0 \
		and str(conversation.service._reply).strip_edges().length() >= 3
	check_case("genuine_stream_before_process_stop", streaming)
	if not streaming:
		write_json("MODEL_STOP_SKIPPED.json", {"reason": "A real partial stream was not observed while pending", "events": conversation.events})
		return
	write_json("MODEL_STOP_REQUESTED.json", {"pending_id": conversation._pending_id,
		"actual_partial": conversation.service._reply, "stats": conversation.service._stats(),
		"unix_seconds": Time.get_unix_time_from_system(), "scope": "Actual genuine partial before external owned-model interruption"})
	deadline = Time.get_ticks_msec() + 15000
	while conversation._pending_id != 0 and Time.get_ticks_msec() < deadline:
		await process_frame
	var failure := ""
	for event: Dictionary in conversation.events:
		if str(event.kind) == "request_finished": failure = str(event.data.get("failure", ""))
	check_case("real_outage_releases_pending_service", conversation._pending_id == 0 and not conversation.service.busy())
	check_case("real_outage_visible_error", not failure.is_empty(), {"failure": failure, "status": conversation._status.text})
	check_case("real_partial_not_committed", conversation.history.size() == before_history)
	check_case("failed_question_not_cleared", conversation._entry.text == question)
	check_case("offline_entry_and_send_usable", conversation._entry.editable and not conversation._send.disabled)
	write_json("OFFLINE_STATE.json", {"failure": failure, "status": conversation._status.text,
		"history": conversation.history.duplicate(true), "events": conversation.events.duplicate(true)})
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(output.path_join("offline.png"))
	var draft := "Как тебя зовут и чем ты занимаешься?"
	conversation._entry.grab_focus()
	key_to_window(KEY_A, true)
	await type_message(draft)
	deadline = Time.get_ticks_msec() + 100000
	while not FileAccess.file_exists(output.path_join("MODEL_RESTORED.json")) and Time.get_ticks_msec() < deadline:
		if FileAccess.file_exists(output.path_join("MODEL_RECOVERY_ERROR.json")): break
		await create_timer(0.2).timeout
	var restored: Variant = JSON.parse_string(FileAccess.get_file_as_string(output.path_join("MODEL_RESTORED.json"))) \
		if FileAccess.file_exists(output.path_join("MODEL_RESTORED.json")) else null
	var ready: bool = restored is Dictionary and bool(restored.get("ready", false))
	check_case("actual_model_restarted_ready", ready)
	check_case("same_shared_service_after_model_restart", conversation.service.get_instance_id() == service_id)
	check_case("new_draft_preserved_during_outage", conversation._entry.text == draft)
	check_case("no_late_partial_history_commit", conversation.history.size() == before_history)
	if not ready: return
	key_to_window(KEY_ENTER)
	await process_frame
	await wait_reply(draft)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(output.path_join("recovered.png"))
	key_to_window(KEY_ESCAPE)
	await process_frame
	await reopen(player)
	check_case("successful_history_survives_reopen_after_restart", conversation.history.size() == before_history + 2)
