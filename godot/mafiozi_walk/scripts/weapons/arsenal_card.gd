extends Button
## Карточка арсенала: её можно перетащить мышью из Q и выбросить на землю.

signal drag_dropped(weapon_id: String)

var weapon_id := "None"
var menu_rect := Rect2()


func configure(id: String, menu_bounds: Rect2) -> void:
	weapon_id = id
	menu_rect = menu_bounds


func _get_drag_data(_at_position: Vector2) -> Variant:
	var preview := PanelContainer.new(); preview.custom_minimum_size = Vector2(150,80)
	preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new(); style.bg_color = Color("f6ecd4"); style.border_color = Color("d9a441")
	style.set_border_width_all(3); style.set_corner_radius_all(9); preview.add_theme_stylebox_override("panel",style)
	var label := Label.new(); label.text = "ВЫБРОСИТЬ"
	label.add_theme_font_size_override("font_size",14); label.add_theme_color_override("font_color",Color("3a2c1c"))
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	preview.add_child(label)
	set_drag_preview(preview)
	return {"arsenal_id":weapon_id}


func _notification(what: int) -> void:
	if what != NOTIFICATION_DRAG_END: return
	if get_viewport().gui_is_drag_successful(): return
	if weapon_id == "" or weapon_id == "None": return
	# Бросок за пределы окна арсенала = выбросить предмет.
	if not menu_rect.has_point(get_viewport().get_mouse_position()):
		drag_dropped.emit(weapon_id)
