extends Control
## Lightweight code-drawn inventory art. New resource kinds can reuse this control
## without adding texture memory or import-time files.

var icon_kind := "wood"

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	queue_redraw()

func set_kind(value: String) -> void:
	icon_kind = value
	queue_redraw()

func _draw() -> void:
	if icon_kind == "wood":
		_draw_wood()
		return
	if icon_kind == "stone":
		_draw_stone()
		return
	if icon_kind == "iron":
		_draw_iron()
		return
	if icon_kind == "meat":
		_draw_meat()
		return
	if icon_kind == "pelt":
		_draw_pelt()
		return
	if icon_kind == "coin":
		var center := size * 0.5
		var radius := minf(size.x, size.y) * 0.29
		draw_circle(center + Vector2(3, 4), radius, Color("806133"))
		draw_circle(center, radius, Color("be8734"))
		draw_circle(center - Vector2(2, 3), radius * 0.82, Color("f4cf73"))
		draw_arc(center - Vector2(2, 3), radius * 0.62, 0, TAU, 32, Color("9d692b"), 2.0)
		draw_string(ThemeDB.fallback_font, center + Vector2(-9, 8), "₡",
			HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color("765020"))
		return
	var center := size * 0.5
	draw_circle(center, minf(size.x,size.y)*0.25,Color("77817e"))
	draw_string(ThemeDB.fallback_font,center-Vector2(5,-5),"?",HORIZONTAL_ALIGNMENT_LEFT,-1,22,Color.WHITE)

## Железо: три слитка со светлой гранью и бликом.
func _draw_iron() -> void:
	var scale := minf(size.x/128.0,size.y/96.0)
	var origin := Vector2((size.x-128.0*scale)*0.5,(size.y-96.0*scale)*0.5)
	for entry: Array in [[Vector2(20,52),Vector2(58,26),Color("5a5f66")],
			[Vector2(56,58),Vector2(50,24),Color("4c5158")],
			[Vector2(38,24),Vector2(52,26),Color("6b7178")]]:
		var at: Vector2 = origin+(entry[0] as Vector2)*scale
		var extent: Vector2 = (entry[1] as Vector2)*scale
		var fill: Color = entry[2]
		draw_rect(Rect2(at,extent),fill)
		draw_rect(Rect2(at,Vector2(extent.x,extent.y*0.30)),fill.lightened(0.28))
		draw_rect(Rect2(at,extent),fill.darkened(0.42),false,maxf(1.0,2.0*scale))
		draw_line(at+Vector2(extent.x*0.16,extent.y*0.16),at+Vector2(extent.x*0.42,extent.y*0.16),fill.lightened(0.55),maxf(1.0,2.0*scale))
		# Фаска по низу и заклёпка: слиток читается как металл.
		draw_line(at+Vector2(extent.x*0.08,extent.y*0.88),at+Vector2(extent.x*0.92,extent.y*0.88),fill.darkened(0.55),maxf(1.0,1.5*scale))
		draw_circle(at+Vector2(extent.x*0.82,extent.y*0.48),maxf(1.0,1.6*scale),fill.lightened(0.65))

## Мясо: тёмно-красный кусок с косточкой и светлым срезом.
func _draw_meat() -> void:
	var scale := minf(size.x/128.0,size.y/96.0)
	var origin := Vector2((size.x-128.0*scale)*0.5,(size.y-96.0*scale)*0.5)
	var flesh := PackedVector2Array([origin+Vector2(26,44)*scale,origin+Vector2(70,22)*scale,
		origin+Vector2(104,46)*scale,origin+Vector2(98,74)*scale,origin+Vector2(52,80)*scale])
	draw_colored_polygon(flesh,Color("8d2f27"))
	var inset := PackedVector2Array([origin+Vector2(34,48)*scale,origin+Vector2(70,32)*scale,
		origin+Vector2(94,50)*scale,origin+Vector2(88,68)*scale,origin+Vector2(54,72)*scale])
	draw_colored_polygon(inset,Color("b34a38"))
	draw_polyline(flesh+PackedVector2Array([flesh[0]]),Color("4c1712"),maxf(1.0,2.0*scale))
	# Кость и жир по краю.
	draw_line(origin+Vector2(96,30)*scale,origin+Vector2(112,18)*scale,Color("e6dcc4"),maxf(2.0,6.0*scale))
	draw_circle(origin+Vector2(113,17)*scale,maxf(2.0,4.0*scale),Color("f2ead9"))

