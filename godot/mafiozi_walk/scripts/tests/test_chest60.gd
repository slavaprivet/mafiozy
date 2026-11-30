extends SceneTree
## Проверка сундука: открытие, перенос ресурсов туда и обратно.

var checks := 0
var failures: Array[String] = []


func check(value: bool, label: String) -> void:
	checks += 1
	if not value: failures.append(label); push_error("CHEST60 " + label)


func visible_pixels(viewport: SubViewport) -> int:
	if not is_instance_valid(viewport): return 0
	if DisplayServer.get_name() == "headless": return 0
	var picture := viewport.get_texture().get_image()
	if picture == null: return 0
	var count := 0
	for y in range(0, picture.get_height(), 8):
		for x in range(0, picture.get_width(), 8):
			if picture.get_pixel(x, y).a > 0.05: count += 1
	return count


func model_parts(viewport: SubViewport) -> int:
	if not is_instance_valid(viewport): return 0
	return viewport.find_children("*", "MeshInstance3D", true, false).size()


func click_control(control: Control, viewport: Viewport) -> void:
	var at := control.get_global_rect().get_center()
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.position = at
		event.global_position = at
		viewport.push_input(event, true)


func drag_control(source: Control, target: Control, viewport: Viewport) -> void:
	var from := source.get_global_rect().get_center()
	var to := target.get_global_rect().get_center()
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.position = from
	press.global_position = from
	viewport.push_input(press, true)
	var motion := InputEventMouseMotion.new()
	motion.position = to
	motion.global_position = to
	motion.relative = to - from
	viewport.push_input(motion, true)
	var release := InputEventMouseButton.new()
	release.button_index = MOUSE_BUTTON_LEFT
	release.position = to
	release.global_position = to
	viewport.push_input(release, true)


func _initialize() -> void: call_deferred("run")


