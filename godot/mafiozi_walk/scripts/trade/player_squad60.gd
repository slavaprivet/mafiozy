extends Node3D
## DSH_PLAYER_SQUAD60: мой отряд из 12 лучников.
## TAB - меню команд: колесо мыши листает, ЛКМ подтверждает.
## Приказы: ИДТИ СЮДА (зелёный призрачный столб), ДЕРЖАТЬ ПОЗИЦИЮ, ЗА МНОЙ.

const Archer = preload("res://scripts/trade/squad_archer60.gd")
const SquadNav = preload("res://scripts/trade/squad_nav60.gd")

const GROUP := "player_squad"
const MAX_SIZE := 12
const FORMATION_RADIUS := 3.2

var player: Node3D
var archers: Array[Node3D] = []
var mark: Vector3 = Vector3.ZERO
var order := "follow"

var _ui: CanvasLayer
var _panel: PanelContainer
var _options: Array[String] = ["come_here", "attack", "hold", "follow"]
var _selected := 0
var _option_buttons: Array[Button] = []
var _hint: Label
var _title_label: Label
var flag_distance := 12.0
var _pillar: Node3D
var _red_marker: Node3D
var _marker_cloth: StandardMaterial3D
var _marker_pole: StandardMaterial3D
var _attack_target: Node3D
var _open := false


func install(center: Vector3, player_node: Node3D, count: int = MAX_SIZE) -> Dictionary:
	player = player_node
	global_position = center
	var rng := RandomNumberGenerator.new()
	rng.seed = 777
	var nav := SquadNav.new() as Node3D
	nav.name = "SquadNav60"
	add_child(nav)
	nav.call_deferred("setup", center)
	nav.set("follow_target", player_node)
	var total := mini(MAX_SIZE, count)
	for index in total:
		var angle := TAU * float(index) / float(maxi(1, total))
		var radius := FORMATION_RADIUS * sqrt(rng.randf_range(0.4, 1.0))
		var spot := center + Vector3(cos(angle) * radius, 0.0, sin(angle) * radius)
		var ground := _ground_height(spot)
		var archer := Archer.new() as CharacterBody3D
		archer.name = "SquadArcher_%d" % index
		get_parent().add_child(archer)
		archer.global_position = Vector3(spot.x, ground + 0.05, spot.z)
		archer.call("install", archer.global_position, player)
		archer.set("nav", nav)
		archers.append(archer)
	add_to_group(GROUP)
	return {"ok": true, "count": archers.size(), "center": str(center)}


func _ground_height(point: Vector3) -> float:
	var space := get_world_3d().direct_space_state if is_inside_tree() else null
	if space != null:
		var from := point + Vector3.UP * 12.0
		var query := PhysicsRayQueryParameters3D.create(from, from - Vector3.UP * 24.0, 1)
		var hit := space.intersect_ray(query)
		if not hit.is_empty(): return (hit["position"] as Vector3).y
	return 0.0


func alive_count() -> int:
	var alive := 0
	for archer: Node3D in archers:
		if is_instance_valid(archer) and not bool(archer.get("dead")): alive += 1
	return alive


func has_squad() -> bool: return alive_count() > 0


# ---------------------------------------------------------------- приказы

## Атака: либо конкретная цель (`focus`), либо все, кого видно в 150 м.
func command_attack_all() -> void:
	order = "attack"
	_red_marker_hide()
	# Красный флажок ставится перед игроком: отряд идёт туда и чистит всё в 150 м.
	var point := _target_point()
	_show_pillar(point, true, Color("c8402f"), Color("c8402f"))
	for archer: Node3D in archers:
		if not is_instance_valid(archer) or bool(archer.get("dead")): continue
		archer.set("order", "attack")
		archer.set("order_point", point)
		archer.set("focus", null)


func command_attack_target(target: Node3D) -> void:
	order = "attack"
	if is_instance_valid(target):
		_show_red_marker(target.global_position)
	for archer: Node3D in archers:
		if not is_instance_valid(archer) or bool(archer.get("dead")): continue
		archer.set("order", "attack")
		archer.set("focus", target)


