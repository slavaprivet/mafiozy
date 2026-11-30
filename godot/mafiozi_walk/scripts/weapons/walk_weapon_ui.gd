extends Control
const Crosshair = preload("res://scripts/weapons/walk_weapon_crosshair.gd")
## Лист пергамента с карандашным наброском кибитки для карточки «План постройки».
const PlanIcon = preload("res://scripts/building/building_plan_icon.gd")
const WeaponIcon = preload("res://scripts/building/weapon_icon.gd")
const ArsenalCard = preload("res://scripts/weapons/arsenal_card.gd")
const ARMOR_NAMES := {"armor_helm":"Тяжёлый шлем", "armor_body":"Тяжёлый нагрудник",
	"armor_pants":"Тяжёлые понти", "armor_boots":"Тяжёлые наголенники"}
## Source visual system: assets/maps/city_rebuild_v1/weapon_hud.mjs:6-20, 65-91.
## Root-owned proposal. UI never mutates inventory, ammo, cargo or item identity.
var host: Node
var menu: PanelContainer
var launcher: Button
var _arsenal_status: Label
var title: Label
var ammo: Label
var count: Label
var grid: GridContainer
var scroll: ScrollContainer
var crosshair: Control
var photo: TextureRect
var plan_icon: Control
var _keycap: PanelContainer
var _plan_skin := false
var choices: Dictionary = {}
var textures: Dictionary = {}
var armor_scroll: ScrollContainer
var armor_grid: GridContainer
var _tab_buttons: Dictionary = {}
var _worn_armor: Array[String] = []
var _owned_armor: Array[String] = ["armor_helm","armor_body","armor_pants","armor_boots"]
var _drop_popup: PanelContainer
var _normal: StyleBoxFlat
var _selected: StyleBoxFlat
var _icon_material: ShaderMaterial
var _last_size := Vector2.ZERO
var _hud_signature := ""
var _menu_signature := ""
var _inventory_revision := 0
var _previous_id := ""
const FAMILIES := {"building_plan":"СТРОИТЕЛЬСТВО · ПКМ", "hatchet":"ТОПОРИК · МЕТАНИЕ", "none":"УБРАТЬ ОРУЖИЕ","sword":"МЕЧ · БЛИЖНИЙ БОЙ","axe":"ТОПОР · ДВУРУЧНОЕ","mace":"БУЛАВА · ОДНОРУЧНОЕ","sledge":"КУВАЛДА · ДВУРУЧНОЕ","spear":"КОПЬЁ · КОЛЮЩЕЕ","bow":"ЛУК · ДАЛЬНИЙ БОЙ","shield":"ЩИТ · БЛОК (ПКМ)","nagan":"РЕВОЛЬВЕР","tt_pistol":"ПИСТОЛЕТ","revolver":"РЕВОЛЬВЕР","deagle":"ТЯЖЁЛЫЙ ПИСТОЛЕТ","golden_colt":"ПИСТОЛЕТ","sawn_off":"ДРОБОВИК","shotgun":"ДРОБОВИК","uzi":"ПИСТОЛЕТ-ПУЛЕМЁТ","golden_uzi":"ПИСТОЛЕТ-ПУЛЕМЁТ","ak74":"АВТОМАТ","m16":"АВТОМАТ","tommy_gun":"ПИСТОЛЕТ-ПУЛЕМЁТ","sniper":"ВИНТОВКА","rpg":"ГРАНАТОМЁТ"}
## DSH_SWORD_PROTO: the prototype sword is always available in the arsenal menu.
const SWORD_ID := "sword"
## DSH_BOW_PROTO: the test bow, shown with its quiver count on the weapon card.
const BOW_ID := "bow"
## DSH_MELEE_SET: every melee weapon of the set, shown with its own category.
const MELEE_IDS := {"hatchet":"ТОПОРИК · МЕТАНИЕ", "shield":"ЩИТ · БЛОК (ПКМ)", "sword":"МЕЧ · БЛИЖНИЙ БОЙ", "mace":"БУЛАВА · ОДНОРУЧНОЕ", "axe":"ТОПОР · ДВУРУЧНОЕ", "sledge":"КУВАЛДА · ДВУРУЧНОЕ", "spear":"КОПЬЁ · КОЛЮЩЕЕ"}
const TWO_SLOT_IDS := ["axe", "sledge", "spear", "bow", "sawn_off", "shotgun", "ak74", "m16", "tommy_gun", "sniper", "rpg"]
const CARD_NAMES := {"building_plan":"План постройки", "hatchet":"Метательный топорик", "none":"Свободные руки", "sword":"Меч", "mace":"Булава", "axe":"Двуручный топор", "sledge":"Кувалда", "spear":"Копьё", "bow":"Лук", "shield":"Щит"}
const CARD_ORDER := ["building_plan","hatchet","none","sword","axe","mace","sledge","spear","bow","shield","nagan","tt_pistol","revolver","deagle","golden_colt","sawn_off","shotgun","uzi","golden_uzi","ak74","m16","tommy_gun","sniper","rpg"]

