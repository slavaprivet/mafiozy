extends "res://scripts/npc/trait_icon01.gd"
## The dynamic attitude to this player, separate from fixed personality traits.
var mood := "neutral"

func configure_mood(info: Dictionary) -> void:
	mood = str(info.get("mood", "neutral"))
	var explanation := "Пока присматривается к вам."
	match mood:
		"friend": explanation = "Рад общению и больше вам доверяет."
		"warm": explanation = "Ваше общение оставило хорошее впечатление."
		"annoyed": explanation = "Вы его задели. Новая грубость может привести к ссоре."
		"wary": explanation = "Между вами остался неприятный осадок."
		"furious": explanation = "Ссора: пока не хочет с вами говорить.\nЕщё около %.1f игровых ч." % (ceilf(float(info.get("remaining_hours", 0.0)) * 10.0) / 10.0)
	tooltip_text = "Отношение к тебе: " + str(info.get("label", "Нейтрально")) + "\n" + explanation
	custom_minimum_size = Vector2(34, 34)
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_HELP
	focus_mode = Control.FOCUS_ALL
	queue_redraw()

func _draw() -> void:
	var side := minf(size.x, size.y)
	draw_set_transform((size - Vector2.ONE * side) * 0.5, 0, Vector2.ONE * (side / 34.0))
	var ink := Color("b9b8a5")
	if mood in ["friend", "warm"]: ink = Color("73ba84")
	elif mood == "annoyed": ink = Color("d9ac57")
	elif mood == "furious": ink = Color("d87565")
	elif mood == "wary": ink = Color("b29b83")
	if appearance == "parchment": ink = ink.darkened(0.38)
	var fill := Color("dbc79f") if appearance == "parchment" else Color("293537")
	if hovered or has_focus(): fill = fill.lightened(0.12)
	draw_circle(Vector2(17, 17), 15.5, fill, true, -1, true)
	draw_arc(Vector2(17, 17), 15.5, 0, TAU, 48, ink, 1.2, true)
	draw_circle(Vector2(12, 14), 1.4, ink, true, -1, true)
	draw_circle(Vector2(22, 14), 1.4, ink, true, -1, true)
	if mood in ["friend", "warm"]:
		draw_arc(Vector2(17, 17), 7, 0.15, PI - 0.15, 20, ink, 1.8, true)
	elif mood in ["annoyed", "furious", "wary"]:
		draw_arc(Vector2(17, 27), 7, PI + 0.3, TAU - 0.3, 20, ink, 1.8, true)
		_line([Vector2(9, 9), Vector2(14, 11)], ink)
		_line([Vector2(20, 11), Vector2(25, 9)], ink)
	else:
		_line([Vector2(12, 23), Vector2(22, 23)], ink)
