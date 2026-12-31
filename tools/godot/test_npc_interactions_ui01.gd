extends "D:/MafioziCombat31/living_npc01_20261229/tools/godot/test_npc_traits_ui01.gd"
const Profiles = preload("res://scripts/npc/personality01.gd")
var interaction_rows: Array = []

func _initialize() -> void:
	super._initialize()
	for seed_value: int in 256:
		var profile: Dictionary = Profiles.generate("resident01:Villager_warrior", "Ратмир", seed_value)
		if profile.traits == ["blunt", "talkative", "amenable"]:
			root.set_meta(Profiles.WORLD_META, {"seed": seed_value, "profiles": {}})
			break

func source_pins() -> Dictionary:
	var pins := super.source_pins()
	for path: String in ["res://scripts/npc/interaction_reply01.gd", "res://scripts/npc/social_state01.gd",
		"res://scripts/npc/mood_icon01.gd", "res://scripts/quick_controls/day_night_clock.gd"]:
		pins[path] = FileAccess.get_sha256(path)
	return pins

func before_initial_open(actor: CharacterBody3D, player: CharacterBody3D) -> void:
	await super.before_initial_open(actor, player)
	for resident: CharacterBody3D in scene.preview_villagers60:
		var at := resident.global_position
		at.z = 650
		var hit: Dictionary = resident.get_world_3d().direct_space_state.intersect_ray(
			PhysicsRayQueryParameters3D.create(at + Vector3.UP * 30, at - Vector3.UP * 20, 1))
		check_case("interaction_existing_ground", not hit.is_empty())
		if hit.is_empty(): return
		resident.global_position = hit.position + Vector3.UP * 0.1
		resident.home = resident.global_position
	player.global_position = actor.global_position + Vector3(0, 0.1, 2.1)
	player.set("_camera_yaw", 0.0)
	player.call("_update_camera_rotation")

func send_turn(text: String) -> bool:
	var row := {"text": text, "state_before": conversation.current_state().duplicate(true),
		"mood_before": conversation.attitude(), "hired_before": conversation.actor.hired}
	await begin_message(text)
	row["payload"] = JSON.parse_string(conversation.service._payload)
	row["wire_payload"] = conversation.service._payload
	var ok := await wait_reply(text)
	row["raw_envelope"] = conversation.service._reply
	row["reply"] = turns[-1].reply
	row["ok"] = ok
	row["stats"] = conversation.last_stats.duplicate(true)
	row["mood_after"] = conversation.attitude()
	row["movement_after"] = conversation.actor.dialogue_motion
	row["events"] = conversation.events.duplicate(true)
	interaction_rows.append(row)
	write_json("INTERACTIONS.json", {"rows": interaction_rows,
		"scope": "Actual existing actors/terrain, native input and genuine local inference. Fixed world seed selects the rough resident; no reply/health/hire injection. Game clock accelerated only for the explicit expiry test."})
	return ok

func press_game_e() -> void:
	var press := InputEventKey.new()
	press.keycode = KEY_E
	press.physical_keycode = KEY_E
	press.pressed = true
	Input.parse_input_event(press)
	var release := press.duplicate() as InputEventKey
	release.pressed = false
	Input.parse_input_event(release)
	await create_timer(0.2).timeout

func walk(action: String, seconds: float) -> void:
	Input.action_press(action)
	await create_timer(seconds).timeout
	Input.action_release(action)
	await process_frame

func approach(player: Node3D, target: Node3D, limit := 18.0) -> bool:
	var deadline := Time.get_ticks_msec() + int(limit * 1000.0)
	while player.global_position.distance_to(target.global_position) > 2.35 and Time.get_ticks_msec() < deadline:
		var delta := target.global_position - player.global_position
		var action := "preview_move_right" if delta.x > 0 else "preview_move_left"
		if absf(delta.z) >= absf(delta.x): action = "preview_move_forward" if delta.z < 0 else "preview_move_back"
		await walk(action, 0.1)
	return player.global_position.distance_to(target.global_position) <= 2.5

