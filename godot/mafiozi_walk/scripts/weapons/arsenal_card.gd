extends Button
## Карточка арсенала: её можно перетащить мышью из Q и выбросить на землю.

const WeaponIcon = preload("res://scripts/building/weapon_icon.gd")

signal drag_dropped(weapon_id: String)

static var _active_drag_card: WeakRef

var weapon_id := "None"
var menu_rect := Rect2()
var menu_control: Control
var _drag_active := false


func configure(id: String, menu_bounds: Variant) -> void:
	weapon_id = id
	if menu_bounds is Control: menu_control = menu_bounds
	elif menu_bounds is Rect2: menu_rect = menu_bounds


func _get_drag_data(_at_position: Vector2) -> Variant:
	if weapon_id in ["none","building_plan"] or disabled: return null
	_drag_active = true
	_active_drag_card = weakref(self)
	var preview := PanelContainer.new(); preview.custom_minimum_size = Vector2(164,112)
	preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new(); style.bg_color = Color("f6ecd4"); style.border_color = Color("d9a441")
	style.set_border_width_all(3); style.set_corner_radius_all(9); preview.add_theme_stylebox_override("panel",style)
	var image: Texture2D = null
	for node: Node in find_children("*","TextureRect",true,false):
		if node is TextureRect and is_instance_valid((node as TextureRect).texture):
			image = (node as TextureRect).texture; break
	if image != null:
		var picture := TextureRect.new(); picture.texture = image; picture.position = Vector2(13,3)
		picture.size = Vector2(138,76); picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		picture.mouse_filter = Control.MOUSE_FILTER_IGNORE; preview.add_child(picture)
	else:
		var icon := WeaponIcon.new(); icon.set_weapon(weapon_id); icon.position = Vector2(13,3)
		icon.size = Vector2(138,76); icon.mouse_filter = Control.MOUSE_FILTER_IGNORE; preview.add_child(icon)
	var label := Label.new(); label.text = "ВЫБРОСИТЬ"; label.position = Vector2(0,81)
	label.size = Vector2(164,23); label.add_theme_font_size_override("font_size",14)
	label.add_theme_color_override("font_color",Color("3a2c1c"))
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; label.mouse_filter = Control.MOUSE_FILTER_IGNORE; preview.add_child(label)
	set_drag_preview(preview)
	var float_tween := create_tween().bind_node(preview).set_loops()
	float_tween.tween_property(preview,"rotation",0.045,0.18).set_trans(Tween.TRANS_SINE)
	float_tween.tween_property(preview,"rotation",-0.045,0.18).set_trans(Tween.TRANS_SINE)
	return {"arsenal_id":weapon_id}


func _notification(what: int) -> void:
	if what != NOTIFICATION_DRAG_END: return
	if not _drag_active: return
	_drag_active = false
	if _active_drag_card == null or _active_drag_card.get_ref() != self: return
	_active_drag_card = null
	if get_viewport().gui_is_drag_successful(): return
	if weapon_id == "" or weapon_id == "None": return
	# Бросок за пределы окна арсенала = выбросить предмет.
	var bounds: Rect2 = menu_control.get_global_rect() if is_instance_valid(menu_control) else menu_rect
	if not bounds.has_point(get_viewport().get_mouse_position()):
		drag_dropped.emit(weapon_id)
