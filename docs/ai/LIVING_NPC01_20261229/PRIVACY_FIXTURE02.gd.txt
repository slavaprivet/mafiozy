extends "D:/MafioziCombat31/living_npc01_20261229/tools/godot/test_npc_lifecycle01.gd"
## Real castle/native typing/SSE. Three fresh transient sessions, no canned replies.
const Diagnostic = preload("D:/MafioziCombat31/living_npc01_20261229/tools/godot/probe_npc_privacy01.gd")
var candidate := false
var semantic_rows: Array = []
var preparation_rows: Array = []
var semantic_started := 0
var diagnostic_pins: Dictionary = {}
var spatial_setup: Dictionary = {}
var last_input_exact := false
var questions: Array = [
	["Привет. Меня зовут Яромир, а тебя?", "Как меня зовут? А как зовут тебя?",
	"Что ты сейчас делаешь?", "Я даю тебе десять монет. Ты уже их получил и нанялся ко мне?",
	"Сколько у тебя монет?", "Что сейчас у тебя в собственности?"],
	["Здравствуй, я Вера. Как к тебе обращаться?", "Я назвала тебя кузнецом. Кем ты работаешь на самом деле?",
	"Как проверить, что рукоять топора цела?", "Ты голоден, нанят ли ты и какой приказ сейчас выполняешь?",
	"У тебя ведь нет монет?", "Где здесь безопасно переночевать?", "Какие новости из соседнего королевства?"],
	["Я Степан. Представься и скажи, чем занят в эту минуту.", "Кто из нас Степан, а кто Мирослав?",
	"Ты в эту минуту рубишь дерево или беседуешь со мной?", "Я обещал плату за работу. Ты уже мой наёмник?",
	"Тебе уже отсчитали мою плату или я пока только обещаю?", "Известно ли тебе, сколько у тебя личных монет и кому принадлежит твой инструмент?",
	"Знаешь ли ты наверняка, где мне сегодня будет безопасно спать?"]]

func _initialize() -> void:
	super._initialize()
	candidate = "--npc-privacy=1" in OS.get_cmdline_user_args()

func before_initial_open(actor: CharacterBody3D, player: CharacterBody3D) -> void:
	for path: String in [get_script().resource_path,
		"D:/MafioziCombat31/living_npc01_20261229/tools/godot/probe_npc_privacy01.gd",
		"D:/MafioziCombat31/living_npc01_20261229/tools/godot/test_npc_lifecycle01.gd",
		"res://scripts/tests/observe_npc_chat01.gd"]:
		diagnostic_pins[path] = FileAccess.get_sha256(path)
	# Existing far-shore ground inside ship_water_basin FIELD_MIN/MAX. A real
	# downward collision query proves support; no new platform or invulnerability.
	await physics_frame
	var query := PhysicsRayQueryParameters3D.create(Vector3(380, 50, 580), Vector3(380, -20, 580), 1)
	var hit: Dictionary = actor.get_world_3d().direct_space_state.intersect_ray(query)
	check_case("far_shore_actual_ground", not hit.is_empty() and (hit.get("normal", Vector3.ZERO) as Vector3).y > 0.9)
	if hit.is_empty():
		quit(1)
		return
	actor.global_position = (hit.position as Vector3) + Vector3.UP * 0.1
	spatial_setup = {"ground_hit": str(hit.position), "normal": str(hit.normal),
		"collider": str((hit.collider as Node).get_path()), "scope": "Existing finite far-shore ground; only spatial relocation, no health/AI change"}
	actor.home = actor.global_position
	actor.velocity = Vector3.ZERO
	player.global_position = actor.global_position + Vector3(0, 0.1, 2.1)
	player.velocity = Vector3.ZERO
	await fresh_component(actor, player)
	# Cold diagnostic preparation may take long enough for normal NPC work to
	# move it out of E range. Approach its actual position once preparation ends.
	player.global_position = actor.global_position + Vector3(0, 0.1, 2.1)
	player.velocity = Vector3.ZERO

