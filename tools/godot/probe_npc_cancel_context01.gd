extends "D:/MafioziCombat31/living_npc01_20261229/tools/godot/probe_npc_immediate_first_ui01.gd"
## Capture exact preparation/foreground payloads in the existing real GUI lifecycle.
## No changed movement, generated replies, model parameters or timing delays.
var context_rows: Array = []

func begin_message(text: String) -> void:
	var before: Variant = JSON.parse_string(conversation.service._payload)
	var row := {"message": text, "at_ms": Time.get_ticks_msec(),
		"preparing_before_typing": conversation.service._preparing,
		"preparation_id": conversation._preparation_id,
		"payload_before_typing": before,
		"state_before_typing": conversation.current_state().duplicate(true)}
	await super.begin_message(text)
	var after: Variant = JSON.parse_string(conversation.service._payload)
	row["payload_after_submit"] = after
	row["state_after_submit"] = conversation.current_state().duplicate(true)
	if before is Dictionary and after is Dictionary:
		row["system_equal"] = before.messages[0].content == after.messages[0].content
		row["system_before_sha256"] = str(before.messages[0].content).sha256_text()
		row["system_after_sha256"] = str(after.messages[0].content).sha256_text()
	context_rows.append(row)
	write_json("CANCEL_CONTEXT.json", {"rows": context_rows, "scope": "Exact payloads captured from actual shared service; real graphical native-input lifecycle, no reply substitution"})

func wait_reply(text: String) -> bool:
	var ok: bool = await super.wait_reply(text)
	if not context_rows.is_empty():
		context_rows[-1]["reply_ok"] = ok
		context_rows[-1]["stats"] = conversation.last_stats.duplicate(true)
		write_json("CANCEL_CONTEXT.json", {"rows": context_rows, "scope": "Exact payloads captured from actual shared service; real graphical native-input lifecycle, no reply substitution"})
	return ok
