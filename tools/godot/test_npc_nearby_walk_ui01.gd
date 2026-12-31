extends "D:/MafioziCombat31/living_npc01_20261229/tools/godot/test_npc_preparation_ui01.gd"
## Native character-controller walk, then existing full preparation/lifecycle QA.
## Scripted camera heading and Godot forward action are not external manual play.

var first_approach: Dictionary = {}
var _walk_clock := 0
var _walk_frames: Array[float] = []

func sample_frame() -> void:
	if _walk_clock > 0:
		var now := Time.get_ticks_usec()
		if _walk_frames.size() < 8192: _walk_frames.append(float(now - _walk_clock) / 1000.0)
		_walk_clock = now
	super.sample_frame()

func before_initial_open(actor: CharacterBody3D, player: CharacterBody3D) -> void:
	var field: Node3D = actor.get_parent()
	var at := field.to_local(actor.global_position)
	at.x = -180.0
	at.y = float(field.call("terrain_height", at.x, at.z)) + 0.1
	actor.global_position = field.to_global(at)
	actor.home = actor.global_position
	actor.velocity = Vector3.ZERO
	player.global_position = actor.global_position + Vector3(0, 0.1, 22.0)
	player.velocity = Vector3.ZERO
	player.call("set_mouse_captured", true)
	var started_at := Time.get_ticks_msec()
	var start_at := player.global_position
	_walk_clock = Time.get_ticks_usec()
	Input.action_press("preview_move_forward")
	while Time.get_ticks_msec() - started_at < 15000 and player.global_position.distance_to(actor.global_position) > 2.1:
		var toward := actor.global_position - player.global_position
		player.set("_camera_yaw", atan2(-toward.x, -toward.z))
		await physics_frame
	Input.action_release("preview_move_forward")
	_walk_clock = 0
	var sorted := _walk_frames.duplicate()
	sorted.sort()
	first_approach = {"elapsed_ms": Time.get_ticks_msec() - started_at,
		"start": str(start_at), "end": str(player.global_position),
		"moved_m": start_at.distance_to(player.global_position),
		"walk_process_frames": sorted.size(),
		"walk_p95_process_frame_ms": sorted[int((sorted.size() - 1) * 0.95)] if not sorted.is_empty() else 0,
		"walk_max_process_frame_ms": sorted[-1] if not sorted.is_empty() else 0,
		"distance_to_actor_m": player.global_position.distance_to(actor.global_position),
		"prepared_before_E": conversation._prepared_once, "preparation_id_before_E": conversation._preparation_id}
	check_case("actual_controller_approach", float(first_approach.moved_m) > 10.0 and float(first_approach.distance_to_actor_m) <= 2.2, first_approach)
	# Base observer now sends the very first E; no final position teleport.

func exercise_dialogue(player: Node3D) -> void:
	check_case("first_approach_opens_via_E_without_teleport", conversation.is_open())
	if conversation.is_open():
		var state: Dictionary = conversation.current_state().duplicate(true)
		await begin_message("Кто ты?")
		var ok := await wait_reply("Кто ты?")
		write_json("NATIVE_APPROACH.json", {"scope": "Before the observer's first E: actual movement from22m using existing controller physics, forward action and scripted camera heading. Initial placement only; no final teleport, invulnerability or supplied answer. Normal model profile, cache not explicitly erased: not an isolated cold-prefix timing control. Followed by independent legacy lifecycle fixture.",
			"approach": first_approach, "state_before_typing": state, "reply_ok": ok,
			"reply": turns[-1].reply, "stats": conversation.last_stats.duplicate(true), "events": conversation.events.duplicate(true)})
	# Independent transient dialogue for the original open/cancel/death/reload QA.
	conversation.close()
	conversation.history.clear()
	conversation.last_stats.clear()
	conversation._prepared_once = false
	conversation._nearby_attempted = false
	conversation.open()
	conversation.close()
	var serial := int(conversation.service._serial)
	await create_timer(1.2).timeout
	check_case("explicit_close_does_not_restart_background", conversation._preparation_id == 0
		and not conversation.service.busy() and int(conversation.service._serial) == serial)
	conversation.nearby_preparation_enabled = false
	await super.exercise_dialogue(player)
