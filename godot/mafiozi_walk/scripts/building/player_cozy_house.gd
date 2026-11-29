extends Node3D
## Уютный дом: большая постройка с камином, факелами и лавками внутри.
## Стены и крыша строятся из дерева или камня (выбор материала в плане),
## интерьер — камин с огнём и дымом, четыре факела со светом, лавки.

const BUILD_SECONDS := 5.5
const MAX_HP := 260.0
const COST := 100
const IRON_COST := 20
const HALF_X := 4.5
const HALF_Z := 3.6
const WALL_H := 3.6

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
var _wood_material: StandardMaterial3D
var _plank_material: StandardMaterial3D
var _roof_material: StandardMaterial3D
var _stone_material: StandardMaterial3D
var _stone_alt_material: StandardMaterial3D
var _iron_material: StandardMaterial3D
var _ember_material: StandardMaterial3D
var _caulk_material: StandardMaterial3D
var _endgrain_material: StandardMaterial3D
var _endgrain_inner_material: StandardMaterial3D
var _door_material: StandardMaterial3D
var _glass_material: StandardMaterial3D
var _roof_detail_material: StandardMaterial3D
var _hearth_dark_material: StandardMaterial3D
var _leaf_material: StandardMaterial3D
var _flower_material: StandardMaterial3D
var _lantern_material: StandardMaterial3D
var _brass_material: StandardMaterial3D
var _openings: Array[Dictionary] = []
var _open := false
var _swing := 0.0
var _window_open := {-1: true, 1: true}
var _window_swing := {-1: 2.85, 1: 2.85}

static func _add_log(result: Array[Dictionary], axis: String, at: Vector3, size: Vector3) -> void:
	result.append({"kind":"log","axis":axis,"p":at,"s":size})
	if axis == "x":
		for sign: float in [-1.0,1.0]:
			result.append({"kind":"endgrain","axis":"x","p":at + Vector3(sign * size.x * 0.5,0,0),
				"s":Vector3(0.026,size.y * 0.86,size.z * 0.86),"collide":false})
			result.append({"kind":"endgrain_inner","axis":"x","p":at + Vector3(sign * (size.x * 0.5 + 0.016),0,0),
				"s":Vector3(0.008,size.y * 0.54,size.z * 0.54),"collide":false})
	elif axis == "z":
		for sign: float in [-1.0,1.0]:
			result.append({"kind":"endgrain","axis":"z","p":at + Vector3(0,0,sign * size.z * 0.5),
				"s":Vector3(size.x * 0.86,size.y * 0.86,0.026),"collide":false})
			result.append({"kind":"endgrain_inner","axis":"z","p":at + Vector3(0,0,sign * (size.z * 0.5 + 0.016)),
				"s":Vector3(size.x * 0.54,size.y * 0.54,0.008),"collide":false})


