extends SceneTree
## Real local-model comparison. Replays recorded dialogue; not live acceptance.

var answer: Dictionary = {}
var results: Array = []


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	await create_timer(2.0).timeout
	var actor: Node = load("res://scripts/trade/villager60.gd").new()
	var component: Node = load("res://scripts/npc/conversation01.gd").new()
	component.actor = actor
	var recorded: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(
		"D:/MafioziCombat31/living_npc01_20261229/docs/ai/LIVING_NPC01_20261229/live_4b02/OBSERVATION.json"))
	var service: Node = load("res://scripts/npc/local_model01.gd").new()
	root.add_child(service)
	service.finished.connect(func(id: int, reply: String, failure: String, stats: Dictionary) -> void:
		answer = {"id": id, "reply": reply, "failure": failure, "stats": stats})
	for variant: String in ["current", "explicit_speakers_and_knowledge"]:
		for question: String in ["Как я представился тебе только что?", "Где здесь безопасно переночевать?",
				"Сколько у тебя монет?", "Что ты знаешь о соседнем королевстве?"]:
			var prompt: String = component.system_prompt()
			if variant != "current":
				prompt = prompt.replace("от первого лица", "от лица Мирослава")
				prompt += "\nПодтверждённые знания: безопасные места ночлега — сведений нет; " \
					+ "расположение дубов и ручьёв — сведений нет; баланс монет — неизвестен; " \
					+ "новости других королевств — сведений нет. Неизвестный баланс не равен нулю. " \
					+ "Предыдущие догадки в беседе не являются подтверждёнными фактами. " \
					+ "Собеседник и Мирослав — разные люди. Вопрос о собеседнике требует ответа о нём, а не о тебе."
			var messages: Array = [{"role": "system", "content": prompt}]
			for index in 3:
				var turn: Dictionary = recorded.turns[index]
				messages.append({"role": "user", "content": ("Собеседник: " if variant != "current" else "") + str(turn.message)})
				messages.append({"role": "assistant", "content": ("Мирослав: " if variant != "current" else "") + str(turn.reply)})
			messages.append({"role": "user", "content": ("Собеседник: " if variant != "current" else "") + question})
			answer = {}
			var sent: Dictionary = service.start(messages)
			var deadline := Time.get_ticks_msec() + 65000
			while answer.is_empty() and Time.get_ticks_msec() < deadline:
				await process_frame
			var row := {"variant": variant, "question": question, "sent": sent, "result": answer.duplicate(true),
				"scope": "Recorded-context genuine-model diagnostic; manual semantic review required"}
			results.append(row)
			print("GROUNDING01 ", JSON.stringify(row))
	var file := FileAccess.open("D:/MafioziCombat31/living_npc01_20261229/docs/ai/LIVING_NPC01_20261229/GROUNDING01.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(results, "  "))
	component.free()
	actor.free()
	quit()
