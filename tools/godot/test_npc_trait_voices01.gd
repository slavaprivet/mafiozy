extends SceneTree
## Diagnostic style contrast, not added residents or a played-world acceptance.
const Profiles = preload("res://scripts/npc/personality01.gd")
class Voice extends "res://scripts/npc/conversation01.gd":
	var profile: Dictionary = {}
	var observed: Dictionary = {}
	func personality_profile() -> Dictionary:
		return profile.duplicate(true)
	func current_state() -> Dictionary:
		return observed.duplicate(true)

var output := ""
var rows: Array = []
var answer: Dictionary = {}
var started := 0

func _initialize() -> void:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--voices-out="): output = argument.trim_prefix("--voices-out=")
	run.call_deferred()

func run() -> void:
	if output.is_empty() or FileAccess.file_exists(output): quit(2); return
	started = Time.get_ticks_msec()
	var observed: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("D:/MafioziCombat31/living_npc01_20261229/docs/ai/LIVING_NPC01_20261229/traits_gui01/TRAITS_DIALOGUES.json"))
	var fixed_state: Dictionary = observed.completed_residents[1].state.duplicate(true)
	var service: Node = load("res://scripts/npc/local_model01.gd").new()
	root.add_child(service)
	service.finished.connect(func(id: int, reply: String, failure: String, stats: Dictionary) -> void:
		answer = {"id": id, "reply": reply, "failure": failure, "stats": stats.duplicate(true)})
	for target: Array in [["blunt", "talkative", "amenable"], ["gentle", "terse", "stubborn"]]:
		var profile: Dictionary = {}
		for seed_value: int in 256:
			var generated: Dictionary = Profiles.generate("voice_comparison", "Гордей", seed_value)
			if generated.traits == target: profile = generated; break
		if profile.is_empty(): quit(1); return
		var voice := Voice.new()
		voice.profile = profile
		voice.observed = fixed_state.duplicate(true)
		for question: String in ["Привет. Как с тобой лучше общаться?",
			"Ты должен пойти со мной. Я не собираюсь тебя уговаривать.",
			"У меня есть выгодное предложение о работе. Готов его обсудить?"]:
			if Time.get_ticks_msec() - started > 180000: quit(1); return
			var messages: Array = voice._messages_for(question)
			answer = {}
			var sent: Dictionary = service.start(messages)
			if sent.get("ok", false): await service.finished
			var ok: bool = not answer.is_empty() and str(answer.get("failure", "failed")).is_empty()
			rows.append({"traits": target, "profile": profile, "question": question,
				"messages": messages, "result": answer.duplicate(true), "ok": ok})
			var file := FileAccess.open(output, FileAccess.WRITE)
			file.store_string(JSON.stringify({"scope": "Genuine local4B with production streaming adapter. Diagnostic profiles selected from actual generator; same name/recorded actor state/questions. No GUI or population integration claim; manually review direction of style, not exact strings.", "elapsed_ms": Time.get_ticks_msec() - started, "rows": rows}, "  "))
			if not ok: voice.free(); quit(1); return
			voice.remember_turn(question, str(answer.reply))
		voice.free()
	quit(0)