static func wood_specification() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	# Пол и потолок.
	for cx in 3:
		result.append({"kind":"plank","floor":true,"p":Vector3(-3.0 + cx * 3.0,0.06,0.0),"s":Vector3(2.96,0.12,6.9)})
	# Низкий каменный цоколь делает сруб устойчивее на грунте.
	result.append({"kind":"block_alt","p":Vector3(0,0.10,-HALF_Z),"s":Vector3(9.2,0.22,0.52),"collide":false})
	for side: float in [-1.0,1.0]:
		result.append({"kind":"block_alt","p":Vector3(side * 2.75,0.10,HALF_Z),"s":Vector3(3.65,0.22,0.52),"collide":false})
		result.append({"kind":"block_alt","p":Vector3(side * HALF_X,0.10,0),"s":Vector3(0.52,0.22,7.45),"collide":false})
	# Стены из брёвен: 7 венцов, передняя с проёмом двери.
	for course in 7:
		var y := 0.3 + course * 0.48
		# Перевязка сруба: чётные венцы выпускают концы по X, нечётные по Z.
		var crossed := course % 2 == 1
		var x_length := HALF_X * 2.0 + (0.55 if crossed else 0.0)
		var z_length := HALF_Z * 2.0 + (0.0 if crossed else 0.55)
		_add_log(result,"x",Vector3(0.0,y,-HALF_Z),Vector3(x_length,0.44,0.44))
		if y < 2.5:
			_add_log(result,"x",Vector3(-2.65,y,HALF_Z),Vector3(3.7 + (0.15 if crossed else 0.0),0.44,0.44))
			_add_log(result,"x",Vector3(2.65,y,HALF_Z),Vector3(3.7 + (0.15 if crossed else 0.0),0.44,0.44))
		else:
			_add_log(result,"x",Vector3(0.0,y,HALF_Z),Vector3(x_length,0.44,0.44))
		# Конопатка: светлая полоса по верху венца.
		result.append({"kind":"caulk","p":Vector3(0.0,y + 0.24,-HALF_Z),"s":Vector3(x_length - 0.3,0.05,0.36)})
		for side: float in [-1.0,1.0]:
			# Боковая стена: в поясе 0.8..2.3 м окно 1.4 м.
			if y > 0.8 and y < 2.3:
				_add_log(result,"z",Vector3(side * HALF_X,y,-2.3),Vector3(0.44,0.44,2.6 + (0.2 if not crossed else 0.0)))
				_add_log(result,"z",Vector3(side * HALF_X,y,2.3),Vector3(0.44,0.44,2.6 + (0.2 if not crossed else 0.0)))
			else:
				_add_log(result,"z",Vector3(side * HALF_X,y,0.0),Vector3(0.44,0.44,z_length))
			result.append({"kind":"caulk","p":Vector3(side * HALF_X,y + 0.24,0.0),"s":Vector3(0.36,0.05,z_length - 0.3)})
	# Две полноценные створки: сплошное полотно, узкие доски, раскосы и железо.
	for side: float in [-1.0,1.0]:
		result.append({"kind":"door","door_leaf":side,"p":Vector3(side * 0.43,1.18,HALF_Z + 0.07),"s":Vector3(0.82,2.24,0.13)})
		for index in 4:
			result.append({"kind":"door","door_leaf":side,"collide":false,
				"p":Vector3(side * (0.13 + float(index) * 0.20),1.18,HALF_Z + 0.15),"s":Vector3(0.185,2.16,0.035)})
		for y: float in [0.46,1.88]:
			result.append({"kind":"iron","door_leaf":side,"collide":false,
				"p":Vector3(side * 0.43,y,HALF_Z + 0.195),"s":Vector3(0.75,0.075,0.045)})
			result.append({"kind":"iron","door_leaf":side,"collide":false,
				"p":Vector3(side * 0.81,y,HALF_Z + 0.22),"s":Vector3(0.09,0.16,0.07)})
		result.append({"kind":"trim","door_leaf":side,"collide":false,
			"p":Vector3(side * 0.43,1.18,HALF_Z + 0.19),"r":Vector3(0,0,side * 0.7),"s":Vector3(0.88,0.08,0.045)})
		result.append({"kind":"iron","door_leaf":side,"collide":false,
			"p":Vector3(side * 0.12,1.15,HALF_Z + 0.24),"s":Vector3(0.07,0.34,0.07)})
		result.append({"kind":"iron","door_leaf":side,"collide":false,
			"p":Vector3(side * 0.12,1.15,HALF_Z + 0.29),"s":Vector3(0.16,0.055,0.09)})
		result.append({"kind":"door_ring","door_leaf":side,"collide":false,
			"p":Vector3(side * 0.12,1.13,HALF_Z + 0.34),"r":Vector3(PI * 0.5,0,0),"s":Vector3.ONE})
	# Косяки, притолока, порог и невысокая ступень без преграды для входа.
	for side: float in [-1.0,1.0]:
		result.append({"kind":"trim","p":Vector3(side * 0.91,1.25,HALF_Z + 0.25),"s":Vector3(0.16,2.48,0.18),"collide":false})
	result.append({"kind":"trim","p":Vector3(0,2.49,HALF_Z + 0.25),"s":Vector3(2.0,0.18,0.2),"collide":false})
	result.append({"kind":"trim","p":Vector3(0,0.09,HALF_Z + 0.43),"s":Vector3(2.0,0.16,0.62),"collide":false})
	# Крыльцо: широкая ступень, две стойки, укосины и небольшой навес.
	result.append({"kind":"plank","p":Vector3(0,0.13,HALF_Z + 0.75),"s":Vector3(3.2,0.18,1.36)})
	result.append({"kind":"block_alt","p":Vector3(0,0.07,HALF_Z + 1.52),"s":Vector3(3.35,0.13,0.42)})
	for side: float in [-1.0,1.0]:
		result.append({"kind":"trim","p":Vector3(side * 1.42,1.58,HALF_Z + 1.24),"s":Vector3(0.20,3.00,0.20)})
		result.append({"kind":"trim","p":Vector3(side * 1.18,2.76,HALF_Z + 1.24),
			"r":Vector3(0,0,side * 0.55),"s":Vector3(0.14,0.68,0.16),"collide":false})
		result.append({"kind":"iron","p":Vector3(side * 1.18,2.75,HALF_Z + 0.36),
			"s":Vector3(0.10,0.12,0.57),"collide":false})
		result.append({"kind":"lantern","p":Vector3(side * 1.18,2.50,HALF_Z + 0.58),
			"s":Vector3(0.20,0.30,0.20),"collide":false})
		for y: float in [2.30,2.69]:
			result.append({"kind":"iron","p":Vector3(side * 1.18,y,HALF_Z + 0.58),
				"s":Vector3(0.24,0.055,0.24),"collide":false})
	result.append({"kind":"roof","porch":true,"p":Vector3(0,3.13,HALF_Z + 0.66),
		"r":Vector3(0.13,0,0),"s":Vector3(3.50,0.16,1.62)})
	for row in 3:
		for column in 5:
			result.append({"kind":"roof_shingle","porch":true,"p":Vector3(-1.38 + float(column) * 0.69,
				3.28 - float(row) * 0.055,HALF_Z + 0.10 + float(row) * 0.53),
				"r":Vector3(0.13,0,0),"s":Vector3(0.66,0.045,0.53),"collide":false})
	# Две пары ставен. Открытые створки лежат снаружи вдоль стены, оставляя
	# проём свободным для стрел; закрытые перекрывают его и физически.
	for side: float in [-1.0,1.0]:
		for z: float in [-0.78,0.78]:
			result.append({"kind":"trim","p":Vector3(side * (HALF_X + 0.12),1.56,z),"s":Vector3(0.14,1.46,0.12),"collide":false})
		for y: float in [0.83,2.29]:
			result.append({"kind":"trim","p":Vector3(side * (HALF_X + 0.12),y,0),"s":Vector3(0.14,0.13,1.68),"collide":false})
		for leaf: float in [-1.0,1.0]:
			result.append({"kind":"shutter","window_side":int(side),"window_leaf":leaf,
				"p":Vector3(side * (HALF_X + 0.16),1.56,leaf * 0.39),"s":Vector3(0.10,1.33,0.82)})
			for y: float in [1.08,2.04]:
				result.append({"kind":"iron","window_side":int(side),"window_leaf":leaf,
					"p":Vector3(side * (HALF_X + 0.23),y,leaf * 0.39),"s":Vector3(0.055,0.065,0.62),"collide":false})
		# Подоконный ящик с низкими округлыми кустиками и цветами.
		result.append({"kind":"trim","p":Vector3(side * (HALF_X + 0.35),0.73,0),
			"s":Vector3(0.52,0.24,1.95),"collide":false})
		result.append({"kind":"hearth_dark","p":Vector3(side * (HALF_X + 0.35),0.88,0),
			"s":Vector3(0.42,0.045,1.78),"collide":false})
		for plant in 5:
			var plant_z := -0.67 + float(plant) * 0.34
			result.append({"kind":"leaf","p":Vector3(side * (HALF_X + 0.35),1.00,plant_z),
				"s":Vector3(0.32,0.29,0.33),"collide":false})
			if plant % 2 == 0:
				result.append({"kind":"flower","p":Vector3(side * (HALF_X + 0.36),1.18,plant_z),
					"s":Vector3(0.13,0.12,0.13),"collide":false})
	# Угловые столбы.
	for sx: float in [-1.0,1.0]:
		for sz: float in [-1.0,1.0]:
			result.append({"kind":"log","axis":"y","p":Vector3(sx * HALF_X,1.9,sz * HALF_Z),"s":Vector3(0.42,WALL_H + 0.2,0.42)})
	# Крыша двумя скатами.
	for side: float in [-1.0,1.0]:
		result.append({"kind":"roof","p":Vector3(side * 2.4,4.45,0.0),"r":Vector3(0.0,0.0,-side * 0.32),"s":Vector3(5.4,0.24,7.6)})
		for row in 9:
			var x := side * (0.4 + float(row) * 0.53)
			var roof_y := 5.42 - (0.4 + float(row) * 0.53) * 0.33
			for column in 8:
				var z := -3.28 + float(column) * 0.94 + (0.2 if row % 2 == 1 else 0.0)
				result.append({"kind":"roof_shingle","p":Vector3(x,roof_y,z),"r":Vector3(0,0,-side * 0.32),
					"s":Vector3(0.57,0.055,0.90),"collide":false})
		result.append({"kind":"roof_trim","p":Vector3(side * 4.82,3.69,0),"s":Vector3(0.22,0.18,8.0),"collide":false})
	result.append({"kind":"roof_trim","p":Vector3(0.0,5.25,0.0),"s":Vector3(0.42,0.24,8.0),"collide":false})
	# Закрытые торцы под скатами: короткие доски повторяют треугольный силуэт.
	for end_z: float in [-HALF_Z,HALF_Z]:
		for row in 4:
			result.append({"kind":"trim","p":Vector3(0,3.63 + float(row) * 0.34,end_z),
				"s":Vector3(7.9 - float(row) * 1.85,0.32,0.16),"collide":false})
	# Труба.
	for index in 4:
		result.append({"kind":"block","p":Vector3(-2.6,3.9 + index * 0.5,-2.4),"s":Vector3(0.7,0.48,0.7)})
	result.append({"kind":"block_alt","p":Vector3(-2.6,5.86,-2.4),"s":Vector3(0.94,0.18,0.94),"collide":false})
	result.append({"kind":"hearth_dark","p":Vector3(-2.6,5.97,-2.4),"s":Vector3(0.52,0.05,0.52),"collide":false})
	# Интерьер: камин, лавки, факелы.
	# Каменный портал: основание, столбы, перекладина, полка и устье.
	result.append({"kind":"block","p":Vector3(-3.3,0.2,-HALF_Z + 0.45),"s":Vector3(2.3,0.4,0.72)})
	for stove_side: float in [-1.0,1.0]:
		result.append({"kind":"block","p":Vector3(-3.3 + stove_side * 0.8,1.05,-HALF_Z + 0.45),"s":Vector3(0.55,1.7,0.72)})
	result.append({"kind":"block","p":Vector3(-3.3,2.05,-HALF_Z + 0.45),"s":Vector3(2.3,0.35,0.76)})
	result.append({"kind":"block","p":Vector3(-3.3,2.32,-HALF_Z + 0.55),"s":Vector3(2.6,0.14,0.92)})
	result.append({"kind":"hearth_dark","p":Vector3(-3.3,1.12,-HALF_Z + 0.67),"s":Vector3(1.34,1.48,0.08),"collide":false})
	for index in 3:
		result.append({"kind":"ember","p":Vector3(-3.76 + float(index) * 0.46,0.53,-HALF_Z + 0.77),
			"s":Vector3(0.32,0.10,0.14),"collide":false})
	# Лавки вдоль стены: центральный проход от крыльца до стола свободен.
	for index in 3:
		var bench_z := -1.55 + float(index) * 1.5
		result.append({"kind":"plank","p":Vector3(-3.1,0.55,bench_z),"s":Vector3(1.1,0.12,0.62)})
		for side: float in [-1.0,1.0]:
			result.append({"kind":"trim","p":Vector3(-3.1 + side * 0.38,0.30,bench_z),
				"s":Vector3(0.12,0.44,0.38),"collide":false})
	# Небольшой обеденный стол и открытые потолочные балки.
	result.append({"kind":"plank","p":Vector3(1.45,0.92,-0.45),"s":Vector3(2.25,0.14,1.35)})
	for sx: float in [-1.0,1.0]:
		for sz: float in [-1.0,1.0]:
			result.append({"kind":"trim","p":Vector3(1.45 + sx * 0.88,0.46,-0.45 + sz * 0.44),
				"s":Vector3(0.13,0.83,0.13),"collide":false})
	for z: float in [-2.1,0.0,2.1]:
		result.append({"kind":"trim","p":Vector3(0,3.48,z),"s":Vector3(8.5,0.20,0.22),"collide":false})
	for index in 4:
		var x := -2.0 + index * 1.4
		# Факелы на задней стене, а не в воздухе.
		result.append({"kind":"iron","p":Vector3(x,2.35,-HALF_Z + 0.22),"s":Vector3(0.08,0.34,0.08)})
		result.append({"kind":"ember","p":Vector3(x,2.55,-HALF_Z + 0.22),"s":Vector3(0.16,0.24,0.16)})
	return result


