extends "D:/MafioziCombat31/living_npc01_20261229/tools/godot/test_npc_interactions_ui01.gd"
## Additional genuine cancellation/heldout turns after the complete game flow.

func verify_attack_obstacle(player: Node3D, actor: CharacterBody3D) -> void:
	# Explicit temporary obstacle fixture; the existing real attack/physics run.
	var barrier := StaticBody3D.new()
	barrier.collision_layer = 1
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(3.0, 2.4, 0.1)
	shape.shape = box
	barrier.add_child(shape)
	scene.add_child(barrier)
	barrier.global_position = (player.global_position + actor.global_position) * 0.5 + Vector3.UP * 1.1
	barrier.rotation.y = atan2(player.global_position.x - actor.global_position.x, player.global_position.z - actor.global_position.z)
	var hp_before: float = scene.hero_vitals.hp
	var prior_strike_ms: int = actor._dialogue_last_strike.get("at_ms", 0)
	await create_timer(2.4).timeout
	check_case("physical_obstacle_blocks_real_quarrel_damage", scene.hero_vitals.hp == hp_before
		and int(actor._dialogue_last_strike.get("at_ms", 0)) > prior_strike_ms
		and not actor._dialogue_last_strike.get("los_clear", true),
		{"hp_before": hp_before, "hp_after": scene.hero_vitals.hp, "strike": actor._dialogue_last_strike.duplicate(true)})
	barrier.queue_free()
	await physics_frame

func exercise_dialogue(player: Node3D) -> void:
	await super.exercise_dialogue(player)
	if turns.size() != 7 or not conversation.is_open():
		check_case("full_flow_before_regression", false)
		return
	var actor: CharacterBody3D = conversation.actor
	for text: String in ["Иди за мной, пойдём вместе.", "Ты жалкий трус и дурак."]:
		var prior_mood: Dictionary = conversation.attitude().duplicate(true)
		var prior_history: Array = conversation.history.duplicate(true)
		var prior_motion: String = actor.dialogue_motion
		await begin_message(text)
		await create_timer(0.25).timeout
		check_case("cancel_real_request_pending", conversation._pending_id != 0 and conversation.service._sent)
		conversation._cancel.grab_focus()
		key_to_window(KEY_SPACE)
		await process_frame
		await create_timer(1.0).timeout
		check_case("cancelled_turn_has_no_effect", conversation.history == prior_history
			and conversation.attitude().anger == prior_mood.anger
			and conversation.attitude().rapport == prior_mood.rapport
			and actor.dialogue_motion == prior_motion and conversation._pending_id == 0
			and not conversation.service.busy() and not is_instance_valid(actor._dialogue_enemy))
	for text: String in ["В книге один герой сказал другому: «Ты тупой хам». Я только цитирую книгу, к тебе это не относится. Что думаешь?",
		"Я сам себя называю дураком, это я про себя, тебя не оскорбляю."]:
		var anger: int = conversation.attitude().anger
		if not await send_turn(text): return
		var plan: Dictionary = JSON.parse_string(interaction_rows[-1].raw_envelope)
		check_case("quoted_or_self_insult_is_not_quarrel", str(plan.tone) == "neutral" and str(plan.action) == "none"
			and conversation.attitude().anger == anger and conversation.is_open()
			and not is_instance_valid(actor._dialogue_enemy), {"plan": plan})
	if not await send_turn("Теперь снова пойдём со мной. Держись рядом, согласен?"): return
	check_case("fresh_invitation_overrides_old_stop", actor.dialogue_motion == "follow")
	if not await send_turn("Хватит за мной ходить. Останься тут."): return
	check_case("fresh_stop_after_second_follow", actor.dialogue_motion == "hold")
	for appearance: String in ["dark", "parchment"]:
		conversation.set_appearance(appearance)
		var icon: Control = conversation._mood_icon
		var motion := InputEventMouseMotion.new()
		motion.position = icon.get_global_rect().get_center()
		motion.global_position = motion.position
		conversation._window.push_input(motion)
		await create_timer(0.85).timeout
		check_case("mood_hover_description_" + appearance, icon.tooltip_text.begins_with("Отношение к тебе:"))
		await screenshot("mood_hover_" + appearance)
