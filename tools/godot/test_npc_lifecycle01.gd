extends "res://scripts/tests/observe_npc_chat01.gd"
## Full-castle UI/lifecycle regression using genuine local inference.
## Controlled death/reload exercise existing game APIs; no fake model replies.


func _initialize() -> void:
	super._initialize()
	dialogue_run = true


func check_case(label: String, ok: bool, detail: Dictionary = {}) -> void:
	var row := {"case": label, "passed": ok, "detail": detail}
	checks.append(row)
	print("NPC_LIFECYCLE01 ", JSON.stringify(row))


func begin_message(text: String) -> void:
	conversation._entry.grab_focus()
	key_to_window(KEY_A, true)
	await type_message(text)
	check_case("native_text_entry", conversation._entry.text == text,
		{"actual": conversation._entry.text, "editing": conversation._entry.is_editing()})
	key_to_window(KEY_ENTER)
	await process_frame


func wait_reply(text: String) -> bool:
	var deadline := Time.get_ticks_msec() + 65000
	while conversation._pending_id != 0 and Time.get_ticks_msec() < deadline:
		await process_frame
	var ok: bool = not conversation.history.is_empty() \
		and str(conversation.history[-2].get("content", "")) == text
	var answer := str(conversation.history[-1].get("content", "")) if ok else ""
	turns.append({"message": text, "reply": answer, "passed": ok, "stats": conversation.last_stats})
	check_case("genuine_transport_reply", ok, {"reply": answer, "status": conversation._status.text})
	return ok


func reopen(player: Node3D) -> void:
	var actor: Node3D = conversation.actor
	player.global_position = actor.global_position + Vector3(0, 0.1, 2.1)
	player.set("velocity", Vector3.ZERO)
	player.call("set_mouse_captured", true)
	var event := InputEventKey.new()
	event.pressed = true
	event.keycode = KEY_E
	event.physical_keycode = KEY_E
	Input.parse_input_event(event)
	event = event.duplicate() as InputEventKey
	event.pressed = false
	Input.parse_input_event(event)
	await process_frame
	check_case("reopen_through_E", conversation.is_open())


func exercise_dialogue(player: Node3D) -> void:
	var before := player.global_position
	Input.action_press("preview_move_forward")
	await create_timer(0.35).timeout
	Input.action_release("preview_move_forward")
	check_case("held_movement_blocked_by_dialogue", player.global_position.distance_to(before) < 0.15)

	var first := "Мирослав, расскажи тремя предложениями, как ты выбираешь дерево для работы."
	await begin_message(first)
	check_case("one_request_in_flight", conversation._pending_id != 0)
	var serial := int(conversation.service.get("_serial"))
	var rejected: Dictionary = conversation.service.start([{"role": "user", "content": "busy probe must not reach model"}])
	check_case("shared_service_rejects_busy", not bool(rejected.get("ok", true)) \
		and int(conversation.service.get("_serial")) == serial)
	key_to_window(KEY_ENTER)
	check_case("repeated_Enter_does_not_duplicate", int(conversation.service.get("_serial")) == serial)
	conversation._entry.grab_focus()
	key_to_window(KEY_A, true)
	var draft := "Спасибо. А зимой?"
	var was_pending: bool = conversation._pending_id != 0
	await type_message(draft)
	check_case("compose_during_pending_covered", was_pending)
	await wait_reply(first)
	check_case("new_draft_preserved_on_reply", conversation._entry.text == draft,
		{"actual": conversation._entry.text})
	key_to_window(KEY_ENTER)
	await process_frame
	await wait_reply(draft)

	var history_before: int = conversation.history.size()
	await begin_message("Расскажи подробнее о жизни лесоруба и о трудностях зимней работы.")
	check_case("cancel_case_has_pending_request", conversation._pending_id != 0)
	conversation._cancel.grab_focus()
	key_to_window(KEY_SPACE)
	await process_frame
	check_case("cancel_button_releases_service", conversation._pending_id == 0 and not conversation.service.busy())
	await create_timer(1.0).timeout
	check_case("cancelled_reply_not_in_history", conversation.history.size() == history_before)
	await begin_message("Как тебя зовут?")
	await wait_reply("Как тебя зовут?")

	history_before = conversation.history.size()
	await begin_message("Расскажи, как безопаснее работать в лесу.")
	var pending_before_close: bool = conversation._pending_id != 0
	key_to_window(KEY_ESCAPE)
	await process_frame
	check_case("close_during_pending", pending_before_close and not conversation.is_open() \
		and conversation._pending_id == 0 and not conversation.service.busy())
	await create_timer(1.0).timeout
	check_case("closed_reply_not_in_history", conversation.history.size() == history_before)
	await reopen(player)
	await begin_message("Рад снова тебя видеть, Мирослав.")
	await wait_reply("Рад снова тебя видеть, Мирослав.")

	conversation._theme_button.grab_focus()
	key_to_window(KEY_SPACE)
	await process_frame
	var appearance_before := str(conversation.appearance)
	key_to_window(KEY_ESCAPE)
	await process_frame
	await reopen(player)
	check_case("appearance_survives_close_reopen", conversation.appearance == appearance_before)

	history_before = conversation.history.size()
	await begin_message("Поделись историей своей жизни.")
	var target: CharacterBody3D = conversation.actor
	var damage_result: Dictionary = target.call("take_hit", target.global_position + Vector3.UP, 1000.0, "sword", 6.0)
	await create_timer(0.5).timeout
	check_case("actual_NPC_death_closes_chat", bool(damage_result.get("dead", false)) \
		and bool(target.get("dead")) and not conversation.is_open() and not conversation.service.busy())
	check_case("dead_NPC_cannot_accept_reply", conversation.history.size() == history_before)
	var old_events: Array = conversation.events.duplicate(true)
	write_json("DEATH_EVENTS.json", {"events": old_events, "damage_result": damage_result})
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(output.path_join("death.png"))

	var old_component_id := conversation.get_instance_id()
	var service_id: int = conversation.service.get_instance_id()
	check_case("reload_requested", reload_current_scene() == OK)
	var deadline := Time.get_ticks_msec() + 120000
	while Time.get_ticks_msec() < deadline:
		await create_timer(1.0).timeout
		scene = current_scene
		if scene != null and bool(scene.get("preview_ready")) \
				and not (scene.get("preview_villagers60") as Array).is_empty(): break
	await create_timer(3.0).timeout
	var new_actor: CharacterBody3D = scene.get("preview_villagers60")[0]
	conversation = new_actor.get_node_or_null("NpcConversation01")
	var new_player: CharacterBody3D = scene.get("_player")
	var field: Node3D = new_actor.get_parent()
	var local_at := field.to_local(new_actor.global_position)
	local_at.x = -65.0
	local_at.y = float(field.call("terrain_height", local_at.x, local_at.z)) + 0.1
	new_actor.global_position = field.to_global(local_at)
	new_actor.set("home", new_actor.global_position)
	check_case("component_recreated_on_scene_reset", conversation != null and conversation.get_instance_id() != old_component_id)
	check_case("one_shared_service_after_reload", conversation.service.get_instance_id() == service_id \
		and root.find_children("LocalNpcModel01", "", false, false).size() == 1 and not conversation.service.busy())
	await reopen(new_player)
	await begin_message("Здравствуй! Представься, пожалуйста.")
	await wait_reply("Здравствуй! Представься, пожалуйста.")
