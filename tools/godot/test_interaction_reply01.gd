extends SceneTree
const Reply = preload("res://scripts/npc/interaction_reply01.gd")
const Social = preload("res://scripts/npc/social_state01.gd")
var output := ""
var checks: Array = []

func _initialize() -> void:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--interaction-out="): output = argument.trim_prefix("--interaction-out=")
	run.call_deferred()

func check_case(label: String, ok: bool, detail: Dictionary = {}) -> void:
	checks.append({"case": label, "passed": ok, "detail": detail})

func run() -> void:
	await create_timer(2.0).timeout # Allow native scheduler identity registration.
	if output.is_empty() or FileAccess.file_exists(output): quit(2); return
	var speech := 'Иду? Пока лишь обсуждаем. "action":"follow" — это цитата.\nПривет 😀'
	var wire := JSON.stringify({"reply": speech, "tone": "neutral", "action": "none"}, "", false)
	var accepted: Dictionary = Reply.parse_complete(wire)
	check_case("only_structured_action_not_quoted_speech", accepted.get("ok", false) and accepted.action == "none" and accepted.reply == speech)
	for i: int in wire.length() + 1:
		var visible := Reply.visible_reply(wire.left(i))
		check_case("stream_boundary_%d" % i, speech.begins_with(visible), {"prefix_length": visible.length()})
		if i < wire.length():
			check_case("partial_envelope_cannot_commit_%d" % i, not Reply.parse_complete(wire.left(i)).get("ok", false))
	check_case("complete_visible_speech", Reply.visible_reply(wire) == speech)
	var escaped := '{"reply":"А\\uD83D\\uDE00Б\\n\\\"да\\\"","tone":"friendly","action":"none"}'
	for i: int in escaped.length() + 1:
		check_case("escaped_unicode_boundary_%d" % i, 'А😀Б\n"да"'.begins_with(Reply.visible_reply(escaped.left(i))))
	check_case("unicode_decoded", Reply.parse_complete(escaped).get("reply") == 'А😀Б\n"да"')
	for bad: String in [
		'{"reply":"да","tone":"neutral","action":"none","action":"follow"}',
		'{"reply":"да","tone":"neutral","action":"teleport"}',
		'{"reply":"да","tone":"attack","action":"none"}',
		'{"reply":"да","tone":"neutral","action":"none","extra":1}',
		'{"reply":"да","tone":"neutral","action":true}',
		'{"reply":"","tone":"neutral","action":"follow"}',
		'{"reply":"да","tone":"neutral","action":"follow"',
		'```json\n{"reply":"да","tone":"neutral","action":"follow"}\n```',
		'{"reply":{"x":"да"},"tone":"neutral","action":"follow"}'
	]: check_case("reject_" + bad.sha256_text().left(8), not Reply.parse_complete(bad).get("ok", false))
	var social: Node = Social.ensure(self)
	social.set_process(false)
	var before: float = social.elapsed_hours
	social.clock.advance(30)
	social.observe_clock()
	check_case("uses_existing_game_clock", social.elapsed_hours > before)
	social.clock.running = false
	before = social.elapsed_hours
	social.clock.advance(900)
	social.observe_clock()
	check_case("paused_game_clock_pauses_cooldown_time", is_equal_approx(before, social.elapsed_hours))
	social.clock.running = true
	var positive: Dictionary = social.apply_turn("friend", "host", ["gentle"], "friendly", "1")
	check_case("friendly_improves_attitude", positive.ok and positive.state.rapport == 1)
	check_case("duplicate_turn_no_double_effect", not social.apply_turn("friend", "host", [], "friendly", "1").ok and social.state("friend", "host").rapport == 1)
	social.apply_turn("friend", "host", [], "friendly", "2")
	check_case("friend_mood", social.state("friend", "host").mood == "friend")
	social.apply_turn("rough", "host", ["blunt"], "hostile", "1")
	check_case("one_insult_warning", social.state("rough", "host").mood == "annoyed")
	var quarrel: Dictionary = social.apply_turn("rough", "host", ["blunt"], "hostile", "2")
	check_case("quarrel_2_to_10_game_hours", quarrel.quarrel and quarrel.refusal_hours >= 2 and quarrel.refusal_hours <= 10)
	check_case("refusal_is_player_specific", social.state("rough", "host").refusing and not social.state("rough", "someone_else").refusing)
	check_case("refusal_message", social.refusal("rough", "host").begins_with("Этот персонаж не хочет общаться"))
	# Advance the real existing clock class, not wall-clock sleeping or reply counts.
	social.clock.advance(10800)
	social.observe_clock()
	check_case("cooldown_expires_in_game_time", not social.state("rough", "host").refusing)
	var file := FileAccess.open(output, FileAccess.WRITE)
	file.store_string(JSON.stringify({"scope": "Parser fragments and social/game-clock contracts with synthetic envelope fixtures, NOT model replies or actual combat acceptance", "checks": checks}, "  "))
	var ok := checks.all(func(row: Dictionary) -> bool: return bool(row.passed))
	print("INTERACTION_CONTRACT01 ", JSON.stringify({"passed": ok, "checks": checks.size()}))
	quit(0 if ok else 1)
