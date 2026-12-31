extends "D:/MafioziCombat31/living_npc01_20261229/tools/godot/test_npc_lifecycle01.gd"
## Existing three residents, assigned profiles, real GUI and real local replies.
var trait_rows: Array = []

func source_pins() -> Dictionary:
	var pins := super.source_pins()
	for path: String in ["res://scripts/npc/personality01.gd", "res://scripts/npc/trait_icon01.gd"]:
		pins[path] = FileAccess.get_sha256(path)
	return pins

func before_initial_open(_actor: CharacterBody3D, player: CharacterBody3D) -> void:
	await physics_frame
	for index: int in (scene.preview_villagers60 as Array).size():
		var actor: CharacterBody3D = scene.preview_villagers60[index]
		var at := Vector3(366 + 9 * index, 0, 580)
		var hit: Dictionary = actor.get_world_3d().direct_space_state.intersect_ray(
			PhysicsRayQueryParameters3D.create(at + Vector3.UP * 30, at - Vector3.UP * 20, 1))
		check_case("existing_ground_%d" % index, not hit.is_empty())
		if hit.is_empty(): return
		actor.global_position = hit.position + Vector3.UP * 0.1
		actor.home = actor.global_position
		actor.velocity = Vector3.ZERO
	player.global_position = conversation.actor.global_position + Vector3(0, 0.1, 2.1)
	player.velocity = Vector3.ZERO

func exercise_dialogue(player: Node3D) -> void:
	if "--npc-qa-manual=1" in OS.get_cmdline_user_args():
		var residents: Array = []
		for actor: Node3D in scene.preview_villagers60:
			var chat: Node = actor.get_node("NpcConversation01")
			residents.append({"profile": chat.personality_profile(), "position": str(actor.global_position)})
		write_json("TRAITS_MANUAL.json", {"scope": "Same existing three residents on actual ground; automatic messages disabled for user exploration. No HP/AI changes.", "residents": residents})
		return
	var shared_service_id: int = conversation.service.get_instance_id()
	var last_expected := ""
	for index: int in (scene.preview_villagers60 as Array).size():
		if not last_expected.is_empty() and not conversation.history.is_empty() \
			and str(conversation.history[-2].content) != last_expected:
			write_json("MANUAL_TAKEOVER.json", {"scope": "Unexpected manual turn: automatic input stopped, window left alone"})
			return
		if index > 0:
			conversation.close()
			conversation = scene.preview_villagers60[index].get_node("NpcConversation01")
			await reopen(player)
		var profile: Dictionary = conversation.personality_profile()
		check_case("shared_service_%d" % index, conversation.service.get_instance_id() == shared_service_id)
		check_case("three_trait_icons_%d" % index, conversation._trait_icons.size() == 3)
		var row := {"actor": str(conversation.actor.get_path()), "profile": profile,
			"state": conversation.current_state().duplicate(true), "questions": []}
		for appearance: String in ["dark", "parchment"]:
			conversation.set_appearance(appearance)
			await create_timer(0.15).timeout
			var icon: Control = conversation._trait_icons[0]
			check_case("icon_header_position_%d_%s" % [index, appearance], icon.get_global_rect().position.y < 100
				and icon.get_global_rect().position.x > 150)
			var motion := InputEventMouseMotion.new()
			motion.position = icon.get_global_rect().get_center()
			motion.global_position = motion.position
			conversation._window.push_input(motion)
			await create_timer(0.85).timeout
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(output.path_join("traits_%d_%s.png" % [index, appearance]))
			motion = InputEventMouseMotion.new()
			motion.position = Vector2(30, 450)
			conversation._window.push_input(motion)
		conversation.set_appearance("dark")
		for question: String in ["Привет. Как тебя зовут и как ты относишься к незнакомцам?",
			"Расскажи о своём ремесле. Что тебе нравится в нём?",
			"Хочу позвать тебя в дорогу. Чем тебя можно убедить?"]:
			if not conversation.is_open(): return
			await begin_message(question)
			var payload: Variant = JSON.parse_string(conversation.service._payload)
			var ok := await wait_reply(question)
			row.questions.append({"question": question, "reply": turns[-1].reply,
				"ok": ok, "payload": payload, "stats": conversation.last_stats.duplicate(true)})
			write_json("TRAITS_DIALOGUES.json", {"scope": "Actual assigned resident profiles, icons and genuine SSE; no scripted NPC replies. No manual acceptance or statistical proof of style.",
				"completed_residents": trait_rows, "current": row})
			if not ok: return # Includes real manual interaction; never type over it.
			last_expected = question
			await create_timer(1.0).timeout
		check_case("profile_unchanged_after_dialogue_%d" % index, profile == conversation.personality_profile())
		trait_rows.append(row)
		write_json("TRAITS_DIALOGUES.json", {"scope": "Actual assigned resident profiles, icons and genuine SSE; no scripted NPC replies. No manual acceptance or statistical proof of style.", "completed_residents": trait_rows})
	check_case("three_real_residents_nine_replies", trait_rows.size() == 3)

func type_message(text: String) -> void:
	conversation._entry.grab_focus()
	await process_frame
	for i: int in text.length():
		var press := InputEventKey.new()
		press.pressed = true
		press.unicode = text.unicode_at(i)
		conversation._window.push_input(press)
		var release := press.duplicate() as InputEventKey
		release.pressed = false
		conversation._window.push_input(release)
		await process_frame

func write_json(filename: String, data: Dictionary) -> void:
	if filename == "OBSERVATION.json" and is_instance_valid(scene):
		var histories: Array = []
		for actor: Node in scene.preview_villagers60:
			var chat: Node = actor.get_node_or_null("NpcConversation01")
			if chat == null: continue
			histories.append({"profile": chat.personality_profile(), "history": chat.history.duplicate(true),
				"last_stats": chat.last_stats.duplicate(true), "open": chat.is_open()})
		data["resident_dialogues"] = histories
		data["history_scope"] = "Bounded transient histories per resident, not a full durable transcript"
	super.write_json(filename, data)
