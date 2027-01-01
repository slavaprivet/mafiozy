extends "test_npc_latency_mood02.gd"
## Independent full repeat, then real cancellation after the first visible words.

func exercise_dialogue(player: Node3D) -> void:
	await super.exercise_dialogue(player)
	if not conversation.is_open(): return
	var actor: CharacterBody3D = conversation.actor
	var prior_history: Array = conversation.history.duplicate(true)
	var prior_mood: Dictionary = conversation.attitude().duplicate(true)
	var prior_motion: String = actor.dialogue_motion
	await begin_message("Пойдём со мной. Расскажи, что думаешь о такой прогулке.")
	var id: int = conversation._pending_id
	var card: int = conversation._pending_card
	var deadline := Time.get_ticks_msec() + 65000
	while conversation._pending_id == id and conversation._visible_first_text_ms < 0 and Time.get_ticks_msec() < deadline:
		await process_frame
	var first: int = conversation._visible_first_text_ms
	check_case("cancel_after_real_visible_words_pending", id != 0 and conversation._pending_id == id and first >= 0,
		{"first_visible_ms": first, "request": id})
	if conversation._pending_id != id: return
	conversation._cancel.grab_focus()
	key_to_window(KEY_SPACE)
	await process_frame
	await create_timer(0.5).timeout
	var rendered: Dictionary = conversation._log._find(card)
	check_case("cancel_hides_rendered_partial", not rendered.is_empty() and not rendered.npc.row.visible)
	var events_before: Array = conversation.events.duplicate(true)
	# Explicit adversarial callback contract, NOT a generated model answer.
	conversation._partial(id, '{"reply":"late","tone":"threat","action":"follow"}', {})
	conversation._reply(id, '{"reply":"late","tone":"threat","action":"follow"}', "", {})
	check_case("late_cancelled_id_cannot_commit", conversation.history == prior_history
		and conversation.attitude().anger == prior_mood.anger and conversation.attitude().rapport == prior_mood.rapport
		and actor.dialogue_motion == prior_motion and conversation._pending_id == 0
		and conversation.events == events_before and not conversation.service.busy()
		and not rendered.npc.row.visible and not is_instance_valid(actor._dialogue_enemy))
	if not await send_turn("Спасибо. Как тебя зовут?"): return
	check_case("real_dialogue_works_after_stream_cancel", conversation.is_open() and conversation.history.size() >= 2)
	write_json("STREAM_CANCEL.json", {"scope": "Real request cancelled via native UI after first visible words; explicit injected stale-id callbacks only test rejection. Subsequent reply is real local inference.", "first_visible_ms": first, "cancelled_id": id})
