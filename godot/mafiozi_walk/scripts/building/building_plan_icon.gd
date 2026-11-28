extends Control
## "План постройки": лист пергамента, приклеенный полоской скотча, с
## карандашным наброском бревенчатой кибитки.
##
## Всё рисуется процедурно в системе координат 256 x 160, поэтому эскиз
## остаётся резким и на карточке меню Q (126 x 79), и в нижней панели HUD
## (93 x 58). Толщина карандашных линий задаётся в экранных пикселях, чтобы
## мелкий вариант не превращался в серую кашу.

const DESIGN := Vector2(256.0, 160.0)
const SHEET := Rect2(22.0, 26.0, 212.0, 108.0)
const CORNER := 5.0
const PAPER_HI := Color("f3e7ca")
const PAPER_LO := Color("d9c199")
const PENCIL := Color("45413a")
const RIM := Color("7a5c3a")

var _rng := RandomNumberGenerator.new()
var _scale := 1.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)


func _draw() -> void:
	var fit := minf(size.x / DESIGN.x, size.y / DESIGN.y)
	if fit <= 0.01:
		return
	_scale = fit
	_rng.seed = 20261128
	draw_set_transform((size - DESIGN * fit) * 0.5, -0.018, Vector2(fit, fit))
	_draw_shadow()
	_draw_paper()
	_draw_vignette()
	_draw_grain()
	_draw_rim()
	_draw_crease()
	_draw_tape()
	_draw_sketch()
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


# --- бумага -------------------------------------------------------------

func _draw_shadow() -> void:
	for step in 4:
		var grow := 2.0 + step * 4.0
		var shade := Color(0.24, 0.15, 0.06, 0.20 - step * 0.045)
		var origin := SHEET.position + Vector2(2.0 + step * 1.6, 3.4 + step * 2.4)
		draw_colored_polygon(_sheet_quad(origin, SHEET.size + Vector2(grow, grow * 0.30)), shade)


func _draw_paper() -> void:
	var x0 := SHEET.position.x
	var x1 := SHEET.end.x
	var top := SHEET.position.y
	var bottom := SHEET.end.y
	var tall := SHEET.size.y
	var y := top
	while y < bottom:
		var t := clampf((y - top) / tall, 0.0, 1.0)
		var inset := CORNER * clampf(maxf((top + CORNER - y) / CORNER, (y - (bottom - CORNER)) / CORNER), 0.0, 1.0)
		var wave := sin(y * 0.19) * 0.26 + sin(y * 0.63 + 1.3) * 0.16
		var left := x0 + inset + wave
		var right := x1 - inset - wave * 0.6
		var tone := PAPER_HI.lerp(PAPER_LO, clampf(t * 1.06, 0.0, 1.0))
		draw_line(Vector2(left, y), Vector2(right, y), tone, 1.0)
		y += 0.9


func _draw_vignette() -> void:
	# Пожелтевший, чуть запылённый край: тонкие полосы вдоль рамки листа.
	var inner := SHEET.size
	for step in 10:
		var inset := 0.6 + step * 1.4
		var shade := Color(0.42, 0.29, 0.13, 0.075 * (1.0 - step / 12.0))
		draw_rect(Rect2(SHEET.position + Vector2(inset, inset), Vector2(inner.x - inset * 2.0, 1.4)), shade, true)
		draw_rect(Rect2(SHEET.position + Vector2(inset, inner.y - inset - 1.4), Vector2(inner.x - inset * 2.0, 1.4)), shade, true)
		draw_rect(Rect2(SHEET.position + Vector2(inset, inset), Vector2(1.4, inner.y - inset * 2.0)), shade, true)
		draw_rect(Rect2(SHEET.position + Vector2(inner.x - inset - 1.4, inset), Vector2(1.4, inner.y - inset * 2.0)), shade, true)


