extends Node3D
## Кузница: каменная постройка с железом. По E открывает горн и позволяет
## выковать оружие из дерева и железа.

const BUILD_SECONDS := 4.0
const CRAFT_SECONDS := 5.0
const MAX_HP := 220.0
const COSTS := {"stone":100,"iron":55,"wood":20}
const WeaponIcon := preload("res://scripts/building/weapon_icon.gd")
const ForgeSlot := preload("res://scripts/building/forge_slot.gd")
const ForgeResourceCard := preload("res://scripts/building/forge_resource_card.gd")
const CastleArmorVisual := preload("res://scripts/combat/castle_armor_visual.gd")
const WEAPON_DESCRIPTIONS := {
	"sword": "быстрые рубящие и колющие удары, лёгкий в руке.",
	"mace": "тяжёлый дробящий удар, ломает щиты и броню.",
	"axe": "широкий замах двуручного топора, самый сильный урон.",
	"sledge": "медленная, но пробивает любую защиту.",
	"spear": "дальний укол, держит врага на расстоянии.",
	"armor_helm": "тяжёлый шлем: закрывает голову, самый дешёвый из доспехов.",
	"armor_body": "тяжёлый нагрудник: максимальная защита корпуса.",
	"armor_pants": "тяжёлые поножи: защита бёдер и колен.",
	"armor_boots": "тяжёлые наголенники: закрывают голени и стопы.",
}
const Chest60Script = preload("res://scripts/inventory/chest60.gd")
const CRAFT_RECIPES := {
	"sword": {"title":"МЕЧ","wood":2,"iron":3,"category":"weapon"},
	"mace": {"title":"БУЛАВА","wood":2,"iron":4,"category":"weapon"},
	"axe": {"title":"ТОПОР","wood":2,"iron":5,"category":"weapon"},
	"sledge": {"title":"КУВАЛДА","wood":2,"iron":6,"category":"weapon"},
	"spear": {"title":"КОПЬЁ","wood":2,"iron":4,"category":"weapon"},
	"armor_helm": {"title":"ТЯЖЁЛЫЙ ШЛЕМ","wood":0,"iron":9,"category":"armor"},
	"armor_body": {"title":"ТЯЖЁЛЫЙ НАГРУДНИК","wood":0,"iron":18,"category":"armor"},
	"armor_pants": {"title":"ТЯЖЁЛЫЕ ПОНЯТИ","wood":0,"iron":14,"category":"armor"},
	"armor_boots": {"title":"ТЯЖЁЛЫЕ НАГОЛЕННИКИ","wood":0,"iron":11,"category":"armor"},
	"chest": {"title":"СУНДУК","wood":5,"iron":0,"category":"build"},
}

var _pieces: Array[Dictionary] = []
var _hp: PackedFloat32Array
var _multimeshes: Dictionary = {}
var _piece_slots: Array[Dictionary] = []
var _body: StaticBody3D
var _shapes: Array[CollisionShape3D] = []
var _build_clock := 0.0
var _complete := false
var _integrity := MAX_HP
var _destroyed := false
var _upgraded := false
var _stone_material: StandardMaterial3D
var _stone_alt_material: StandardMaterial3D
var _iron_material: StandardMaterial3D
var _ember_material: StandardMaterial3D
var _wood_material: StandardMaterial3D
var _soot_material: StandardMaterial3D
var _inventory: Node
var _weapons: Node
var _player: Node3D
var _ui: CanvasLayer
var _panel: PanelContainer
var _labels: Dictionary = {}
var _crafted: Array[String] = []
var _selected_recipe := "sword"
var _cost_line: Label
var _craft_button: Button
var _slots: Dictionary = {}
var _weapon_buttons: Dictionary = {}
var _desc_label: Label
var _result_icon: Control
var _pending := {"wood":0,"iron":0}
var _table_weapon := ""
var _table_item: Node3D
var _table_label: Label3D
var _plus_label: Label
var _resource_cards: Dictionary = {}
var _tab_buttons: Dictionary = {}
var _active_category := "weapon"
var _armor_pieces: Array[String] = []
var _crafting_id := ""
var _craft_elapsed := 0.0
var _craft_costs := {"wood":0,"iron":0}
var _craft_health_owner: Object
var _craft_start_hp := INF
var _craft_parts: Array[MeshInstance3D] = []
var _armor_reveal: MeshInstance3D
var _armor_full_mesh: Mesh
var _armor_stages: Array[ArrayMesh] = []
var _craft_sparks: GPUParticles3D
var _hammer: Node3D
var _hammer_pose: SkeletonModifier3D
var _forge_pose_samples := 0
var _previous_station_hold := false
var _progress: Node3D
var _progress_fill: MeshInstance3D
var _progress_text: Label3D

class HammerPose extends SkeletonModifier3D:
	var forge: WeakRef
	func _process_modification_with_delta(_delta: float) -> void:
		var owner: Variant = forge.get_ref() if forge != null else null
		if is_instance_valid(owner): owner._pose_forge_arm()