## Ближайший враг к центру взгляда игрока в радиусе 150 м - для одиночной атаки.
func _nearest_enemy() -> Node3D:
	var best: Node3D = null
	var best_score := 150.0
	var origin: Vector3 = player.global_position if is_instance_valid(player) else global_position
	var yaw := float(player.get("_camera_yaw")) if is_instance_valid(player) else 0.0
	var forward := Vector3(-sin(yaw), 0.0, -cos(yaw))
	for group: String in ["bandit60", "animals60"]:
		for node: Node in get_tree().get_nodes_in_group(group):
			if not (node is Node3D) or bool(node.get("dead")): continue
			var delta: Vector3 = (node as Node3D).global_position - origin
			delta.y = 0.0
			var distance := delta.length()
			if distance > 150.0 or distance < 0.1: continue
			var facing := forward.dot(delta.normalized())
			if facing < 0.2: continue
			var score := distance * (2.0 - facing)
			if score < best_score:
				best_score = score
				best = node as Node3D
	return best


func command_follow() -> void:
	order = "follow"
	_apply_order("follow", Vector3.ZERO)


func command_hold() -> void:
	order = "hold"
	var point := _target_point()
	_apply_order("hold", point)
	_show_pillar(point, true, Color("3f74c9"), Color("3f74c9"))


func command_move(point: Vector3) -> void:
	order = "move"
	mark = point
	_apply_order("move", point)
	_show_pillar(point)


func _apply_order(kind: String, point: Vector3) -> void:
	for archer: Node3D in archers:
		if not is_instance_valid(archer) or bool(archer.get("dead")): continue
		archer.set("order", kind)
		archer.set("order_point", point)


func _squad_center() -> Vector3:
	var sum := Vector3.ZERO
	var count := 0
	for archer: Node3D in archers:
		if not is_instance_valid(archer) or bool(archer.get("dead")): continue
		sum += archer.global_position
		count += 1
	if count == 0: return global_position
	return sum / float(count)


func _pillar_hide_delay(_seconds: float) -> void:
	pass


func _pillar_hide() -> void:
	if is_instance_valid(_pillar): _pillar.visible = false


func _red_marker_hide() -> void:
	if is_instance_valid(_red_marker): _red_marker.visible = false


func _show_red_marker(point: Vector3) -> void:
	_show_pillar(point, true, Color("c8402f"), Color("c8402f"))


## Единый флажок-маркер: полотно и древко ВСЕГДА одного цвета.
## Стоит на земле и не исчезает до следующего приказа.
func _show_pillar(point: Vector3, blink: bool = true,
		cloth_color: Color = Color("8a5a2f"), _pole_color: Color = Color("8a5a2f")) -> void:
	_build_pillar_once()
	if not is_instance_valid(_pillar): return
	var ghost := Color(cloth_color.r, cloth_color.g, cloth_color.b, 0.78)
	if _marker_cloth != null:
		_marker_cloth.albedo_color = ghost
		_marker_cloth.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if _marker_pole != null:
		_marker_pole.albedo_color = ghost
		_marker_pole.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_pillar.global_position = point
	_pillar.visible = true
	_pillar.scale = Vector3.ONE
	if blink:
		var plant := create_tween()
		_pillar.scale = Vector3(0.35, 0.2, 0.35)
		plant.tween_property(_pillar, "scale", Vector3(1.1, 1.04, 1.1), 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		plant.tween_property(_pillar, "scale", Vector3.ONE, 0.12)


func _build_pillar_once() -> void:
	if is_instance_valid(_pillar): return
	_pillar = Node3D.new()
	_pillar.name = "SquadOrderFlag"
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.54, 0.35, 0.18, 0.78)
	wood.roughness = 0.85
	wood.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_marker_pole = wood
	var pole := MeshInstance3D.new()
	var pole_mesh := CylinderMesh.new()
	pole_mesh.top_radius = 0.045
	pole_mesh.bottom_radius = 0.06
	pole_mesh.height = 2.6
	pole.mesh = pole_mesh
	pole.material_override = wood
	pole.position.y = 1.3
	_pillar.add_child(pole)
	var cloth := StandardMaterial3D.new()
	cloth.albedo_color = Color(0.54, 0.35, 0.18, 0.78)
	cloth.cull_mode = BaseMaterial3D.CULL_DISABLED
	cloth.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cloth.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_marker_cloth = cloth
	var flag := MeshInstance3D.new()
	var flag_mesh := QuadMesh.new()
	flag_mesh.size = Vector2(1.0, 0.6)
	flag.mesh = flag_mesh
	flag.material_override = cloth
	flag.position = Vector3(0.52, 2.3, 0.0)
	_pillar.add_child(flag)
	var base := MeshInstance3D.new()
	var base_mesh := CylinderMesh.new()
	base_mesh.top_radius = 0.22
	base_mesh.bottom_radius = 0.28
	base_mesh.height = 0.1
	base.mesh = base_mesh
	base.material_override = wood
	base.position.y = 0.05
	_pillar.add_child(base)
	add_child(_pillar)