func _draw_grain() -> void:
	var x0 := SHEET.position.x + 3.0
	var x1 := SHEET.end.x - 3.0
	var y0 := SHEET.position.y + 3.0
	var y1 := SHEET.end.y - 3.0
	# Пятна от времени: мягкие разводы.
	for blot in 4:
		var centre := Vector2(_rng.randf_range(x0 + 14.0, x1 - 14.0), _rng.randf_range(y0 + 12.0, y1 - 12.0))
		var radius := _rng.randf_range(8.0, 15.0)
		for ring in 4:
			draw_circle(centre, radius * (1.0 - ring * 0.22), Color(0.50, 0.38, 0.20, 0.012 + ring * 0.008))
	# Зерно бумаги.
	for speck in 200:
		var point := Vector2(_rng.randf_range(x0, x1), _rng.randf_range(y0, y1))
		draw_circle(point, _rng.randf_range(0.3, 0.85), Color(0.42, 0.31, 0.17, _rng.randf_range(0.03, 0.09)))
	# Тёмные крапинки и волокна.
	for fleck in 24:
		var point := Vector2(_rng.randf_range(x0, x1), _rng.randf_range(y0, y1))
		draw_circle(point, _rng.randf_range(0.35, 0.7), Color(0.34, 0.24, 0.12, _rng.randf_range(0.07, 0.15)))
	for fibre in 40:
		var point := Vector2(_rng.randf_range(x0, x1), _rng.randf_range(y0, y1))
		var tail := point + Vector2(_rng.randf_range(2.0, 6.5), _rng.randf_range(-0.5, 0.5))
		draw_line(point, tail, Color(1.0, 0.96, 0.85, 0.06), 0.7)
	# След от руки, которая держала лист.
	for smudge in 2:
		var centre := Vector2(_rng.randf_range(x1 - 56.0, x1 - 14.0), _rng.randf_range(y1 - 30.0, y1 - 10.0))
		for ring in 3:
			draw_circle(centre, 8.5 - ring * 2.3, Color(0.36, 0.28, 0.18, 0.020))


func _draw_rim() -> void:
	var quad := _sheet_quad(SHEET.position, SHEET.size)
	var jittered := PackedVector2Array()
	for point: Vector2 in quad:
		jittered.append(point + Vector2(_rng.randf_range(-0.35, 0.35), _rng.randf_range(-0.35, 0.35)))
	jittered.append(quad[0])
	draw_polyline(jittered, Color(RIM, 0.40), _px(0.9), true)


func _draw_crease() -> void:
	# Вертикальный сгиб листа: мягкий блик и тень рядом.
	var x := SHEET.end.x - 30.0
	var top := SHEET.position.y + 3.0
	var bottom := SHEET.end.y - 3.0
	draw_line(Vector2(x, top), Vector2(x, bottom), Color(1.0, 0.97, 0.88, 0.08), _px(1.0))
	draw_line(Vector2(x + 1.1, top), Vector2(x + 1.1, bottom), Color(0.38, 0.29, 0.17, 0.045), _px(1.0))


func _draw_tape() -> void:
	var strip := PackedVector2Array([Vector2(38.0, 14.0), Vector2(97.0, 11.0), Vector2(99.0, 32.0), Vector2(36.0, 35.0)])
	draw_colored_polygon(strip, Color(0.98, 0.94, 0.76, 0.56))
	var outline := strip.duplicate()
	outline.append(strip[0])
	draw_polyline(outline, Color(0.55, 0.47, 0.32, 0.22), _px(0.9), true)
	draw_line(Vector2(41.0, 18.0), Vector2(94.0, 15.0), Color(1.0, 0.99, 0.90, 0.18), _px(2.2))
	draw_line(Vector2(40.0, 30.5), Vector2(95.0, 27.5), Color(0.42, 0.35, 0.23, 0.11), _px(0.9))


# --- карандашный эскиз ---------------------------------------------------

