extends "test_npc_interactions_regression01.gd"
## Genuine gameplay/model regression plus actual production header geometry.

func send_turn(text: String) -> bool:
	var accepted := await super.send_turn(text)
	if accepted and conversation.is_open():
		var mood: Control = conversation._mood_icon
		var sizes: Array = []
		var traits_ok := true
		for icon: Control in conversation._trait_icons:
			sizes.append(str(icon.size))
			traits_ok = traits_ok and icon.size.is_equal_approx(Vector2(34, 34))
		check_case("actual_header_mood_square_and_same_size", mood.size.is_equal_approx(Vector2(34, 34)) and traits_ok,
			{"mood": str(mood.size), "traits": sizes, "appearance": conversation.appearance})
		check_case("real_visible_stream_before_completion", conversation.last_stats.get("visible_first_text_ms", -1) >= 0
			and conversation.last_stats.visible_first_text_ms < conversation.last_stats.elapsed_ms,
			conversation.last_stats.duplicate(true))
	return accepted

func exercise_dialogue(player: Node3D) -> void:
	await super.exercise_dialogue(player)
	if not conversation.is_open(): return
	for appearance: String in ["dark", "parchment"]:
		conversation.set_appearance(appearance)
		await create_timer(0.35).timeout
		var mood: Control = conversation._mood_icon
		check_case("final_header_square_" + appearance, mood.size.is_equal_approx(Vector2(34, 34)), {"size": str(mood.size)})
		await screenshot("square_header_" + appearance)
