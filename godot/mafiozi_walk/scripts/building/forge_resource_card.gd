extends Panel
## Компактная карточка ресурса в окне кузницы: иконка, количество и
## перетаскивание в ячейку стола.

const ResourceIcon := preload("res://scripts/inventory/resource_item_icon.gd")
const TITLES := {"wood":"Древесина · Брёвна", "stone":"Камень · Блоки", "iron":"Железо · Слитки"}

var inventory: Node
var resource_id := "wood"
var _icon: Control
var _count: Label


func configure(inv: Node, id: String) -> void:
	inventory = inv
	resource_id = id
	custom_minimum_size = Vector2(116,86)
	mouse_filter = Control.MOUSE_FILTER_STOP
	# Подпись при наведении: что это за ресурс и сколько его.
	tooltip_text = str(TITLES.get(id,"Ресурс"))
	var style := StyleBoxFlat.new()
	style.bg_color = Color("f3e6c8"); style.border_color = Color("b99a6c")
	style.set_border_width_all(1); style.set_corner_radius_all(7)
	add_theme_stylebox_override("panel",style)
	_icon = ResourceIcon.new(); _icon.set_kind(id)
	_icon.position = Vector2(13,4); _icon.size = Vector2(90,58); _icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_icon)
	_count = Label.new(); _count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_count.position = Vector2(0,62); _count.size = Vector2(116,20)
	_count.add_theme_font_size_override("font_size",12); _count.add_theme_color_override("font_color",Color("3a2c1c"))
	_count.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(_count)
	refresh()


func refresh() -> void:
	var amount := int(inventory.call("count",resource_id)) if is_instance_valid(inventory) else 0
	if is_instance_valid(_count): _count.text = "× %d" % amount
	if is_instance_valid(_icon): _icon.modulate = Color(1,1,1,1) if amount > 0 else Color(1,1,1,0.35)
	tooltip_text = "%s\nв наличии: %d\nперетащи в ячейку" % [str(TITLES.get(resource_id,"Ресурс")),amount]


func _get_drag_data(_at_position: Vector2) -> Variant:
	if not is_instance_valid(inventory): return null
	var amount := int(inventory.call("count",resource_id))
	if amount <= 0: return null
	var preview := PanelContainer.new(); preview.custom_minimum_size = Vector2(92,72); preview.size = Vector2(92,72)
	preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new(); style.bg_color = Color("f6ecd4"); style.border_color = Color("d9a441")
	style.set_border_width_all(3); style.set_corner_radius_all(9)
	style.shadow_color = Color(0,0,0,0.35); style.shadow_size = 6
	preview.add_theme_stylebox_override("panel",style)
	var icon := ResourceIcon.new(); icon.set_kind(resource_id); icon.custom_minimum_size = Vector2(86,64); icon.size = Vector2(86,64)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE; preview.add_child(icon)
	var label := Label.new(); label.text = "× %d" % amount; label.position = Vector2(52,44)
	label.add_theme_font_size_override("font_size",14); label.add_theme_color_override("font_color",Color("3a2c1c"))
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE; preview.add_child(label)
	# Курсор «несёт» саму иконку ресурса с количеством.
	set_drag_preview(preview)
	return {"resource_id":resource_id,"amount":amount}