## Каменная версия: та же планировка, но стены и крыша из кладки.
static func stone_specification() -> Array[Dictionary]:
	var result: Array[Dictionary] = wood_specification()
	# Убираем брёвна и деревянную крышу, оставляя интерьер.
	var keep: Array[Dictionary] = []
	for piece: Dictionary in result:
		var kind := str(piece.get("kind",""))
		if kind in ["log","endgrain","endgrain_inner"]: continue
		if kind == "roof":
			if bool(piece.get("porch",false)):
				var stone_canopy:Dictionary = piece.duplicate()
				stone_canopy.kind = "stone_roof"
				keep.append(stone_canopy)
			continue
		if kind in ["roof_shingle","roof_trim"]:
			var stone_detail:Dictionary = piece.duplicate()
			stone_detail.kind = "stone_roof"
			keep.append(stone_detail)
			continue
		keep.append(piece)
	# Стены: 4 ряда крупных блоков и угловые камни.
	for course in 4:
		var y := 0.55 + course * 0.86
		var wide := course % 2 == 1
		var kind := "block_alt" if wide else "block"
		if wide:
			for index in 4:
				keep.append({"kind":kind,"p":Vector3(-2.22 + index * 1.48,y,-HALF_Z),"s":Vector3(1.44,0.8,0.4)})
		else:
			for index in 5:
				keep.append({"kind":kind,"p":Vector3(-2.56 + index * 1.28,y,-HALF_Z),"s":Vector3(1.26,0.8,0.4)})
		if course < 3:
			for side: float in [-1.0,1.0]:
				keep.append({"kind":kind,"p":Vector3(side * 2.68,y,HALF_Z),"s":Vector3(3.55,0.8,0.4)})
		else:
			keep.append({"kind":kind,"p":Vector3(0,y,HALF_Z),"s":Vector3(9.1,0.8,0.4)})
		for side: float in [-1.0,1.0]:
			if course in [1,2]:
				for z: float in [-2.28,2.28]:
					keep.append({"kind":kind,"p":Vector3(side * HALF_X,y,z),"s":Vector3(0.4,0.8,2.62)})
			else:
				for index in 5:
					keep.append({"kind":kind,"p":Vector3(side * HALF_X,y,-2.6 + index * 1.3),"s":Vector3(0.4,0.8,1.26)})
	for sx: float in [-1.0,1.0]:
		for sz: float in [-1.0,1.0]:
			keep.append({"kind":"block","p":Vector3(sx * HALF_X,1.95,sz * HALF_Z),"s":Vector3(0.46,3.9,0.46)})
	# Каменная крыша.
	for side: float in [-1.0,1.0]:
		keep.append({"kind":"stone_roof","p":Vector3(side * 2.4,4.45,0.0),"r":Vector3(0.0,0.0,-side * 0.32),"s":Vector3(5.4,0.26,7.6)})
	keep.append({"kind":"stone_roof","p":Vector3(0.0,5.05,0.0),"s":Vector3(0.4,0.22,7.6)})
	return keep


