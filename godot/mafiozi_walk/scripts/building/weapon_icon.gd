extends Control
## Иконки оружия для стола кузницы: рисуются кодом, без текстур.

var weapon_id := "sword"

const METAL_LIGHT := Color("e2e7ec")
const METAL := Color("b6bec7")
const METAL_DARK := Color("767e88")
const OUTLINE := Color("2f343a")
const WOOD := Color("7a4a26")
const WOOD_DARK := Color("53321a")
const LEATHER := Color("3f2f22")
const GOLD := Color("d9a441")


func set_weapon(value: String) -> void:
	weapon_id = value
	queue_redraw()


func _p(x: float, y: float) -> Vector2:
	var s := minf(size.x,size.y)
	return Vector2((size.x - s) * 0.5 + x * s,(size.y - s) * 0.5 + y * s)


func _poly(points: Array, fill: Color) -> void:
	var scaled := PackedVector2Array()
	for point: Vector2 in points: scaled.append(_p(point.x,point.y))
	draw_colored_polygon(scaled,fill)
	var loop := scaled.duplicate(); loop.append(scaled[0])
	draw_polyline(loop,OUTLINE,maxf(1.0,minf(size.x,size.y) * 0.022),true)


func _bar(from: Vector2, to: Vector2, color: Color, width: float, outline: bool = true) -> void:
	var s := minf(size.x,size.y)
	if outline: draw_line(_p(from.x,from.y),_p(to.x,to.y),OUTLINE,width * s + 2.0,true)
	draw_line(_p(from.x,from.y),_p(to.x,to.y),color,width * s,true)


func _draw() -> void:
	match weapon_id:
		"axe": _draw_axe()
		"mace": _draw_mace()
		"sledge": _draw_sledge()
		"spear": _draw_spear()
		"armor_body": _draw_armor_body()
		"armor_helm": _draw_armor_helm()
		"armor_pants": _draw_armor_pants()
		"armor_boots": _draw_armor_boots()
		_: _draw_sword()


## Тяжёлый нагрудник: кираса с наплечниками и заклёпками.
func _draw_armor_body() -> void:
	_poly([Vector2(0.22,0.20),Vector2(0.40,0.12),Vector2(0.60,0.12),Vector2(0.78,0.20),
		Vector2(0.72,0.62),Vector2(0.60,0.86),Vector2(0.40,0.86),Vector2(0.28,0.62)],METAL)
	_poly([Vector2(0.40,0.12),Vector2(0.60,0.12),Vector2(0.62,0.30),Vector2(0.38,0.30)],METAL_LIGHT)
	for side: float in [0.28,0.72]:
		draw_circle(_p(side,0.22),minf(size.x,size.y) * 0.045,METAL_DARK)
	_bar(Vector2(0.50,0.32),Vector2(0.50,0.80),METAL_DARK,0.014,false)
	_poly([Vector2(0.14,0.24),Vector2(0.26,0.20),Vector2(0.28,0.46),Vector2(0.16,0.50)],METAL_DARK)
	_poly([Vector2(0.74,0.20),Vector2(0.86,0.24),Vector2(0.84,0.50),Vector2(0.72,0.46)],METAL_DARK)


## Тяжёлый шлем: купол, наносник и прорезь.
func _draw_armor_helm() -> void:
	_poly([Vector2(0.26,0.62),Vector2(0.30,0.26),Vector2(0.50,0.12),Vector2(0.70,0.26),Vector2(0.74,0.62)],METAL)
	_poly([Vector2(0.50,0.12),Vector2(0.70,0.26),Vector2(0.70,0.34),Vector2(0.50,0.22)],METAL_LIGHT)
	_poly([Vector2(0.24,0.62),Vector2(0.76,0.62),Vector2(0.74,0.70),Vector2(0.26,0.70)],METAL_DARK)
	draw_rect(Rect2(_p(0.30,0.42),Vector2(minf(size.x,size.y) * 0.16,minf(size.x,size.y) * 0.07)),OUTLINE)
	draw_rect(Rect2(_p(0.54,0.42),Vector2(minf(size.x,size.y) * 0.16,minf(size.x,size.y) * 0.07)),OUTLINE)
	_bar(Vector2(0.50,0.24),Vector2(0.50,0.62),METAL_LIGHT,0.014,false)


## Тяжёлые поножи (штаны): пояс и две штанины.
func _draw_armor_pants() -> void:
	_poly([Vector2(0.28,0.16),Vector2(0.72,0.16),Vector2(0.70,0.34),Vector2(0.30,0.34)],METAL_DARK)
	_poly([Vector2(0.30,0.34),Vector2(0.48,0.34),Vector2(0.46,0.86),Vector2(0.32,0.86)],METAL)
	_poly([Vector2(0.52,0.34),Vector2(0.70,0.34),Vector2(0.68,0.86),Vector2(0.54,0.86)],METAL)
	_bar(Vector2(0.32,0.40),Vector2(0.32,0.82),METAL_LIGHT,0.012,false)
	_bar(Vector2(0.54,0.40),Vector2(0.54,0.82),METAL_LIGHT,0.012,false)


## Тяжёлые наголенники (ноги): два сапога с пластинами.
func _draw_armor_boots() -> void:
	for side: float in [0.0,0.5]:
		var x := 0.24 + side
		_poly([Vector2(x,0.30),Vector2(x + 0.22,0.30),Vector2(x + 0.22,0.70),Vector2(x,0.70)],METAL)
		_poly([Vector2(x,0.66),Vector2(x + 0.34,0.66),Vector2(x + 0.34,0.82),Vector2(x,0.82)],METAL_DARK)
		_bar(Vector2(x + 0.11,0.34),Vector2(x + 0.11,0.66),METAL_LIGHT,0.012,false)