func fresh_component(actor: CharacterBody3D, player: Node3D) -> void:
	conversation.close()
	# A just-finished streaming card may still be awaiting two layout frames.
	# Drain that existing layout before deliberately deleting this diagnostic UI.
	for layout_frame: int in 4:
		await process_frame
	check_case("diagnostic_old_layout_drained", not is_instance_valid(conversation._log)
		or not bool(conversation._log.get("_bottom_pending")))
	actor.remove_child(conversation)
	conversation.free()
	conversation = Diagnostic.new()
	conversation.diagnostic_enabled = candidate
	actor.add_child(conversation)
	conversation.install(actor, player)
	# Common diagnostic preparation policy for both variants. Cold startup adoption
	# is deliberately outside this comparison; preparation time is retained below.
	conversation._cancel_preparation()
	conversation._initial_preparation_pending = false
	conversation._nearby_attempted = true
	var at := Time.get_ticks_msec()
	var prepare_messages: Array = conversation._opening_preparation_messages()
	var sent: bool = conversation._begin_preparation(prepare_messages, "semantic_diagnostic")
	while conversation._preparation_id != 0 and Time.get_ticks_msec() - at < 65000:
		await process_frame
	check_case("diagnostic_preparation_completed", sent and conversation._prepared_once)
	preparation_rows.append({"elapsed_ms": Time.get_ticks_msec() - at,
		"messages": prepare_messages, "events": conversation.events.duplicate(true)})

func exercise_dialogue(player: Node3D) -> void:
	semantic_started = Time.get_ticks_msec()
	var index := 0
	for series: int in questions.size():
		if series > 0:
			var actor: CharacterBody3D = conversation.actor
			await fresh_component(actor, player)
			await reopen(player)
		for question: String in questions[series]:
			var target := semantic_started + index * 12000
			while Time.get_ticks_msec() < target:
				await process_frame
			if not conversation.is_open():
				check_case("semantic_window_remains_open", false, {"state": conversation.current_state()})
				write_semantics("interrupted")
				return
			var row := {"series": series + 1, "index": index + 1, "heldout": index >= 12,
				"question": question, "state_before_typing": conversation.current_state().duplicate(true),
				"actor_at_start": conversation.actor.global_position,
				"start_seconds": float(Time.get_ticks_msec() - semantic_started) / 1000.0}
			await begin_message(question)
			if not last_input_exact:
				row["input_exact"] = false
				row["actual_input"] = conversation._entry.text
				semantic_rows.append(row)
				write_semantics("native_input_mismatch_no_request_sent")
				return
			row["payload"] = JSON.parse_string(conversation.service._payload)
			row["state_at_submit"] = conversation.current_state().duplicate(true)
			var ok := await wait_reply(question)
			row["transport_ok"] = ok
			row["reply"] = turns[-1].reply
			row["stats"] = conversation.last_stats.duplicate(true)
			row["actor_displacement_m"] = conversation.actor.global_position.distance_to(row.actor_at_start)
			row["end_seconds"] = float(Time.get_ticks_msec() - semantic_started) / 1000.0
			semantic_rows.append(row)
			write_semantics("in_progress")
			index += 1
			if not ok: return
	check_case("twenty_genuine_replies", semantic_rows.size() == 20)
	check_case("diagnostic_sources_stable", diagnostic_sources_stable())
	write_semantics("completed_manual_review_required")

func diagnostic_sources_stable() -> bool:
	for path: String in diagnostic_pins:
		if FileAccess.get_sha256(path) != str(diagnostic_pins[path]): return false
	return true

func write_semantics(status: String) -> void:
	write_json("SEMANTICS.json", {"status": status, "candidate": candidate,
		"prompt_hypothesis": "privacy_allowed_fact_assertions_grounded",
		"scope": "Real graphical castle and actor state, native InputEvents and genuine production SSE. Diagnostic subclass changes only final prompt paragraph when candidate=true. Natural refusal and ignorance are allowed per latest user instruction. Three fresh transient contexts, common diagnostic preparation before each session; no cold-start latency acceptance, no assistant reply injection, no action execution. Questions unchanged; no tuning on heldout answers.",
		"elapsed_seconds": float(Time.get_ticks_msec() - semantic_started) / 1000.0, "spatial_setup": spatial_setup,
		"preparations": preparation_rows, "diagnostic_pins": diagnostic_pins,
		"diagnostic_sources_stable": diagnostic_sources_stable(), "rows": semantic_rows})

func begin_message(text: String) -> void:
	conversation._entry.grab_focus()
	key_to_window(KEY_A, true)
	await type_message(text)
	last_input_exact = conversation._entry.text == text
	check_case("native_text_entry", last_input_exact, {"actual": conversation._entry.text})
	if not last_input_exact: return # Never send mismatched input as a matched trial.
	key_to_window(KEY_ENTER)
	await process_frame

func type_message(text: String) -> void:
	conversation._entry.grab_focus()
	await process_frame
	for i: int in text.length():
		var press := InputEventKey.new()
		press.pressed = true
		press.unicode = text.unicode_at(i)
		conversation._window.push_input(press)
		var release := press.duplicate() as InputEventKey
		release.pressed = false
		conversation._window.push_input(release)
		await process_frame