func open_menu() -> void:
	if not has_squad():
		_notify("У вас еще нет отряда, чтобы управлять им", false)
		return
	_build_ui()
	_open = true
	_panel.visible = true
	_update_title()
	_selected = _options.find(order) if _options.has(order) else 0
	_sync_buttons()
	_refresh_preview()
	if is_instance_valid(player) and player.has_method("set_mouse_captured"):
		player.call("set_mouse_captured", true)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func close_menu() -> void:
	_open = false
	if is_instance_valid(_panel): _panel.visible = false


## Заголовок всегда показывает живых: погибших вычитаем.
func _update_title() -> void:
	if is_instance_valid(_title_label):
		_title_label.text = "ОТРЯД · %d ЛУЧНИКОВ" % alive_count()


## Призрак флажка текущего приказа: виден сразу, пока меню открыто.
func _refresh_preview() -> void:
	if not _open: return
	match _options[_selected]:
		"hold":
			_show_pillar(_target_point(), false, Color("3f74c9"), Color("3f74c9"))
		"attack":
			_attack_target = null
			_show_pillar(_target_point(), false, Color("c8402f"), Color("c8402f"))
		"come_here":
			_show_pillar(_target_point(), false, Color("8a5a2f"), Color("8a5a2f"))
		_:
			_pillar_hide()


func _ensure_pillar_visible() -> void:
	if is_instance_valid(_pillar):
		_pillar.visible = true
		_pillar.scale = Vector3.ONE

func _process(_delta: float) -> void:
	_update_title()
	if _open and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if _open and is_instance_valid(_pillar) and _options[_selected] in ["come_here", "attack", "hold"]:
		_pillar.global_position = _target_point()


## TAB открывает и закрывает меню отряда.
func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or event.echo: return
	if (event as InputEventKey).keycode != KEY_TAB: return
	if _open: close_menu()
	else: open_menu()
	get_viewport().set_input_as_handled()


func _input(event: InputEvent) -> void:
	if not _open: return
	if event is InputEventMouseButton and event.pressed:
		var button := (event as InputEventMouseButton).button_index
		# ЛКМ подтверждает выбранный приказ (курсора нет, клик идёт в центр).
		if button == MOUSE_BUTTON_LEFT:
			_confirm(_options[_selected])
			get_viewport().set_input_as_handled()
			return
		if button == MOUSE_BUTTON_WHEEL_UP:
			_selected = posmod(_selected - 1, _options.size())
			_sync_buttons()
			_refresh_preview()
			get_viewport().set_input_as_handled()
		elif button == MOUSE_BUTTON_WHEEL_DOWN:
			_selected = posmod(_selected + 1, _options.size())
			_sync_buttons()
			_refresh_preview()
			get_viewport().set_input_as_handled()
	if event is InputEventKey and event.pressed and not event.echo:
		if (event as InputEventKey).keycode == KEY_ESCAPE:
			close_menu()
			get_viewport().set_input_as_handled()
		elif (event as InputEventKey).keycode == KEY_ENTER:
			_confirm(_options[_selected])
			get_viewport().set_input_as_handled()
		elif (event as InputEventKey).keycode == KEY_Q:
			# Ближе
			flag_distance = maxf(2.0, flag_distance - 1.0)
			_refresh_preview()
			_update_hint()
			get_viewport().set_input_as_handled()
		elif (event as InputEventKey).keycode == KEY_E:
			# Дальше
			flag_distance = minf(60.0, flag_distance + 1.0)
			_refresh_preview()
			_update_hint()
			get_viewport().set_input_as_handled()


func _confirm(kind: String) -> void:
	match kind:
		"come_here": command_move(_target_point())
		"attack": command_attack_all()
		"hold": command_hold()
		_: command_follow()
	# Меню остаётся открытым: можно расставить несколько флажков подряд.
	_sync_buttons()
	_refresh_preview()