static func panel_style(background: String, border: String, radius: int = 6) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(background); style.border_color = Color(border)
	style.set_border_width_all(1); style.set_corner_radius_all(radius)
	style.shadow_color = Color(0,0,0,.42); style.shadow_size = 5; style.shadow_offset = Vector2(0,3)
	return style

static func label(value: String, pixels: int, color: String = "d6d7d2") -> Label:
	var result := Label.new(); result.text = value
	result.add_theme_font_size_override("font_size", pixels)
	result.add_theme_color_override("font_color", Color(color))
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return result

static func margins(amount: int) -> MarginContainer:
	var result := MarginContainer.new()
	for side: String in ["left","right","top","bottom"]: result.add_theme_constant_override("margin_"+side, amount)
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return result

static func keycap(key: String, gold: bool = false) -> PanelContainer:
	var result := PanelContainer.new(); result.custom_minimum_size = Vector2(30,30)
	result.add_theme_stylebox_override("panel",panel_style("9c8155" if gold else "30373c", "bba783" if gold else "69706f",4))
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var text := label(key,16 if gold else 13,"211d17" if gold else "d6d7d2")
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; result.add_child(text)
	return result

static func picture(height: float) -> TextureRect:
	var result := TextureRect.new(); result.custom_minimum_size = Vector2(0,height)
	result.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; result.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return result

