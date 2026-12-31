extends SceneTree
const Profiles = preload("res://scripts/npc/personality01.gd")
const Service = preload("res://scripts/npc/local_model01.gd")
class Recorded extends "res://scripts/npc/conversation01.gd":
	var profile: Dictionary = {}
	var observed: Dictionary = {}
	func personality_profile() -> Dictionary: return profile.duplicate(true)
	func current_state() -> Dictionary: return observed.duplicate(true)

var output := ""
var checks: Array = []
func _initialize() -> void:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--context-out="): output = argument.trim_prefix("--context-out=")
	run.call_deferred()
func check_case(label: String, ok: bool) -> void:
	checks.append({"case": label, "passed": ok})
func run() -> void:
	await create_timer(2.0).timeout
	if output.is_empty() or FileAccess.file_exists(output): quit(2); return
	var base := "D:/MafioziCombat31/living_npc01_20261229/docs/ai/LIVING_NPC01_20261229/"
	var recorded: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(base + "interactions_gui04/INTERACTIONS.json"))
	var compared: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(base + "DYNAMIC_CONTEXT03.json"))
	var component := Recorded.new()
	component.interactions_enabled = true
	for seed_value: int in 256:
		component.profile = Profiles.generate("resident01:Villager_warrior", "Ратмир", seed_value)
		if component.profile.traits == ["blunt", "talkative", "amenable"]: break
	for index: int in 5:
		var original: Dictionary = recorded.rows[index + 2]
		component.observed = original.state_before.duplicate(true)
		component.history = original.payload.messages.slice(1, original.payload.messages.size() - 1).duplicate(true)
		var actual: Array = component._messages_for(str(original.text))
		var expected: Array = JSON.parse_string(compared.rows[index].wire).messages
		check_case("production_matches_real_tested_wire_%d" % index, actual == expected)
	var system_before: String = component.system_prompt()
	component.observed["здоровье"] = 71.0
	component.observed["договорённость о движении"] = "follow"
	component.observed["отношение к собеседнику"] = "Раздражён"
	check_case("system_stable_when_actual_state_changes", component.system_prompt() == system_before)
	var messages: Array = component._messages_for("Как ты?")
	check_case("current_snapshot_not_stale", JSON.parse_string(messages[-1].content)["сведения"] == component.observed)
	check_case("sole_initial_system", messages.filter(func(m: Dictionary) -> bool: return m.role == "system").size() == 1)
	var combinations: Dictionary = {}
	for seed_value: int in 64:
		component.profile = Profiles.generate("resident01:Villager_warrior", "Ратмир", seed_value)
		var key := str(component.profile.traits)
		if combinations.has(key): continue
		combinations[key] = true
		for sample: String in ["я".repeat(800), '"'.repeat(800), "\\".repeat(800), "\n".repeat(800)]:
			component.history.clear()
			for i: int in 6:
				component.history.append({"role": "user" if i % 2 == 0 else "assistant", "content": "а".repeat(500)})
			var history_before := component.history.duplicate(true)
			messages = component._messages_for(sample)
			var chars := 0
			for message: Dictionary in messages: chars += str(message.content).length()
			check_case("escaped_input_fits_" + key + "_" + str(sample.unicode_at(0)), chars <= Service.MAX_CONTEXT_CHARS
				and messages.size() <= 14 and component.history == history_before
				and JSON.parse_string(messages[-1].content)["слова собеседника"] == sample
				and JSON.parse_string(messages[-1].content)["сведения"] == component.observed)
	check_case("all_eight_profiles_exercised", combinations.size() == 8)
	var regression: Script = load("D:/MafioziCombat31/living_npc01_20261229/tools/godot/test_npc_interactions_regression01.gd")
	check_case("graphical_regression_compiles", regression != null and regression.can_instantiate())
	component.free()
	var passed: bool = checks.all(func(row: Dictionary) -> bool: return bool(row.passed))
	var file := FileAccess.open(output, FileAccess.WRITE)
	file.store_string(JSON.stringify({"scope": "Recorded wire equality and bounded serialization contracts; no model/gameplay acceptance.", "checks": checks, "passed": passed}, "  "))
	quit(0 if passed else 1)
