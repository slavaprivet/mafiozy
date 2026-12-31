extends "D:/MafioziCombat31/living_npc01_20261229/tools/godot/test_npc_preparation_ui01.gd"
## Same auto-open path as normal QA launcher, no walking/preparation wait added.

func exercise_dialogue(player: Node3D) -> void:
	var before := {"state": conversation.current_state().duplicate(true),
		"prepared_before_typing": conversation._prepared_once,
		"preparation_id": conversation._preparation_id,
		"events": conversation.events.duplicate(true)}
	var question := "Представься, пожалуйста."
	await begin_message(question)
	var ok := await wait_reply(question)
	write_json("IMMEDIATE_FIRST.json", {"scope": "Actual castle, observer's normal auto-open first E and immediate native text entry. No extra walk/wait or injected reply. Fresh-model identity must be corroborated externally. No universal latency or semantic acceptance.",
		"before": before, "reply_ok": ok, "reply": turns[-1].reply,
		"stats": conversation.last_stats.duplicate(true), "events": conversation.events.duplicate(true)})
	if "--first-only" in OS.get_cmdline_user_args(): return
	# Independent transient dialogue for inherited real cancel/death/reload QA.
	conversation.nearby_preparation_enabled = false
	conversation.close()
	conversation.history.clear()
	conversation.last_stats.clear()
	conversation._prepared_once = false
	await super.exercise_dialogue(player)