func configure(weapon_host: Node, baked_textures: Dictionary = {}) -> void:
	host = weapon_host; textures = baked_textures
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); mouse_filter = Control.MOUSE_FILTER_IGNORE
	_normal = panel_style("e9dcc0","a48b62",7); _selected = panel_style("f6e7bd","bd8337",7)
	_icon_material = ShaderMaterial.new()
	var icon_shader := Shader.new()
	# The game renders its model thumbnails with transparent backgrounds. Keep dark
	# leather and bowstring visible, and reveal a warm edge around the hovered item.
	icon_shader.code = """shader_type canvas_item;
uniform float glow : hint_range(0.0, 1.0) = 0.0;
void fragment() {
	vec4 c = texture(TEXTURE, UV);
	vec2 d = TEXTURE_PIXEL_SIZE * 3.0;
	float near_alpha = max(max(texture(TEXTURE, UV + vec2(d.x, 0.0)).a,
		texture(TEXTURE, UV - vec2(d.x, 0.0)).a),
		max(texture(TEXTURE, UV + vec2(0.0, d.y)).a,
		texture(TEXTURE, UV - vec2(0.0, d.y)).a));
	float rim = glow * max(near_alpha - c.a, 0.0) * 0.8;
	vec3 colour = c.rgb * (1.0 + glow * 0.28) + vec3(0.23, 0.13, 0.025) * glow * c.a;
	COLOR = vec4(colour + vec3(1.0, 0.69, 0.24) * rim, max(c.a, rim));
}"""
	_icon_material.shader = icon_shader
	launcher = Button.new(); launcher.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND; launcher.focus_mode = Control.FOCUS_NONE
	launcher.add_theme_stylebox_override("normal",panel_style("252b2f","5b605f"))
	launcher.add_theme_stylebox_override("hover",panel_style("30383d","b09a74"))
	launcher.add_theme_stylebox_override("pressed",_selected)
	launcher.pressed.connect(_launcher_pressed); add_child(launcher)
	var padding := margins(10); padding.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); launcher.add_child(padding)
	var row := HBoxContainer.new(); row.mouse_filter = Control.MOUSE_FILTER_IGNORE; row.add_theme_constant_override("separation",12); padding.add_child(row)
	photo = picture(58); photo.custom_minimum_size.x = 112; row.add_child(photo)
	plan_icon = PlanIcon.new(); plan_icon.custom_minimum_size = Vector2(112,58); plan_icon.visible = false; row.add_child(plan_icon)
	var copy := VBoxContainer.new(); copy.mouse_filter = Control.MOUSE_FILTER_IGNORE; copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL; row.add_child(copy)
	title = label("Без оружия",14); copy.add_child(title)
	ammo = label("ОРУЖИЕ УБРАНО",12,"adb8be"); copy.add_child(ammo)
	_keycap = keycap("Q"); row.add_child(_keycap)
	menu = PanelContainer.new(); menu.visible = false; add_child(menu)
	menu.add_theme_stylebox_override("panel",panel_style("e7d5adf8","8d6942",9))
	var menu_margin := margins(15); menu.add_child(menu_margin)
	var column := VBoxContainer.new(); column.add_theme_constant_override("separation",10); menu_margin.add_child(column)
	var heading := HBoxContainer.new(); column.add_child(heading)
	var heading_copy := VBoxContainer.new(); heading_copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL; heading.add_child(heading_copy)
	heading_copy.add_child(label("А Р С Е Н А Л",18,"382b1f"))
	count = label("",11,"66533c"); heading_copy.add_child(count)
	_arsenal_status = label("",10,"765f42"); heading_copy.add_child(_arsenal_status)
	var close := Button.new(); close.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND; close.text = "×"; close.custom_minimum_size = Vector2(30,30); close.pressed.connect(func(): host.set_menu(false)); heading.add_child(close)
	# Вкладки арсенала: оружие и выкованная в кузнице броня.
	var tabs := HBoxContainer.new(); tabs.add_theme_constant_override("separation",6); column.add_child(tabs)
	for tab_id: String in ["weapon","armor"]:
		var tab := Button.new(); tab.text = "ОРУДИЕ" if tab_id == "weapon" else "БРОНЯ"
		tab.custom_minimum_size = Vector2(150,30); tab.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		tab.add_theme_font_size_override("font_size",12)
		tab.add_theme_stylebox_override("normal",_normal); tab.add_theme_stylebox_override("hover",panel_style("fff1cb","d99027",7))
		var tab_pressed := panel_style("f3e2bd","b07f36",7); tab_pressed.set_border_width_all(2)
		tab.add_theme_stylebox_override("pressed",tab_pressed); tab.add_theme_stylebox_override("focus",tab_pressed)
		tab.add_theme_stylebox_override("disabled",panel_style("d9c9aa","a59678",7))
		for color_key: String in ["font_color","font_hover_color","font_pressed_color","font_focus_color"]:
			tab.add_theme_color_override(color_key,Color("34281d"))
		tab.add_theme_color_override("font_disabled_color",Color("8b8474"))
		tab.pressed.connect(_show_tab.bind(tab_id)); tabs.add_child(tab); _tab_buttons[tab_id] = tab
	scroll = ScrollContainer.new(); scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL; scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; column.add_child(scroll)
	armor_scroll = ScrollContainer.new(); armor_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	armor_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; armor_scroll.visible = false; column.add_child(armor_scroll)
	armor_grid = GridContainer.new(); armor_grid.columns = 3; armor_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	armor_grid.add_theme_constant_override("h_separation",10); armor_grid.add_theme_constant_override("v_separation",10); armor_scroll.add_child(armor_grid)
	grid = GridContainer.new(); grid.columns = 3; grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL; grid.add_theme_constant_override("h_separation",10); grid.add_theme_constant_override("v_separation",10); scroll.add_child(grid)
	for id: String in CARD_ORDER:
		var choice := ArsenalCard.new(); choice.configure(id,menu); choice.drag_dropped.connect(_weapon_dragged_out); choice.name=id; choice.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND; choice.custom_minimum_size = Vector2(190,139); choice.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		choice.add_theme_stylebox_override("normal",_normal)
		var hover_style := panel_style("fff1cb","d99027",7)
		hover_style.set_border_width_all(2)
		hover_style.shadow_color = Color(0.83, 0.47, 0.10, 0.65)
		hover_style.shadow_size = 10
		choice.add_theme_stylebox_override("hover",hover_style)
		choice.add_theme_stylebox_override("focus",hover_style)
		choice.add_theme_stylebox_override("disabled",panel_style("d9c9aa","a59678",7))
		choice.pressed.connect(func(): host.equip(id)); choice.gui_input.connect(_weapon_context.bind(id)); grid.add_child(choice)
		if _stored_items().has(id): choice.visible = false
		var inner := margins(10); inner.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); choice.add_child(inner)
		var content := VBoxContainer.new(); content.mouse_filter = Control.MOUSE_FILTER_IGNORE; inner.add_child(content)
		var image: TextureRect = null
		if id == "building_plan":
			# План постройки — не оружие: вместо рендера модели на карточке
			# лежит лист пергамента с карандашным эскизом кибитки.
			var plan := PlanIcon.new() as Control
			plan.custom_minimum_size = Vector2(0,79)
			plan.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			content.add_child(plan)
		else:
			image = picture(79)
			image.texture = textures.get(id)
			image.material = _icon_material.duplicate()
			content.add_child(image)
			choice.mouse_entered.connect(_set_icon_hover.bind(image, true))
			choice.mouse_exited.connect(_set_icon_hover.bind(image, false))
		var name_label := label(CARD_NAMES.get(id, host.LABELS[id]),12,"34281d"); content.add_child(name_label)
		var detail := label("",10,"67533c"); content.add_child(detail)
		choices[id] = {"button":choice,"image":image,"detail":detail,"selected":false}
	column.add_child(label("ЛКМ  выбрать или взять     Q  закрыть     7  лук     G  выбросить",11,"66533c"))
	crosshair = Crosshair.new(); add_child(crosshair)
	refresh()

