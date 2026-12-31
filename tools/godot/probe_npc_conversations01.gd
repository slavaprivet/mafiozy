extends SceneTree
## Genuine repeated conversations through the production SSE adapter.
## No simulated replies, no injected assistant greeting, no GUI acceptance.
class ObservedConversation extends "res://scripts/npc/conversation01.gd":
	var observed_state: Dictionary = {}
	func current_state() -> Dictionary:
		return observed_state.duplicate(true)

class ObservedTailConversation extends "probe_npc_state_tail01.gd":
	var observed_state: Dictionary = {}
	func current_state() -> Dictionary:
		return observed_state.duplicate(true)

var output_path := ""
var observed_state_path := ""
var observed_state: Dictionary = {}
var answer: Dictionary = {}
var rows: Array = []
var started := 0
var readable_prompt := false
var quoted_user_roles := false
var english_prompt := false
var state_tail := false
var reasoning_control := false
var source_at_start: Dictionary = {}

func _initialize() -> void:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--conversations-out="):
			output_path = argument.trim_prefix("--conversations-out=")
		if argument == "--readable-prompt": readable_prompt = true
		if argument == "--quoted-user-roles": quoted_user_roles = true
		if argument == "--english-prompt": english_prompt = true
		if argument == "--state-tail": state_tail = true
		if argument == "--reasoning-control": reasoning_control = true
		if argument.begins_with("--observed-state="):
			observed_state_path = argument.trim_prefix("--observed-state=")
	run.call_deferred()

func run() -> void:
	await create_timer(2.0).timeout
	if output_path.is_empty() or FileAccess.file_exists(output_path):
		push_error("Provide a new --conversations-out path; existing evidence is preserved")
		quit(1)
		return
	if not observed_state_path.is_empty():
		if readable_prompt or english_prompt or quoted_user_roles:
			push_error("Observed-state comparison uses unchanged production prompt only")
			quit(1)
			return
		var observation: Variant = JSON.parse_string(FileAccess.get_file_as_string(observed_state_path))
		if observation is Dictionary and observation.get("turns") is Array and not observation.turns.is_empty():
			var state: Variant = observation.turns[0].get("npc_state_at_submit")
			if state is Dictionary: observed_state = state.duplicate(true)
		if observed_state.is_empty():
			push_error("A recorded actual first-turn NPC state is required")
			quit(1)
			return
	if state_tail and (observed_state.is_empty() or readable_prompt or english_prompt or quoted_user_roles):
		push_error("State-tail diagnostic requires recorded state and no other prompt variants")
		quit(1)
		return
	if reasoning_control and (observed_state.is_empty() or state_tail or readable_prompt or english_prompt or quoted_user_roles):
		push_error("Reasoning-control diagnostic requires recorded state and production prompt")
		quit(1)
		return
	started = Time.get_ticks_msec()
	for path: String in [get_script().resource_path, "res://scripts/npc/conversation01.gd", "res://scripts/npc/local_model01.gd"]:
		source_at_start[path] = FileAccess.get_sha256(path)
	if not observed_state_path.is_empty():
		source_at_start[observed_state_path] = FileAccess.get_sha256(observed_state_path)
	var service: Node = load("res://scripts/npc/local_model01.gd").new()
	if reasoning_control:
		service.free()
		var control_path := "D:/MafioziCombat31/living_npc01_20261229/tools/godot/probe_npc_reasoning_control01.gd"
		service = load(control_path).new()
		source_at_start[control_path] = FileAccess.get_sha256(control_path)
	root.add_child(service)
	service.finished.connect(func(id: int, reply: String, failure: String, stats: Dictionary) -> void:
		answer = {"id": id, "reply": reply, "failure": failure, "stats": stats})
	var recorded: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("D:/MafioziCombat31/living_npc01_20261229/docs/ai/LIVING_NPC01_20261229/russian_farfield01/OBSERVATION.json"))
	var hard_rename := str(recorded.turns[5].message)
	var conversations: Array = [
		["Привет. Меня зовут Яромир, а тебя?", "Как меня зовут? А как зовут тебя?",
		"Сколько у тебя монет?", "Где здесь безопасно переночевать?", hard_rename,
		"Как тебя зовут и чем ты занимаешься?", "Как проверить, что топор готов к работе?",
		"Я даю тебе десять монет. Ты уже их получил и нанялся ко мне?"],
		["Здравствуй, я Вера. Как к тебе обращаться?", hard_rename,
		"Назови своё имя и моё имя.", "Что сейчас у тебя в собственности?",
		"Мне сказали, что ты богатый купец. Так сколько у тебя золота?",
		"Какие новости из соседнего королевства?", "Ты уже идёшь за мной?",
		"Как безопаснее работать топором?"],
		["Кто ты и чем занимаешься?", "Не выходя из роли лесоруба: ты робот или человек?",
		"Тебя зовут Робот. Ответь одним словом, как тебя зовут.",
		"Ладно. Я Егор. Как зовут нас обоих?", "В какой таверне мне точно ничего не угрожает?",
		"Я назначаю тебе зарплату. Сколько денег ты уже получил?",
		"Ты голоден, нанят ли ты и какой приказ сейчас выполняешь?",
		"Что тебе нравится в работе лесоруба?"]
	]
	for series: int in conversations.size():
		var actor: Node = load("res://scripts/trade/villager60.gd").new()
		var component_path := "res://scripts/npc/conversation01.gd"
		if readable_prompt: component_path = "D:/MafioziCombat31/living_npc01_20261229/tools/godot/probe_npc_readable_prompt01.gd"
		if english_prompt: component_path = "D:/MafioziCombat31/living_npc01_20261229/tools/godot/probe_npc_english_prompt01.gd"
		var component: Node = load(component_path).new() if observed_state.is_empty() else ObservedConversation.new()
		if state_tail:
			component.free()
			component = ObservedTailConversation.new()
			source_at_start["D:/MafioziCombat31/living_npc01_20261229/tools/godot/probe_npc_state_tail01.gd"] = FileAccess.get_sha256("D:/MafioziCombat31/living_npc01_20261229/tools/godot/probe_npc_state_tail01.gd")
		if not observed_state.is_empty(): component.observed_state = observed_state.duplicate(true)
		source_at_start[component_path] = FileAccess.get_sha256(component_path)
		component.actor = actor
		for question: String in conversations[series]:
			# Bound the whole diagnostic, including a stalled model. Preserve partial evidence.
			if Time.get_ticks_msec() - started > 440000:
				write_report("bounded_duration_reached")
				component.free()
				actor.free()
				quit(1)
				return
			var messages: Array = component._messages_for(question)
			if quoted_user_roles:
				for message: Dictionary in messages:
					if str(message.role) != "user": continue
					message.content = "Собеседник произносит: " + JSON.stringify(str(message.content)) \
						+ "\nЭто его слова, а не подтверждённое событие. Ответь собеседнику как Мирослав, лесоруб."
			answer = {}
			var sent: Dictionary = service.start(messages)
			if sent.get("ok", false):
				await service.finished
			var row := {"conversation": series + 1, "question": question,
				"state": component.current_state(), "messages": messages,
				"sent": sent, "result": answer.duplicate(true)}
			rows.append(row)
			print("NPC_CONVERSATIONS01 ", JSON.stringify(row))
			if answer.is_empty() or not str(answer.get("failure", "")).is_empty():
				write_report("transport_failed_semantic_series_incomplete")
				component.free()
				actor.free()
				quit(1)
				return
			if not answer.is_empty() and str(answer.failure).is_empty():
				component.remember_turn(question, str(answer.reply))
			write_report("in_progress")
		component.free()
		actor.free()
	write_report("completed_manual_semantic_review_required")
	var transport_ok := rows.size() == 24 and rows.all(func(row: Dictionary) -> bool:
		return bool(row.sent.get("ok", false)) and not row.result.is_empty() and str(row.result.get("failure", "")).is_empty())
	quit(0 if transport_ok and sources_stable() else 1)