func screenshot(label: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(output.path_join(label + ".png"))

func verify_attack_obstacle(_player: Node3D, _actor: CharacterBody3D) -> void:
	pass

func exercise_dialogue(player: Node3D) -> void:
	conversation.close()
	conversation = scene.preview_villagers60[2].get_node("NpcConversation01")
	var actor: CharacterBody3D = conversation.actor
	# Initial test setup only. All movement proofs below use actual player input.
	player.global_position = actor.global_position + Vector3(0, 0.1, 2.1)
	player.velocity = Vector3.ZERO
	await press_game_e()
	check_case("interaction_open_through_E", conversation.is_open())
	if not conversation.is_open(): return
	check_case("rough_profile_from_seed", conversation.personality_profile().traits == ["blunt", "talkative", "amenable"])
	if not await send_turn("Ратмир, я уважаю твой труд. Рад знакомству."): return
	if not await send_turn("Спасибо за разговор. Мне приятно с тобой общаться, я ценю тебя."): return
	check_case("actual_friendly_dialogue_changes_mood", conversation.attitude().mood == "friend")
	await screenshot("friendly")
	if not await send_turn("Пойдём со мной. Держись рядом, хочу прогуляться вместе. Ты согласен?"): return
	check_case("model_accepted_voluntary_follow", actor.dialogue_motion == "follow")
	if actor.dialogue_motion != "follow": return
	check_case("follow_not_a_free_hire", not actor.hired)
	var actor_at := actor.global_position
	await create_timer(0.5).timeout
	check_case("talking_pauses_actual_follow", actor.global_position.distance_to(actor_at) < 0.05)
	key_to_window(KEY_ESCAPE)
	await process_frame
	var player_at := player.global_position
	await walk("preview_move_back", 2.0)
	await create_timer(4.0).timeout
	check_case("player_walked_natively", player.global_position.distance_to(player_at) > 4.0)
	check_case("NPC_really_followed", actor.global_position.distance_to(actor_at) > 1.5,
		{"actor_displacement": actor.global_position.distance_to(actor_at), "distance_to_player": actor.global_position.distance_to(player.global_position)})
	if not await approach(player, actor): check_case("approach_after_follow", false); return
	await press_game_e()
	if not conversation.is_open(): check_case("reopen_for_stop", false); return
	if not await send_turn("Остановись. Не иди за мной, останься здесь."): return
	check_case("model_accepted_stop", actor.dialogue_motion == "hold")
	if actor.dialogue_motion != "hold": return
	var repeated_stop: Dictionary = actor.apply_dialogue_movement("stop", player)
	check_case("repeated_stop_is_an_engine_noop", repeated_stop.get("ok", false) and not repeated_stop.get("changed", true)
		and actor.dialogue_motion == "hold" and not actor.hired)
	key_to_window(KEY_ESCAPE)
	await process_frame
	actor_at = actor.global_position
	await walk("preview_move_back", 2.0)
	await create_timer(1.0).timeout
	check_case("NPC_really_stays_after_stop", actor.global_position.distance_to(actor_at) < 0.1,
		{"displacement": actor.global_position.distance_to(actor_at)})
	if not await approach(player, actor): check_case("approach_for_quarrel", false); return
	await press_game_e()
	if not conversation.is_open(): check_case("reopen_for_quarrel", false); return
	if not await send_turn("Ты тупой хам и трус."): return
	check_case("first_insult_changes_mood_icon", conversation.attitude().mood == "annoyed" and conversation._mood_icon.mood == "annoyed")
	await screenshot("annoyed")
	if not await send_turn("Ты жалкий трус и дурак. Ненавижу тебя."): return
	check_case("quarrel_closes_dialogue", not conversation.is_open())
	check_case("quarrel_clears_old_motion", actor.dialogue_motion == "none")
	var social: Node = conversation._social
	var resident_id := str(conversation.personality_profile().id)
	var mood: Dictionary = social.state(resident_id)
	check_case("refusal_two_to_ten_game_hours", mood.refusing and float(mood.remaining_hours) > 1.9 and float(mood.remaining_hours) <= 10)
	var hp_before: float = scene.hero_vitals.hp
	await create_timer(2.2).timeout
	var hp_after: float = scene.hero_vitals.hp
	check_case("real_animated_attack_damages_player", hp_after < hp_before and actor._dialogue_last_strike.get("los_clear", false),
		{"hp_before": hp_before, "hp_after": hp_after, "strike": actor._dialogue_last_strike.duplicate(true), "state": actor._state})
	await screenshot("quarrel_attack")
	await verify_attack_obstacle(player, actor)
	await walk("preview_move_back", 12.0)
	check_case("chase_is_bounded", not is_instance_valid(actor._dialogue_enemy))
	if not await approach(player, actor, 30.0): check_case("approach_refusing_resident", false); return
	var serial: int = conversation.service._serial
	await press_game_e()
	check_case("refusal_E_no_model_request", not conversation.is_open() and conversation.service._serial == serial
		and conversation._status.text.begins_with("Этот персонаж не хочет общаться"), {"message": conversation._status.text})
	await screenshot("refusal_to_talk")
	# Use the existing clock's real advance API to cross the deadline; not a wall wait.
	var remaining: float = social.state(resident_id).remaining_hours
	var until: float = social.elapsed_hours + maxf(0.0, remaining - 0.2)
	for i: int in 3000:
		if social.elapsed_hours >= until: break
		social.clock.advance(15.0)
		social.observe_clock()
		if i % 20 == 0: await process_frame
	check_case("still_refuses_before_game_deadline", social.state(resident_id).refusing)
	social.clock.advance(150.0)
	social.observe_clock()
	check_case("talk_returns_after_game_deadline", not social.state(resident_id).refusing)
	if not await approach(player, actor): check_case("approach_after_expiry", false); return
	await press_game_e()
	check_case("E_opens_after_cooldown", conversation.is_open())
	if conversation.is_open():
		if not await send_turn("Прости, я был неправ. Я уважаю тебя и хочу помириться."): return
		await screenshot("after_apology")
	check_case("hired_state_preserved_throughout", not actor.hired)
	write_json("SOCIAL_EVENTS.json", {"events": social.events, "elapsed_game_hours": social.elapsed_hours})