func _stored_items() -> Array:
	if not is_instance_valid(host) or host.get("scene") == null: return []
	var scene: Node = host.get("scene") as Node
	if scene == null or not scene.has_meta("chest_stored_items"): return []
	return Array(scene.get_meta("chest_stored_items"))


func refresh_storage_visibility() -> void:
	var stored := _stored_items()
	for id: String in choices:
		var entry: Dictionary = choices[id]
		var button: Node = entry.get("button")
		if is_instance_valid(button): button.visible = not stored.has(id)
	if is_instance_valid(armor_scroll) and armor_scroll.visible: _refresh_armor()

## Переключение вкладок арсенала.
func _show_tab(tab_id: String) -> void:
	if is_instance_valid(scroll): scroll.visible = tab_id == "weapon"
	if is_instance_valid(armor_scroll): armor_scroll.visible = tab_id == "armor"
	for key: String in _tab_buttons:
		var tab: Button = _tab_buttons[key]
		tab.modulate = Color(1,1,1,1) if key == tab_id else Color(1,1,1,0.62)
	if tab_id == "armor": _refresh_armor()


## Вкладка брони: выкованные в кузнице тяжёлые доспехи.
func _refresh_armor() -> void:
	if not is_instance_valid(armor_grid): return
	var equipment:=_armor_equipment()
	if is_instance_valid(equipment):
		for entry:Dictionary in [{"item":"armor_helm","slot":"head"},{"item":"armor_body","slot":"torso"},{"item":"armor_pants","slot":"legs"},{"item":"armor_boots","slot":"feet"}]:
			var item_id:=str(entry.item)
			if not str(equipment.call("get_equipped_armor",str(entry.slot))).ends_with("_forged"): _worn_armor.erase(item_id)
	for child: Node in armor_grid.get_children(): child.queue_free()
	# Проверочный комплект доступен в инвентаре Q сразу после запуска.
	var pieces: Array = _owned_armor.duplicate()
	if is_instance_valid(equipment):
		for entry:Dictionary in [{"item":"armor_helm","slot":"head"},{"item":"armor_body","slot":"torso"},{"item":"armor_pants","slot":"legs"},{"item":"armor_boots","slot":"feet"}]:
			if str(equipment.call("get_equipped_armor",str(entry.slot))) == "heavy_%s_forged" % str(entry.slot) and not pieces.has(entry.item):
				pieces.append(entry.item); _owned_armor.append(entry.item)
			if str(equipment.call("get_equipped_armor",str(entry.slot))) == "heavy_%s_forged" % str(entry.slot) and not _worn_armor.has(entry.item):
				_worn_armor.append(entry.item)
	for node: Node in get_tree().get_nodes_in_group("player_forge"):
		if not is_instance_valid(node): continue
		var snapshot: Dictionary = node.call("snapshot")
		for id: String in Array(snapshot.get("armor",[])):
			if not pieces.has(id): pieces.append(id)
	if pieces.is_empty():
		armor_grid.add_child(label("Пока нет доспехов — скуй их в кузнице",12,"67533c"))
		return
	for id: String in pieces:
		if _stored_items().has(id): continue
		var card := ArsenalCard.new(); card.configure(id,menu); card.drag_dropped.connect(_armor_dragged_out)
		card.custom_minimum_size = Vector2(190,139); card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		card.add_theme_stylebox_override("normal",_normal)
		var hover_style := panel_style("fff1cb","d99027",7); hover_style.set_border_width_all(2)
		card.add_theme_stylebox_override("hover",hover_style)
		card.add_theme_stylebox_override("pressed",hover_style); card.add_theme_stylebox_override("focus",hover_style)
		card.pressed.connect(_toggle_armor.bind(id)); card.gui_input.connect(_armor_context.bind(id)); armor_grid.add_child(card)
		var inner := margins(10); inner.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); card.add_child(inner)
		var content := VBoxContainer.new(); content.mouse_filter = Control.MOUSE_FILTER_IGNORE; inner.add_child(content)
		var icon := WeaponIcon.new(); icon.set_weapon(id); icon.custom_minimum_size = Vector2(0,79)
		icon.size_flags_horizontal = Control.SIZE_EXPAND_FILL; icon.mouse_filter = Control.MOUSE_FILTER_IGNORE; content.add_child(icon)
		content.add_child(label(ARMOR_NAMES.get(id,id),12,"34281d"))
		var slot:=str({"armor_helm":"head","armor_body":"torso","armor_pants":"legs","armor_boots":"feet"}.get(id,""))
		var occupied:=is_instance_valid(equipment) and not str(equipment.call("get_equipped_armor",slot)).is_empty()
		content.add_child(label("ЛКМ СНЯТЬ · НАДЕТО" if _worn_armor.has(id) else "ДОСПЕХ УЖЕ НАДЕТ" if occupied else "ЛКМ НАДЕТЬ",10,"67533c"))


