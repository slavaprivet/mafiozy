extends ScrollContainer
## Plain-text message cards. Network/model state stays in the conversation owner.

var _column: VBoxContainer
var _intro: Label
var _turns: Array[Dictionary] = []
var _serial := 0
var _bottom_pending := false


func _ready() -> void:
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	_column = VBoxContainer.new()
	_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_column.add_theme_constant_override("separation", 14)
	add_child(_column)
	_intro = Label.new()
	_intro.text = "Начни разговор своими словами."
	_intro.theme_type_variation = "NpcMuted"
	_intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_column.add_child(_intro)


func _card(parent: VBoxContainer, author: String, text: String, from_player: bool) -> Dictionary:
	var row := HBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(row)
	var spacer := Control.new()
	spacer.custom_minimum_size.x = 64
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if from_player: row.add_child(spacer)
	var bubble := PanelContainer.new()
	bubble.theme_type_variation = "NpcUserBubble" if from_player else "NpcReplyBubble"
	bubble.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(bubble)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 6)
	bubble.add_child(content)
	var byline := HBoxContainer.new()
	content.add_child(byline)
	var name_label := Label.new()
	name_label.text = author
	name_label.theme_type_variation = "NpcMuted"
	name_label.add_theme_font_size_override("font_size", 15)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	byline.add_child(name_label)
	var delivery := Label.new()
	delivery.theme_type_variation = "NpcMuted"
	delivery.add_theme_font_size_override("font_size", 13)
	byline.add_child(delivery)
	var body := Label.new()
	body.text = text
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.mouse_filter = Control.MOUSE_FILTER_PASS
	content.add_child(body)
	if not from_player: row.add_child(spacer)
	return {"body": body, "delivery": delivery, "row": row}


func begin_turn(text: String, npc_name: String) -> int:
	_serial += 1
	_intro.visible = false
	var group := VBoxContainer.new()
	group.add_theme_constant_override("separation", 12)
	_column.add_child(group)
	var user := _card(group, "Ты", text, true)
	user.delivery.text = "Отправлено"
	var npc := _card(group, npc_name, "…", false)
	npc.delivery.text = "Обдумывает ответ"
	_turns.append({"id": _serial, "group": group, "user": user, "npc": npc,
		"user_text": text, "reply": ""})
	_prune()
	_bottom.call_deferred()
	return _serial


func update_reply(id: int, text: String) -> void:
	var turn := _find(id)
	if turn.is_empty(): return
	var follow := _near_bottom()
	turn.reply = text
	turn.npc.body.text = text + " ▌"
	turn.npc.delivery.text = "Отвечает"
	if follow: _bottom.call_deferred()


func finish_turn(id: int, text: String, seconds: float) -> void:
	var turn := _find(id)
	if turn.is_empty(): return
	var follow := _near_bottom()
	turn.reply = text
	turn.npc.body.text = text
	turn.npc.delivery.text = "%.1f с" % seconds
	_prune()
	if follow: _bottom.call_deferred()


func fail_turn(id: int, cancelled: bool) -> void:
	var turn := _find(id)
	if turn.is_empty(): return
	var follow := _near_bottom()
	turn.npc.row.visible = false
	turn.user.delivery.text = "Отменено" if cancelled else "Ответ не получен"
	if follow: _bottom.call_deferred()


func _find(id: int) -> Dictionary:
	for turn: Dictionary in _turns:
		if int(turn.id) == id: return turn
	return {}


func _prune() -> void:
	var chars := 0
	for turn: Dictionary in _turns: chars += str(turn.user_text).length() + str(turn.reply).length()
	while _turns.size() > 8 or (chars > 14000 and _turns.size() > 1):
		var oldest: Dictionary = _turns.pop_front()
		chars -= str(oldest.user_text).length() + str(oldest.reply).length()
		oldest.group.queue_free()


func _near_bottom() -> bool:
	var bar := get_v_scroll_bar()
	return bar.max_value - scroll_vertical <= bar.page + 40.0


func _bottom() -> void:
	if _bottom_pending or not is_inside_tree(): return
	_bottom_pending = true
	var previous := scroll_vertical
	# Nested cards need layout passes before the scrollbar knows their new height.
	# Coalesce streaming updates and respect scrolling performed during that wait.
	await get_tree().process_frame
	if not is_inside_tree():
		_bottom_pending = false
		return
	await get_tree().process_frame
	_bottom_pending = false
	if not is_inside_tree(): return
	if scroll_vertical != previous and not _near_bottom(): return
	scroll_vertical = int(get_v_scroll_bar().max_value)