## Шкура: растянутый меховой лоскут с лапами и светлой изнанкой.
func _draw_pelt() -> void:
	var scale := minf(size.x/128.0,size.y/96.0)
	var origin := Vector2((size.x-128.0*scale)*0.5,(size.y-96.0*scale)*0.5)
	var hide := PackedVector2Array([origin+Vector2(30,26)*scale,origin+Vector2(64,16)*scale,
		origin+Vector2(98,28)*scale,origin+Vector2(112,52)*scale,origin+Vector2(96,76)*scale,
		origin+Vector2(64,84)*scale,origin+Vector2(32,72)*scale,origin+Vector2(18,48)*scale])
	draw_colored_polygon(hide,Color("6b5238"))
	var inner := PackedVector2Array([origin+Vector2(40,34)*scale,origin+Vector2(64,26)*scale,
		origin+Vector2(90,36)*scale,origin+Vector2(98,54)*scale,origin+Vector2(86,68)*scale,
		origin+Vector2(62,74)*scale,origin+Vector2(40,64)*scale,origin+Vector2(30,50)*scale])
	draw_colored_polygon(inner,Color("8a6c4a"))
	draw_polyline(hide+PackedVector2Array([hide[0]]),Color("3d2c1b"),maxf(1.0,2.0*scale))
	# Шерстинки.
	for index in 7:
		var at := origin+Vector2(44+index*7,38+((index*5)%28))*scale
		draw_line(at,at+Vector2(0,7)*scale,Color("4a3724"),maxf(1.0,1.2*scale))

func _draw_stone() -> void:
	var scale := minf(size.x/128.0,size.y/96.0)
	var origin := Vector2((size.x-128.0*scale)*0.5,(size.y-96.0*scale)*0.5)
	for entry: Array in [[Vector2(16,54),Vector2(52,30),Color("8d8d86")],
			[Vector2(60,58),Vector2(48,26),Color("7b7b74")],
			[Vector2(40,26),Vector2(44,24),Color("9a9a92")]]:
		var at: Vector2 = origin+(entry[0] as Vector2)*scale
		var extent: Vector2 = (entry[1] as Vector2)*scale
		var fill: Color = entry[2]
		draw_rect(Rect2(at,extent),fill)
		draw_rect(Rect2(at,Vector2(extent.x,extent.y*0.34)),fill.lightened(0.16))
		draw_rect(Rect2(at,extent),fill.darkened(0.28),false,maxf(1.0,2.0*scale))
		draw_line(at+Vector2(extent.x*0.34,extent.y*0.34),at+Vector2(extent.x*0.34,extent.y),fill.darkened(0.18),maxf(1.0,1.5*scale))
		# Трещина и скол: камень читается как обломок породы.
		draw_line(at+Vector2(extent.x*0.58,extent.y*0.36),at+Vector2(extent.x*0.50,extent.y*0.80),fill.darkened(0.38),maxf(1.0,1.2*scale))
		draw_colored_polygon(PackedVector2Array([at+Vector2(extent.x*0.82,extent.y*0.34),
			at+Vector2(extent.x,extent.y*0.34),at+Vector2(extent.x*0.94,extent.y*0.46)]),fill.lightened(0.22))

func _draw_wood() -> void:
	var scale := minf(size.x/128.0,size.y/96.0)
	var origin := Vector2((size.x-128.0*scale)*0.5,(size.y-96.0*scale)*0.5)
	for entry: Array in [[Vector2(22,53),-0.20,Color("754526")],
			[Vector2(48,31),0.13,Color("996036")],[Vector2(57,61),-0.05,Color("87502c")]]:
		_draw_log(origin+(entry[0] as Vector2)*scale,float(entry[1]),entry[2] as Color,scale)

func _draw_log(at: Vector2,angle: float,bark: Color,scale: float) -> void:
	var length := 64.0*scale
	var radius := 13.0*scale
	var axis := Vector2(cos(angle),sin(angle))
	var side := Vector2(-axis.y,axis.x)
	var start := at
	var finish := at+axis*length
	var polygon := PackedVector2Array([start-side*radius,start+side*radius,
		finish+side*radius,finish-side*radius])
	draw_colored_polygon(polygon,bark)
	draw_line(start-side*radius*0.72,finish-side*radius*0.72,bark.lightened(0.18),2.0*scale,true)
	draw_line(start+side*radius*0.35,finish+side*radius*0.35,bark.darkened(0.20),2.0*scale,true)
	draw_circle(finish,radius,Color("c58a51"))
	draw_circle(finish,radius*0.72,Color("ddb173"))
	draw_arc(finish,radius*0.43,0.0,TAU,18,Color("9c6339"),1.4*scale,true)
	draw_arc(finish,radius*0.24,0.0,TAU,14,Color("a86c3c"),1.2*scale,true)
	draw_circle(finish,radius*0.10,Color("82502e"))
	# Светлая полоса по верху ствола: объём без текстур.
	draw_line(start-side*radius*0.55+side*radius*0.10,finish-side*radius*0.55+side*radius*0.10,
		bark.lightened(0.34),1.4*scale,true)