func _weapon_dragged_out(id: String) -> void:
	if host.has_method("throw_arsenal_item"): host.call("throw_arsenal_item",id)

func _armor_dragged_out(id: String) -> void:
	_drop_armor(id)


func _weapon_context(event: InputEvent, id: String) -> void:
	# ПКМ — маленькая плашка «Выбросить», как в инвентаре материалов.
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		_show_drop_popup(id)


func _show_drop_popup(id: String) -> void:
	if id in ["none","building_plan"]: return
	if is_instance_valid(_drop_popup): _drop_popup.queue_free()
	_drop_popup = PanelContainer.new(); _drop_popup.name = "ArsenalDropPopup"
	var style := StyleBoxFlat.new(); style.bg_color = Color("f6ecd4"); style.border_color = Color("d9a441")
	style.set_border_width_all(2); style.set_corner_radius_all(8)
	style.content_margin_left = 12; style.content_margin_right = 12; style.content_margin_top = 8; style.content_margin_bottom = 8
	_drop_popup.add_theme_stylebox_override("panel",style)
	add_child(_drop_popup)
	_drop_popup.position = get_viewport().get_mouse_position() + Vector2(12,12)
	var button := Button.new(); button.text = "Выбросить"
	button.custom_minimum_size = Vector2(170,32); button.add_theme_font_size_override("font_size",14)
	button.add_theme_color_override("font_color",Color("3a2c1c"))
	button.pressed.connect(func(): _confirm_drop(id))
	_drop_popup.add_child(button)
	_drop_popup.reset_size()


func _confirm_drop(id: String) -> void:
	if is_instance_valid(_drop_popup): _drop_popup.queue_free()
	_drop_popup = null
	if id.begins_with("armor_"):
		_drop_armor(id)
	elif host.has_method("throw_arsenal_item"):
		host.call("throw_arsenal_item",id)


func _armor_context(event: InputEvent, id: String) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		_show_drop_popup(id)


## ПКМ по доспеху — выбросить его из арсенала.
func _drop_armor(id: String) -> void:
	var slot:=str({"armor_helm":"head","armor_body":"torso","armor_pants":"legs","armor_boots":"feet"}.get(id,""))
	var equipment:=_armor_equipment()
	if slot.is_empty() or not pieces_has_armor(id) or not is_instance_valid(equipment): return
	if not bool(equipment.call("drop_forged",slot).get("ok",false)): return
	_worn_armor.erase(id)
	_owned_armor.erase(id)
	for node: Node in get_tree().get_nodes_in_group("player_forge"):
		if is_instance_valid(node) and node.has_method("forget_armor"):
			node.call("forget_armor",id)
	_refresh_armor()

func pieces_has_armor(id: String) -> bool:
	if _owned_armor.has(id): return true
	for node: Node in get_tree().get_nodes_in_group("player_forge"):
		if is_instance_valid(node) and Array(node.call("snapshot").get("armor",[])).has(id): return true
	return false


func stow_armor_for_chest(id: String) -> bool:
	if not pieces_has_armor(id): return false
	var slot := str({"armor_helm":"head","armor_body":"torso",
		"armor_pants":"legs","armor_boots":"feet"}.get(id, ""))
	var equipment := _armor_equipment()
	if is_instance_valid(equipment) and str(equipment.call("get_equipped_armor", slot)) == "heavy_%s_forged" % slot:
		if not bool(equipment.call("remove", slot).get("ok", false)): return false
		_worn_armor.erase(id)
	return true


func _toggle_armor(id: String) -> void:
	if _stored_items().has(id): return
	var slot:=str({"armor_helm":"head","armor_body":"torso","armor_pants":"legs","armor_boots":"feet"}.get(id,""))
	var equipment:=_armor_equipment()
	if slot.is_empty() or not is_instance_valid(equipment): return
	var worn_id:=str(equipment.call("get_equipped_armor",slot))
	if _worn_armor.has(id):
		if worn_id.ends_with("_forged") and bool(equipment.call("remove",slot).get("ok",false)): _worn_armor.erase(id)
	else:
		var result:Dictionary=equipment.call("equip_forged",slot)
		if bool(result.get("ok",false)): _worn_armor.append(id)
	_refresh_armor()

func _armor_equipment()->Node:
	if not is_instance_valid(host) or not is_instance_valid(host.scene): return null
	for node:Node in get_tree().get_nodes_in_group("castle_armor_displays"):
		if is_instance_valid(node) and node.get("weapons")==host: return node
	return null