func _draw_sword() -> void:
	_poly([Vector2(0.50,0.03),Vector2(0.57,0.16),Vector2(0.57,0.57),Vector2(0.43,0.57),Vector2(0.43,0.16)],METAL)
	_poly([Vector2(0.50,0.03),Vector2(0.57,0.16),Vector2(0.57,0.57),Vector2(0.50,0.57)],METAL_LIGHT)
	_bar(Vector2(0.50,0.14),Vector2(0.50,0.55),METAL_DARK,0.016,false)
	# Гарда с ромбом и обмотка рукояти.
	_poly([Vector2(0.30,0.57),Vector2(0.70,0.57),Vector2(0.68,0.64),Vector2(0.32,0.64)],GOLD)
	_poly([Vector2(0.455,0.64),Vector2(0.545,0.64),Vector2(0.545,0.85),Vector2(0.455,0.85)],LEATHER)
	for index in 3:
		_bar(Vector2(0.455,0.68 + float(index) * 0.05),Vector2(0.545,0.66 + float(index) * 0.05),GOLD,0.012,false)
	draw_circle(_p(0.50,0.88),minf(size.x,size.y) * 0.055,GOLD)
	draw_arc(_p(0.50,0.88),minf(size.x,size.y) * 0.055,0.0,TAU,18,OUTLINE,maxf(1.0,minf(size.x,size.y) * 0.02),true)


func _draw_mace() -> void:
	_bar(Vector2(0.50,0.90),Vector2(0.50,0.34),WOOD,0.055)
	_bar(Vector2(0.50,0.86),Vector2(0.50,0.72),LEATHER,0.062)
	draw_circle(_p(0.50,0.22),minf(size.x,size.y) * 0.145,METAL)
	for index in 6:
		var angle := TAU * float(index) / 6.0 - PI * 0.5
		var tip := Vector2(0.50 + cos(angle) * 0.235,0.22 + sin(angle) * 0.235)
		_poly([Vector2(0.50 + cos(angle - 0.16) * 0.12,0.22 + sin(angle - 0.16) * 0.12),
			Vector2(0.50 + cos(angle + 0.16) * 0.12,0.22 + sin(angle + 0.16) * 0.12),tip],METAL_DARK)
	draw_circle(_p(0.46,0.17),minf(size.x,size.y) * 0.045,METAL_LIGHT)
	draw_arc(_p(0.50,0.22),minf(size.x,size.y) * 0.145,0.0,TAU,22,OUTLINE,maxf(1.0,minf(size.x,size.y) * 0.022),true)


func _draw_axe() -> void:
	_bar(Vector2(0.32,0.94),Vector2(0.52,0.10),WOOD,0.055)
	_bar(Vector2(0.36,0.86),Vector2(0.40,0.70),LEATHER,0.062)
	# Широкое бородатое лезвие с заточкой и заклёпками.
	_poly([Vector2(0.50,0.06),Vector2(0.80,0.10),Vector2(0.90,0.26),Vector2(0.86,0.46),
		Vector2(0.66,0.56),Vector2(0.50,0.40)],METAL)
	_poly([Vector2(0.80,0.10),Vector2(0.90,0.26),Vector2(0.86,0.46),Vector2(0.80,0.44),Vector2(0.82,0.24)],METAL_LIGHT)
	_bar(Vector2(0.84,0.13),Vector2(0.88,0.28),METAL_DARK,0.012,false)
	draw_circle(_p(0.56,0.22),minf(size.x,size.y) * 0.022,METAL_DARK)
	draw_circle(_p(0.57,0.34),minf(size.x,size.y) * 0.022,METAL_DARK)


func _draw_sledge() -> void:
	_bar(Vector2(0.50,0.94),Vector2(0.50,0.22),WOOD,0.06)
	_bar(Vector2(0.50,0.88),Vector2(0.50,0.74),LEATHER,0.068)
	_poly([Vector2(0.16,0.06),Vector2(0.84,0.06),Vector2(0.84,0.30),Vector2(0.16,0.30)],METAL)
	_poly([Vector2(0.16,0.06),Vector2(0.84,0.06),Vector2(0.84,0.13),Vector2(0.16,0.13)],METAL_LIGHT)
	_poly([Vector2(0.16,0.25),Vector2(0.84,0.25),Vector2(0.84,0.30),Vector2(0.16,0.30)],METAL_DARK)
	_poly([Vector2(0.455,0.30),Vector2(0.545,0.30),Vector2(0.52,0.38),Vector2(0.48,0.38)],METAL_DARK)


func _draw_spear() -> void:
	_bar(Vector2(0.50,0.94),Vector2(0.50,0.26),WOOD,0.045)
	_bar(Vector2(0.50,0.88),Vector2(0.50,0.74),LEATHER,0.052)
	# Листовидное жало с центральным ребром и втулкой.
	_poly([Vector2(0.50,0.02),Vector2(0.62,0.12),Vector2(0.60,0.26),Vector2(0.50,0.32),
		Vector2(0.40,0.26),Vector2(0.38,0.12)],METAL)
	_poly([Vector2(0.50,0.02),Vector2(0.56,0.12),Vector2(0.50,0.30)],METAL_LIGHT)
	_bar(Vector2(0.50,0.05),Vector2(0.50,0.29),METAL_DARK,0.012,false)
	_poly([Vector2(0.44,0.30),Vector2(0.56,0.30),Vector2(0.54,0.36),Vector2(0.46,0.36)],GOLD)
