extends SceneTree

const ArsenalCard = preload("res://scripts/weapons/arsenal_card.gd")

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var holder := Control.new()
	root.add_child(holder)
	var dropped: Array[String] = []
	var cards: Array[Button] = []
	for id in ["sword", "hatchet", "mace", "armor_helm"]:
		var card := ArsenalCard.new()
		card.configure(id, Rect2(-100, -100, 1, 1))
		card.drag_dropped.connect(func(item_id: String): dropped.append(item_id))
		holder.add_child(card)
		cards.append(card)
	await process_frame
	# Drag-end notifications reach every Control. Only the source may discard.
	cards[0].set("_drag_active", true)
	ArsenalCard._active_drag_card = weakref(cards[0])
	for card in cards:
		card.notification(Control.NOTIFICATION_DRAG_END)
	if dropped != ["sword"]:
		push_error("ARSENAL_DRAG_ISOLATION_FAIL dropped=" + str(dropped))
		quit(1)
		return
	# A second drag must remain independent from the first.
	cards[3].set("_drag_active", true)
	ArsenalCard._active_drag_card = weakref(cards[3])
	for card in cards:
		card.notification(Control.NOTIFICATION_DRAG_END)
	if dropped != ["sword", "armor_helm"]:
		push_error("ARSENAL_DRAG_ISOLATION_FAIL second=" + str(dropped))
		quit(1)
		return
	# An old card retaining its flag cannot discard during another card's drag.
	cards[1].set("_drag_active", true)
	cards[0].set("_drag_active", true)
	ArsenalCard._active_drag_card = weakref(cards[0])
	for card in cards:
		card.notification(Control.NOTIFICATION_DRAG_END)
	if dropped != ["sword", "armor_helm", "sword"]:
		push_error("ARSENAL_DRAG_ISOLATION_FAIL stale=" + str(dropped))
		quit(1)
		return
	print("ARSENAL_DRAG_ISOLATION_PASS ", dropped)
	quit()