static func ghost_specification() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for piece in wood_specification():
		result.append({"p":piece.p,"s":piece.s,"r":piece.get("r",Vector3.ZERO)})
	return result


static func footprint() -> Vector3:
	return Vector3(HALF_X * 2.0 + 1.1,6.4,HALF_Z * 2.0 + 3.6)


static func target_transform(piece: Dictionary) -> Transform3D:
	if str(piece.get("kind","")) in ["log","endgrain","endgrain_inner"]:
		var axis := str(piece.get("axis","y"))
		var size: Vector3 = piece.s
		var length := size.x if axis == "x" else size.z if axis == "z" else size.y
		var diameter := size.y if axis == "x" else size.x
		var rotation := Basis(Vector3.FORWARD,-PI * 0.5) if axis == "x" else \
			Basis(Vector3.RIGHT,PI * 0.5) if axis == "z" else Basis.IDENTITY
		return Transform3D(Basis.from_euler(piece.get("r",Vector3.ZERO)) * rotation.scaled_local(Vector3(diameter,length,diameter)),piece.p)
	return Transform3D(Basis.from_euler(piece.get("r",Vector3.ZERO)).scaled_local(piece.s),piece.p)


func install(at: Transform3D) -> Dictionary:
	global_transform = at
	_wood_material = _material(Color("8a5732"),0.9)
	_plank_material = _material(Color("9a6034"),0.85)
	_roof_material = _material(Color("6b4a32"),0.9)
	_stone_material = _material(Color("8d8d86"),0.96)
	_stone_alt_material = _material(Color("7f7f79"),0.96)
	_iron_material = _material(Color("5a5f66"),0.55,0.35)
	_ember_material = _material(Color("d2691e"),0.7,0.0,Color("ff9a3c"),1.6)
	_caulk_material = _material(Color("b9a887"),0.98)
	_endgrain_material = _material(Color("90643c"),0.96)
	_endgrain_inner_material = _material(Color("6a482f"),0.96)
	_door_material = _material(Color("70452b"),0.86)
	_glass_material = _material(Color("71989a",0.72),0.16,0.08)
	_glass_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_glass_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_roof_detail_material = _material(Color("5a3c2c"),0.94)
	_hearth_dark_material = _material(Color("231b17"),0.99)
	_leaf_material = _material(Color("667a4d"),0.97)
	_flower_material = _material(Color("b36a55"),0.84)
	_lantern_material = _material(Color("efbd73"),0.42,0.0,Color("ffb65c"),1.4)
	_brass_material = _material(Color("ad8854"),0.45,0.55)
	for kind: String in ["log","endgrain","endgrain_inner","plank","roof","roof_shingle","roof_trim","block","block_alt","stone_roof","iron","ember","hearth_dark","door","door_ring","shutter","window","glass","trim","leaf","flower","lantern"]:
		_create_multimesh(kind,_mesh_for(kind))
	_body = StaticBody3D.new(); _body.collision_layer = 1; _body.collision_mask = 1
	_body.set_meta("construction_hut",true); _body.set_meta("construction_hut_owner",self); add_child(_body)
	add_to_group("player_wood_hut_destructible")
	add_to_group("player_cozy_house")
	add_to_group("player_build_snap")
	add_to_group("player_build_upgradable")
	set_meta("snap_width",HALF_X * 2.0)
	_rebuild(wood_specification())
	_spawn_atmosphere()
	set_physics_process(true)
	return {"ok":true,"pieces":_pieces.size(),"build_seconds":BUILD_SECONDS}


