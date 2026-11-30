extends SceneTree

const Merchant = preload("res://scripts/trade/merchant60.gd")
const Inventory = preload("res://scripts/inventory/resource_inventory.gd")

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
	var player := CharacterBody3D.new()
	root.add_child(player)
	var inventory := Inventory.new()
	root.add_child(inventory)
	inventory.install(player)
	var merchant := Merchant.new()
	root.add_child(merchant)
	merchant.install(Vector3.ZERO, player, inventory)
	var panel: Node = merchant.get("_trade_panel")
	check(merchant.open(), "merchant opens the shared transfer panel")
	var tabs: Dictionary = panel.get("_tab_buttons")
	for category in ["weapon", "armor", "resource"]:
		check((tabs[category] as Array).size() == 1, category + " has only the player tab")
	panel.call("_select_tab", "resource")
	check((panel.call("_ids_for", false) as Array).has("wood"), "merchant starter wood visible")
	check(not (panel.call("_ids_for", false) as Array).has("coins"), "coins are currency, not wares")
	check(inventory.add_resource("wood", 5), "seed player wood")
	check(panel.call("_transfer", "wood", 3, true, 4), "sell 3 wood into selected merchant slot")
	check(inventory.count("wood") == 2 and int(merchant.stock.wood) == 8,
		"partial sale conserves wood")
	check(inventory.count("coins") > 0, "sale pays coins")
	check(int((panel.get("_slot_positions") as Dictionary).resource.right.wood) == 4,
		"merchant goods use chosen slot")
	check(panel.call("_transfer", "wood", 1, false, 5), "buy one wood back")
	check(inventory.count("wood") == 3 and int(merchant.stock.wood) == 7,
		"purchase conserves wood")
	check(not panel.call("_transfer", "stone", 100, false), "cannot buy beyond merchant stock")
	panel.set("_tab", "weapon")
	merchant.item_stock["sword"] = 1
	check((panel.call("_ids_for", false) as Array).has("sword"), "sold weapon appears among wares")
	panel.set("_tab", "armor")
	merchant.item_stock["armor_helm"] = 1
	check((panel.call("_ids_for", false) as Array).has("armor_helm"), "sold armor appears among wares")
	check(not (panel.call("_ids_for", false) as Array).has("sword"), "armor tab filters merchant wares")
	check(merchant.close() and not merchant.is_open(), "merchant closes")
	check(merchant.open(), "merchant can reopen")
	check(panel.close() and not merchant.is_open(), "close button clears merchant state")
	print("MERCHANT_TRADE61_RESULT ", JSON.stringify({"checks": checks, "failures": failures}))
	quit(0 if failures.is_empty() else 1)
