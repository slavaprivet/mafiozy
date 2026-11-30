extends StaticBody3D
## DSH_CORPSE60: тело разбойника. Подходишь, E — обыскать: открывается тот же
## двухпанельный обмен, что у сундука (слева мой инвентарь, справа тело).
## Через 5 минут тело исчезает вместе с недограбленным.

const Chest60Script = preload("res://scripts/inventory/chest60.gd")
const LIFETIME := 300.0

var player: Node3D
var inventory: Node
var loot_coins := 0
var loot_weapon := ""
var _box: Node3D
var _label: Label3D
var _timer := 0.0
var _taken := false


func install(at: Vector3, player_node: Node3D, inventory_node: Node,
		coins: int, weapon_id: String) -> Dictionary:
	player = player_node
	inventory = inventory_node
	global_position = at
	loot_coins = coins
	loot_weapon = weapon_id
	collision_layer = 1
	collision_mask = 0
	_build_body()
	_build_box()
	add_to_group("corpse60")
	set_meta("corpse", true)
	return {"ok": true, "coins": coins, "weapon": weapon_id}


## Тело: упавшая фигура в тёмном капюшоне.
func _build_body() -> void:
	var body := Node3D.new()
	body.rotation.x = -PI * 0.5
	body.position.y = 0.16
	add_child(body)
	var cloth := StandardMaterial3D.new()
	cloth.albedo_color = Color("2b2723")
	cloth.roughness = 0.95
	var skin := StandardMaterial3D.new()
	skin.albedo_color = Color("c8a888")
	skin.roughness = 0.8
	var torso := MeshInstance3D.new()
	var capsule := CapsuleMesh.new()
	capsule.radius = 0.27
	capsule.height = 0.92
	torso.mesh = capsule
	torso.material_override = cloth
	torso.position.y = 0.62
	body.add_child(torso)
	var head := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.16
	sphere.height = 0.30
	head.mesh = sphere
	head.material_override = skin
	head.position = Vector3(0.0, 1.16, 0.0)
	body.add_child(head)
	for side in [-1.0, 1.0]:
		var arm := MeshInstance3D.new()
		var limb := CapsuleMesh.new()
		limb.radius = 0.07
		limb.height = 0.60
		arm.mesh = limb
		arm.material_override = cloth
		arm.position = Vector3(0.34 * float(side), 0.70, 0.05)
		arm.rotation.z = 0.7 * float(side)
		body.add_child(arm)


## Мешок с добычей: открывает окно обмена как у сундука.
func _build_box() -> void:
	_box = Chest60Script.new() as StaticBody3D
	_box.name = "CorpseContainer"
	add_child(_box)
	_box.global_position = global_position
	var result: Dictionary = _box.call("install", global_position, player, inventory, null)
	if _box.has_method("look_like_corpse"):
		_box.call("look_like_corpse")
	# Прячем сундук целиком: обыскиваем тело, а не ящик.
	for child: Node in _box.find_children("*", "MeshInstance3D", true, false):
		(child as MeshInstance3D).visible = false
	if _box.get("_hint") != null:
		var hint := _box.get("_hint") as Label3D
		if is_instance_valid(hint): hint.text = "E · обыскать тело"
	_box.set("res_storage", {"coins": loot_coins})
	if loot_weapon != "":
		_box.set("item_storage", {"weapon": loot_weapon, "amount": 1})
	_label = Label3D.new()
	_label.text = "ОБЫСКАТЬ ТЕЛО · E"
	_label.font_size = 40
	_label.pixel_size = 0.005
	_label.outline_size = 9
	_label.outline_modulate = Color("15120c")
	_label.modulate = Color("e4c98a")
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.no_depth_test = true
	_label.position = Vector3(0.0, 0.75, 0.0)
	add_child(_label)


func prompt() -> Dictionary:
	if _taken or not is_instance_valid(player): return {}
	if global_position.distance_to(player.global_position) > 2.8: return {}
	return {"owner": "corpse60", "key": "E", "label": "Обыскать тело",
		"world": global_position + Vector3.UP * 1.0}


func _unhandled_input(event: InputEvent) -> void:
	if not is_instance_valid(_box): return
	if not (event is InputEventKey) or not event.pressed or event.echo: return
	if (event as InputEventKey).keycode != KEY_E: return
	if global_position.distance_to(player.global_position) > 3.2: return
	if bool(_box.call("open")):
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	_timer += delta
	if _timer >= LIFETIME:
		_taken = true
		queue_free()


func snapshot() -> Dictionary:
	return {"ok": true, "coins": loot_coins, "weapon": loot_weapon, "age": _timer}