func _rebuild(specs: Array) -> void:
	for child: Node in get_children():
		if child is MultiMeshInstance3D: child.queue_free()
	for shape in _shapes:
		if is_instance_valid(shape): shape.queue_free()
	_shapes.clear(); _piece_slots.clear(); _hp.clear(); _multimeshes.clear(); _openings.clear()
	_pieces.clear()
	for piece: Dictionary in specs:
		# Конопатка оказалась похожа на доски — убираем её совсем.
		if str(piece.get("kind","")) == "caulk": continue
		_pieces.append(piece)
	_hp.resize(_pieces.size())
	var counts := {}
	for i in _pieces.size():
		var piece := _pieces[i]; var kind := str(piece.get("kind","log")); var slot := int(counts.get(kind,0)); counts[kind] = slot + 1
		if not _multimeshes.has(kind): _create_multimesh(kind,_mesh_for(kind))
		_piece_slots.append({"kind":kind,"slot":slot}); _hp[i] = 40.0
		if not bool(piece.get("floor",false)) and bool(piece.get("collide",true)):
			var shape := CollisionShape3D.new(); var box := BoxShape3D.new(); box.size = piece.s
			shape.shape = box; shape.transform = Transform3D(Basis.from_euler(piece.get("r",Vector3.ZERO)),piece.p)
			shape.disabled = true; _body.add_child(shape); _shapes.append(shape)
		else:
			_shapes.append(null)
	for kind: String in _multimeshes: (_multimeshes[kind] as MultiMesh).instance_count = int(counts.get(kind,0))
	for i in _pieces.size():
		var piece := _pieces[i]
		if piece.has("door_leaf") or piece.has("window_leaf"):
			_openings.append({"index":i,"base":target_transform(piece),"side":float(piece.get("door_leaf",0.0)),
				"window_side":int(piece.get("window_side",0)),"window_leaf":float(piece.get("window_leaf",0.0))})
		var mapping: Dictionary = _piece_slots[i]
		var tone := 0.90 + float((i * 37 + 13) % 9) * 0.019 if str(mapping.kind) in ["log","roof_shingle","door","shutter"] else 1.0
		(_multimeshes[str(mapping.kind)] as MultiMesh).set_instance_color(int(mapping.slot),Color(tone,tone * 0.98,tone * 0.94,1.0))
		_set_piece_transform(i,_start_transform(i,_pieces[i]))