func _draw_sketch() -> void:
	var apex := Vector2(128.0, 38.0)
	var eave_l := Vector2(76.0, 80.0)
	var eave_r := Vector2(180.0, 80.0)
	var wall_l := 86.0
	var wall_r := 170.0
	var eave_y := 81.0
	var base_y := 122.0
	var floor_y := 123.0

	# Ось дома — тонкий пунктир над коньком.
	for step in 3:
		var y := 28.0 + step * 2.8
		draw_line(Vector2(apex.x, y), Vector2(apex.x, y + 1.3), Color(PENCIL, 0.15), _px(0.9))

	# Крыша: плотные скаты и толщина кровли.
	draw_colored_polygon(PackedVector2Array([apex, eave_l, eave_l + Vector2(0.0, 5.0), apex + Vector2(0.0, 5.0)]), Color(PENCIL, 0.10))
	draw_colored_polygon(PackedVector2Array([apex, eave_r, eave_r + Vector2(0.0, 5.0), apex + Vector2(0.0, 5.0)]), Color(PENCIL, 0.10))
	_pencil([apex, eave_l + Vector2(-2.0, 0.0)], 2.2, 0.64)
	_pencil([apex, eave_r + Vector2(2.0, 0.0)], 2.2, 0.64)
	_pencil([apex + Vector2(-0.6, 5.0), eave_l + Vector2(-1.0, 5.0)], 1.2, 0.36)
	_pencil([apex + Vector2(0.6, 5.0), eave_r + Vector2(1.0, 5.0)], 1.2, 0.36)
	# Немного черепицы у свесов.
	for side in 2:
		var to := eave_l if side == 0 else eave_r
		for step in 3:
			var outer := apex.lerp(to, 0.78 + step * 0.07)
			_pencil([outer, outer + Vector2(0.0, 5.0)], 0.8, 0.18, 0.2)
	# Свес кровли.
	_pencil([eave_l + Vector2(-2.0, -0.4), eave_l + Vector2(-2.0, 3.2)], 1.1, 0.40, 0.25)
	_pencil([eave_r + Vector2(2.0, -0.4), eave_r + Vector2(2.0, 3.2)], 1.1, 0.40, 0.25)

	# Фронтон: редкие доски, чтобы читалась деревянная ферма.
	for x: float in [104.0, 128.0, 152.0]:
		var top := _roof_y(x, apex, eave_l, eave_r) + 2.4
		_pencil([Vector2(x, top), Vector2(x, eave_y)], 0.8, 0.20, 0.3)

	# Бревенчатые стены: пять брёвен с тенью снизу и торцами через ряд.
	for row in 5:
		var y := 88.0 + row * 8.0
		var stub := 4.0 if row % 2 == 0 else 0.8
		if y > 95.0:
			_pencil([Vector2(wall_l - stub, y + 0.4), Vector2(116.5, y + 0.4)], 1.5, 0.58, 0.45)
			_pencil([Vector2(140.5, y + 0.2), Vector2(wall_r + stub, y + 0.2)], 1.5, 0.58, 0.45)
		else:
			_pencil([Vector2(wall_l - stub, y + 0.4), Vector2(wall_l + 42.0, y + 0.9), Vector2(wall_r + stub, y + 0.2)], 1.5, 0.58, 0.5)
		# Нижняя кромка бревна: даёт толщину, а не просто линию.
		_pencil([Vector2(wall_l, y + 2.6), Vector2(wall_r, y + 2.2)], 0.9, 0.16, 0.5)
	# Тень под свесом кровли.
	draw_rect(Rect2(wall_l, eave_y + 0.6, wall_r - wall_l, 3.0), Color(PENCIL, 0.10), true)

	# Дверной проём: тёмный, как в самой кибитке.
	var door := Rect2(118.0, 96.0, 21.0, 26.0)
	draw_rect(door, Color(PENCIL, 0.34), true)
	draw_rect(Rect2(door.position.x, door.position.y, door.size.x, 4.0), Color(PENCIL, 0.14), true)
	draw_rect(Rect2(door.position.x + 1.0, door.position.y + 4.0, 3.0, door.size.y - 5.0), Color(1.0, 0.96, 0.86, 0.07), true)
	_pencil([door.position, door.position + Vector2(door.size.x, 0.0),
		door.position + door.size, door.position + Vector2(0.0, door.size.y)], 1.5, 0.60)
	_pencil([door.position + Vector2(3.0, 3.0), door.position + Vector2(door.size.x - 3.0, 3.0)], 0.8, 0.22, 0.25)
	# Крыльцо.
	_pencil([Vector2(114.0, base_y + 2.2), Vector2(143.0, base_y + 2.2)], 1.0, 0.34, 0.3)

	# Окна: тёмное стекло и светлый переплёт.
	for window: Rect2 in [Rect2(96.0, 86.0, 15.0, 12.0), Rect2(145.0, 86.0, 15.0, 12.0)]:
		draw_rect(window, Color(PENCIL, 0.44), true)
		_pencil([window.position, window.position + Vector2(window.size.x, 0.0),
			window.position + window.size, window.position + Vector2(0.0, window.size.y)], 1.2, 0.62)
		draw_line(window.position + Vector2(window.size.x * 0.5, 0.0), window.position + Vector2(window.size.x * 0.5, window.size.y), Color(PAPER_HI, 0.62), _px(0.9))
		draw_line(window.position + Vector2(0.0, window.size.y * 0.5), window.position + Vector2(window.size.x, window.size.y * 0.5), Color(PAPER_HI, 0.62), _px(0.9))

	# Земля, пара травинок и камешки.
	_pencil([Vector2(60.0, floor_y + 0.8), Vector2(196.0, floor_y - 0.2)], 1.1, 0.30, 0.45)
	for x: float in [66.0, 190.0]:
		_pencil([Vector2(x, floor_y + 0.6), Vector2(x - 1.5, floor_y - 3.0)], 0.8, 0.22, 0.2)
		_pencil([Vector2(x, floor_y + 0.6), Vector2(x + 1.8, floor_y - 2.4)], 0.8, 0.22, 0.2)
	draw_circle(Vector2(82.0, floor_y + 2.4), 1.3, Color(PENCIL, 0.14))
	draw_circle(Vector2(184.0, floor_y + 2.0), 1.8, Color(PENCIL, 0.12))

	# Размерная линия со стрелками.
	var dim_y := 129.0
	_pencil([Vector2(wall_l, floor_y + 2.0), Vector2(wall_l, dim_y + 2.0)], 0.8, 0.24, 0.2)
	_pencil([Vector2(wall_r, floor_y + 2.0), Vector2(wall_r, dim_y + 2.0)], 0.8, 0.24, 0.2)
	_pencil([Vector2(wall_l, dim_y), Vector2(wall_r, dim_y)], 0.9, 0.32, 0.2)
	_pencil([Vector2(wall_l, dim_y), Vector2(wall_l + 5.5, dim_y - 2.4)], 0.9, 0.38, 0.1)
	_pencil([Vector2(wall_l, dim_y), Vector2(wall_l + 5.5, dim_y + 2.4)], 0.9, 0.38, 0.1)
	_pencil([Vector2(wall_r, dim_y), Vector2(wall_r - 5.5, dim_y - 2.4)], 0.9, 0.38, 0.1)
	_pencil([Vector2(wall_r, dim_y), Vector2(wall_r - 5.5, dim_y + 2.4)], 0.9, 0.38, 0.1)

	# Тень у основания дома.
	for step in 12:
		var x := 96.0 + step * 5.4
		_pencil([Vector2(x, base_y + 2.6), Vector2(x + 2.0, base_y + 5.0)], 0.8, 0.10, 0.25)