## Надетые тяжёлые доспехи появляются на герое металлическими плитами.
func _apply_armor_visual() -> void:
	var scene: Node = host.scene
	if not is_instance_valid(scene): return
	var hero: Node = scene.get("_player")
	if not is_instance_valid(hero): return
	var visual: Node3D = hero.get("_visual") as Node3D
	if not is_instance_valid(visual): return
	var plate_material := StandardMaterial3D.new(); plate_material.albedo_color = Color("aeb6bf")
	plate_material.metallic = 0.6; plate_material.roughness = 0.45
	var dark_material := StandardMaterial3D.new(); dark_material.albedo_color = Color("767e88")
	dark_material.metallic = 0.55; dark_material.roughness = 0.5
	# Нагрудник
	_place_plate(visual,"ForgedArmorBody",_worn_armor.has("armor_body"),Vector3(0.46,0.44,0.28),
		Vector3(0.0,1.12,0.02),plate_material)
	# Шлем
	_place_plate(visual,"ForgedArmorHelm",_worn_armor.has("armor_helm"),Vector3(0.30,0.24,0.30),
		Vector3(0.0,1.66,0.01),dark_material)
	# Поняти
	_place_plate(visual,"ForgedArmorPantsLeft",_worn_armor.has("armor_pants"),Vector3(0.16,0.34,0.20),
		Vector3(-0.10,0.62,0.0),plate_material)
	_place_plate(visual,"ForgedArmorPantsRight",_worn_armor.has("armor_pants"),Vector3(0.16,0.34,0.20),
		Vector3(0.10,0.62,0.0),plate_material)
	# Наголенники
	_place_plate(visual,"ForgedArmorBootsLeft",_worn_armor.has("armor_boots"),Vector3(0.17,0.22,0.24),
		Vector3(-0.10,0.20,0.02),dark_material)
	_place_plate(visual,"ForgedArmorBootsRight",_worn_armor.has("armor_boots"),Vector3(0.17,0.22,0.24),
		Vector3(0.10,0.20,0.02),dark_material)


func _place_plate(visual: Node3D, node_name: String, worn: bool, size: Vector3, at: Vector3, material: Material) -> void:
	var existing: Node = visual.get_node_or_null(node_name)
	if worn:
		if is_instance_valid(existing): return
		var piece := MeshInstance3D.new(); piece.name = node_name
		var box := BoxMesh.new(); box.size = size; box.material = material
		piece.mesh = box; piece.position = at; visual.add_child(piece)
	elif is_instance_valid(existing):
		existing.queue_free()


func _set_icon_hover(image: TextureRect, hovered: bool) -> void:
	if not is_instance_valid(image): return
	var material := image.material as ShaderMaterial
	if material != null: material.set_shader_parameter("glow", 1.0 if hovered else 0.0)

func set_thumbnail(id: String, texture: Texture2D) -> void:
	if not choices.has(id) or texture == null: return
	var image: TextureRect = choices[id].image
	if image == null: return
	textures[id] = texture; image.texture = texture
	if host.fire_state.get("weaponId","none") == id: photo.texture = texture

func invalidate_inventory() -> void:
	_inventory_revision += 1

static func firearm_reticle_allowed(id:String,allowed:bool,armed:bool,aiming:bool,held:bool,scoped:bool)->bool:
	# `armed()` also means a sword, axe, bow or building tool is selected.  Feeding
	# those states into the firearm crosshair left a dark sight floating above the
	# third-person hero whenever a melee mouse button was held.
	var firearm:=id!="none" and id!="building_plan" and id!=BOW_ID and not MELEE_IDS.has(id)
	return firearm and allowed and armed and (aiming or held) and not scoped

func _process(_delta: float) -> void:
	var view := get_viewport_rect().size
	if view == _last_size: return
	_last_size = view
	var narrow := view.x <= 760
	var width := minf(360 if narrow else 430,view.x-36)
	launcher.position = Vector2(18,view.y-96); launcher.size = Vector2(width,78)
	var menu_width := minf(540 if narrow else 690,view.x-36)
	var menu_height := minf(view.y*.58 if narrow else view.y*.74,700)
	menu.position = Vector2(18,view.y-108-menu_height); menu.size = Vector2(menu_width,menu_height)
	grid.columns = 2 if narrow else 3
	for id: String in choices: choices[id].button.custom_minimum_size.x = (menu_width-55)/grid.columns-10
	crosshair.position = view*.5

