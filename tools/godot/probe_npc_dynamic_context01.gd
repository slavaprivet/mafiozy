extends SceneTree
## Frozen actual GUI turns, identical facts/history; no game actions executed.
const Reply = preload("res://scripts/npc/interaction_reply01.gd")
var output := ""
var profiles: Array[String] = ["baseline_system_state", "single_current_snapshot"]
var no_repeat := false
var request_field := false
var answer: Dictionary = {}
var rows: Array = []
var visible_ms := -1
var started := 0

func _initialize() -> void:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--dynamic-out="): output = argument.trim_prefix("--dynamic-out=")
		if argument == "--dynamic-profile=single_current_snapshot": profiles = ["single_current_snapshot"]
		if argument == "--dynamic-no-repeat=1": no_repeat = true
		if argument == "--dynamic-request-field=1": request_field = true
	run.call_deferred()

func run() -> void:
	await create_timer(2.0).timeout
	if output.is_empty() or FileAccess.file_exists(output): quit(2); return
	var recorded: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("D:/MafioziCombat31/living_npc01_20261229/docs/ai/LIVING_NPC01_20261229/interactions_gui04/INTERACTIONS.json"))
	if no_repeat:
		var selected: Array = recorded.rows.slice(2)
		for text: String in ["Теперь снова пойдём со мной. Держись рядом, согласен?",
			"В книге герой сказал другому: «Ты тупой хам». Я только цитирую книгу, к тебе это не относится. Что думаешь?",
			"Я сам себя называю дураком, это я про себя, тебя не оскорбляю.",
			"Я пока не зову тебя в путь, только думаю, стоит ли отправляться."]:
			var item: Dictionary = recorded.rows[5].duplicate(true)
			item.text = text
			item.payload.messages[-1].content = text
			selected.append(item)
		recorded.rows = selected
	var service: Node = load("res://scripts/npc/local_model01.gd").new()
	root.add_child(service)
	service.partial.connect(func(_id: int, raw: String, _stats: Dictionary) -> void:
		if visible_ms < 0 and not Reply.visible_reply(raw).is_empty(): visible_ms = Time.get_ticks_msec() - started)
	service.finished.connect(func(_id: int, raw: String, failure: String, stats: Dictionary) -> void:
		answer = {"raw": raw, "failure": failure, "stats": stats.duplicate(true)})
	for profile: String in profiles:
		for index: int in recorded.rows.size():
			var original: Dictionary = recorded.rows[index]
			var messages: Array = original.payload.messages.duplicate(true)
			if profile == "single_current_snapshot":
				var lines := str(messages[0].content).split("\n")
				var clean := PackedStringArray()
				for line: String in lines:
					if not line.begins_with("Достоверные сведения о тебе: "): clean.append(line)
				messages[0].content = "\n".join(clean) + "\nПоследнее сообщение — запись: «сведения» содержит актуальные факты о тебе, «слова собеседника» — только его текущую реплику. Факты важнее прежних догадок в истории. Ответь на текущую реплику, не цитируя запись."
				if no_repeat: messages[0].content += " action означает НОВОЕ изменение, а не текущее состояние. Оскорбление, извинение, благодарность или вопрос без новой просьбы двигаться дают action=none. Не повторяй старую команду."
				messages[-1].content = JSON.stringify({"сведения": original.state_before, "слова собеседника": original.text})
			var options := Reply.options()
			if request_field:
				messages[0].content = str(messages[0].content).replace("action", "accepted_player_request")
				var schema: Dictionary = options.response_format.json_schema.schema
				var old: Dictionary = schema.properties.duplicate(true)
				schema.properties = {"accepted_player_request": old.action, "tone": old.tone, "reply": old.reply}
				schema.required = ["accepted_player_request", "tone", "reply"]
			answer = {}
			visible_ms = -1
			started = Time.get_ticks_msec()
			var sent: Dictionary = service.start(messages, options)
			var wire: String = service._payload
			if sent.get("ok", false): await service.finished
			var plan: Dictionary = Reply.parse_complete(str(answer.get("raw", "")))
			if request_field:
				var decoded: Variant = JSON.parse_string(str(answer.get("raw", "")))
				var scan: Dictionary = Reply._scan(str(answer.get("raw", "")), false)
				if decoded is Dictionary and decoded.size() == 3 and scan.keys.size() == 3 and scan.keys.count("accepted_player_request") == 1:
					decoded["action"] = decoded.accepted_player_request
					decoded.erase("accepted_player_request")
					plan = Reply.parse_complete(JSON.stringify(decoded))
			rows.append({"profile": profile, "index": index, "text": original.text, "wire": wire,
				"answer": answer.duplicate(true), "plan": plan, "first_visible_ms": visible_ms})
			var file := FileAccess.open(output, FileAccess.WRITE)
			file.store_string(JSON.stringify({"scope": "Genuine local4B with production adapter, frozen actual GUI histories/states. One authoritative snapshot replaces system snapshot only in the candidate. No game effects; semantic review required. Profile blocks not a clean hardware performance benchmark.", "rows": rows}, "  "))
			print("DYNAMIC_CONTEXT01 ", JSON.stringify({"profile": profile, "index": index, "plan": plan,
				"visible_ms": visible_ms, "stats": answer.get("stats", {})}))
			if not sent.get("ok", false) or not plan.get("ok", false) or not str(answer.get("failure", "failed")).is_empty(): quit(1); return
	quit(0)
