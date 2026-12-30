extends SceneTree
## Real GUI layout regression. Text is a UI fixture, not model output.
var checks: Array = []
var log_view: Node

func _initialize() -> void:
	run.call_deferred()

func settle() -> void:
	for index in 6: await process_frame

func check_case(label: String, passed: bool) -> void:
	checks.append({"case": label, "passed": passed, "scroll": log_view.scroll_vertical,
		"maximum": log_view.get_v_scroll_bar().max_value, "page": log_view.get_v_scroll_bar().page})
	print("SCROLL01 ", JSON.stringify(checks[-1]))

func at_bottom() -> bool:
	var bar: VScrollBar = log_view.get_v_scroll_bar()
	return bar.max_value - bar.page - bar.value <= 3.0

func run() -> void:
	await create_timer(2.0).timeout
	var window := Window.new()
	window.size = Vector2i(700, 400)
	root.add_child(window)
	log_view = load("res://scripts/npc/dialogue_log01.gd").new()
	log_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	window.add_child(log_view)
	window.show()
	await settle()
	var fixture := "Текст интерфейсной проверки длинной строки без нейросети. ".repeat(12)
	for index in 4:
		var turn: int = log_view.begin_turn(fixture, "Тест")
		await settle()
		log_view.finish_turn(turn, fixture, 1.0)
		await settle()
	check_case("append_follows_after_layout", at_bottom())
	var pending: int = log_view.begin_turn("Следующий вопрос", "Тест")
	await settle()
	log_view.update_reply(pending, fixture.repeat(3))
	await settle()
	check_case("large_stream_growth_follows", at_bottom())
	log_view.scroll_vertical = 0
	await settle()
	log_view.update_reply(pending, fixture.repeat(4))
	await settle()
	check_case("stream_preserves_older_reading", log_view.scroll_vertical == 0)
	log_view.finish_turn(pending, fixture.repeat(5), 1.0)
	await settle()
	check_case("finish_preserves_older_reading", log_view.scroll_vertical == 0)
	var failed: int = log_view.begin_turn(fixture, "Тест")
	await settle()
	log_view.scroll_vertical = 0
	await settle()
	log_view.fail_turn(failed, true)
	await settle()
	check_case("cancel_preserves_older_reading", log_view.scroll_vertical == 0)
	var output := "D:/MafioziCombat31/living_npc01_20261229/docs/ai/LIVING_NPC01_20261229/SCROLL01.json"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--scroll-out="): output = arg.trim_prefix("--scroll-out=")
	var file := FileAccess.open(output, FileAccess.WRITE)
	file.store_string(JSON.stringify({"scope": "Actual GUI layout; synthetic text fixtures, no inference", "checks": checks}, "  "))
	quit(0 if checks.all(func(row: Dictionary) -> bool: return row.passed) else 1)