static func specification() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var half_x := 3.1
	var half_z := 2.6
	# Пол: тонкие плиты без коллайдеров, чтобы свободно заходить внутрь.
	for cx in 2:
		for cz in 2:
			result.append({"kind":"block","floor":true,"p":Vector3(-1.55 + cx * 3.1,0.03,-1.3 + cz * 2.6),"s":Vector3(3.05,0.06,2.55)})
	# Сплошная подложка за кладкой: через стыки видно тёмный раствор, а не улицу.
	result.append({"kind":"block_alt","p":Vector3(0.0,1.9,-half_z + 0.26),"s":Vector3(half_x * 2.0 + 0.4,3.7,0.14)})
	for side: float in [-1.0,1.0]:
		result.append({"kind":"block_alt","p":Vector3(side * (half_x - 0.26),1.9,0.0),"s":Vector3(0.14,3.7,half_z * 2.0 + 0.4)})
	# Угловые камни закрывают стык задней и боковых стен.
	for side: float in [-1.0,1.0]:
		result.append({"kind":"block","p":Vector3(side * half_x,1.9,-half_z),"s":Vector3(0.42,3.75,0.42)})
	# Задняя и боковые стены: кладка без щелей, блоки почти встык, углы перекрыты.
	for course in 4:
		var y := 0.5 + course * 0.86
		var wide := course % 2 == 1
		var kind := "block_alt" if wide else "block"
		if wide:
			for index in 4:
				result.append({"kind":kind,"p":Vector3(-2.22 + index * 1.48,y,-half_z),"s":Vector3(1.44,0.8,0.38)})
		else:
			for index in 5:
				result.append({"kind":kind,"p":Vector3(-2.56 + index * 1.28,y,-half_z),"s":Vector3(1.26,0.8,0.38)})
		for side: float in [-1.0,1.0]:
			if wide:
				for index in 3:
					result.append({"kind":kind,"p":Vector3(side * half_x,y,-1.55 + index * 1.55),"s":Vector3(0.38,0.8,1.5)})
			else:
				for index in 4:
					result.append({"kind":kind,"p":Vector3(side * half_x,y,-1.92 + index * 1.28),"s":Vector3(0.38,0.8,1.26)})
	# Пояс под крышей: закрывает щель между кладкой и скатами.
	for index in 5:
		result.append({"kind":"block","p":Vector3(-2.6 + index * 1.3,3.66,-half_z),"s":Vector3(1.24,0.26,0.42)})
	for side: float in [-1.0,1.0]:
		for index in 4:
			result.append({"kind":"block","p":Vector3(side * half_x,3.66,-1.95 + index * 1.3),"s":Vector3(0.42,0.26,1.24)})
	# Передок открыт: два угловых столба и каменная перекладина над входом.
	for side: float in [-1.0,1.0]:
		result.append({"kind":"block","p":Vector3(side * 2.75,1.9,2.45),"s":Vector3(0.55,3.9,0.55)})
	result.append({"kind":"block","p":Vector3(0.0,3.98,2.45),"s":Vector3(6.2,0.46,0.6)})
	# Крыша из двух плит, скаты лежат на поясе кладки.
	for side: float in [-1.0,1.0]:
		result.append({"kind":"roof","p":Vector3(side * 1.55,4.3,0.0),"r":Vector3(0.0,0.0,-side * 0.30),"s":Vector3(3.6,0.22,5.8)})
		for row in 5:
			var edge_x := 0.28+float(row)*0.62
			var roof_y := 4.30 + (1.55-edge_x)*0.309 + 0.10
			for column in 6:
				var tile_z := -2.27+float(column)*0.91
				if side < 0.0 and row >= 2 and column == 0: continue
				result.append({"kind":"roof","floor":true,
					"p":Vector3(side*edge_x,roof_y,tile_z),"r":Vector3(0,0,-side*0.30),
					"s":Vector3(0.60,0.055,0.85)})
		result.append({"kind":"wood","floor":true,"p":Vector3(side*3.27,3.85,0),
			"s":Vector3(0.13,0.17,5.95)})
	result.append({"kind":"wood","floor":true,"p":Vector3(0,4.93,0),"s":Vector3(0.23,0.18,5.9)})
	for row in 3:
		result.append({"kind":"wood","floor":true,"p":Vector3(0,4.01+float(row)*0.24,2.50),
			"s":Vector3(4.8-float(row)*1.45,0.20,0.13)})
	# Труба с железным кожухом, выходит над скатом.
	for index in 3:
		result.append({"kind":"block","p":Vector3(-2.1,4.4 + index * 0.5,-1.9),"s":Vector3(0.62,0.46,0.62)})
	result.append({"kind":"iron","p":Vector3(-2.1,5.66,-1.9),"s":Vector3(0.76,0.12,0.76)})
	# Пламенная печь у задней стены: корпус, козырёк и устье.
	result.append({"kind":"block","p":Vector3(-1.9,0.95,-1.75),"s":Vector3(1.7,1.7,1.1)})
	result.append({"kind":"block","p":Vector3(-1.9,1.9,-1.75),"s":Vector3(1.9,0.26,1.2)})
	result.append({"kind":"soot","floor":true,"p":Vector3(-1.9,1.04,-1.13),"s":Vector3(1.02,0.94,0.13)})
	result.append({"kind":"ember","floor":true,"p":Vector3(-1.9,0.72,-1.02),"s":Vector3(0.82,0.20,0.15)})
	for side: float in [-1.0,1.0]:
		result.append({"kind":"block_alt","floor":true,"p":Vector3(-1.9+side*0.65,1.10,-1.05),
			"s":Vector3(0.28,1.18,0.28)})
		result.append({"kind":"iron","floor":true,"p":Vector3(-1.9+side*0.49,1.04,-0.96),
			"s":Vector3(0.045,0.82,0.08)})
	result.append({"kind":"block_alt","floor":true,"p":Vector3(-1.9,1.70,-1.05),"s":Vector3(1.58,0.25,0.34)})
	result.append({"kind":"iron","floor":true,"p":Vector3(-1.9,2.09,-1.02),"s":Vector3(1.80,0.10,0.78)})
	result.append({"kind":"soot","floor":true,"p":Vector3(-1.9,2.01,-1.03),"s":Vector3(1.42,0.055,0.62)})
	for index in 5:
		var coal_x := -2.24 + float(index)*0.17
		result.append({"kind":"soot","floor":true,"p":Vector3(coal_x,0.79,-0.94),
			"s":Vector3(0.14,0.14,0.17)})
		if index % 2 == 0:
			result.append({"kind":"ember","floor":true,"p":Vector3(coal_x,0.85,-0.86),
				"s":Vector3(0.09,0.08,0.10)})
	# Кузнечный стол справа: четыре ножки и столешница. Без коллизий, чтобы
	# к столу можно было подойти с любой стороны, а не обходить его.
	for sx: float in [-1.0,1.0]:
		for sz: float in [-1.0,1.0]:
			result.append({"kind":"wood","floor":true,"p":Vector3(1.9 + sx * 0.55,0.48,0.9 + sz * 0.38),"s":Vector3(0.16,0.92,0.16)})
	for strip in 5:
		result.append({"kind":"wood","floor":true,"p":Vector3(1.17+strip*0.37,1.00,0.9),
			"s":Vector3(0.35,0.19,1.25)})
	result.append({"kind":"wood","floor":true,"p":Vector3(1.9,0.33,0.9),"s":Vector3(1.52,0.10,0.95)})
	for side: float in [-1.0,1.0]:
		result.append({"kind":"wood","floor":true,"p":Vector3(1.9+side*0.56,0.59,0.9),
			"s":Vector3(0.08,0.56,0.86)})
	result.append({"kind":"iron","floor":true,"p":Vector3(1.9,0.89,1.46),"s":Vector3(1.25,0.11,0.09)})
	result.append({"kind":"iron","floor":true,"p":Vector3(2.54,1.06,0.66),"s":Vector3(0.12,0.23,0.25)})
	result.append({"kind":"iron","floor":true,"p":Vector3(2.36,1.13,0.66),"s":Vector3(0.29,0.08,0.24)})
	# Наковальня на пне, бочка, куча угля и точильный круг.
	# Наковальня: пень, ножка, рог и лицо — из нескольких деталей.
	result.append({"kind":"block","floor":true,"p":Vector3(0.35,0.18,1.55),"s":Vector3(0.52,0.36,0.52)})
	result.append({"kind":"iron","floor":true,"p":Vector3(0.35,0.42,1.55),"s":Vector3(0.24,0.14,0.28)})
	result.append({"kind":"iron","floor":true,"p":Vector3(0.35,0.56,1.55),"s":Vector3(0.66,0.18,0.3)})
	result.append({"kind":"iron","floor":true,"p":Vector3(0.35,0.7,1.55),"s":Vector3(0.74,0.1,0.34)})
	result.append({"kind":"iron","floor":true,"p":Vector3(0.78,0.56,1.55),"s":Vector3(0.24,0.08,0.16)})
	result.append({"kind":"iron","floor":true,"p":Vector3(0.06,0.58,1.55),"s":Vector3(0.14,0.06,0.22)})
	result.append({"kind":"wood","p":Vector3(2.6,0.55,1.8),"s":Vector3(0.66,0.9,0.66)})
	result.append({"kind":"iron","p":Vector3(2.6,1.02,1.8),"s":Vector3(0.7,0.06,0.7)})
	result.append({"kind":"block","p":Vector3(-2.6,0.25,1.75),"s":Vector3(1.0,0.3,0.9)})
	result.append({"kind":"iron","p":Vector3(-2.5,0.52,1.85),"s":Vector3(0.44,0.1,0.32)})
	# Точильный круг на стойке и инструменты на столе.
	result.append({"kind":"block","p":Vector3(-0.35,0.5,1.85),"s":Vector3(0.30,0.9,0.30)})
	result.append({"kind":"iron","p":Vector3(-0.35,1.02,1.85),"s":Vector3(0.5,0.22,0.10)})
	result.append({"kind":"iron","p":Vector3(0.75,1.12,0.9),"s":Vector3(0.08,0.06,0.5)})
	result.append({"kind":"iron","p":Vector3(0.95,1.12,0.9),"s":Vector3(0.08,0.06,0.42)})
	result.append({"kind":"iron","p":Vector3(1.15,1.12,0.9),"s":Vector3(0.08,0.06,0.46)})
	return result


static func ghost_specification() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for piece in specification():
		result.append({"p":piece.p,"s":piece.s,"r":piece.get("r",Vector3.ZERO)})
	return result


static func footprint() -> Vector3:
	return Vector3(7.0,6.2,6.2)


static func target_transform(piece: Dictionary) -> Transform3D:
	return Transform3D(Basis.from_euler(piece.get("r",Vector3.ZERO)).scaled_local(piece.s),piece.p)


