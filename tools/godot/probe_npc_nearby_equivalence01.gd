extends SceneTree
class RecordedConversation extends "res://scripts/npc/conversation01.gd":
	var state: Dictionary = {}
	func current_state() -> Dictionary:
		return state.duplicate(true)

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	await create_timer(2.0).timeout # Allow scheduler to pin this short-lived child.
	var output := ""
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--equivalence-out="): output = argument.trim_prefix("--equivalence-out=")
	if output.is_empty() or FileAccess.file_exists(output):
		push_error("New equivalence output required")
		quit(1)
		return
	var baseline: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("D:/MafioziCombat31/living_npc01_20261229/docs/ai/LIVING_NPC01_20261229/MODERN_OBSERVED_CONVERSATIONS01.json"))
	var checks: Array = []
	for row: Dictionary in baseline.rows:
		var component := RecordedConversation.new()
		component.state = row.state.duplicate(true)
		component.history = row.messages.slice(1, row.messages.size() - 1).duplicate(true)
		var before := component.current_state()
		var messages := component._messages_for(str(row.question))
		var warm := component._opening_preparation_messages()
		checks.append({"case": "frozen_real_request_%d" % checks.size(),
			"passed": messages == row.messages and before == component.current_state()
				and str(warm[0].content) == str(messages[0].content)})
		component.free()
	var closed := RecordedConversation.new()
	closed.state = baseline.rows[0].state.duplicate(true)
	closed.state.erase("занятие сейчас")
	closed.state.erase("перемещение сейчас")
	var before := closed.current_state()
	closed._opening_preparation_messages()
	checks.append({"case": "forecast_does_not_change_closed_actor_state", "passed": closed.current_state() == before})
	closed.free()
	var fixture: Script = load("D:/MafioziCombat31/living_npc01_20261229/tools/godot/test_npc_nearby_walk_ui01.gd")
	checks.append({"case": "native_walk_fixture_compiles", "passed": fixture != null and fixture.can_instantiate()})
	var passed := checks.size() == 26 and checks.all(func(check: Dictionary) -> bool: return bool(check.passed))
	var file := FileAccess.open(output, FileAccess.WRITE)
	file.store_string(JSON.stringify({"scope": "Offline invariant against24 frozen real production request contexts: real prompts/history unchanged; preparation forecast cannot change actual state. No model replies or live-world acceptance.", "checks": checks, "passed": passed,
		"conversation_sha256": FileAccess.get_sha256("res://scripts/npc/conversation01.gd")}, "  "))
	quit(0 if passed else 1)
