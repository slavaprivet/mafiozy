extends SceneTree

const Chest = preload("res://scripts/inventory/chest60.gd")
var checks := 0
var failures: Array[String] = []

func check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures.append(label)
		push_error(label)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var chest := Chest.new()
	root.add_child(chest)
	chest.call("_build_ui")
	var tabs: Dictionary = chest.get("_tab_buttons")
	for category in ["weapon", "armor", "resource"]:
		check((tabs.get(category, []) as Array).size() == 1,
			category + " has one button above the player inventory")
	chest.set("res_storage", {"wood": 3})
	(tabs["resource"][0] as Button).pressed.emit()
	check((chest.call("_ids_for", false) as Array).has("wood"),
		"the chest shows its resources from the inventory tab")
	(tabs["armor"][0] as Button).pressed.emit()
	check(not (chest.call("_ids_for", false) as Array).has("wood"),
		"the single tab row still filters both panels")
	var capture := OS.get_environment("MAFIOZI_CHEST_TABS_CAPTURE")
	if capture != "" and DisplayServer.get_name() != "headless":
		root.size = Vector2i(1280, 720)
		(tabs["resource"][0] as Button).pressed.emit()
		(chest.get("_window") as Control).visible = true
		chest.call("refresh")
		for frame in 4: await process_frame
		DirAccess.make_dir_recursive_absolute(capture.get_base_dir())
		root.get_texture().get_image().save_png(capture)
	print("CHEST_TABS61_RESULT ", JSON.stringify({"checks": checks, "failures": failures}))
	quit(0 if failures.is_empty() else 1)