func install(at: Transform3D) -> Dictionary:
	global_transform = at
	_pieces = specification(); _hp.resize(_pieces.size())
	_stone_material = _material(Color("8d8d86"),0.96)
	_stone_alt_material = _material(Color("7f7f79"),0.96)
	var slate_material := _material(Color("51565a"),0.96)
	_iron_material = _material(Color("5a5f66"),0.55,0.35)
	_ember_material = _material(Color("d2691e"),0.7,0.0,Color("ff9a3c"),1.6)
	_wood_material = _material(Color("765036"),0.86)
	_soot_material = _material(Color("211e1c"),0.97)
	_create_multimesh("block",_box_mesh(_stone_material))
	_create_multimesh("block_alt",_box_mesh(_stone_alt_material))
	_create_multimesh("roof",_box_mesh(slate_material))
	_create_multimesh("iron",_box_mesh(_iron_material))
	_create_multimesh("ember",_box_mesh(_ember_material))
	_create_multimesh("wood",_box_mesh(_wood_material))
	_create_multimesh("soot",_box_mesh(_soot_material))
	_body = StaticBody3D.new(); _body.collision_layer = 1; _body.collision_mask = 1
	_body.set_meta("construction_hut",true); _body.set_meta("construction_hut_owner",self); add_child(_body)
	add_to_group("player_wood_hut_destructible")
	add_to_group("player_build_snap")
	add_to_group("player_build_upgradable")
	add_to_group("player_forge")
	set_meta("snap_width",6.6)
	var counts := {"block":0,"block_alt":0,"roof":0,"iron":0,"ember":0,"wood":0,"soot":0}
	for i in _pieces.size():
		var piece := _pieces[i]; var kind := str(piece.get("kind","block")); var slot := int(counts[kind]); counts[kind] = slot + 1
		_piece_slots.append({"kind":kind,"slot":slot}); _hp[i] = 24.0
		var shape := CollisionShape3D.new(); var box := BoxShape3D.new(); box.size = piece.s
		shape.shape = box; shape.transform = Transform3D(Basis.from_euler(piece.get("r",Vector3.ZERO)),piece.p)
		# Плиты пола коллайдеров не получают: внутрь кузни заходят свободно.
		if bool(piece.get("floor",false)):
			shape.free()
			_shapes.append(null)
		else:
			shape.disabled = true
			_body.add_child(shape); _shapes.append(shape)
	for kind: String in counts:
		var mm := _multimeshes[kind] as MultiMesh
		mm.instance_count = int(counts[kind])
		for slot in mm.instance_count:
			var tone := 0.91 + float((slot*13+5)%9)*0.018 if kind in ["roof","block","block_alt","wood"] else 1.0
			mm.set_instance_color(slot,Color(tone,tone,tone))
	for i in _pieces.size(): _set_piece_transform(i,_start_transform(i,_pieces[i]))
	_spawn_fire()
	set_physics_process(true)
	return {"ok":true,"pieces":_pieces.size(),"build_seconds":BUILD_SECONDS}


## Живой горн: пламя и дым на устье печи.
func _spawn_fire() -> void:
	var fire := GPUParticles3D.new(); fire.name = "ForgeFire"
	fire.position = Vector3(-1.9,0.82,-0.94); fire.amount = 28; fire.lifetime = 0.72; fire.emitting = true
	var fire_process := ParticleProcessMaterial.new()
	fire_process.direction = Vector3(0,1,0); fire_process.spread = 19.0
	fire_process.initial_velocity_min = 0.55; fire_process.initial_velocity_max = 1.35
	fire_process.gravity = Vector3(0,-0.25,0); fire_process.scale_min = 0.45; fire_process.scale_max = 1.0
	var fire_quad := QuadMesh.new(); fire_quad.size = Vector2(0.28,0.61)
	var fire_material := StandardMaterial3D.new()
	fire_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fire_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fire_material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	fire_material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	fire_material.albedo_color = Color.WHITE
	fire_material.albedo_texture = _flame_texture()
	fire_quad.material = fire_material
	fire.process_material = fire_process; fire.draw_pass_1 = fire_quad; add_child(fire)
	var sparks := GPUParticles3D.new(); sparks.name = "ForgeSparks"
	sparks.position = Vector3(-1.9,0.92,-0.89); sparks.amount = 12; sparks.lifetime = 0.58; sparks.emitting = true
	var spark_process := ParticleProcessMaterial.new()
	spark_process.direction = Vector3(0,1,0); spark_process.spread = 38.0
	spark_process.initial_velocity_min = 0.65; spark_process.initial_velocity_max = 1.55
	spark_process.gravity = Vector3(0,-2.1,0); spark_process.scale_min = 0.4; spark_process.scale_max = 0.9
	var spark_quad := QuadMesh.new(); spark_quad.size = Vector2(0.045,0.09)
	var spark_material := StandardMaterial3D.new(); spark_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	spark_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	spark_material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	spark_material.albedo_color = Color(1.0,0.76,0.30,0.9)
	spark_material.emission_enabled = true; spark_material.emission = Color(1.0,0.32,0.05)
	spark_quad.material = spark_material; sparks.process_material = spark_process; sparks.draw_pass_1 = spark_quad; add_child(sparks)
	var smoke := GPUParticles3D.new(); smoke.name = "ForgeSmoke"
	# Дым выходит из трубы на крыше, а не внутрь помещения.
	smoke.position = Vector3(-2.1,5.95,-1.9); smoke.amount = 18; smoke.lifetime = 3.2; smoke.emitting = true
	var smoke_process := ParticleProcessMaterial.new()
	smoke_process.direction = Vector3(0.3,1,0); smoke_process.spread = 26.0
	smoke_process.initial_velocity_min = 0.4; smoke_process.initial_velocity_max = 0.9
	smoke_process.gravity = Vector3(0.45,0.25,0); smoke_process.scale_min = 0.9; smoke_process.scale_max = 2.2
	var smoke_quad := QuadMesh.new(); smoke_quad.size = Vector2(0.9,0.9)
	var smoke_material := StandardMaterial3D.new()
	smoke_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smoke_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smoke_material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	smoke_material.albedo_color = Color(0.52,0.52,0.54,0.42)
	smoke_quad.material = smoke_material
	smoke.process_material = smoke_process; smoke.draw_pass_1 = smoke_quad; add_child(smoke)
	# Тёплый свет от горна, чтобы внутри не было темно.
	var glow := OmniLight3D.new(); glow.name = "ForgeGlow"
	glow.position = Vector3(-1.9,1.23,-0.7); glow.light_color = Color(1.0,0.52,0.22)
	glow.light_energy = 1.65; glow.omni_range = 6.3; glow.shadow_enabled = false
	add_child(glow)


func _flame_texture() -> Texture2D:
	# One small generated texture shapes every billboard into a tapered flame.
	var image := Image.create(32,64,false,Image.FORMAT_RGBA8)
	for y in 64:
		var down := float(y) / 63.0
		var width := 0.06 + pow(down,0.78) * 0.40
		var vertical := minf(1.0,down * 5.0) * minf(1.0,(1.0-down)*8.0)
		for x in 32:
			var across := absf((float(x)+0.5)/32.0 - 0.5)
			var alpha := clampf((width-across)/0.09,0.0,1.0) * vertical
			var warm := Color(1.0,lerpf(0.28,0.88,down),lerpf(0.05,0.37,down),alpha)
			image.set_pixel(x,y,warm)
	return ImageTexture.create_from_image(image)


