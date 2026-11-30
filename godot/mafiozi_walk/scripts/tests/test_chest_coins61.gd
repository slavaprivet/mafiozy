extends SceneTree

const Chest = preload("res://scripts/inventory/chest60.gd")
const Inventory = preload("res://scripts/inventory/resource_inventory.gd")
var failures: Array[String] = []
var checks := 0

func check(value: bool, name: String) -> void:
	checks += 1
	if not value:
		failures.append(name)
		push_error(name)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var player := CharacterBody3D.new()
	root.add_child(player)
	var inv := Inventory.new()
	root.add_child(inv)
	inv.install(player)
	var chest := Chest.new()
	root.add_child(chest)
	chest.set("player", player)
	chest.set("inventory", inv)
	chest.add_to_group("chest60")
	chest.call("_build_ui")
	(chest.get("_window") as Control).visible = true
	chest.call("_select_tab", "resource")
	check(inv.add_resource("coins", 10), "seed coins")
	check(chest.call("_transfer", "coins", 7, true, 1), "store seven coins")
	check(inv.count("coins") == 3 and int(chest.res_storage.get("coins", 0)) == 7,
		"stored coins conserved")
	check("МОНЕТЫ: 7" in (chest.get("_right_count") as Label).text,
		"chest shows its coin balance")
	var coin_stage := Node3D.new()
	root.add_child(coin_stage)
	check(chest.call("_build_icon_model", coin_stage, "coins") and coin_stage.get_child_count() >= 3,
		"coin card uses a three dimensional model")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	chest.call("_card_input", click, "coins", false, 7)
	chest.call("_finish_drag_at", chest.get("_press_at"))
	var popup: Control = chest.get("_amount_popup")
	check(popup.visible, "coin slider appears when clicking chest coin")
	var slider: HSlider = chest.get("_amount_slider")
	slider.value = 5
	chest.call("_confirm_amount")
	check(inv.count("coins") == 8 and int(chest.res_storage.get("coins", 0)) == 2,
		"slider withdraws selected five coins")
	check(chest.call("_transfer", "coins", 2, false), "withdraw remaining coins")
	check(inv.count("coins") == 10 and not chest.res_storage.has("coins"),
		"empty coin slot disappears")
	print("CHEST_COINS61_RESULT ", JSON.stringify({"checks": checks, "failures": failures}))
	quit(0 if failures.is_empty() else 1)
