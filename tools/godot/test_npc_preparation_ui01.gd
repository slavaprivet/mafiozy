extends "D:/MafioziCombat31/living_npc01_20261229/tools/godot/test_npc_lifecycle01.gd"
## Real castle/native InputEvents, real inference. Not external manual acceptance.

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
	conversation._prepared_once = false
	conversation.open()
	var preparation_id := int(conversation._preparation_id)
	check_case("open_prepares_without_pending_chat", preparation_id != 0 and conversation._pending_id == 0
		and conversation.history.is_empty() and conversation.service.busy())
	check_case("preparation_only_one_generated_token", int(JSON.parse_string(conversation.service._payload).max_tokens) == 1)
	check_case("preparation_keeps_entry_and_send_enabled", conversation._entry.editable and not conversation._send.disabled)
	var extra: Dictionary = conversation.service.prepare([{ "role": "user", "content": "must not displace preparation" }])
	check_case("duplicate_preparation_rejected", not bool(extra.get("ok", true)) and int(conversation._preparation_id) == preparation_id)
	key_to_window(KEY_ESCAPE)
	await process_frame
	check_case("close_cancels_preparation", not conversation.is_open() and not conversation.service.busy()
		and conversation._preparation_id == 0 and conversation.history.is_empty())
	await super.reopen(player)
	preparation_id = int(conversation._preparation_id)
	check_case("reopen_prepares_after_cancel", preparation_id != 0)
	await begin_message("Ты кто?")
	check_case("real_message_preempts_preparation", conversation._preparation_id == 0
		and conversation._pending_id != 0 and not bool(conversation.service._preparing))
	await wait_reply("Ты кто?")
	check_case("no_diagnostic_greeting_in_history", conversation.history.size() == 2
		and str(conversation.history[0].content) == "Ты кто?")
	await super.exercise_dialogue(player)

func reopen(player: Node3D) -> void:
	await super.reopen(player)
	# Existing lifecycle reload produces a new genuine actor/component. Let its
	# preparation complete before that fixture submits its final real message.
	if conversation.history.is_empty() and conversation._preparation_id != 0:
		var deadline := Time.get_ticks_msec() + 65000
		while conversation._preparation_id != 0 and Time.get_ticks_msec() < deadline:
			await process_frame
		check_case("fresh_component_preparation_finishes", conversation._prepared_once and not conversation.service.busy())
		check_case("completed_preparation_has_no_history_or_reply_stats", conversation.history.is_empty()
			and conversation.last_stats.is_empty() and conversation._pending_id == 0)
		write_json("PREPARATION_EVENTS.json", {"events": conversation.events.duplicate(true),
			"history": conversation.history.duplicate(true), "status": conversation._status.text})