func _material(color: Color, roughness: float, metallic: float = 0.0, emission: Color = Color.BLACK, energy: float = 0.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new(); material.albedo_color = color; material.roughness = roughness; material.metallic = metallic
	if energy > 0.0: material.emission_enabled = true; material.emission = emission; material.emission_energy_multiplier = energy
	return material


func _box_mesh(material: Material) -> BoxMesh:
	var mesh := BoxMesh.new(); mesh.size = Vector3.ONE; mesh.material = material; return mesh


func _mesh_for(kind: String) -> Mesh:
	if kind == "wood": return _box_mesh(_wood_material)
	if kind == "soot": return _box_mesh(_soot_material)
	if kind == "iron": return _box_mesh(_iron_material)
	if kind == "ember": return _box_mesh(_ember_material)
	if kind == "block_alt": return _box_mesh(_stone_alt_material)
	if kind == "roof": return _box_mesh(_material(Color("51565a"),0.96))
	return _box_mesh(_stone_material)


func _create_multimesh(kind: String, mesh: Mesh) -> void:
	var multimesh := MultiMesh.new(); multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true; multimesh.mesh = mesh
	var visual := MultiMeshInstance3D.new(); visual.name = kind.capitalize() + "Batch"; visual.multimesh = multimesh
	_multimeshes[kind] = multimesh; add_child(visual)


func _start_transform(index: int, piece: Dictionary) -> Transform3D:
	var target := target_transform(piece)
	target.origin += Vector3(0.0,-3.4 - float(index % 4) * 0.3,0.0)
	return target


func _set_piece_transform(index: int, value: Transform3D) -> void:
	var mapping: Dictionary = _piece_slots[index]
	(_multimeshes[str(mapping.kind)] as MultiMesh).set_instance_transform(int(mapping.slot),value)


func _physics_process(delta: float) -> void:
	if _complete: return
	_build_clock = minf(BUILD_SECONDS,_build_clock + delta)
	for i in _pieces.size():
		var delay := float(i) / maxf(1.0,float(_pieces.size())) * 1.6
		var t := clampf((_build_clock - delay) / 1.3,0.0,1.0); t = t * t * (3.0 - 2.0 * t)
		_set_piece_transform(i,_start_transform(i,_pieces[i]).interpolate_with(target_transform(_pieces[i]),t))
	if _build_clock >= BUILD_SECONDS:
		_complete = true
		for i in _pieces.size(): _set_piece_transform(i,target_transform(_pieces[i]))
		for shape: CollisionShape3D in _shapes:
			if is_instance_valid(shape): shape.set_deferred("disabled",false)
		set_physics_process(false)


func bind_player(value: Node3D) -> void: _player = value

func bind_resources(inventory: Node, weapons: Node) -> void:
	_inventory = inventory; _weapons = weapons


func upgrade_cost() -> int: return 0
func is_upgraded() -> bool: return true
func upgrade_to(_tier: String) -> bool: return false


func apply_melee_hit(_collider: Node, _point: Vector3, _speed: float, _impulse: Vector3, _weapon_id: String = "sword") -> Dictionary:
	if not _complete or _destroyed: return {"ok":false,"reason":"building"}
	return {"ok":false,"reason":"stone"}


func apply_explosion(event: Dictionary) -> Dictionary:
	if not _complete or _destroyed: return {"ok":false,"reason":"building","detached":0}
	var world_point: Vector3 = event.get("position",global_position)
	var power := maxf(0.0,float(event.get("power",0.0)))
	if power < 12.0:
		_integrity = maxf(0.0,_integrity - power * 5.0)
		if _integrity > 0.0: return {"ok":true,"detached":0,"hp":_integrity}
	_collapse(world_point)
	return {"ok":true,"detached":_pieces.size(),"queued":0,"event_id":str(event.get("event_id",""))}


func _collapse(world_point: Vector3) -> void:
	if _destroyed: return
	_destroyed = true
	if not _crafting_id.is_empty(): _cancel_craft()
	for i in _pieces.size():
		_hp[i] = 0.0
		if is_instance_valid(_shapes[i]): _shapes[i].set_deferred("disabled",true)
		_set_piece_transform(i,Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 0.001),Vector3(0,-1000,0)))
		var piece := _pieces[i]
		var debris := RigidBody3D.new(); debris.mass = 4.0; debris.collision_layer = 1; debris.collision_mask = 1
		var box := BoxShape3D.new(); box.size = piece.s
		var collision := CollisionShape3D.new(); collision.shape = box; debris.add_child(collision)
		var mesh_instance := MeshInstance3D.new(); mesh_instance.mesh = _mesh_for(str(piece.get("kind","block")))
		mesh_instance.transform = Transform3D(target_transform(piece).basis,Vector3.ZERO); debris.add_child(mesh_instance)
		get_parent().add_child(debris); debris.global_transform = Transform3D(Basis.IDENTITY,to_global(piece.p))
		var away := debris.global_position - world_point
		if away.length_squared() < 0.01: away = Vector3.UP
		debris.apply_central_impulse(away.normalized() * 3.0 + Vector3.UP * 2.0)
		get_tree().create_timer(10.0).timeout.connect(debris.queue_free)
	set_physics_process(false)


# --- горн и крафт ---------------------------------------------------------

func action() -> Dictionary:
	if not _complete or _destroyed: return {}
	if _crafting_id != "": return {"owner":"forge","key":"","label":"Ковка · %d с"%ceili(CRAFT_SECONDS-_craft_elapsed),"world":to_global(Vector3(1.9,2.0,0.9))}
	if _table_weapon != "":
		return {"owner":"forge","key":"E","label":"Взять %s"%str(CRAFT_RECIPES[_table_weapon].title),
			"world":to_global(Vector3(1.9,1.95,0.9))}
	return {"owner":"forge","key":"E","label":"Ковать","world":to_global(Vector3(1.9,1.5,0.9))}


func open_crafting() -> bool:
	if not _complete or _destroyed: return false
	_build_ui()
	_ui.visible = true
	_refresh_ui()
	set_process(true)
	if is_instance_valid(_player) and _player.has_method("set_mouse_captured"): _player.call("set_mouse_captured",false)
	return true


func close_crafting() -> void:
	_refund_pending()
	if is_instance_valid(_ui): _ui.visible = false
	set_process(_crafting_id != "")
	if is_instance_valid(_player) and _player.has_method("set_mouse_captured"): _player.call("set_mouse_captured",true)


## Esc закрывает горн, а Q (меню оружия) и B (инвентарь) закрывают его сами,
## чтобы окна не наслаивались друг на друга.
func _input(event: InputEvent) -> void:
	if not is_instance_valid(_ui) or not _ui.visible:
		# Окно закрыто: E у самой кузницы открывает горн с любой стороны,
		# не полагаясь на подсказки мира и поворот камеры.
		if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_E:
			if not _complete or _destroyed: return
			var hero: Node3D = _player
			if not is_instance_valid(hero) and is_instance_valid(get_tree().current_scene):
				hero = get_tree().current_scene.get("_player") as Node3D
			if not is_instance_valid(hero): return
			# Если рядом лежит выброшенное оружие, E должен подбирать его,
			# а не открывать кузню.
			if _pickup_nearby(): return
			# E у кузни срабатывает только у самого стола.
			var table_point := to_global(Vector3(1.9,1.0,0.9))
			if table_point.distance_to(hero.global_position) > 3.2: return
			if is_instance_valid(_weapons) and bool(_weapons.get("menu_open")): return
			interact()
			get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		close_crafting()
		get_viewport().set_input_as_handled()
	# E забирает выкованное прямо из открытого окна.
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_E and _table_weapon != "":
		take_weapon()
		close_crafting()
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if _crafting_id != "": _advance_craft(delta)
	if not is_instance_valid(_ui) or not _ui.visible:
		set_process(_crafting_id != ""); return
	# Окно инвентаря (B) может быть открыто одновременно: из него тащат ресурсы.
	var glow := get_node_or_null("ForgeGlow") as OmniLight3D
	if is_instance_valid(glow):
		glow.light_energy = 1.75 + sin(Time.get_ticks_msec() * 0.008) * 0.25 + sin(Time.get_ticks_msec() * 0.021) * 0.12
	if is_instance_valid(_weapons) and bool(_weapons.get("menu_open")):
		close_crafting()


## Закрытие или смена оружия возвращает всё из ячеек в инвентарь.
func _refund_pending() -> void:
	if is_instance_valid(_inventory):
		for id: String in _pending:
			var amount := int(_pending[id])
			if amount > 0: _inventory.call("add_resource",id,amount)
			_pending[id] = 0