func _target_point() -> Vector3:
	# Как у построек: точка отсчитывается от игрока по направлению взгляда и
	# проецируется на грунт. Дистанция задаётся Q/E, поэтому флажок ставится и
	# под ноги, и далеко впереди.
	var origin: Vector3 = player.global_position if is_instance_valid(player) else global_position
	var yaw := float(player.get("_camera_yaw")) if is_instance_valid(player) else 0.0
	var forward := Vector3(-sin(yaw), 0.0, -cos(yaw))
	var flat := origin + forward * maxf(flag_distance, 2.0)
	var space := get_world_3d().direct_space_state
	if space != null:
		var down := PhysicsRayQueryParameters3D.create(flat + Vector3.UP * 40.0, flat - Vector3.UP * 40.0, 1)
		var ground := space.intersect_ray(down)
		if not ground.is_empty():
			return (ground["position"] as Vector3) + Vector3.UP * 0.02
	return flat

func _style(bg: String, border: String) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(bg)
	style.border_color = Color(border)
	style.set_border_width_all(2)
	style.set_corner_radius_all(10)
	return style


func _build_ui() -> void:
	if is_instance_valid(_panel): return
	_ui = CanvasLayer.new()
	_ui.layer = 61
	add_child(_ui)
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(root)
	_panel = PanelContainer.new()
	# Узкая панель слева под HUD.
	_panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_panel.position = Vector2(24, 96)
	_panel.custom_minimum_size = Vector2(286, 196)
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_theme_stylebox_override("panel", _style("efdfbb", "8d6942"))
	_panel.visible = false
	root.add_child(_panel)
	var margin := MarginContainer.new()
	for side: String in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		margin.add_theme_constant_override(side, 12)
	_panel.add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	margin.add_child(column)
	var title := Label.new()
	_title_label = title
	title.text = "ОТРЯД · %d ЛУЧНИКОВ" % alive_count()
	title.add_theme_font_size_override("font_size", 18)
	title.add_theme_color_override("font_color", Color("382b1f"))
	column.add_child(title)
	_hint = Label.new()
	_hint.text = _hint_text()
	_hint.add_theme_font_size_override("font_size", 10)
	_hint.add_theme_color_override("font_color", Color("8a6a33"))
	column.add_child(_hint)
	column.add_child(_rule())
	_option_buttons.clear()
	for index in _options.size():
		var button := Button.new()
		button.custom_minimum_size = Vector2(0, 30)
		button.mouse_filter = Control.MOUSE_FILTER_IGNORE
		button.add_theme_font_size_override("font_size", 12)
		button.add_theme_color_override("font_color", Color("2c2118"))
		column.add_child(button)
		_option_buttons.append(button)
	column.add_child(_rule())
	var close := Button.new()
	close.text = "ЗАКРЫТЬ"
	close.custom_minimum_size = Vector2(0, 40)
	close.pressed.connect(func() -> void: close_menu())
	column.add_child(close)
	# Панель не должна перехватывать мышь: игрок продолжает крутить камеру.
	_make_mouse_transparent(_panel)


func _make_mouse_transparent(node: Node) -> void:
	if node is Control:
		(node as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	for child: Node in node.get_children():
		_make_mouse_transparent(child)


func _rule() -> ColorRect:
	var rule := ColorRect.new()
	rule.color = Color("c9b088")
	rule.custom_minimum_size = Vector2(0, 1)
	return rule


func _option_title(kind: String) -> String:
	match kind:
		"come_here": return "ИДТИ СЮДА · коричневый флажок"
		"attack": return "АТАКА · все цели до 150 м"
		"hold": return "ДЕРЖАТЬ ПОЗИЦИЮ"
		_: return "ЗА МНОЙ"


func _hint_text() -> String:
	return "Колесо - выбор · Q/E - дистанция %.0f м · ЛКМ/Enter - поставить · TAB - закрыть" % flag_distance


func _update_hint() -> void:
	if is_instance_valid(_hint):
		_hint.text = _hint_text()


func _sync_buttons() -> void:
	for index in _option_buttons.size():
		var button := _option_buttons[index]
		var chosen := index == _selected
		button.text = ("▸ " if chosen else "   ") + _option_title(_options[index])
		button.add_theme_stylebox_override("normal",
			_style("f2d79a" if chosen else "e5d3ac", "d99027" if chosen else "b99b6a"))
		button.add_theme_stylebox_override("hover", _style("f6e3b8", "d99027"))


func _notify(text: String, good: bool) -> void:
	var scene := get_tree().current_scene
	if scene != null and scene.has_method("_notify_player"):
		scene.call("_notify_player", text, good)
