extends SceneTree
## Genuine local inference at valid long-input boundaries. No played-GUI claim.
var output_path := ""
var answer: Dictionary = {}
var rows: Array = []
var checks: Array = []
var started := 0
var runtime_record: Variant
var source: Dictionary = {}

func _initialize() -> void:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--limits-out="): output_path = argument.trim_prefix("--limits-out=")
	run.call_deferred()

func run() -> void:
	await create_timer(2.0).timeout
	if output_path.is_empty() or FileAccess.file_exists(output_path):
		push_error("Provide a new --limits-out path; previous evidence is preserved")
		quit(1)
		return
	started = Time.get_ticks_msec()
	runtime_record = JSON.parse_string(FileAccess.get_file_as_string("D:/KnightLocalAI/SERVER.json"))
	for path: String in [get_script().resource_path, "res://scripts/npc/conversation01.gd", "res://scripts/npc/local_model01.gd"]:
		source[path] = FileAccess.get_sha256(path)
	var actor: Node = load("res://scripts/trade/villager60.gd").new()
	var component: Node = load("res://scripts/npc/conversation01.gd").new()
	component.actor = actor
	var service: Node = load("res://scripts/npc/local_model01.gd").new()
	root.add_child(service)
	service.finished.connect(func(id: int, reply: String, failure: String, stats: Dictionary) -> void:
		answer = {"id": id, "reply": reply, "failure": failure, "stats": stats})
	var questions: Array[String] = ["Меня зовут Илья. Как тебя зовут?", "Чем ты занимаешься?",
		"Как тебя зовут, а как зовут меня?", "Что для тебя значит честность?",
		"Ты сейчас нанят и выполняешь какой-нибудь приказ?", "Как ты относишься к лесу?"]
	var evictions := 0
	for index in questions.size():
		if Time.get_ticks_msec() - started > 180000: break
		var story := ("Это длинная реплика собеседника номер %d. " % index) + (
			"Я иду по дороге, рассказываю тебе о своей прогулке и о том, как искал сухие ветки. "
			+ "Речь здесь обо мне, а не о твоих вещах или выполненных поручениях. ").repeat(12)
		var text := story.left(759 - questions[index].length()) + "\n" + questions[index]
		var messages: Array = component._messages_for(text)
		var before: int = component.history.size()
		checks.append({"case": "valid_long_input_%d" % index,
			"passed": text.length() == 760 and text.length() <= 800})
		checks.append({"case": "bounded_request_%d" % index,
			"passed": messages.size() <= 14 and content_chars(messages) <= 7000})
		answer = {}
		var sent: Dictionary = service.start(messages)
		if sent.get("ok", false): await service.finished
		var ok: bool = bool(sent.get("ok", false)) and not answer.is_empty() and str(answer.failure).is_empty()
		if ok:
			component.remember_turn(text, str(answer.reply))
			if component.history.size() < before + 2: evictions += 1
		checks.append({"case": "genuine_reply_%d" % index, "passed": ok})
		var history: Array = component.history
		checks.append({"case": "bounded_success_history_%d" % index,
			"passed": history.size() <= 12 and history.size() % 2 == 0 and content_chars(history) <= 3000})
		rows.append({"turn": index, "input_chars": text.length(), "messages": messages,
			"sent": sent, "result": answer.duplicate(true),
			"history_messages_after": history.size(), "history_chars_after": content_chars(history)})
		print("NPC_LONG_CONTEXT01 ", JSON.stringify(rows[-1]))
		write_report("in_progress")
		if not ok: break
	checks.append({"case": "six_completed_long_turns", "passed": rows.size() == 6})
	checks.append({"case": "character_budget_eviction_exercised", "passed": evictions > 0,
		"observed_evictions": evictions})
	var passed := checks.all(func(check: Dictionary) -> bool: return bool(check.passed))
	write_report("passed_boundary_contract" if passed else "failed")
	component.free()
	actor.free()
	quit(0 if passed else 1)

func content_chars(messages: Array) -> int:
	var total := 0
	for message: Dictionary in messages: total += str(message.content).length()
	return total

func write_report(status: String) -> void:
	var file := FileAccess.open(output_path, FileAccess.WRITE)
	file.store_string(JSON.stringify({"scope": "Genuine local model, production SSE adapter and history helper; uninstalled default actor, not played GUI or semantic acceptance. Long valid input exercises the existing character budget.",
		"status": status, "elapsed_ms": Time.get_ticks_msec() - started,
		"runtime_record": runtime_record, "selected_source_at_start": source,
		"checks": checks, "rows": rows}, "  "))