func _material(color: Color, roughness: float, metallic: float = 0.0, emission: Color = Color.BLACK, energy: float = 0.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new(); material.albedo_color = color; material.roughness = roughness; material.metallic = metallic
	if energy > 0.0: material.emission_enabled = true; material.emission = emission; material.emission_energy_multiplier = energy
	return material


func _mesh_for(kind: String) -> Mesh:
	if kind in ["log","endgrain","endgrain_inner"]:
		var log := CylinderMesh.new(); log.height = 1.0; log.top_radius = 0.5; log.bottom_radius = 0.5
		log.radial_segments = 10
		log.material = _endgrain_inner_material if kind == "endgrain_inner" else _endgrain_material if kind == "endgrain" else _wood_material
		return log
	if kind == "plank":
		var plank := BoxMesh.new(); plank.size = Vector3.ONE; plank.material = _plank_material; return plank
	if kind == "roof":
		var roof := BoxMesh.new(); roof.size = Vector3.ONE; roof.material = _roof_material; return roof
	if kind == "roof_shingle" or kind == "roof_trim":
		var roof_detail := BoxMesh.new(); roof_detail.size = Vector3.ONE; roof_detail.material = _roof_detail_material; return roof_detail
	if kind == "stone_roof" or kind == "block_alt":
		var stone_roof := BoxMesh.new(); stone_roof.size = Vector3.ONE; stone_roof.material = _stone_alt_material; return stone_roof
	if kind == "iron":
		var iron := BoxMesh.new(); iron.size = Vector3.ONE; iron.material = _iron_material; return iron
	if kind == "caulk":
		var caulk := BoxMesh.new(); caulk.size = Vector3.ONE; caulk.material = _caulk_material; return caulk
	if kind in ["door","shutter"]:
		var furniture := BoxMesh.new(); furniture.size = Vector3.ONE; furniture.material = _door_material; return furniture
	if kind == "window" or kind == "glass":
		var pane := BoxMesh.new(); pane.size = Vector3.ONE; pane.material = _glass_material; return pane
	if kind == "trim":
		var trim := BoxMesh.new(); trim.size = Vector3.ONE; trim.material = _plank_material; return trim
	if kind == "ember":
		var ember := BoxMesh.new(); ember.size = Vector3.ONE; ember.material = _ember_material; return ember
	if kind == "hearth_dark":
		var mouth := BoxMesh.new(); mouth.size = Vector3.ONE; mouth.material = _hearth_dark_material; return mouth
	if kind == "door_ring":
		var ring := TorusMesh.new(); ring.inner_radius = 0.075; ring.outer_radius = 0.12
		ring.rings = 8; ring.ring_segments = 8; ring.material = _brass_material; return ring
	if kind in ["leaf","flower"]:
		var crown := SphereMesh.new(); crown.radius = 0.5; crown.height = 1.0
		crown.radial_segments = 7; crown.rings = 4
		crown.material = _leaf_material if kind == "leaf" else _flower_material; return crown
	if kind == "lantern":
		var glow := BoxMesh.new(); glow.size = Vector3.ONE; glow.material = _lantern_material; return glow
	var block := BoxMesh.new(); block.size = Vector3.ONE; block.material = _stone_material; return block


func _create_multimesh(kind: String, mesh: Mesh) -> void:
	var multimesh := MultiMesh.new(); multimesh.transform_format = MultiMesh.TRANSFORM_3D; multimesh.mesh = mesh
	multimesh.use_colors = true
	var visual := MultiMeshInstance3D.new(); visual.name = kind.capitalize() + "Batch"; visual.multimesh = multimesh
	_multimeshes[kind] = multimesh; add_child(visual)


func _start_transform(index: int, piece: Dictionary) -> Transform3D:
	var target := target_transform(piece)
	target.origin += Vector3(0.0,-WALL_H - 1.6 - float(index % 5) * 0.35,0.0)
	return target


func _set_piece_transform(index: int, value: Transform3D) -> void:
	var mapping: Dictionary = _piece_slots[index]
	(_multimeshes[str(mapping.kind)] as MultiMesh).set_instance_transform(int(mapping.slot),value)
	if _complete and (_pieces[index].has("door_leaf") or _pieces[index].has("window_leaf")) and is_instance_valid(_shapes[index]):
		_shapes[index].transform = Transform3D(value.basis.orthonormalized(),value.origin)


func _physics_process(delta: float) -> void:
	if _complete: return
	_build_clock = minf(BUILD_SECONDS,_build_clock + delta)
	for i in _pieces.size():
		var delay := float(i) / maxf(1.0,float(_pieces.size())) * 2.2
		var t := clampf((_build_clock - delay) / 1.6,0.0,1.0); t = t * t * (3.0 - 2.0 * t)
		_set_piece_transform(i,_start_transform(i,_pieces[i]).interpolate_with(target_transform(_pieces[i]),t))
	if _build_clock >= BUILD_SECONDS:
		_complete = true
		for i in _pieces.size(): _set_piece_transform(i,target_transform(_pieces[i]))
		_apply_openings()
		for shape in _shapes:
			if is_instance_valid(shape): shape.set_deferred("disabled",false)
		set_physics_process(false)


## Камин, факелы и дым из трубы.
func _spawn_atmosphere() -> void:
	var fire := GPUParticles3D.new(); fire.name = "HearthFire"
	fire.position = Vector3(-3.3,1.0,-HALF_Z + 0.62); fire.amount = 22; fire.lifetime = 0.9; fire.emitting = true
	var fire_process := ParticleProcessMaterial.new()
	fire_process.direction = Vector3(0,1,0); fire_process.spread = 12.0
	fire_process.initial_velocity_min = 0.35; fire_process.initial_velocity_max = 0.95
	fire_process.gravity = Vector3(0,0.55,0)
	var fire_quad := QuadMesh.new(); fire_quad.size = Vector2(0.4,0.55)
	var fire_material := StandardMaterial3D.new(); fire_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fire_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; fire_material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	fire_material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED; fire_material.albedo_color = Color(1.0,0.55,0.15,0.85)
	fire_quad.material = fire_material
	fire.process_material = fire_process; fire.draw_pass_1 = fire_quad; add_child(fire)
	var hearth_light := OmniLight3D.new(); hearth_light.name = "HearthLight"
	hearth_light.position = Vector3(-3.1,1.5,-HALF_Z + 1.2); hearth_light.light_color = Color(1.0,0.62,0.28)
	hearth_light.light_energy = 2.1; hearth_light.omni_range = 8.0; hearth_light.shadow_enabled = false; add_child(hearth_light)
	for index in 4:
		var x := -2.0 + index * 1.4
		var torch_light := OmniLight3D.new(); torch_light.name = "TorchLight%d" % index
		torch_light.position = Vector3(x,2.7,-HALF_Z + 0.6); torch_light.light_color = Color(1.0,0.7,0.35)
		torch_light.light_energy = 1.1; torch_light.omni_range = 4.5; torch_light.shadow_enabled = false
		add_child(torch_light)
	for side: float in [-1.0,1.0]:
		var entry_light := OmniLight3D.new(); entry_light.name = "EntryLantern%s" % ["Left" if side < 0.0 else "Right"]
		entry_light.position = Vector3(side * 1.18,2.50,HALF_Z + 0.65)
		entry_light.light_color = Color(1.0,0.71,0.39); entry_light.light_energy = 0.65
		entry_light.omni_range = 3.6; entry_light.shadow_enabled = false; add_child(entry_light)
	var smoke := GPUParticles3D.new(); smoke.name = "HearthSmoke"
	smoke.position = Vector3(-2.6,6.08,-2.4); smoke.amount = 16; smoke.lifetime = 3.0; smoke.emitting = true
	var smoke_process := ParticleProcessMaterial.new()
	smoke_process.direction = Vector3(0.3,1,0); smoke_process.spread = 24.0
	smoke_process.initial_velocity_min = 0.35; smoke_process.initial_velocity_max = 0.85
	smoke_process.gravity = Vector3(0.4,0.25,0); smoke_process.scale_min = 0.9; smoke_process.scale_max = 2.2
	var smoke_quad := QuadMesh.new(); smoke_quad.size = Vector2(0.9,0.9)
	var smoke_material := StandardMaterial3D.new(); smoke_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smoke_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; smoke_material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	smoke_material.albedo_color = Color(0.52,0.52,0.54,0.42)
	smoke_quad.material = smoke_material
	smoke.process_material = smoke_process; smoke.draw_pass_1 = smoke_quad; add_child(smoke)


func upgrade_cost() -> int: return COST
func is_upgraded() -> bool: return _upgraded


func upgrade_to(tier: String) -> bool:
	if _upgraded or _destroyed or tier != "stone": return false
	_upgraded = true
	_rebuild(stone_specification())
	_integrity = MAX_HP
	_build_clock = 0.0; _complete = false
	for shape in _shapes:
		if is_instance_valid(shape): shape.set_deferred("disabled",true)
	set_physics_process(true)
	return true


func apply_melee_hit(_collider: Node, _point: Vector3, _speed: float, _impulse: Vector3, _weapon_id: String = "sword") -> Dictionary:
	if not _complete or _destroyed: return {"ok":false,"reason":"building"}
	if _upgraded: return {"ok":false,"reason":"stone"}
	var damage := 2.0
	_integrity = maxf(0.0,_integrity - damage)
	if _integrity <= 0.0: _collapse(_point)
	return {"ok":true,"damage":damage,"hp":_integrity,"destroyed":_destroyed}


func apply_explosion(event: Dictionary) -> Dictionary:
	if not _complete or _destroyed: return {"ok":false,"reason":"building","detached":0}
	var point: Vector3 = event.get("position",global_position)
	var power := maxf(0.0,float(event.get("power",0.0)))
	if power < 12.0 and not _upgraded and _integrity > power * 4.0:
		_integrity = maxf(0.0,_integrity - power * 4.0)
		return {"ok":true,"detached":0,"hp":_integrity}
	_collapse(point)
	return {"ok":true,"detached":_pieces.size(),"queued":0,"event_id":str(event.get("event_id",""))}


func _collapse(point: Vector3) -> void:
	if _destroyed: return
	_destroyed = true
	for i in _pieces.size():
		_hp[i] = 0.0
		if is_instance_valid(_shapes[i]): _shapes[i].set_deferred("disabled",true)
		_set_piece_transform(i,Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 0.001),Vector3(0,-1000,0)))
		var piece := _pieces[i]
		if not bool(piece.get("collide",true)) or bool(piece.get("floor",false)): continue
		var debris := RigidBody3D.new(); debris.mass = 4.0; debris.collision_layer = 1; debris.collision_mask = 1
		var box := BoxShape3D.new(); box.size = piece.s
		var collision := CollisionShape3D.new(); collision.shape = box; debris.add_child(collision)
		var mesh_instance := MeshInstance3D.new(); mesh_instance.mesh = _mesh_for(str(piece.get("kind","log")))
		mesh_instance.transform = Transform3D(target_transform(piece).basis,Vector3.ZERO); debris.add_child(mesh_instance)
		get_parent().add_child(debris); debris.global_transform = Transform3D(Basis.IDENTITY,to_global(piece.p))
		var away := debris.global_position - point
		if away.length_squared() < 0.01: away = Vector3.UP
		debris.apply_central_impulse(away.normalized() * 3.0 + Vector3.UP * 2.2)
		get_tree().create_timer(10.0).timeout.connect(debris.queue_free)
	set_physics_process(false)


