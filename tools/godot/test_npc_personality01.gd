extends SceneTree
const Profiles = preload("res://scripts/npc/personality01.gd")
const Conversation = preload("res://scripts/npc/conversation01.gd")
const Icon = preload("res://scripts/npc/trait_icon01.gd")
var output := ""
var checks: Array = []

func _initialize() -> void:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--traits-out="): output = argument.trim_prefix("--traits-out=")
	run.call_deferred()

func check_case(label: String, ok: bool, detail: Dictionary = {}) -> void:
	checks.append({"case": label, "passed": ok, "detail": detail})

func run() -> void:
	if output.is_empty() or FileAccess.file_exists(output):
		quit(2)
		return
	var actor: Node = load("res://scripts/trade/villager60.gd").new()
	var gui_script: Script = load("D:/MafioziCombat31/living_npc01_20261229/tools/godot/test_npc_traits_ui01.gd")
	check_case("manual_and_graphical_fixture_compiles", gui_script != null and gui_script.can_instantiate())
	var component := Conversation.new()
	component.actor = actor
	var recorded: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("D:/MafioziCombat31/living_npc01_20261229/docs/ai/LIVING_NPC01_20261229/privacy_baseline06/SEMANTICS.json"))
	var first: Dictionary = recorded.rows[0]
	var prompt: String = component._system_prompt_for(first.state_at_submit)
	check_case("accepted_miroslav_exact_prompt_preserved", prompt == str(first.payload.messages[0].content),
		{"new_sha256": prompt.sha256_text(), "old_sha256": str(first.payload.messages[0].content).sha256_text()})
	check_case("miroslav_exact_character_preserved", component.personality_profile() == Profiles.legacy())
	var combinations: Dictionary = {}
	for i: int in 128:
		var profile: Dictionary = Profiles.generate("resident:" + str(i), "Житель", 918273)
		check_case("deterministic_%d" % i, profile == Profiles.generate("resident:" + str(i), "Житель", 918273))
		check_case("independent_axes_%d" % i, profile.traits.size() == 3
			and str(profile.traits[0]) in ["gentle", "blunt"]
			and str(profile.traits[1]) in ["terse", "talkative"]
			and str(profile.traits[2]) in ["amenable", "stubborn"])
		combinations[JSON.stringify(profile.traits)] = true
	check_case("seeded_population_has_variety", combinations.size() == 8, {"combinations": combinations.size()})
	root.set_meta(Profiles.WORLD_META, {"seed": 918273, "profiles": {}})
	var original := resident("Villager_miner", "miner")
	root.add_child(original)
	var profile: Dictionary = Profiles.ensure(original)
	original.name = "renamed_after_assignment"
	check_case("assigned_profile_not_rerolled_on_rename", profile == Profiles.ensure(original))
	var dialogue := Conversation.new()
	dialogue.actor = original
	var read_once: Dictionary = dialogue.personality_profile()
	read_once.traits.clear()
	check_case("callers_cannot_mutate_actor_profile", Profiles.ensure(original) == profile)
	dialogue.free()
	original.free()
	var recreated := resident("Villager_miner", "miner")
	root.add_child(recreated)
	check_case("world_session_profile_survives_actor_recreation", Profiles.ensure(recreated) == profile)
	check_case("display_name_separate_from_miroslav", str(profile.name) == "Гордей")
	for id: String in Profiles.TRAITS:
		var icon := Icon.new()
		icon.configure(id)
		check_case("icon_tooltip_%s" % id, icon.tooltip_text.contains(str(Profiles.TRAITS[id].title))
			and icon.tooltip_text.contains(str(Profiles.TRAITS[id].description))
			and icon.custom_minimum_size == Vector2(34, 34))
		icon.free()
	var file := FileAccess.open(output, FileAccess.WRITE)
	file.store_string(JSON.stringify({"scope": "Headless profile contracts and exact saved Miroslav prompt equivalence; no model/GUI acceptance", "checks": checks}, "  "))
	var ok := checks.all(func(row: Dictionary) -> bool: return bool(row.passed))
	component.free()
	actor.free()
	recreated.free()
	print("NPC_PERSONALITY01 ", JSON.stringify({"passed": ok, "checks": checks.size()}))
	quit(0 if ok else 1)

func resident(id: String, role: String) -> Node:
	var actor: Node = load("res://scripts/trade/villager60.gd").new()
	actor.name = id
	actor.role = role
	actor.set_process(false)
	actor.set_physics_process(false)
	return actor
