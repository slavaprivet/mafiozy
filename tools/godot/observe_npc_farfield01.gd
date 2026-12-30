extends "res://scripts/tests/observe_npc_chat01.gd"
## The same real castle and actors; farther spatial setup for longer conversation.
## Does not disable enemies, change health or promise a permanently safe location.

func _initialize() -> void:
	super._initialize()
	dialogue_run = true

func exercise_dialogue(player: Node3D) -> void:
	conversation.close()
	var actor: CharacterBody3D = conversation.actor
	var field: Node3D = actor.get_parent()
	var local_at := field.to_local(actor.global_position)
	local_at.x = -180.0
	local_at.y = float(field.call("terrain_height", local_at.x, local_at.z)) + 0.1
	actor.global_position = field.to_global(local_at)
	actor.home = actor.global_position
	actor.velocity = Vector3.ZERO
	player.global_position = actor.global_position + Vector3(0, 0.1, 2.1)
	player.velocity = Vector3.ZERO
	player.set_mouse_captured(true)
	conversation.open()
	await create_timer(0.5).timeout
	write_json("CONVERSATION_SPATIAL_SETUP.json", {"scope": "Actual existing actors moved to farther clearing; no AI disabled or HP altered",
		"actor_position": str(actor.global_position), "player_position": str(player.global_position),
		"npc_health": actor.health, "player_health": scene.hero_vitals.hp,
		"conversation_open": conversation.is_open()})
	checks.append({"case": "farther_spatial_setup_opens_conversation", "passed": conversation.is_open()})
	if "--npc-qa-manual=1" in OS.get_cmdline_user_args():
		write_json("MANUAL_MODE.json", {"scope": "Same genuine scene/actors and far-field setup; automatic scripted questions skipped for external Windows interaction. No health/AI changes."})
		return
	if conversation.is_open(): await super.exercise_dialogue(player)