func refresh() -> void:
	if not is_instance_valid(host): return
	var state: Dictionary = host.fire_state
	var id: String = host.arsenal_display_id29()
	var reload := float(state.get("reloadRemaining",0))
	var magazine := int(state.get("magazine",0)); var reserve := int(state.get("reserveAmmo",0))
	var hud_signature := "%s:%d:%d:%.1f" % [id,magazine,reserve,reload]
	# DSH_BOW_PROTO: the bow has no magazine, so its signature must carry the quiver
	# count - without it the card froze at the first reading while the arrows fell.
	var bow_now: Dictionary = {}
	if id == BOW_ID:
		var bow_node: Node = host.scene.get("preview_bow_prototype") if is_instance_valid(host.scene) else null
		if is_instance_valid(bow_node): bow_now = bow_node.call("snapshot")
		hud_signature = "%s:%d:%s" % [id, int(bow_now.get("arrows_left", 0)), str(bow_now.get("quiver_worn", false))]
	var hatchet_count:=0
	if id=="hatchet" and is_instance_valid(host.scene.preview_sword_prototype):
		hatchet_count=host.scene.preview_sword_prototype._hatchet32.count();hud_signature="hatchet:%d"%hatchet_count
	elif is_instance_valid(host.scene):
		var melee_host: Node = host.scene.get("preview_sword_prototype")
		var hatchets: Node = melee_host.get("_hatchet32") if is_instance_valid(melee_host) else null
		if is_instance_valid(hatchets): hatchet_count = hatchets.count()
	if hud_signature != _hud_signature:
		_hud_signature = hud_signature
		if id != _previous_id:
			_previous_id=id; title.text=host.LABELS.get(id,id); photo.texture=textures.get(id)
			var plan_equipped := id == "building_plan"
			if is_instance_valid(plan_icon): plan_icon.visible = plan_equipped
			photo.visible = not plan_equipped
			_apply_plan_skin(plan_equipped)
		if id=="hatchet":ammo.text="ТОПОРИКИ %d / 3"%hatchet_count
		elif id == "building_plan":
			ammo.text = "ПКМ · ВЫБРАТЬ ПОСТРОЙКУ"
		elif MELEE_IDS.has(id):
			ammo.text = str(MELEE_IDS[id])
		elif id == BOW_ID:
			# DSH_BOW_PROTO: the quiver is the bow's ammunition, so the card shows the
			# arrows left instead of a meaningless empty magazine.
			if bool(bow_now.get("quiver_worn", false)):
				ammo.text = "СТРЕЛ %d / 20" % int(bow_now.get("arrows_left", 0))
			else:
				ammo.text = "БЕЗ КОЛЧАНА · 0 СТРЕЛ"
		elif id == "none":
			ammo.text = "ОРУЖИЕ УБРАНО"
		else:
			ammo.text = "ПЕРЕЗАРЯДКА · %.1f С" % reload if reload > 0 else ("ПУСТО · 0 / %d" % reserve if magazine == 0 else "%d / %d" % [magazine,reserve])
		ammo.add_theme_color_override("font_color",Color("6f5938") if _plan_skin else Color("bda879" if reload>0 else ("d99b94" if id!="none" and not MELEE_IDS.has(id) and id!=BOW_ID and magazine==0 else "adb8be")))
	if menu.visible != host.menu_open: menu.visible = host.menu_open
	if is_instance_valid(_arsenal_status):
		_arsenal_status.text = "выбрано: %s%s" % [id,
			"" if host.menu_open else "  ·  меню закрыто"]
	var scoped:bool=host.aim_camera!=null and host.aim_camera.scoped()
	var allowed:bool=host._combat_allowed() and not host.controls_blocked() and not host.player._text_control_focused()
	# Walk shows ordinary crosshair only while aiming or holding the trigger.
	var firearm_reticle:bool=firearm_reticle_allowed(id,allowed,host.armed(),host._aiming,host._held,scoped)
	var show_reticle:bool=firearm_reticle or (allowed and host.cargo_reticle_requested and not scoped)
	if crosshair.visible != show_reticle: crosshair.visible = show_reticle
	if show_reticle:
		var value:float=host._posture_view.get("value",0.0)
		var moving:bool=Vector2(host.player.velocity.x,host.player.velocity.z).length_squared()>.01
		var input:Dictionary={"aiming":host._aiming,"posture":"prone" if value>=1.95 else "crouch" if value>=.95 else "stand","moving":moving,"running":moving and Input.is_action_pressed(host.player.ACTION_RUN)}
		crosshair.present(state,input,get_viewport_rect().size.y,host.player.get_preview_camera().fov,firearm_reticle)
	if not host.menu_open:
		_menu_signature=""
		return
	var owned: Array = host.inventory.get_owned_ids()
	var castle_storage: Node = host.castle_storage_owner
	var castle_bag: Dictionary = castle_storage.snapshot() if is_instance_valid(castle_storage) else {}
	var carried: Dictionary = castle_bag.get("carried", {})
	var rack: Dictionary = castle_bag.get("rack", {})
	var menu_signature := "%s|%s|%d|%d|%d" % [",".join(owned),hud_signature,_inventory_revision,int(castle_bag.get("revision", -1)),hatchet_count]
	if menu_signature == _menu_signature: return
	_menu_signature=menu_signature
	var count_text := "ВЫБЕРИТЕ ОСНОВНОЕ ОРУЖИЕ" if is_instance_valid(castle_storage) else \
		"ПРИ СЕБЕ: %d · ВЫБЕРИТЕ ОРУЖИЕ" % owned.size()
	if count.text != count_text: count.text=count_text
	for key: String in choices:
		var choice: Dictionary = choices[key]; var selected := key == id
		var medieval := MELEE_IDS.has(key) or key == BOW_ID
		var on_rack: bool = is_instance_valid(castle_storage) and medieval and rack.has(key)
		var available := key in ["none","building_plan"] or ((carried.has(key) or on_rack) if is_instance_valid(castle_storage) and medieval else medieval or owned.has(key))
		# The three throwing hatchets belong to the melee host, not to a castle rack.
		# The card is selectable while at least one physical hatchet remains.
		if key == "hatchet": available = hatchet_count > 0
		var shield_blocked := is_instance_valid(castle_storage) and key == "shield" and id != "sword"
		if shield_blocked: available = false
		# Rack cards select that real weapon immediately, replacing the active one.
		var shown := (key in ["none","building_plan"] or medieval) if is_instance_valid(castle_storage) else available
		if choice.button.visible != shown: choice.button.visible = shown
		if choice.button.disabled == available: choice.button.disabled = not available
		if choice.selected != selected:
			choice.selected=selected
			choice.button.add_theme_stylebox_override("normal",_selected if selected else _normal)
			choice.detail.add_theme_color_override("font_color",Color("86551e" if selected else "67533c"))
		if not available:
			if medieval and shown:
				choice.detail.text = "ТОЛЬКО С МЕЧОМ" if shield_blocked else "НЕТ В АРСЕНАЛЕ"
			continue
		var rounds: Variant = state if selected else host.inventory.get_fire_state(key)
		var detail: String = ("РУКИ СВОБОДНЫ" if selected else "УБРАТЬ ОРУЖИЕ") if key=="none" else ("В РУКАХ" if selected else FAMILIES[key])
		if key == "building_plan":
			detail = "В РУКАХ · ПКМ ВЫБРАТЬ" if selected else "ВСЕГДА ДОСТУПЕН"
		elif medieval:
			var status := "В РУКАХ" if selected else "ЛКМ ВЗЯТЬ" if on_rack else "ПРИ СЕБЕ"
			detail = status
		elif key != "none" and rounds is Dictionary:
			detail += " · %d / %d" % [int(rounds.magazine),int(rounds.reserveAmmo)]
		if choice.detail.text != detail: choice.detail.text = detail

