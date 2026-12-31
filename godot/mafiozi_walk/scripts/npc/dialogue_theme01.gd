extends RefCounted
## Two readable medieval dialogue treatments sharing the same UI and behaviour.


static func box(fill: Color, edge: Color, padding: int, radius: int = 6) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = edge
	style.set_border_width_all(1)
	style.set_corner_radius_all(radius)
	style.content_margin_left = padding
	style.content_margin_right = padding
	style.content_margin_top = padding
	style.content_margin_bottom = padding
	return style


static func build(appearance: String) -> Theme:
	var parchment := appearance == "parchment"
	var panel := Color("e8d8b7") if parchment else Color("1c2225")
	var inset := Color("f2e6cd") if parchment else Color("12191c")
	var ink := Color("30281e") if parchment else Color("eee8d8")
	var muted := Color("6c5940") if parchment else Color("bcb49f")
	var accent := Color("80613a") if parchment else Color("b59a60")
	var border := Color("b39a70") if parchment else Color("555548")
	var button := Color("dac6a0") if parchment else Color("303a3e")
	var hover := Color("cfb88c") if parchment else Color("424d4e")
	var theme := Theme.new()
	theme.default_font_size = 20
	theme.set_color("font_color", "Label", ink)
	theme.set_stylebox("panel", "TooltipPanel", box(panel, accent, 12, 7))
	theme.set_color("font_color", "TooltipLabel", ink)
	theme.set_font_size("font_size", "TooltipLabel", 16)
	theme.set_type_variation("NpcMuted", "Label")
	theme.set_color("font_color", "NpcMuted", muted)
	theme.set_type_variation("NpcBadge", "PanelContainer")
	theme.set_stylebox("panel", "NpcBadge", box(button, accent, 2, 8))
	theme.set_type_variation("NpcLogArea", "PanelContainer")
	theme.set_stylebox("panel", "NpcLogArea", box(inset, border, 12, 8))
	theme.set_type_variation("NpcUserBubble", "PanelContainer")
	theme.set_stylebox("panel", "NpcUserBubble", box(Color("e4cfa8") if parchment else Color("343b36"), border, 14, 8))
	theme.set_type_variation("NpcReplyBubble", "PanelContainer")
	theme.set_stylebox("panel", "NpcReplyBubble", box(Color("f4ead5") if parchment else Color("202b2e"), border, 14, 8))
	var outer := box(panel, accent, 0, 8)
	outer.set_border_width_all(2)
	outer.shadow_color = Color(0, 0, 0, 0.5)
	outer.shadow_size = 12
	theme.set_stylebox("panel", "PanelContainer", outer)
	for control: String in ["TextEdit", "LineEdit"]:
		theme.set_stylebox("normal", control, box(inset, border, 12))
		theme.set_stylebox("read_only", control, box(inset, border, 12))
		var focus := box(Color(0, 0, 0, 0), accent, 12)
		focus.draw_center = false
		focus.set_border_width_all(2)
		theme.set_stylebox("focus", control, focus)
		theme.set_color("font_color", control, ink)
		theme.set_color("font_readonly_color", control, ink)
		theme.set_color("font_uneditable_color", control, ink)
		theme.set_color("font_placeholder_color", control, muted)
		theme.set_color("caret_color", control, accent)
		theme.set_color("selection_color", control, Color("bda378") if parchment else Color("59665e"))
		theme.set_color("selected_font_color", control, ink)
	theme.set_constant("line_spacing", "TextEdit", 6)
	for state: String in ["normal", "hover", "pressed", "disabled", "focus"]:
		var fill := hover if state in ["hover", "pressed"] else button
		theme.set_stylebox(state, "Button", box(fill, accent if state != "disabled" else border, 10))
	theme.set_color("font_color", "Button", ink)
	theme.set_color("font_hover_color", "Button", ink)
	theme.set_color("font_pressed_color", "Button", ink)
	theme.set_color("font_focus_color", "Button", ink)
	theme.set_color("font_disabled_color", "Button", muted.darkened(0.15))
	theme.set_font_size("font_size", "Button", 18)
	theme.set_type_variation("NpcSendButton", "Button")
	for state: String in ["normal", "hover", "pressed", "disabled", "focus"]:
		var fill := Color("755331") if parchment else Color("635638")
		if state == "hover": fill = fill.lightened(0.1)
		if state == "disabled": fill = button
		theme.set_stylebox(state, "NpcSendButton", box(fill, accent, 10))
	for state: String in ["font_color", "font_focus_color", "font_hover_color", "font_pressed_color"]:
		theme.set_color(state, "NpcSendButton", Color("fff3da"))
	var line := StyleBoxLine.new()
	line.color = border
	line.thickness = 1
	theme.set_stylebox("separator", "HSeparator", line)
	var frame := box(panel, accent, 2, 8)
	frame.border_width_top = 30
	theme.set_stylebox("embedded_border", "Window", frame)
	theme.set_color("title_color", "Window", ink)
	theme.set_font_size("title_font_size", "Window", 17)
	return theme