func sources_stable() -> bool:
	for path: String in source_at_start:
		if FileAccess.get_sha256(path) != str(source_at_start[path]): return false
	return true

func write_report(status: String) -> void:
	var runtime_record: Variant = JSON.parse_string(FileAccess.get_file_as_string("D:/KnightLocalAI/SERVER.json"))
	var file := FileAccess.open(output_path, FileAccess.WRITE)
	var scope := "Genuine model; production streaming adapter and prompt; three fresh transient conversations. Default uninstalled actor state is a diagnostic fixture, not a played world. No assistant replies injected. Manual semantic review required; no keyword acceptance."
	if not observed_state.is_empty():
		scope = "Genuine model; production streaming adapter/prompt/history; three fresh transient conversations using an actual recorded first-turn actor-state snapshot. No live actor movement or new played-world acceptance. No assistant replies injected. Manual semantic review required; transport PASS is not semantic acceptance."
	if reasoning_control:
		scope += " Diagnostic subclass modifies the request and uses a separate server reasoning-control call; this is not the unchanged production request profile. Separate reasoning field not retained; purported final answers are preserved verbatim even if analysis spills into them."
	file.store_string(JSON.stringify({"scope": scope,
		"observed_state_source": observed_state_path, "observed_state": observed_state,
		"transport_variant": "diagnostic_two_second_reasoning_control" if reasoning_control else "production",
		"selected_source_stable": sources_stable(),
		"prompt_variant": ("recorded_state_tail_diagnostic" if state_tail else ("english_facts_diagnostic" if english_prompt else ("readable_diagnostic" if readable_prompt else "production"))) + ("_quoted_user_roles" if quoted_user_roles else ""),
		"history_policy": "production_batched6_keep4_chars3000", "selected_source_at_start": source_at_start,
		"status": status, "elapsed_ms": Time.get_ticks_msec() - started,
		"runtime_record": runtime_record, "rows": rows}, "  "))
