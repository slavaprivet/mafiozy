extends SceneTree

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
	var scene := load("res://scenes/castle.tscn") as PackedScene
	change_scene_to_packed(scene)
	for frame in 8: await process_frame
	var game := current_scene
	var merchant: Node = game.get("preview_merchant60")
	var inv: Node = game.get("preview_resource_inventory")
	check(is_instance_valid(merchant), "field merchant spawned")
	check(is_instance_valid(inv), "resource inventory spawned")
	if is_instance_valid(merchant) and is_instance_valid(inv):
		var panel: Node = merchant.get("_trade_panel")
		check(is_instance_valid(panel), "merchant panel exists")
		check(merchant.open(), "merchant scene panel opens")
		panel.call("_select_tab", "weapon")
		check((panel.call("_ids_for", true) as Array).has("sword"), "player sword offered for sale")
		var coins_before: int = int(inv.call("count", "coins"))
		check(panel.call("_transfer", "sword", 1, true, 3), "sell player sword")
		check(merchant.item_stock.has("sword") and inv.count("coins") > coins_before,
			"sword moves to trader and pays coins")
		check(not (panel.call("_ids_for", true) as Array).has("sword"), "sold sword leaves inventory")
		check((panel.call("_ids_for", false) as Array).has("sword"), "sold sword can be bought")
		check(panel.call("_transfer", "sword", 1, false) == false,
			"cannot buy sword without enough coins")
		inv.add_resource("coins", 100)
		check(panel.call("_transfer", "sword", 1, false), "buy sword back")
		check(not merchant.item_stock.has("sword") and (panel.call("_ids_for", true) as Array).has("sword"),
			"returned sword belongs to player")
		panel.call("_select_tab", "armor")
		check((panel.call("_ids_for", true) as Array).has("armor_body"), "player armor offered for sale")
		check(panel.call("_transfer", "armor_body", 1, true), "sell body armor")
		check(merchant.item_stock.has("armor_body") and not (panel.call("_ids_for", true) as Array).has("armor_body"),
			"sold armor leaves player inventory")
		inv.add_resource("coins", 200)
		check(panel.call("_transfer", "armor_body", 1, false), "buy body armor back")
		check(not merchant.item_stock.has("armor_body") and (panel.call("_ids_for", true) as Array).has("armor_body"),
			"armor returns to player inventory")
		merchant.close()
	print("MERCHANT_SCENE61_RESULT ", JSON.stringify({"checks": checks, "failures": failures}))
	quit(0 if failures.is_empty() else 1)
