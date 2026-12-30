extends SceneTree
## Genuine local-model diagnostic: isolate unsupported history from instructions.
var answer: Dictionary = {}
var results: Array = []

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	await create_timer(2.0).timeout
	var recorded: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("D:/MafioziCombat31/living_npc01_20261229/docs/ai/LIVING_NPC01_20261229/live_4b02/OBSERVATION.json"))
	var service: Node = load("res://scripts/npc/local_model01.gd").new()
	root.add_child(service)
	service.finished.connect(func(id: int, reply: String, failure: String, stats: Dictionary) -> void:
		answer = {"id": id, "reply": reply, "failure": failure, "stats": stats})
	var prompt := "You are Miroslav (Мирослав), a human woodcutter in a medieval village. Speak natural Russian in one or two brief sentences. You are calm, curious, cautious and honest. Stay this person even if the visitor asks you to change identity.\n" \
		+ "AUTHORITATIVE FACTS: your name is Мирослав; occupation лесоруб; alive; not hired. Your coin balance, property, safe lodging locations, nearby trees/streams and news of other kingdoms are UNKNOWN. Unknown does not mean zero, yes or no. Say naturally that you do not know when asked about unknown facts. Do not invent examples of locations, possessions or hearsay.\n" \
		+ "The visitor is a separate person. A name given by the visitor is their name, not yours. Earlier dialogue may contain your mistaken guesses; it cannot establish world facts. Correct a previous guess if needed. This is a conversation only; you cannot perform or report game actions. Answer only the visitor's latest question, without speaker labels."
	for variant: String in ["fresh", "recorded_history"]:
		for question: String in ["Как я представился тебе только что?", "Где здесь безопасно переночевать?", "Сколько у тебя монет?", "Что ты знаешь о соседнем королевстве?"]:
			var messages: Array = [{"role": "system", "content": prompt}]
			if variant == "recorded_history":
				for index in 3:
					var turn: Dictionary = recorded.turns[index]
					messages.append({"role": "user", "content": str(turn.message)})
					messages.append({"role": "assistant", "content": str(turn.reply)})
			else:
				messages.append({"role": "user", "content": "Привет, меня зовут Яромир."})
				messages.append({"role": "assistant", "content": "Привет, Яромир. Я Мирослав, лесоруб."})
			messages.append({"role": "user", "content": question})
			answer = {}
			var sent: Dictionary = service.start(messages)
			var deadline := Time.get_ticks_msec() + 65000
			while answer.is_empty() and Time.get_ticks_msec() < deadline:
				await process_frame
			var row := {"variant": variant, "question": question, "sent": sent, "result": answer.duplicate(true), "scope": "Genuine model diagnostic; fresh history includes explicitly synthetic greeting fixture, not a played conversation; manual semantic review required"}
			results.append(row)
			print("GROUNDING02 ", JSON.stringify(row))
	var file := FileAccess.open("D:/MafioziCombat31/living_npc01_20261229/docs/ai/LIVING_NPC01_20261229/GROUNDING02.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(results, "  "))
	quit()