func _build_ui() -> void:
	if is_instance_valid(_ui): return
	_ui = CanvasLayer.new(); _ui.layer = 31; _ui.visible = false; add_child(_ui)
	var room := CenterContainer.new(); room.set_anchors_preset(Control.PRESET_FULL_RECT); _ui.add_child(room)
	room.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var row := HBoxContainer.new(); row.add_theme_constant_override("separation",10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE; room.add_child(row)
	_panel = PanelContainer.new(); row.add_child(_panel)
	var content := HBoxContainer.new(); content.add_theme_constant_override("separation",12); _panel.add_child(content)
	var style := StyleBoxFlat.new(); style.bg_color = Color("e7d5ad"); style.border_color = Color("8a6a44")
	style.set_border_width_all(2); style.set_corner_radius_all(8)
	style.content_margin_left = 18; style.content_margin_right = 18; style.content_margin_top = 14; style.content_margin_bottom = 14
	_panel.add_theme_stylebox_override("panel",style)
	var column := VBoxContainer.new(); column.add_theme_constant_override("separation",8); column.size_flags_horizontal = Control.SIZE_EXPAND_FILL; content.add_child(column)
	var title := Label.new(); title.text = "КУЗНЯ"; title.add_theme_font_size_override("font_size",20); title.add_theme_color_override("font_color",Color("3a2c1c")); column.add_child(title)
	var hint := Label.new(); hint.text = "Выбери оружие и перетащи ресурсы из колонки справа в ячейки · Esc — закрыть"
	hint.add_theme_font_size_override("font_size",11); hint.add_theme_color_override("font_color",Color("7a6446")); column.add_child(hint)
	# Вкладки: оружие или доспехи на одном столе.
	var tabs := HBoxContainer.new(); tabs.add_theme_constant_override("separation",6); column.add_child(tabs)
	for category: String in ["weapon","armor","build"]:
		var tab := Button.new()
		tab.text = "ОРУДИЕ" if category == "weapon" else ("ДОСПЕХИ" if category == "armor" else "ПОСТРОЙКИ")
		tab.custom_minimum_size = Vector2(140,28); tab.add_theme_font_size_override("font_size",12); _style_button(tab)
		tab.pressed.connect(_select_category.bind(category)); tabs.add_child(tab); _tab_buttons[category] = tab
	# Иконки оружия: наведение показывает описание, нажатие выбирает рецепт.
	var weapons_row := HBoxContainer.new(); weapons_row.add_theme_constant_override("separation",6); column.add_child(weapons_row)
	for id: String in CRAFT_RECIPES:
		var button := Button.new(); button.custom_minimum_size = Vector2(64,64); _style_button(button)
		var icon := WeaponIcon.new(); icon.set_weapon(id); icon.position = Vector2(5,5); icon.size = Vector2(54,54)
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE; button.add_child(icon)
		button.pressed.connect(_select_recipe.bind(id))
		button.mouse_entered.connect(_show_description.bind(id))
		weapons_row.add_child(button); _weapon_buttons[id] = button
	_desc_label = Label.new(); _desc_label.custom_minimum_size = Vector2(430,34); _desc_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_desc_label.add_theme_font_size_override("font_size",12); _desc_label.add_theme_color_override("font_color",Color("5c452c")); column.add_child(_desc_label)
	# Ячейки под ресурсы и итоговая иконка.
	var craft_row := HBoxContainer.new(); craft_row.add_theme_constant_override("separation",8); column.add_child(craft_row)
	var wood_slot := ForgeSlot.new(); wood_slot.configure("wood",2); wood_slot.drop_requested.connect(_on_drop)
	wood_slot.return_requested.connect(_on_return); craft_row.add_child(wood_slot); _slots["wood"] = wood_slot
	var plus := Label.new(); plus.text = "+"; plus.add_theme_font_size_override("font_size",20); plus.add_theme_color_override("font_color",Color("7a6446")); craft_row.add_child(plus); _plus_label = plus
	var iron_slot := ForgeSlot.new(); iron_slot.configure("iron",3); iron_slot.drop_requested.connect(_on_drop)
	iron_slot.return_requested.connect(_on_return); craft_row.add_child(iron_slot); _slots["iron"] = iron_slot
	var arrow := Label.new(); arrow.text = "→"; arrow.add_theme_font_size_override("font_size",20); arrow.add_theme_color_override("font_color",Color("7a6446")); craft_row.add_child(arrow)
	var result := Panel.new(); result.custom_minimum_size = Vector2(78,78)
	var result_style := StyleBoxFlat.new(); result_style.bg_color = Color("f8edd6"); result_style.border_color = Color("b07f36")
	result_style.set_border_width_all(2); result_style.set_corner_radius_all(8); result.add_theme_stylebox_override("panel",result_style)
	craft_row.add_child(result)
	_result_icon = WeaponIcon.new(); _result_icon.position = Vector2(7,5); _result_icon.size = Vector2(64,64); result.add_child(_result_icon)
	_craft_button = Button.new(); _craft_button.text = "СОЗДАТЬ"; _craft_button.custom_minimum_size = Vector2(430,36)
	_craft_button.add_theme_font_size_override("font_size",15); _style_button(_craft_button)
	_craft_button.pressed.connect(_craft_selected); column.add_child(_craft_button)
	var close_button := Button.new(); close_button.text = "ВЫЙТИ"; close_button.custom_minimum_size = Vector2(430,30)
	close_button.add_theme_font_size_override("font_size",12); _style_button(close_button)
	close_button.pressed.connect(close_crafting); column.add_child(close_button)
	# Рядом со столом — панель ресурсов, чтобы тащить было близко.
	var resources_panel := PanelContainer.new(); resources_panel.name = "ForgeResources"
	resources_panel.custom_minimum_size = Vector2(214,0)
	var res_style := StyleBoxFlat.new(); res_style.bg_color = Color("e7d5ad"); res_style.border_color = Color("8a6a44")
	res_style.set_border_width_all(2); res_style.set_corner_radius_all(8)
	res_style.content_margin_left = 12; res_style.content_margin_right = 12; res_style.content_margin_top = 10; res_style.content_margin_bottom = 10
	resources_panel.add_theme_stylebox_override("panel",res_style); row.add_child(resources_panel)
	var resources_column := VBoxContainer.new(); resources_column.add_theme_constant_override("separation",6)
	resources_panel.add_child(resources_column)
	var resources_title := Label.new(); resources_title.text = "РЕСУРСЫ"
	resources_title.add_theme_font_size_override("font_size",13); resources_title.add_theme_color_override("font_color",Color("3a2c1c"))
	resources_column.add_child(resources_title)
	var resources_hint := Label.new(); resources_hint.text = "перетащи в ячейку"
	resources_hint.add_theme_font_size_override("font_size",10); resources_hint.add_theme_color_override("font_color",Color("7a6446"))
	resources_column.add_child(resources_hint)
	for id: String in ["wood","stone","iron"]:
		var card := ForgeResourceCard.new(); card.configure(_inventory,id)
		resources_column.add_child(card); _resource_cards[id] = card


func _style_button(button: Button) -> void:
	var normal := StyleBoxFlat.new(); normal.bg_color = Color("f6e9cb"); normal.border_color = Color("c2a273"); normal.set_border_width_all(1); normal.set_corner_radius_all(6)
	var hover := normal.duplicate(); hover.bg_color = Color("fcf3dc"); hover.border_color = Color("b07f36"); hover.set_border_width_all(2)
	var disabled := normal.duplicate(); disabled.bg_color = Color("ded0b2"); disabled.border_color = Color("b9a684")
	button.add_theme_stylebox_override("normal",normal); button.add_theme_stylebox_override("hover",hover)
	button.add_theme_stylebox_override("disabled",disabled)
	for key: String in ["font_color","font_hover_color","font_pressed_color","font_focus_color"]:
		button.add_theme_color_override(key,Color("3a2c1c"))
	button.add_theme_color_override("font_disabled_color",Color("8b8474"))


func _show_description(id: String) -> void:
	if not CRAFT_RECIPES.has(id) or not is_instance_valid(_desc_label): return
	_desc_label.text = "%s — %s" % [str(CRAFT_RECIPES[id].title),str(WEAPON_DESCRIPTIONS.get(id,""))]


func _select_category(category: String) -> void:
	if category == _active_category: return
	_active_category = category
	_refund_pending()
	for id: String in CRAFT_RECIPES:
		if str(CRAFT_RECIPES[id].get("category","weapon")) == category:
			_selected_recipe = id; break
	_show_description(_selected_recipe)
	_refresh_ui()


func _select_recipe(id: String) -> void:
	if not CRAFT_RECIPES.has(id): return
	_refund_pending()
	_selected_recipe = id
	_show_description(id)
	_refresh_ui()


func _on_drop(resource_id: String, amount: int) -> void:
	if not is_instance_valid(_inventory): return
	var recipe: Dictionary = CRAFT_RECIPES[_selected_recipe]
	var need := int(recipe.get(resource_id,0)) - int(_pending.get(resource_id,0))
	if need <= 0: return
	var take := mini(maxi(1,amount),need)
	if not bool(_inventory.call("spend_resource",resource_id,take)): return
	_pending[resource_id] = int(_pending.get(resource_id,0)) + take
	_refresh_ui()


func _on_return(resource_id: String) -> void:
	if not is_instance_valid(_inventory): return
	var amount := int(_pending.get(resource_id,0))
	if amount <= 0: return
	_inventory.call("add_resource",resource_id,amount)
	_pending[resource_id] = 0
	_refresh_ui()


func _refresh_ui() -> void:
	var recipe: Dictionary = CRAFT_RECIPES[_selected_recipe]
	for id: String in _slots:
		var slot: ForgeSlot = _slots[id]
		slot.set_required(int(recipe.get(id,0)))
		slot.set_stored(int(_pending.get(id,0)))
	for id: String in _weapon_buttons:
		var button: Button = _weapon_buttons[id]
		button.visible = str(CRAFT_RECIPES[id].get("category","weapon")) == _active_category
		button.modulate = Color(1,1,1,1) if id == _selected_recipe else Color(1,1,1,0.7)
	for category: String in _tab_buttons:
		var tab: Button = _tab_buttons[category]
		tab.modulate = Color(1,1,1,1) if category == _active_category else Color(1,1,1,0.62)
	if is_instance_valid(_result_icon): _result_icon.set_weapon(_selected_recipe)
	for id: String in _resource_cards:
		var card: ForgeResourceCard = _resource_cards[id]
		card.refresh()
	if is_instance_valid(_desc_label) and _desc_label.text.is_empty(): _show_description(_selected_recipe)
	var wood_needed := int(recipe.wood) > 0
	if _slots.has("wood"):
		(_slots["wood"] as Control).visible = wood_needed
	if is_instance_valid(_plus_label): _plus_label.visible = wood_needed
	var ready := int(_pending.get("wood",0)) >= int(recipe.wood) and int(_pending.get("iron",0)) >= int(recipe.iron)
	if is_instance_valid(_craft_button):
		_craft_button.text = "КУЁТСЯ · %d С"%ceili(CRAFT_SECONDS-_craft_elapsed) if _crafting_id != "" else "ЗАБЕРИ СО СТОЛА" if _table_weapon != "" else "СОЗДАТЬ"
		_craft_button.disabled = _crafting_id != "" or _table_weapon != "" or not ready


func _craft_selected() -> void:
	_craft(_selected_recipe)


## Ковка из ячеек: ресурсы уже списаны при перетаскивании, оружие ложится
## на стол и ждёт «Взять E». Каждая ковка оплачивается заново: без ячеек
## с ресурсами кнопка не сработает, поэтому «бесконечных мечей» не будет.
func _craft(id: String) -> void:
	if _table_weapon != "" or _crafting_id != "" or not CRAFT_RECIPES.has(id): return
	var recipe: Dictionary = CRAFT_RECIPES[id]
	if int(_pending.get("wood",0)) < int(recipe.wood) or int(_pending.get("iron",0)) < int(recipe.iron): return
	_craft_costs={"wood":int(recipe.wood),"iron":int(recipe.iron)}
	_craft_health_owner=null; _craft_start_hp=INF
	var scene:Node=_weapons.get("scene") as Node if is_instance_valid(_weapons) else get_tree().current_scene
	if is_instance_valid(scene):
		_craft_health_owner=scene.get("hero_vitals") as Object
		if is_instance_valid(_craft_health_owner): _craft_start_hp=float(_craft_health_owner.get("hp"))
	_pending["wood"] = 0; _pending["iron"] = 0
	_spawn_table_item(id)
	_crafting_id=id; _craft_elapsed=0.0
	_start_craft_visuals()
	_refresh_ui()
	close_crafting()
	set_process(true)

func _start_craft_visuals() -> void:
	if is_instance_valid(_player):
		_previous_station_hold=bool(_player.get("_station_hold"))
		var work_spot:=to_global(Vector3(1.9,0.05,1.4))
		_player.global_position=work_spot
		_player.set("velocity",Vector3.ZERO)
		_player.call("set_station_hold",true)
		var forward:Vector3=-global_basis.z.normalized()
		var heading:=atan2(-forward.x,-forward.z)
		_player.set("_heading",heading)
		var visual:Node3D=_player.get("_visual") as Node3D
		if is_instance_valid(visual): visual.rotation.y=heading+deg_to_rad(float(_player.get("visual_yaw_degrees")))
	_craft_parts.clear()
	_armor_reveal=null; _armor_full_mesh=null; _armor_stages.clear()
	if _crafting_id.begins_with("armor_"):
		_armor_reveal=_table_item.find_child("ArmorDisplay",true,false) as MeshInstance3D
		if is_instance_valid(_armor_reveal):
			_armor_full_mesh=_armor_reveal.mesh
			_armor_stages=_build_armor_reveal_stages(_armor_full_mesh)
	for node:Node in _table_item.find_children("*","MeshInstance3D",true,false):
		var part:=node as MeshInstance3D
		if part==_armor_reveal:
			part.visible=false
		else:
			part.visible=false; _craft_parts.append(part)
	if is_instance_valid(_table_label): _table_label.visible=false
	_craft_sparks=GPUParticles3D.new(); _craft_sparks.name="ForgeWorkbenchSparks"
	_craft_sparks.position=Vector3(1.9,1.22,0.9); _craft_sparks.amount=28; _craft_sparks.lifetime=0.32
	var spark_motion:=ParticleProcessMaterial.new(); spark_motion.direction=Vector3.UP
	spark_motion.spread=75.0; spark_motion.initial_velocity_min=0.5; spark_motion.initial_velocity_max=1.5
	spark_motion.gravity=Vector3(0,-3.0,0); spark_motion.scale_min=0.3; spark_motion.scale_max=0.85
	_craft_sparks.process_material=spark_motion
	var spark_quad:=QuadMesh.new(); spark_quad.size=Vector2(0.045,0.045)
	var spark_material:=StandardMaterial3D.new(); spark_material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	spark_material.billboard_mode=BaseMaterial3D.BILLBOARD_ENABLED; spark_material.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	spark_material.albedo_color=Color("ffb44e"); spark_material.emission_enabled=true
	spark_material.emission=Color("ff9a33"); spark_material.emission_energy_multiplier=2.0
	spark_quad.material=spark_material; _craft_sparks.draw_pass_1=spark_quad; add_child(_craft_sparks)
	_progress=Node3D.new(); _progress.name="ForgeCraftProgress"; _progress.position=Vector3(1.9,2.15,0.9); add_child(_progress)
	var back:=MeshInstance3D.new(); var back_mesh:=BoxMesh.new(); back_mesh.size=Vector3(1.14,0.12,0.025); back_mesh.material=_material(Color("182021"),1.0); back.mesh=back_mesh; _progress.add_child(back)
	_progress_fill=MeshInstance3D.new(); var fill_mesh:=BoxMesh.new(); fill_mesh.size=Vector3(1.08,0.07,0.03); fill_mesh.material=_material(Color("c8843f"),0.75); _progress_fill.mesh=fill_mesh; _progress_fill.position.z=0.02; _progress.add_child(_progress_fill)
	_progress_text=Label3D.new(); _progress_text.text="КОВКА · 5 С"; _progress_text.font_size=36; _progress_text.pixel_size=0.005; _progress_text.billboard=BaseMaterial3D.BILLBOARD_ENABLED; _progress_text.position.y=0.20; _progress_text.modulate=Color("ffe0a6"); _progress.add_child(_progress_text)
	if is_instance_valid(_player):
		var rig:=_player.get("_pose_skeleton") as Skeleton3D
		if is_instance_valid(rig):
			var hand:=rig.find_bone("hand_r")
			if hand>=0:
				_hammer_pose=HammerPose.new(); _hammer_pose.name="ForgeHammerArmPose"
				(_hammer_pose as HammerPose).forge=weakref(self); _hammer_pose.influence=1.0; rig.add_child(_hammer_pose)
				var grip:=BoneAttachment3D.new(); grip.name="ForgeHammerGrip"; grip.bone_idx=hand; rig.add_child(grip)
				_hammer=Node3D.new(); _hammer.name="ForgeHammer"; grip.add_child(_hammer); _hammer.position=Vector3(0,-0.12,0.05)
				_hammer.rotation.x=PI
				var shaft:=MeshInstance3D.new(); var cylinder:=CylinderMesh.new(); cylinder.height=0.48; cylinder.top_radius=0.022; cylinder.bottom_radius=0.028; cylinder.material=_material(Color("70452c"),0.9); shaft.mesh=cylinder; _hammer.add_child(shaft)
				var head:=MeshInstance3D.new(); var box:=BoxMesh.new(); box.size=Vector3(0.25,0.10,0.12); box.material=_material(Color("777e85"),0.45,0.7); head.mesh=box; head.position.y=0.25; _hammer.add_child(head)

func _pickup_nearby() -> bool:
	var scene_root: Node = get_tree().current_scene
	if not is_instance_valid(scene_root): return false
	var castle: Variant = scene_root.get("preview_castle")
	if not is_instance_valid(castle): return false
	var storage: Variant = castle.get("armory_storage")
	if not is_instance_valid(storage) or not storage.has_method("pickup_action43"): return false
	return not storage.call("pickup_action43").is_empty()


func _advance_craft(delta:float)->void:
	if _crafting_id.is_empty(): return
	if is_instance_valid(_craft_health_owner) and float(_craft_health_owner.get("hp"))<_craft_start_hp-0.0001:
		_cancel_craft()
		return
	_craft_elapsed=minf(CRAFT_SECONDS,_craft_elapsed+delta)
	var t:=_craft_elapsed/CRAFT_SECONDS
	if is_instance_valid(_progress_fill): _progress_fill.scale.x=maxf(0.001,t); _progress_fill.position.x=-0.54*(1.0-t)
	if is_instance_valid(_progress_text): _progress_text.text="КОВКА · %d С"%ceili(CRAFT_SECONDS-_craft_elapsed)
	if is_instance_valid(_armor_reveal) and not _armor_stages.is_empty():
		var stage:=clampi(ceili(t*float(_armor_stages.size())),1,_armor_stages.size())-1
		_armor_reveal.mesh=_armor_stages[stage]
		_armor_reveal.visible=true
	for i in _craft_parts.size():
		if is_instance_valid(_craft_parts[i]): _craft_parts[i].visible=t>=float(i+1)/float(_craft_parts.size())
	if _craft_elapsed<CRAFT_SECONDS: return
	var finished:=_crafting_id; _crafting_id=""; _table_weapon=finished
	if not _crafted.has(finished): _crafted.append(finished)
	for part in _craft_parts:
		if is_instance_valid(part): part.visible=true
	if is_instance_valid(_armor_reveal): _armor_reveal.mesh=_armor_full_mesh; _armor_reveal.visible=true
	_armor_stages.clear(); _armor_reveal=null; _armor_full_mesh=null
	if is_instance_valid(_table_label): _table_label.visible=true
	_clear_craft_visuals()
	_craft_costs={"wood":0,"iron":0}; _craft_health_owner=null; _craft_start_hp=INF
	if is_instance_valid(_inventory) and _inventory.has_method("notify"):
		_inventory.call("notify","%s выкован · забери со стола по E"%str(CRAFT_RECIPES[finished].title),true)
	set_process(is_instance_valid(_ui) and _ui.visible)


func _cancel_craft() -> void:
	if _crafting_id.is_empty(): return
	_crafting_id=""; _craft_elapsed=0.0
	for resource_id:String in ["wood","iron"]:
		var amount:=int(_craft_costs.get(resource_id,0))
		if amount>0 and is_instance_valid(_inventory): _inventory.call("add_resource",resource_id,amount)
	_craft_costs={"wood":0,"iron":0}; _craft_health_owner=null; _craft_start_hp=INF
	if is_instance_valid(_table_item): _table_item.queue_free()
	if is_instance_valid(_table_label): _table_label.queue_free()
	_table_item=null; _table_label=null; _table_weapon=""
	_craft_parts.clear(); _armor_stages.clear(); _armor_reveal=null; _armor_full_mesh=null
	_clear_craft_visuals()
	if is_instance_valid(_inventory): _inventory.call("notify","Ковка прервана · ресурсы возвращены",false)
	set_process(is_instance_valid(_ui) and _ui.visible)


func _clear_craft_visuals() -> void:
	if is_instance_valid(_hammer): _hammer.get_parent().queue_free()
	_hammer=null
	if is_instance_valid(_hammer_pose): _hammer_pose.queue_free()
	_hammer_pose=null
	if is_instance_valid(_player): _player.call("set_station_hold",_previous_station_hold)
	if is_instance_valid(_progress): _progress.queue_free()
	_progress=null; _progress_fill=null; _progress_text=null
	if is_instance_valid(_craft_sparks): _craft_sparks.queue_free()
	_craft_sparks=null


func _exit_tree() -> void:
	if is_instance_valid(_player) and not _crafting_id.is_empty(): _player.call("set_station_hold",_previous_station_hold)
	if is_instance_valid(_hammer): _hammer.get_parent().queue_free()
	if is_instance_valid(_hammer_pose): _hammer_pose.queue_free()


func _pose_forge_arm() -> void:
	if _crafting_id.is_empty() or not is_instance_valid(_player): return
	var rig:=_player.get("_pose_skeleton") as Skeleton3D
	if not is_instance_valid(rig) or _player.get("_pose_authority") != &"on_foot": return
	var upper:=rig.find_bone("upperarm_r"); var fore:=rig.find_bone("forearm_r"); var hand:=rig.find_bone("hand_r")
	if mini(upper,mini(fore,hand))<0: return
	# The hand drives the hammer through a real shoulder/elbow chain. The short
	# downstroke ends over the same workbench that holds the finished item.
	var phase:=fposmod(_craft_elapsed*2.2,1.0)
	var lift:=smoothstep(0.0,0.24,phase) * (1.0-smoothstep(0.24,0.48,phase))
	var target_world:=to_global(Vector3(1.9,1.25+lift*0.43,0.9))
	var target:Vector3=rig.global_transform.affine_inverse()*target_world
	var shoulder:Vector3=rig.get_bone_global_pose(upper).origin
	var elbow:Vector3=rig.get_bone_global_pose(fore).origin
	var wrist:Vector3=rig.get_bone_global_pose(hand).origin
	var a:=shoulder.distance_to(elbow); var b:=elbow.distance_to(wrist)
	var direction:=target-shoulder
	if a<0.001 or b<0.001 or direction.length_squared()<0.0001: return
	var distance:=clampf(direction.length(),absf(a-b)+0.001,a+b-0.001)
	direction=direction.normalized()
	var pole:=elbow-shoulder-direction*(elbow-shoulder).dot(direction)
	if pole.length_squared()<0.0001: pole=Vector3.RIGHT-direction*direction.x
	pole=pole.normalized()
	var along:float=(a*a-b*b+distance*distance)/(2.0*distance)
	var wanted_elbow:=shoulder+direction*along+pole*sqrt(maxf(0.0,a*a-along*along))
	_point_forge_bone(rig,upper,fore,wanted_elbow)
	_point_forge_bone(rig,fore,hand,shoulder+direction*distance)
	_forge_pose_samples+=1


func _point_forge_bone(rig:Skeleton3D,bone:int,child:int,target:Vector3)->void:
	var current:Transform3D=rig.get_bone_global_pose(bone)
	var from:Vector3=rig.get_bone_global_pose(child).origin-current.origin
	var to:Vector3=target-current.origin
	if from.length_squared()<0.000001 or to.length_squared()<0.000001: return
	var rotated:=Basis(Quaternion(from.normalized(),to.normalized()))*current.basis
	var parent_index:=rig.get_bone_parent(bone)
	var parent_basis:=rig.get_bone_global_pose(parent_index).basis if parent_index>=0 else Basis.IDENTITY
	var local:Transform3D=rig.get_bone_pose(bone)
	local.basis=parent_basis.inverse()*rotated
	rig.set_bone_pose(bone,local)


func _build_armor_reveal_stages(source:Mesh)->Array[ArrayMesh]:
	var stages:Array[ArrayMesh]=[]
	if not source is ArrayMesh: return stages
	var lowest:=INF; var highest:=-INF
	for surface in source.get_surface_count():
		var vertices:PackedVector3Array=source.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
		for vertex:Vector3 in vertices:
			lowest=minf(lowest,vertex.y); highest=maxf(highest,vertex.y)
	if not is_finite(lowest) or highest-lowest<0.001: return stages
	for step in 12:
		var cutoff:=lerpf(lowest,highest,float(step+1)/12.0)
		var stage_mesh:=ArrayMesh.new()
		for surface in source.get_surface_count():
			var arrays:Array=source.surface_get_arrays(surface)
			var vertices:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
			var indices:PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
			var visible_indices:=PackedInt32Array()
			for index in range(0,indices.size()-2,3):
				var a:=indices[index]; var b:=indices[index+1]; var c:=indices[index+2]
				if maxf(vertices[a].y,maxf(vertices[b].y,vertices[c].y))<=cutoff+0.0001:
					visible_indices.append_array(PackedInt32Array([a,b,c]))
			if visible_indices.is_empty(): continue
			var visible_arrays:=arrays.duplicate(true); visible_arrays[Mesh.ARRAY_INDEX]=visible_indices
			stage_mesh.add_surface_from_arrays(source.surface_get_primitive_type(surface),visible_arrays)
			stage_mesh.surface_set_material(stage_mesh.get_surface_count()-1,source.surface_get_material(surface))
		stages.append(stage_mesh)
	return stages


func _spawn_table_item(id: String) -> void:
	if is_instance_valid(_table_item): _table_item.queue_free()
	if is_instance_valid(_table_label): _table_label.queue_free()
	var holder := Node3D.new(); holder.name = "ForgeTableItem"; add_child(holder)
	if id == "chest":
		holder.position = Vector3(1.9, 1.02, 0.9)
		var box := MeshInstance3D.new()
		var mesh := BoxMesh.new(); mesh.size = Vector3(0.54, 0.34, 0.40)
		box.mesh = mesh; holder.add_child(box)
	elif id.begins_with("armor_"):
		holder.position = Vector3(1.9,1.14,0.9)
		_build_armor_model(holder,id)
	else:
		# Инструмент лежит плашмя на столешнице, не проваливаясь внутрь.
		holder.position = Vector3(1.9,1.15,0.9); holder.rotation = Vector3(PI * 0.5,0.35,0.0)
		var prototype:Node=get_tree().current_scene.get("preview_sword_prototype") if is_instance_valid(get_tree().current_scene) else null
		if is_instance_valid(prototype) and prototype.has_method("_build_weapon_model"):
			var actual:=prototype.call("_build_weapon_model",holder,id) as Node3D
			if is_instance_valid(actual): actual.scale=Vector3.ONE*0.48
		else:
			var metal := StandardMaterial3D.new(); metal.albedo_color = Color("cfd4da"); metal.metallic = 0.7; metal.roughness = 0.35
			var blade := MeshInstance3D.new(); var box := BoxMesh.new(); box.size = Vector3(0.07,0.58,0.11); box.material = metal
			blade.mesh = box; blade.rotation.z = -0.55; holder.add_child(blade)
			var handle := MeshInstance3D.new(); var cylinder := CylinderMesh.new(); cylinder.height = 0.24
			cylinder.top_radius = 0.035; cylinder.bottom_radius = 0.035
			var wood := StandardMaterial3D.new(); wood.albedo_color = Color("6b4426"); cylinder.material = wood
			handle.mesh = cylinder; handle.position = Vector3(0.12,-0.34,0.0); handle.rotation.z = -0.55; holder.add_child(handle)
	# Подпись висит над столом и не крутится вместе с инструментом.
	var label := Label3D.new(); label.text = "Взять E"
	label.font_size = 40; label.pixel_size = 0.005; label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.outline_size = 8; label.outline_modulate = Color(0.1,0.05,0.02,0.8)
	label.position = Vector3(1.9,1.95,0.9); label.modulate = Color("ffe6a6"); add_child(label)
	_table_item = holder; _table_label = label


## На столе лежит та же модель доспеха, что и у предмета на земле.
func _build_armor_model(holder: Node3D, id: String) -> void:
	var equipment_visual:Node=_player.get_node_or_null("CastleArmorVisual") if is_instance_valid(_player) else null
	var slot:=str({"armor_helm":"head","armor_body":"torso","armor_pants":"legs","armor_boots":"feet"}.get(id,""))
	if slot.is_empty(): return
	var temporary:=not is_instance_valid(equipment_visual)
	if temporary: equipment_visual=CastleArmorVisual.new()
	var actual:Node3D=equipment_visual.call("make_ground_preview","heavy_"+slot) as Node3D
	if is_instance_valid(actual):
		actual.scale=Vector3.ONE*1.4
		holder.add_child(actual)
	if temporary: equipment_visual.free()


func take_weapon() -> bool:
	var id := _table_weapon
	if id == "": return false
	_table_weapon = ""
	if is_instance_valid(_table_item): _table_item.queue_free(); _table_item = null
	if is_instance_valid(_table_label): _table_label.queue_free(); _table_label = null
	if id == "chest":
		_spawn_chest_near_player()
	elif str(CRAFT_RECIPES[id].get("category","weapon")) == "armor":
		if not _armor_pieces.has(id): _armor_pieces.append(id)
	elif is_instance_valid(_weapons) and _weapons.has_method("equip"):
		_weapons.call("equip",id)
	if is_instance_valid(_inventory) and _inventory.has_method("notify"):
		_inventory.call("notify","%s в инвентаре"%str(CRAFT_RECIPES[id].title),true)
	_refresh_ui()
	return true


func _spawn_chest_near_player() -> Node3D:
	var scene: Node = get_tree().current_scene
	if scene == null or not is_instance_valid(_player): return null
	var chest := Chest60Script.new() as StaticBody3D
	chest.name = "CraftedChest60"
	scene.add_child(chest)
	var forward: Vector3 = -_player.global_basis.z
	forward.y = 0.0
	if forward.length_squared() < 0.01: forward = Vector3.FORWARD
	var at: Vector3 = _player.global_position + forward.normalized() * 1.4
	var result: Dictionary = chest.call("install", at, _player,
		scene.get("preview_resource_inventory"), scene.get("preview_battlefield_props"))
	if not bool(result.get("ok", false)):
		chest.queue_free()
		return null
	return chest


func interact() -> bool:
	if _crafting_id != "": return false
	if _table_weapon != "": return take_weapon()
	return open_crafting()


func forget_armor(id: String) -> bool:
	if not _armor_pieces.has(id): return false
	_armor_pieces.erase(id)
	return true


func snapshot() -> Dictionary:
	return {"complete":_complete,"pieces":_pieces.size(),"destroyed":_destroyed,"hp":_integrity,
		"crafted":_crafted.duplicate(),"table":_table_weapon,"armor":_armor_pieces.duplicate(),
		"crafting":_crafting_id,"craft_elapsed":_craft_elapsed,
		"ui":is_instance_valid(_ui) and _ui.visible}