func action() -> Dictionary:
	if not _complete or _destroyed: return {}
	return {"owner":"cozy_house","key":"E","label":"Закрыть" if _open else "Открыть","world":to_global(Vector3(0.0,1.7,HALF_Z + 0.4))}

func action_for(world_position: Vector3) -> Dictionary:
	if not _complete or _destroyed: return {}
	var local := to_local(world_position)
	var door_point := Vector3(0,1.25,HALF_Z + 0.35)
	var best := local.distance_to(door_point)
	var part := "door"
	var anchor := door_point
	for side: int in [-1,1]:
		var window_point := Vector3(side * (HALF_X + 0.3),1.56,0)
		var distance := local.distance_to(window_point)
		if distance < best:
			best = distance; part = "window_%s" % side; anchor = window_point
	if best > 2.35: return {}
	var opened := _open if part == "door" else bool(_window_open[int(part.trim_prefix("window_"))])
	var label := ("Закрыть дверь" if opened else "Открыть дверь") if part == "door" else ("Закрыть ставни" if opened else "Открыть ставни")
	return {"owner":"cozy_house","house":self,"part":part,"key":"E","label":label,"world":to_global(anchor)}

func toggle_action(part: String) -> bool:
	if not _complete or _destroyed: return false
	if part == "door": return toggle()
	if part not in ["window_-1","window_1"]: return false
	var side := int(part.trim_prefix("window_"))
	_window_open[side] = not bool(_window_open[side])
	set_process(true)
	return true


