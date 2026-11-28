extends Panel
## Ячейка стола кузницы под ресурс: принимает перетаскивание из инвентаря,
## показывает иконку ресурса и сколько уже положено из нужного.

signal drop_requested(resource_id: String, amount: int)
signal return_requested(resource_id: String)

const ResourceIcon := preload("res://scripts/inventory/resource_item_icon.gd")
const TITLES := {"wood":"Древесина", "stone":"Камень", "iron":"Железо"}

var resource_id := "wood"
var required := 2
var stored := 0
var _icon: Control
var _count: Label


func configure(id: String, need: int) -> void:
	resource_id = id
	required = need
	custom_minimum_size = Vector2(78,78)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var style := StyleBoxFlat.new()
	style.bg_color = Color("f3e6c8"); style.border_color = Color("b99a6c")
	style.set_border_width_all(2); style.set_corner_radius_all(8)
	add_theme_stylebox_override("panel",style)
	_icon = ResourceIcon.new(); _icon.set_kind(id); _icon.position = Vector2(9,6); _icon.size = Vector2(60,60)
	_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(_icon)
	_count = Label.new(); _count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_count.position = Vector2(0,58); _count.size = Vector2(78,18)
	_count.add_theme_font_size_override("font_size",12); _count.add_theme_color_override("font_color",Color("3a2c1c"))
	_count.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(_count)
	_refresh()


func set_required(need: int) -> void:
	required = need
	_refresh()


func set_stored(value: int) -> void:
	stored = value
	_refresh()


func _refresh() -> void:
	if is_instance_valid(_count): _count.text = "%d / %d" % [stored,required]
	if is_instance_valid(_icon): _icon.modulate = Color(1,1,1,1) if stored > 0 else Color(1,1,1,0.35)
	tooltip_text = "%s · нужно %d\nсейчас: %d\nперетащи сюда или нажми, чтобы вернуть" % [str(TITLES.get(resource_id,"Ресурс")),required,stored]


func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	return data is Dictionary and str(data.get("resource_id","")) == resource_id


func _drop_data(_at_position: Vector2, data: Variant) -> void:
	if not data is Dictionary: return
	drop_requested.emit(resource_id,int(data.get("amount",1)))


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and stored > 0:
		return_requested.emit(resource_id)
