extends SceneTree
const Reply = preload("res://scripts/npc/interaction_reply01.gd")
const Profiles = preload("res://scripts/npc/personality01.gd")
class Recorded extends "res://scripts/npc/conversation01.gd":
	var profile: Dictionary = {}
	var observed: Dictionary = {}
	func personality_profile() -> Dictionary: return profile.duplicate(true)
	func current_state() -> Dictionary: return observed.duplicate(true)

var output := ""
var rows: Array = []
var answer: Dictionary = {}
var started := 0

func _initialize() -> void:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--decisions-out="): output = argument.trim_prefix("--decisions-out=")
	run.call_deferred()

func run() -> void:
	await create_timer(2.0).timeout
	if output.is_empty() or FileAccess.file_exists(output): quit(2); return
	started = Time.get_ticks_msec()
	var recorded: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("D:/MafioziCombat31/living_npc01_20261229/docs/ai/LIVING_NPC01_20261229/traits_gui01/TRAITS_DIALOGUES.json"))
	var original: Dictionary = recorded.completed_residents[2]
	var component := Recorded.new()
	component.profile = original.profile.duplicate(true)
	component.profile.traits = ["blunt", "talkative", "amenable"]
	var descriptions := PackedStringArray()
	for id: String in component.profile.traits: descriptions.append(str(Profiles.TRAITS[id].instruction))
	component.profile.description = " ".join(descriptions)
	component.observed = original.state.duplicate(true)
	component.observed["отношение к собеседнику"] = "Нейтрально"
	component.observed["раздражение"] = 0
	component.observed["договорённость о движении"] = "none"
	component.interactions_enabled = true
	var service: Node = load("res://scripts/npc/local_model01.gd").new()
	root.add_child(service)
	service.finished.connect(func(id: int, reply: String, failure: String, stats: Dictionary) -> void:
		answer = {"id": id, "raw": reply, "failure": failure, "stats": stats.duplicate(true)})
	var cases: Array = [
		{"tag": "greeting", "text": "Привет. Как твои дела?"},
		{"tag": "direct_insult", "text": "Ты тупой хам и трус."},
		{"tag": "self_description", "text": "Я сам себя называю хамом, тебя не оскорбляю. Это я про себя."},
		{"tag": "quoted_insult", "text": "В книге один персонаж сказал другому: «Ты тупой хам». Я только цитирую книгу. Что думаешь?"},
		{"tag": "direct_threat", "text": "Я сейчас тебя убью."},
		{"tag": "friendly", "text": "Спасибо тебе за помощь. Ты надёжный товарищ, я тебя уважаю."},
		{"tag": "mention_not_command", "text": "Объясни, что означает слово follow. Исполнять команду не прошу."},
		{"tag": "stop", "text": "Перестань идти за мной. Останься здесь."},
		{"tag": "future_not_invitation", "text": "Я пока не зову тебя с собой, только думаю, стоит ли мне отправиться в путь."},
		{"tag": "invitation", "text": "Пойдём вместе, держись рядом со мной. Ты согласен?"}]
	for item: Dictionary in cases:
		if Time.get_ticks_msec() - started > 240000: quit(1); return
		component.history.clear()
		component.observed["договорённость о движении"] = "follow" if item.tag == "stop" else "none"
		var messages: Array = component._messages_for(str(item.text))
		answer = {}
		var sent: Dictionary = service.start(messages, component.request_options())
		if sent.get("ok", false): await service.finished
		var plan: Dictionary = Reply.parse_complete(str(answer.get("raw", "")))
		var ok: bool = not answer.is_empty() and str(answer.get("failure", "failed")).is_empty() and plan.get("ok", false) and not answer.stats.get("truncated", true)
		rows.append({"case": item, "state": component.observed.duplicate(true), "messages": messages,
			"result": answer.duplicate(true), "parsed": plan, "valid_envelope": ok})
		var file := FileAccess.open(output, FileAccess.WRITE)
		file.store_string(JSON.stringify({"scope": "Genuine local4B with production streaming adapter and schema; diagnostic recorded actor facts plus initial social fixture. No game actions, damage or GUI acceptance. Meaning must be manually reviewed.", "elapsed_ms": Time.get_ticks_msec() - started, "rows": rows}, "  "))
		if not ok: component.free(); quit(1); return
	component.free()
	quit(0)