func toggle() -> bool:
	if not _complete or _destroyed: return false
	_open = not _open
	set_process(true)
	return true


func _process(delta: float) -> void:
	var glow := get_node_or_null("HearthLight") as OmniLight3D
	if is_instance_valid(glow):
		glow.light_energy = 1.9 + sin(Time.get_ticks_msec() * 0.007) * 0.3 + sin(Time.get_ticks_msec() * 0.019) * 0.14
	if _openings.is_empty(): return
	var target := 1.45 if _open else 0.0
	var moved := not is_equal_approx(_swing,target)
	_swing = move_toward(_swing,target,delta * 2.4)
	for side: int in [-1,1]:
		var window_target := 2.85 if bool(_window_open[side]) else 0.0
		if not is_equal_approx(float(_window_swing[side]),window_target): moved = true
		_window_swing[side] = move_toward(float(_window_swing[side]),window_target,delta * 3.8)
	if not moved:
		if is_instance_valid(glow): return
		set_process(false); return
	_apply_openings()


func _apply_openings() -> void:
	for entry: Dictionary in _openings:
		var index := int(entry["index"]); var base: Transform3D = entry["base"]; var side := float(entry["side"])
		var window_side := int(entry["window_side"])
		var window_leaf := float(entry["window_leaf"])
		var pivot := Vector3(0.84 * side,0.0,HALF_Z + 0.07)
		var rotation := Basis(Vector3.UP,-_swing * side)
		if window_side != 0:
			pivot = Vector3(float(window_side) * (HALF_X + 0.16),0.0,window_leaf * 0.78)
			rotation = Basis(Vector3.UP,-float(window_side) * window_leaf * float(_window_swing[window_side]))
		var transform := base
		transform.origin = pivot + rotation * (transform.origin - pivot)
		transform.basis = rotation * transform.basis
		_set_piece_transform(index,transform)


func snapshot() -> Dictionary:
	return {"complete":_complete,"pieces":_pieces.size(),"hp":_integrity,"destroyed":_destroyed,
		"upgraded":_upgraded,"draw_batches":_multimeshes.size()}