func _roof_y(x: float, apex: Vector2, eave_l: Vector2, eave_r: Vector2) -> float:
	if x < apex.x:
		return lerpf(eave_l.y, apex.y, (x - eave_l.x) / (apex.x - eave_l.x))
	return lerpf(apex.y, eave_r.y, (x - apex.x) / (eave_r.x - apex.x))


# --- вывод ---------------------------------------------------------------

func _pencil(points: Array, width_px := 1.6, alpha := 0.72, jitter := 0.55) -> void:
	if points.size() < 2:
		return
	var line := PackedVector2Array()
	for point: Vector2 in points:
		line.append(_lean(point))
	draw_polyline(line, Color(PENCIL, minf(alpha + 0.06, 0.90)), _px(width_px), true)
	if jitter <= 0.0:
		return
	var doubled := PackedVector2Array()
	for point: Vector2 in line:
		doubled.append(point + Vector2(_rng.randf_range(-jitter, jitter), _rng.randf_range(-jitter, jitter)))
	draw_polyline(doubled, Color(PENCIL, alpha * 0.40), _px(width_px * 0.7), true)


func _lean(point: Vector2) -> Vector2:
	# Лёгкий наклон вправо: линии рисует рука, а не линейка.
	return Vector2(point.x + (point.y - 82.0) * 0.014, point.y)


func _sheet_quad(origin: Vector2, extent: Vector2, cut := CORNER) -> PackedVector2Array:
	var x0 := origin.x
	var y0 := origin.y
	var x1 := origin.x + extent.x
	var y1 := origin.y + extent.y
	var bevel := minf(cut, minf(extent.x, extent.y) * 0.5)
	return PackedVector2Array([
		Vector2(x0 + bevel, y0), Vector2(x1 - bevel, y0), Vector2(x1, y0 + bevel),
		Vector2(x1, y1 - bevel), Vector2(x1 - bevel, y1), Vector2(x0 + bevel, y1),
		Vector2(x0, y1 - bevel), Vector2(x0, y0 + bevel)])


func _px(value: float) -> float:
	# Экранная толщина линии -> локальные единицы листа.
	return clampf(value / maxf(_scale, 0.05), value, value * 1.9)