func _apply_plan_skin(enabled: bool) -> void:
	# Когда в руках план постройки, нижняя карточка сама становится листом
	# пергамента: тёмные чернила на бумаге вместо светлого текста на коже.
	if _plan_skin == enabled: return
	_plan_skin = enabled
	if enabled:
		launcher.add_theme_stylebox_override("normal", panel_style("dcc39a","7a5a36",5))
		launcher.add_theme_stylebox_override("hover", panel_style("e9d5b0","a9782f",5))
		launcher.add_theme_stylebox_override("pressed", panel_style("cfb489","7a5a36",5))
		title.add_theme_color_override("font_color", Color("2e2418"))
		if is_instance_valid(_keycap):
			_keycap.add_theme_stylebox_override("panel", panel_style("f2e3c2","6a5232",4))
			var letter := _keycap.get_child(0) as Label
			if letter != null: letter.add_theme_color_override("font_color", Color("2c2217"))
	else:
		launcher.add_theme_stylebox_override("normal", panel_style("252b2f","5b605f"))
		launcher.add_theme_stylebox_override("hover", panel_style("30383d","b09a74"))
		launcher.add_theme_stylebox_override("pressed", _selected)
		title.add_theme_color_override("font_color", Color("d6d7d2"))
		if is_instance_valid(_keycap):
			_keycap.add_theme_stylebox_override("panel", panel_style("30373c","69706f",4))
			var letter := _keycap.get_child(0) as Label
			if letter != null: letter.add_theme_color_override("font_color", Color("d6d7d2"))

func _launcher_pressed() -> void:
	if not is_instance_valid(host) or not host._owner_current(): return
	if host.player._pose_authority != &"on_foot" or not host.player._jump.is_empty() or bool(host.scene.get("preview_dead")) or bool(host.scene.get("preview_physics_fault")): return
	# Clicking the visible launcher explicitly starts an interaction. A free
	# cursor can open the arsenal without a separate click in the 3D world.
	if not host.player._free_mouse_look: host.player.set_mouse_captured(true)
	host.set_menu(not host.menu_open)