func run() -> void:
	var packed: PackedScene = load("res://scenes/castle.tscn")
	var scene := packed.instantiate()
	root.add_child(scene)
	current_scene = scene
	var deadline := Time.get_ticks_msec() + 240000
	while Time.get_ticks_msec() < deadline and scene.get("preview_ready") != true:
		await process_frame
	for frame in 30: await physics_frame
	var forge_script: Script = load("res://scripts/building/player_forge.gd")
	var recipes: Dictionary = forge_script.get_script_constant_map().get("CRAFT_RECIPES", {})
	check(recipes.has("chest") and int(recipes.chest.wood) == 5, "the chest recipe costs 5 wood")
	check(str(recipes.chest.get("category", "")) == "build", "the chest sits in its own build tab")
	var chest: Node = scene.get("preview_chest60")
	var inventory: Node = scene.get("preview_resource_inventory")
	check(is_instance_valid(chest), "the chest is installed in the live scene")
	check(is_instance_valid(inventory), "the resource inventory is present")
	if not is_instance_valid(chest) or not is_instance_valid(inventory):
		print("CHEST60_RESULT ", JSON.stringify({"checks": checks, "failures": failures}))
		quit(1)
		return
	var player: Node3D = scene.get("_player")
	chest.global_position = player.global_position + Vector3(1.0, 0.0, 0.0)
	check(not bool(chest.call("is_open")), "the chest starts closed")
	check(bool(chest.call("open")), "the chest opens")
	await process_frame
	check(bool(chest.call("is_open")), "the chest window is open")
	var chest_window: Control = chest.get("_window")
	var initial_window_rect := chest_window.get_global_rect()
	inventory.call("add_resource", "wood", 5)
	check(int(inventory.call("count", "wood")) == 5, "wood is in the inventory")
	check(bool(chest.call("_transfer", "wood", 3, true)), "three logs go into the chest")
	await process_frame
	var previews: Dictionary = chest.get("_preview_viewports")
	check(previews.has("wood"), "wood card uses the pickup's three-dimensional mesh")
	check(model_parts(previews.get("wood")) >= 3, "wood preview contains three real log meshes")
	check(int(inventory.call("count", "wood")) == 2, "the inventory lost three logs")
	check(int((chest.get("res_storage") as Dictionary).get("wood", 0)) == 3, "the chest holds three logs")
	check(bool(chest.call("_transfer", "wood", 2, false)), "two logs come back")
	check(int(inventory.call("count", "wood")) == 4, "the inventory got two logs back")
	check(int((chest.get("res_storage") as Dictionary).get("wood", 0)) == 1, "one log stays in the chest")
	check(not bool(chest.call("_transfer", "stone", 5, true)), "cannot store more stone than owned")
	inventory.call("add_resource", "wolf_meat", 5)
	chest.call("refresh")
	await process_frame
	chest.call("_select_for_slider", "wolf_meat", true)
	await process_frame
	check(chest_window.get_global_rect() == initial_window_rect,
		"selecting a resource does not resize or move the chest window")
	var slider: HSlider = chest.get("_amount_slider")
	check(slider != null and is_equal_approx(slider.max_value, 5.0), "the inline slider covers the whole stack")
	await process_frame
	var amount_popup: PanelContainer = chest.get("_amount_popup")
	var left_grid: GridContainer = chest.get("_left_grid")
	var source_card: Control
	for candidate: Control in left_grid.get_children():
		if candidate.get("item_id") == "wolf_meat": source_card = candidate
	check(is_instance_valid(amount_popup) and amount_popup.visible, "amount chooser is visible as a popup")
	check(is_instance_valid(source_card), "the resource source card is visible")
	check(is_instance_valid(source_card) and amount_popup.get_global_rect().end.y <= source_card.get_global_rect().position.y,
		"amount chooser sits above the resource being moved")
	slider.value = 3
	await process_frame
	check(int((chest.get("res_storage") as Dictionary).get("wolf_meat", 0)) == 0, "slider preview does not transfer before confirmation")
	chest.call("_confirm_amount")
	await process_frame
	check(chest_window.get_global_rect() == initial_window_rect,
		"transferring a resource does not resize or move the chest window")
	check(int((chest.get("res_storage") as Dictionary).get("wolf_meat", 0)) == 3, "confirmation transfers exactly three")
	check(int(inventory.call("count", "wolf_meat")) == 2, "two meat remain in inventory")
	chest.call("_select_for_slider", "wolf_meat", false, 5)
	await process_frame
	var right_grid: GridContainer = chest.get("_right_grid")
	var stored_card: Control
	for candidate: Control in right_grid.get_children():
		if candidate.get("item_id") == "wolf_meat": stored_card = candidate
	check(is_instance_valid(stored_card) and amount_popup.get_global_rect().end.y <= stored_card.get_global_rect().position.y,
		"return amount chooser sits above the chest resource")
	slider.value = 2
	chest.call("_confirm_amount")
	await process_frame
	check(int((chest.get("res_storage") as Dictionary).get("wolf_meat", 0)) == 1, "two meat return from chest")
	check(int(inventory.call("count", "wolf_meat")) == 4, "four meat in inventory after return")
	check(int((chest.get("_slot_positions") as Dictionary).resource.left.get("wolf_meat", -1)) == 5, "returned stack occupies selected inventory slot")
	check(bool(chest.call("_transfer", "wolf_meat", 1, true, 4)), "resource enters selected chest slot")
	check(int((chest.get("_slot_positions") as Dictionary).resource.right.get("wolf_meat", -1)) == 4, "chest slot index is preserved")
	var chest_grid: GridContainer = chest.get("_right_grid")
	check(str(chest_grid.get_child(4).get("item_id")) == "wolf_meat", "selected chest cell shows the transferred resource")
	check(bool(chest.call("_transfer", "wolf_meat", 3, true)), "remaining meat goes into chest")
	check(int(inventory.call("count", "wolf_meat")) == 0, "inventory meat count reaches zero")
	check(not (chest.call("_ids_for", true) as Array).has("wolf_meat")
		and str(((chest.get("_left_grid") as GridContainer).get_child(5).get_child(0) as Label).text) == "ПУСТО",
		"inventory shows an empty slot when resource count reaches zero")
	check(bool(chest.call("_transfer", "wolf_meat", 5, false)), "all meat returns from chest")
	check(not (chest.call("_ids_for", false) as Array).has("wolf_meat")
		and str(((chest.get("_right_grid") as GridContainer).get_child(4).get_child(0) as Label).text) == "ПУСТО",
		"chest shows an empty slot when resource count reaches zero")
	inventory.call("add_resource", "stone", 2)
	chest.call("refresh")
	await process_frame
	var stone_card: Control
	for candidate: Control in left_grid.get_children():
		if candidate.get("item_id") == "stone": stone_card = candidate
	check(is_instance_valid(stone_card), "stone card is visible for dragging")
	if is_instance_valid(stone_card):
		var press := InputEventMouseButton.new()
		press.button_index = MOUSE_BUTTON_LEFT
		press.pressed = true
		chest.call("_card_input", press, "stone", true, 2)
		chest.call("_finish_drag_at", chest_grid.get_child(7).get_global_rect().get_center())
		check(str(chest.get("_amount_id")) == "stone", "dragging stone opens amount choice")
		check(int(chest.get("_amount_target_slot")) == 7, "drag gesture targets the hovered chest slot")
		slider.value = 1
		chest.call("_confirm_amount")
		check(int((chest.get("_slot_positions") as Dictionary).resource.right.get("stone", -1)) == 7, "drag confirmation puts stone in slot seven")
		await process_frame
		for candidate: Control in left_grid.get_children():
			if candidate.get("item_id") == "stone": stone_card = candidate
		drag_control(stone_card, chest_grid.get_child(8), chest.get_viewport())
		await process_frame
		check(str(chest.get("_amount_id")) == "stone",
			"real mouse drag from inventory to chest opens the amount chooser")
		slider.value = 1
		chest.call("_confirm_amount")
		check(int((chest.get("res_storage") as Dictionary).get("stone", 0)) == 2,
			"real mouse drag transfers the selected stone into the chest")
	var category_buttons: Dictionary = chest.get("_tab_buttons")
	check((category_buttons.get("armor", []) as Array).size() == 1
		and (category_buttons["armor"][0] as Button).visible,
		"category controls appear only above the player inventory")
	(category_buttons["armor"][0] as Button).pressed.emit()
	check(str(chest.get("_tab")) == "armor", "inventory armor tab switches the shared category")
	check(str(((chest.get("_right_grid") as GridContainer).get_child(0).get_child(0) as Label).text) == "ПУСТО",
		"resource contents disappear from chest while armor tab is selected")
	(category_buttons["resource"][0] as Button).pressed.emit()
	check(str(chest.get("_tab")) == "resource", "inventory resource tab switches both panels")
	check((chest.call("_ids_for", false) as Array).has("wood"),
		"chest resources reappear only in their own tab")
	click_control(category_buttons["armor"][0] as Button, chest.get_viewport())
	await process_frame
	check(str(chest.get("_tab")) == "armor", "mouse click on inventory armor tab changes both panels")
	if DisplayServer.get_name() != "headless" and OS.get_environment("MAFIOZI_CHEST_CAPTURE") != "":
		for frame in 3: await process_frame
		var capture_dir := OS.get_environment("MAFIOZI_CHEST_CAPTURE")
		DirAccess.make_dir_recursive_absolute(capture_dir)
		chest.get_viewport().get_texture().get_image().save_png(capture_dir.path_join("armor_tab.png"))
	(category_buttons["weapon"][0] as Button).pressed.emit()
	check(str(chest.get("_tab")) == "weapon", "inventory weapon tab switches both panels")
	check(str(((chest.get("_right_grid") as GridContainer).get_child(0).get_child(0) as Label).text) == "ПУСТО",
		"the weapon tab does not show stored resources")
	chest.call("_select_tab", "weapon")
	await process_frame
	check(previews.has("sword"), "sword card uses the game's three-dimensional weapon model")
	check(model_parts(previews.get("sword")) > 0, "sword preview contains real model geometry")
	check(bool(chest.call("_transfer", "sword", 1, true, 6)), "a weapon can be put into the selected chest slot")
	await process_frame
	check(chest_window.get_global_rect() == initial_window_rect,
		"moving a weapon does not resize or move the chest window")
	check((chest.get("item_storage") as Dictionary).has("sword"), "the sword is stored")
	check(int((chest.get("_slot_positions") as Dictionary).weapon.right.get("sword", -1)) == 6, "the sword stays in the selected slot")
	var weapons: Node = scene.get("preview_weapons")
	check(not bool(weapons.call("equip", "sword").get("ok", false)), "stored sword cannot be equipped from Q")
	check(bool(chest.call("_transfer", "sword", 1, false)), "the sword can be taken back")
	check(not (chest.get("item_storage") as Dictionary).has("sword"), "the sword is back in the arsenal list")
	chest.call("_select_tab", "armor")
	await process_frame
	check(previews.has("armor_helm"), "armor card uses the game's three-dimensional armor model")
	check(model_parts(previews.get("armor_helm")) > 0, "armor preview contains real model geometry")
	if DisplayServer.get_name() != "headless":
		chest.call("_select_tab", "resource")
		for id: String in ["stone", "iron", "wolf_meat", "wolf_pelt"]:
			chest.call("_model_icon", id)
		for frame in 3: await process_frame
		for id: String in ["wood", "stone", "iron", "wolf_meat", "wolf_pelt", "sword", "armor_helm"]:
			check(visible_pixels(previews.get(id)) > 0, id + " preview renders visible pixels")
		var capture_dir := OS.get_environment("MAFIOZI_CHEST_CAPTURE")
		for arg: String in OS.get_cmdline_user_args():
			if arg.begins_with("--capture-chest="): capture_dir = arg.trim_prefix("--capture-chest=")
		if capture_dir != "":
			DirAccess.make_dir_recursive_absolute(capture_dir)
			for id: String in ["wood", "stone", "iron", "wolf_meat", "wolf_pelt", "sword", "armor_helm"]:
				var image: Image = (previews[id] as SubViewport).get_texture().get_image()
				image.save_png(capture_dir.path_join(id + ".png"))
		chest.call("_select_tab", "armor")
	check(bool(chest.call("_transfer", "armor_helm", 1, true)), "armor goes into the chest")
	await process_frame
	check(chest_window.get_global_rect() == initial_window_rect,
		"moving armor does not resize or move the chest window")
	check(Array(scene.get_meta("chest_stored_items", [])).has("armor_helm"), "stored armor is hidden from Q")
	check(bool(chest.call("_transfer", "armor_helm", 1, false)), "armor can return from the chest")
	# Второй изготовленный сундук имеет собственные ресурсы и предметы.
	chest.call("_select_tab", "weapon")
	check(bool(chest.call("_transfer", "sword", 1, true)), "first chest stores the sword again")
	chest.call("_select_tab", "armor")
	check(bool(chest.call("_transfer", "armor_helm", 1, true)), "first chest stores armor again")
	var second_script: Script = load("res://scripts/inventory/chest60.gd")
	var second: StaticBody3D = second_script.new()
	scene.add_child(second)
	second.call("install", player.global_position + Vector3(1.0, 0.0, 1.0),
		player, inventory, scene.get("preview_battlefield_props"))
	check((second.get("res_storage") as Dictionary).is_empty(), "new chest starts without resources")
	check((second.get("item_storage") as Dictionary).is_empty(), "new chest starts without items")
	check(bool(second.call("open")), "the second chest opens")
	check(not bool(chest.call("is_open")), "opening another chest closes the first window")
	second.call("_select_tab", "weapon")
	check(not (second.call("_ids_for", true) as Array).has("sword"), "sword stored in first chest is absent from second inventory")
	check(not bool(second.call("_transfer", "sword", 1, true)), "second chest cannot duplicate stored sword")
	second.call("_select_tab", "armor")
	check(not (second.call("_ids_for", true) as Array).has("armor_helm"), "armor stored in first chest is absent from second inventory")
	check(not bool(second.call("_transfer", "armor_helm", 1, true)), "second chest cannot duplicate stored armor")
	second.call("_select_tab", "resource")
	check(bool(second.call("_transfer", "wood", 2, true)), "wood transfers into second chest")
	check(int((chest.get("res_storage") as Dictionary).get("wood", 0)) == 1,
		"first chest keeps its own wood count")
	check(int((second.get("res_storage") as Dictionary).get("wood", 0)) == 2,
		"second chest keeps only its deposited wood")
	check(int(inventory.call("count", "wood"))
		+ int((chest.get("res_storage") as Dictionary).get("wood", 0))
		+ int((second.get("res_storage") as Dictionary).get("wood", 0)) == 5,
		"wood total across inventory and both chests is conserved")
	check(bool(second.call("_transfer", "wood", 1, false)), "one log returns from second chest")
	check(int((chest.get("res_storage") as Dictionary).get("wood", 0)) == 1
		and int((second.get("res_storage") as Dictionary).get("wood", 0)) == 1,
		"taking from second chest does not change first chest")
	check(bool(chest.call("open")), "first chest reopens")
	chest.call("_select_tab", "weapon")
	check(bool(chest.call("_transfer", "sword", 1, false)), "sword returns from first chest")
	check(Array(scene.get_meta("chest_stored_items", [])).has("armor_helm"),
		"armor remains globally stored after sword retrieval")
	check(bool(second.call("open")), "second chest reopens")
	second.call("_select_tab", "weapon")
	check(bool(second.call("_transfer", "sword", 1, true)), "retrieved sword can move into second chest")
	check(not (chest.get("item_storage") as Dictionary).has("sword")
		and (second.get("item_storage") as Dictionary).has("sword"),
		"sword exists in exactly one chest")
	check(Array(scene.get_meta("chest_stored_items", [])).has("sword")
		and Array(scene.get_meta("chest_stored_items", [])).has("armor_helm"),
		"Q tracks items in both chests")
	second.call("close")
	chest.call("close")
	check(not bool(chest.call("is_open")), "the chest closes")
	var b_key := InputEventKey.new()
	b_key.pressed = true
	b_key.physical_keycode = KEY_B
	chest.get_viewport().push_input(b_key, true)
	await process_frame
	var equipment: Control = weapons.get("_walk_ui")
	check(bool(weapons.get("menu_open")) and not bool(inventory.call("is_open")),
		"B opens the shared Q equipment screen instead of the old resource window")
	check(is_instance_valid(equipment) and (equipment.get("resources_scroll") as Control).visible,
		"B selects the resources tab in the shared equipment screen")
	(equipment.get("_tab_buttons") as Dictionary)["armor"].pressed.emit()
	check((equipment.get("armor_scroll") as Control).visible,
		"armor is reachable from the B equipment screen")
	chest.get_viewport().push_input(b_key, true)
	await process_frame
	check(not bool(weapons.get("menu_open")), "B closes the shared equipment screen")
	print("CHEST60_RESULT ", JSON.stringify({"checks": checks, "failures": failures}))
	scene.queue_free()
	for frame in 3: await process_frame
	quit(0 if failures.is_empty() else 1)
