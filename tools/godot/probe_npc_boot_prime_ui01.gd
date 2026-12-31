extends "D:/MafioziCombat31/living_npc01_20261229/tools/godot/probe_npc_immediate_first_ui01.gd"
## Diagnostic only: prepare the upcoming woodcutter's default profile before
## constructing the world. The actual first actor/state must match the forecast.
var forecast_sha := ""

func _initialize() -> void:
	super._initialize()
	if "--prime-before-scene" not in OS.get_cmdline_user_args(): return
	var actor: Node = load("res://scripts/trade/villager60.gd").new()
	var profile: Node = load("res://scripts/npc/conversation01.gd").new()
	profile.actor = actor
	var messages: Array = profile._opening_preparation_messages()
	forecast_sha = str(messages[0].content).sha256_text()
	var service: Node = load("res://scripts/npc/local_model01.gd").new()
	service.name = "LocalNpcModel01"
	root.add_child(service)
	var submitted: Dictionary = service.prepare(messages)
	write_json("BOOT_PRIME.json", {"scope": "Default-profile forecast only, not a world NPC or fabricated response. Same actual service/model. Existing two-second observer startup timer unchanged.",
		"at_ms": Time.get_ticks_msec(), "messages": messages, "system_sha256": forecast_sha, "submitted": submitted})
	profile.free()
	actor.free()

func exercise_dialogue(player: Node3D) -> void:
	if not forecast_sha.is_empty():
		var actual: Array = conversation._messages_for("Представься, пожалуйста.")
		var matches: bool = forecast_sha == str(actual[0].content).sha256_text()
		check_case("forecast_matches_actual_first_actor_context", matches)
		write_json("FORECAST_MATCH.json", {"passed": matches, "forecast_sha256": forecast_sha,
			"actual_sha256": str(actual[0].content).sha256_text()})
	await super.exercise_dialogue(player)
