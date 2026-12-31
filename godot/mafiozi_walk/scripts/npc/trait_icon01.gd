extends Control
## Small drawn pictograms, not font/emoji glyphs. Native hover tooltips.
const Personality = preload("res://scripts/npc/personality01.gd")
var trait_id := "calm"
var appearance := "dark"
var hovered := false

func configure(id: String) -> void:
	trait_id = id
	var info: Dictionary = Personality.TRAITS[id]
	tooltip_text = str(info.title) + "\n" + str(info.description)
	custom_minimum_size = Vector2(34, 34)
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_HELP
	focus_mode = Control.FOCUS_ALL
	queue_redraw()

func _ready() -> void:
	mouse_entered.connect(func() -> void: hovered = true; queue_redraw())
	mouse_exited.connect(func() -> void: hovered = false; queue_redraw())
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)

func set_appearance(value: String) -> void:
	appearance = value
	queue_redraw()

func _make_custom_tooltip(_text: String) -> Object:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", get_theme_stylebox("panel", "TooltipPanel"))
	var label := Label.new()
	label.custom_minimum_size.x = 270
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.text = tooltip_text
	label.add_theme_font_size_override("font_size", 16)
	label.add_theme_color_override("font_color", Color("30281e") if appearance == "parchment" else Color("eee8d8"))
	panel.add_child(label)
	return panel

func _line(points: Array, ink: Color, width := 1.8) -> void:
	var polygon := PackedVector2Array()
	for p: Vector2 in points: polygon.append(p)
	draw_polyline(polygon, ink, width, true)

func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0, size / Vector2(34, 34))
	var paper := appearance == "parchment"
	var ink := Color("70502c") if paper else Color("dcc58a")
	var fill := Color("dbc79f") if paper else Color("293537")
	if hovered or has_focus(): fill = fill.lightened(0.12)
	draw_circle(Vector2(17, 17), 15.5, fill, true, -1, true)
	draw_arc(Vector2(17, 17), 15.5, 0, TAU, 48, ink.darkened(0.25), 1.2, true)
	match trait_id:
		"calm":
			_line([Vector2(8, 14), Vector2(12, 12), Vector2(17, 14), Vector2(22, 12), Vector2(26, 14)], ink)
			_line([Vector2(8, 21), Vector2(12, 19), Vector2(17, 21), Vector2(22, 19), Vector2(26, 21)], ink)
		"curious":
			draw_arc(Vector2(15, 14), 6, 0, TAU, 32, ink, 2, true)
			_line([Vector2(20, 19), Vector2(26, 25)], ink, 2.5)
		"cautious":
			_line([Vector2(17, 7), Vector2(26, 10), Vector2(24, 21), Vector2(17, 27), Vector2(10, 21), Vector2(8, 10), Vector2(17, 7)], ink)
			_line([Vector2(17, 12), Vector2(17, 19)], ink)
			draw_circle(Vector2(17, 23), 1, ink, true, -1, true)
		"gentle":
			_line([Vector2(17, 25), Vector2(8, 16), Vector2(8, 12), Vector2(11, 9), Vector2(14, 9), Vector2(17, 12), Vector2(20, 9), Vector2(23, 9), Vector2(26, 12), Vector2(26, 16), Vector2(17, 25)], ink)
		"blunt":
			_line([Vector2(20, 7), Vector2(10, 18), Vector2(17, 18), Vector2(14, 27), Vector2(25, 14), Vector2(18, 14), Vector2(20, 7)], ink, 2)
		"terse", "talkative":
			_line([Vector2(8, 9), Vector2(25, 9), Vector2(25, 21), Vector2(16, 21), Vector2(11, 26), Vector2(11, 21), Vector2(8, 21), Vector2(8, 9)], ink)
			_line([Vector2(12, 15), Vector2(21, 15)], ink)
			if trait_id == "talkative":
				_line([Vector2(12, 12), Vector2(21, 12)], ink, 1.3)
				_line([Vector2(12, 18), Vector2(21, 18)], ink, 1.3)
		"amenable":
			_line([Vector2(7, 17), Vector2(12, 12), Vector2(17, 14), Vector2(21, 11), Vector2(28, 17), Vector2(21, 25), Vector2(16, 22), Vector2(12, 23), Vector2(7, 17)], ink)
			_line([Vector2(12, 12), Vector2(13, 18), Vector2(17, 19), Vector2(20, 16), Vector2(25, 21)], ink)
		"stubborn":
			_line([Vector2(9, 25), Vector2(8, 17), Vector2(12, 10), Vector2(20, 8), Vector2(26, 14), Vector2(25, 25), Vector2(9, 25)], ink, 2)
			_line([Vector2(12, 18), Vector2(22, 18)], ink, 2)
