extends "res://scripts/inventory/chest60.gd"
## Reuses the chest's cards, 3D previews, drag ghost, slots and amount slider.
## The sole tab row is above the player's inventory; transfers are paid trades.

const ResourceCatalog = preload("res://scripts/inventory/resource_inventory.gd")

var merchant: Node

func bind(owner: Node, player_node: Node3D, inventory_node: Node) -> void:
	merchant = owner
	player = player_node
	inventory = inventory_node
	item_storage = merchant.get("item_stock")
	add_to_group("chest60") # The arsenal hides equipment currently owned by the trader.

func prompt() -> Dictionary:
	return {} # The merchant owns the E prompt.

func _unhandled_input(_event: InputEvent) -> void:
	pass # E and Escape are handled by the merchant.

func _process(_delta: float) -> void:
	_update_ghost()

func _build_ui() -> void:
	super._build_ui()
	for node: Node in _window.find_children("*", "Label", true, false):
		var label := node as Label
		if label.text == "СУНДУК": label.text = "ТОРГОВЕЦ"

func close() -> bool:
	var closed := super.close()
	if closed and is_instance_valid(merchant): merchant.set("_open", false)
	return closed

func refresh() -> void:
	super.refresh()
	if not is_instance_valid(_window) or not _window.visible: return
	if is_instance_valid(_left_count):
		_left_count.text = "ВСЕГО: %d · МОНЕТЫ: %d ₡" % [
			_total_left(), int(inventory.call("count", "coins"))]
	if is_instance_valid(_right_count):
		var total := 0
		for id: String in _ids_for(false): total += _amount_of(id, false)
		_right_count.text = "ТОВАРОВ: %d" % total

func _panel_body(panel: PanelContainer, title_text: String, hint_text: String) -> Array:
	if title_text == "СУНДУК":
		title_text = "ТОРГОВЕЦ"
		hint_text = "перетащи к себе — купить за монеты · ПКМ — всё"
	else:
		hint_text = "перетащи торговцу — продать · ЛКМ — количество"
	return super._panel_body(panel, title_text, hint_text)

func _ids_for(side_left: bool) -> Array:
	if _tab == "resource":
		var result: Array = []
		for id: String in ResourceCatalog.CATALOG.keys():
			if id == "coins": continue
			if _resource_amount(id, side_left) > 0: result.append(id)
		return result
	if side_left: return super._ids_for(true)
	var result: Array = []
	for id: String in item_storage.keys():
		if (id.begins_with("armor_")) == (_tab == "armor"):
			result.append(id)
	return result

func _resource_amount(id: String, side_left: bool) -> int:
	if side_left:
		return int(inventory.call("count", id)) if is_instance_valid(inventory) else 0
	return int((merchant.get("stock") as Dictionary).get(id, 0))

func _amount_of(id: String, side_left: bool) -> int:
	if _tab == "resource": return _resource_amount(id, side_left)
	return super._amount_of(id, side_left)

func _card(grid: GridContainer, id: String, amount: int, side_left: bool, index: int) -> void:
	super._card(grid, id, amount, side_left, index)
	var card := grid.get_child(grid.get_child_count() - 1) as Control
	var price := int(merchant.call("price_of", id)) if _tab == "resource" and side_left else \
		int(merchant.call("buy_price", id)) if _tab == "resource" else \
		int(merchant.call("item_sell_price", id)) if side_left else \
		int(merchant.call("item_buy_price", id))
	for node: Node in card.find_children("*", "Label", true, false):
		var label := node as Label
		if label.text.begins_with("× "):
			label.text = "× %d · %d ₡" % [amount, price]
			break

func _transfer(id: String, amount: int, from_left: bool, target_slot: int = -1) -> bool:
	if not is_instance_valid(merchant) or amount <= 0: return false
	if not _ids_for(from_left).has(id) or _amount_of(id, from_left) < amount: return false
	if target_slot >= 0 and _slot_item(not from_left, target_slot) not in ["", id]: return false
	var ok := false
	if _tab == "resource":
		var result: Dictionary = merchant.call("sell" if from_left else "buy", id, amount)
		ok = bool(result.get("ok", false)) and int(result.get("amount", 0)) == amount
	elif amount == 1:
		if from_left:
			if item_storage.has(id) or not _prepare_item_storage(id): return false
			var payment := int(merchant.call("item_sell_price", id))
			if payment <= 0 or not bool(inventory.call("add_resource", "coins", payment)):
				return false
			item_storage[id] = 1
			merchant.set("coins_sold", int(merchant.get("coins_sold")) + payment)
			ok = true
		else:
			var price := int(merchant.call("item_buy_price", id))
			if price <= 0 or not bool(inventory.call("spend_resource", "coins", price)):
				if inventory.has_method("notify"):
					inventory.call("notify", "Не хватает монет для покупки", false)
				return false
			item_storage.erase(id)
			merchant.set("coins_spent", int(merchant.get("coins_spent")) + price)
			ok = true
		_sync_kept_items()
		_notify_arsenal()
	if not ok: return false
	_place_in_slot(id, not from_left, target_slot)
	if _amount_of(id, from_left) <= 0: _positions(from_left).erase(id)
	refresh()
	return true
