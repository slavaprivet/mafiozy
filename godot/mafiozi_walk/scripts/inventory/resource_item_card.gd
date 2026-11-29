extends Button
## Dragging this card outside the inventory requests one atomic world drop.

const ResourceItemIcon=preload("res://scripts/inventory/resource_item_icon.gd")
signal drop_outside(item_id: String, amount: int)
signal drag_started(item_id: String)
signal context_requested(item_id: String, screen_position: Vector2)

var item_id:=""
var available_count:=0
var drop_boundary: Control
var _drag_amount:=0

func configure(id: String,boundary: Control) -> void:
	item_id=id; drop_boundary=boundary

func set_available(value: int) -> void:
	available_count=maxi(0,value)

func _gui_input(event: InputEvent) -> void:
	if not event is InputEventMouseButton: return
	var mouse := event as InputEventMouseButton
	if mouse.button_index != MOUSE_BUTTON_RIGHT or not mouse.pressed or available_count <= 0: return
	context_requested.emit(item_id, get_viewport().get_mouse_position())
	accept_event()

func _get_drag_data(_at_position: Vector2) -> Variant:
	_drag_handled=false
	if item_id.is_empty() or available_count<=0: return null
	# Перетаскивание из окна выбрасывает ровно ОДИН предмет, а не весь стак.
	_drag_amount=1
	drag_started.emit(item_id)
	var preview:=PanelContainer.new(); preview.custom_minimum_size=Vector2(150,112); preview.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var style:=StyleBoxFlat.new(); style.bg_color=Color("26302f"); style.border_color=Color("e0b65f"); style.set_border_width_all(2); style.set_corner_radius_all(10); preview.add_theme_stylebox_override("panel",style)
	var icon:=ResourceItemIcon.new(); icon.set_kind(item_id); icon.position=Vector2(10,4); icon.size=Vector2(130,74); icon.mouse_filter=Control.MOUSE_FILTER_IGNORE; preview.add_child(icon)
	var amount:=Label.new(); amount.text="ВЫБРОСИТЬ"; amount.position=Vector2(0,82); amount.size=Vector2(150,20)
	amount.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER; amount.add_theme_font_size_override("font_size",14)
	amount.add_theme_color_override("font_color",Color("ead9ad")); amount.mouse_filter=Control.MOUSE_FILTER_IGNORE; preview.add_child(amount)
	set_drag_preview(preview)
	var float_tween:=create_tween().bind_node(preview).set_loops()
	float_tween.tween_property(preview,"rotation",0.045,0.18).set_trans(Tween.TRANS_SINE)
	float_tween.tween_property(preview,"rotation",-0.045,0.18).set_trans(Tween.TRANS_SINE)
	return {"resource_id":item_id,"amount":_drag_amount}

var _drag_handled:=false

func _notification(what: int) -> void:
	if what!=NOTIFICATION_DRAG_END or _drag_amount<=0: return
	# Один дроп за одно перетаскивание: иначе отпускание мыши могло сработать
	# несколько раз и выбросить лишнее.
	if _drag_handled: return
	_drag_handled=true
	var amount:=_drag_amount; _drag_amount=0
	if get_viewport().gui_is_drag_successful() or not is_instance_valid(drop_boundary): return
	# Выброс за окном делает сам инвентарь: так он не теряется, даже если
	# карточка перестроилась во время перетаскивания.
	pass
