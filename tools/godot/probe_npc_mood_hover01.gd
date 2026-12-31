extends SceneTree
## Actual production controls and native tooltips only; no NPC/model fixture.
const Trait = preload("res://scripts/npc/trait_icon01.gd")
const Mood = preload("res://scripts/npc/mood_icon01.gd")
const ThemeFactory = preload("res://scripts/npc/dialogue_theme01.gd")
var output := ""
var rows: Array = []
var window: Window
var mood: Control
var info := {"mood": "friend", "label": "Дружелюбен", "remaining_hours": 0.0}

func _initialize() -> void:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--hover-out="): output = argument.trim_prefix("--hover-out=")
	run.call_deferred()

func labels(node: Node, result: Array) -> void:
	if node is Label and node.is_visible_in_tree() and str(node.text).begins_with("Отношение к тебе:"):
		result.append({"path": str(node.get_path()), "text": node.text})
	for child: Node in node.get_children(true): labels(child, result)

func move_to(at: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = at
	motion.global_position = at
	window.push_input(motion, true)

func observe(tag: String, icon: Control, physical_mouse := false) -> void:
	move_to(Vector2(20, 220))
	await create_timer(0.2).timeout
	if physical_mouse:
		root.grab_focus()
		window.grab_focus()
		# A synthetic leave does not move the OS pointer. Warp it away first,
		# otherwise a repeated warp to its unchanged position emits no motion.
		Input.warp_mouse(window.position + Vector2i(20, 220))
		await create_timer(0.2).timeout
		Input.warp_mouse(window.position + Vector2i(icon.get_global_rect().get_center()))
	else:
		move_to(icon.get_global_rect().get_center())
	await create_timer(1.2).timeout
	var found: Array = []
	labels(root, found)
	rows.append({"tag": tag, "hovered": icon.hovered, "rect": str(icon.get_global_rect()),
		"native_tooltip_labels": found, "physical_mouse": physical_mouse, "root_size": str(root.size),
		"viewport_size": str(root.get_visible_rect().size)})
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(output.path_join(tag + ".png"))
	print("HOVER01 ", JSON.stringify(rows[-1]))

func run() -> void:
	await create_timer(2.0).timeout
	if output.is_empty(): quit(2); return
	DirAccess.make_dir_recursive_absolute(output)
	root.mode = Window.MODE_WINDOWED
	root.content_scale_size = Vector2i.ZERO
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.content_scale_factor = 1.0
	root.size = Vector2i(850, 420)
	root.position = Vector2i(200, 100)
	root.gui_embed_subwindows = true
	root.title = "NPC · проверка подсказки настроения"
	window = Window.new()
	window.size = Vector2i(650, 290)
	window.position = Vector2i(70, 50)
	window.theme = ThemeFactory.build("dark")
	root.add_child(window)
	var panel := PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	window.add_child(panel)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	panel.add_child(row)
	var title := Label.new()
	title.text = "Ратмир"
	row.add_child(title)
	var trait_control: Control = Trait.new()
	trait_control.configure("blunt")
	trait_control.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(trait_control)
	mood = Mood.new()
	mood.configure_mood(info)
	mood.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(mood)
	var timer := Timer.new()
	timer.wait_time = 0.25
	timer.timeout.connect(func() -> void: mood.configure_mood(info))
	root.add_child(timer)
	timer.start()
	window.show()
	root.grab_focus()
	await create_timer(0.5).timeout
	await observe("polling_native", mood)
	await observe("polling_physical", mood, true)
	timer.stop()
	await observe("static_native", mood)
	await observe("static_physical", mood, true)
	window.theme = ThemeFactory.build("parchment")
	mood.set_appearance("parchment")
	await process_frame
	await observe("parchment_physical", mood, true)
	var passed := true
	for observed: Dictionary in rows:
		if not bool(observed.physical_mouse): continue
		passed = (passed and bool(observed.hovered) and not observed.native_tooltip_labels.is_empty()
			and observed.root_size == "(850, 420)" and observed.viewport_size == "(850.0, 420.0)")
	var file := FileAccess.open(output.path_join("HOVER.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify({"scope": "Production UI controls only. Physical hover must reveal a rendered tooltip in both themes and with polling. Native-only events before physical mouse entry are diagnostic, not acceptance. No model/gameplay assertions.", "rows": rows, "passed": passed}, "  "))
	quit(0 if passed else 1)
