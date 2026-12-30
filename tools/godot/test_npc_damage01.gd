extends "res://scripts/tests/observe_npc_chat01.gd"
## Full real castle scene; controlled nonlethal health API calls, not physical-hit acceptance.

func _initialize() -> void:
	super._initialize()
	dialogue_run = true

func verify(label: String, ok: bool, detail: Dictionary = {}) -> void:
	checks.append({"case": label, "passed": ok, "detail": detail})
	print("DAMAGE_CHAT01 ", JSON.stringify(checks[-1]))

func send_message(text: String) -> void:
	conversation._entry.grab_focus()
	key_to_window(KEY_A, true)
	await type_message(text)
	key_to_window(KEY_ENTER)
	await process_frame

func exercise_dialogue(player: Node3D) -> void:
	for target_kind: String in ["npc", "player"]:
		var previous_history: int = conversation.history.size()
		await send_message("Расскажи о своём ремесле и о том, как проходит рабочий день.")
		verify(target_kind + "_request_pending", conversation._pending_id != 0)
		var target: CharacterBody3D = conversation.actor
		var old_hp: float = float(target.health) if target_kind == "npc" else float(scene.hero_vitals.hp)
		var damage: Dictionary
		if target_kind == "npc":
			damage = target.take_hit(target.global_position + Vector3.UP, 5.0, "beast", 0.0)
		else:
			damage = scene.hero_vitals.apply_damage(5.0, "chest", "blunt", false)
		await create_timer(0.5).timeout
		var current_hp: float = float(target.health) if target_kind == "npc" else float(scene.hero_vitals.hp)
		verify(target_kind + "_actual_nonlethal_health_decrease", current_hp < old_hp and current_hp > 0.0,
			{"before": old_hp, "after": current_hp, "native_result": damage})
		verify(target_kind + "_damage_closes_pending_chat", not conversation.is_open() \
			and conversation._pending_id == 0 and not conversation.service.busy())
		verify(target_kind + "_damage_restores_previous_capture", bool(player.get("_free_mouse_look")))
		await create_timer(2.0).timeout
		verify(target_kind + "_interrupted_reply_not_committed", conversation.history.size() == previous_history)
		player.global_position = target.global_position + Vector3(0, 0.1, 2.1)
		player.velocity = Vector3.ZERO
		conversation.open()
		await create_timer(0.4).timeout
		verify(target_kind + "_can_reopen_at_current_health", conversation.is_open())
		if not conversation.is_open(): return
		var question := "Как тебя зовут и какое у тебя ремесло?"
		await send_message(question)
		var deadline := Time.get_ticks_msec() + 65000
		while conversation._pending_id != 0 and Time.get_ticks_msec() < deadline:
			await process_frame
		var success: bool = conversation.history.size() == previous_history + 2
		verify(target_kind + "_genuine_reply_after_reopen", success)
		if success:
			turns.append({"message": question, "reply": conversation.history[-1].content,
				"stats": conversation.last_stats, "scope": "Genuine local response after controlled nonlethal damage"})
