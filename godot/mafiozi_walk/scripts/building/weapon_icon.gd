extends Control
## Иконки оружия для стола кузницы: рисуются кодом, без текстур.

var weapon_id := "sword"

func set_weapon(value: String) -> void:
	weapon_id = value
	queue_redraw()

func _draw() -> void:
	var s := minf(size.x,size.y)
	var origin := (size - Vector2(s,s)) * 0.5
	var metal := Color("cfd4da")
	var metal_dark := Color("8f959d")
	var wood := Color("6b4426")
	var leather := Color("4a3a2a")
	match weapon_id:
		"axe":
			_draw_handle(origin,s,Vector2(0.32,0.72),Vector2(0.32,0.08))
			var blade := PackedVector2Array([origin+Vector2(s*0.30,s*0.08),origin+Vector2(s*0.70,s*0.04),
				origin+Vector2(s*0.74,s*0.38),origin+Vector2(s*0.30,s*0.40)])
			draw_colored_polygon(blade,metal)
			draw_line(origin+Vector2(s*0.30,s*0.08),origin+Vector2(s*0.74,s*0.38),metal_dark,maxf(1.0,s*0.025))
			draw_rect(Rect2(origin+Vector2(s*0.26,s*0.06),Vector2(s*0.10,s*0.36)),metal_dark)
		"mace":
			_draw_handle(origin,s,Vector2(0.32,0.74),Vector2(0.32,0.30))
			draw_circle(origin+Vector2(s*0.32,s*0.22),s*0.17,metal)
			for index in 6:
				var angle := TAU * float(index) / 6.0
				var tip := origin+Vector2(s*0.32,s*0.22)+Vector2(cos(angle),sin(angle))*s*0.21
				draw_line(origin+Vector2(s*0.32,s*0.22)+Vector2(cos(angle),sin(angle))*s*0.12,tip,metal_dark,maxf(2.5,s*0.045))
		"sledge":
			_draw_handle(origin,s,Vector2(0.34,0.74),Vector2(0.34,0.16))
			draw_rect(Rect2(origin+Vector2(s*0.12,s*0.06),Vector2(s*0.44,s*0.22)),metal)
			draw_rect(Rect2(origin+Vector2(s*0.12,s*0.06),Vector2(s*0.44,s*0.07)),metal.lightened(0.25))
			draw_rect(Rect2(origin+Vector2(s*0.28,s*0.26),Vector2(s*0.12,s*0.10)),metal_dark)
		"spear":
			_draw_handle(origin,s,Vector2(0.34,0.86),Vector2(0.34,0.22))
			var head := PackedVector2Array([origin+Vector2(s*0.34,s*0.02),origin+Vector2(s*0.45,s*0.24),
				origin+Vector2(s*0.34,s*0.30),origin+Vector2(s*0.23,s*0.24)])
			draw_colored_polygon(head,metal)
			draw_line(origin+Vector2(s*0.34,s*0.04),origin+Vector2(s*0.34,s*0.28),metal_dark,maxf(1.0,s*0.02))
		_:
			# Меч: клинок, гарда и рукоять.
			var blade := PackedVector2Array([origin+Vector2(s*0.50,s*0.04),origin+Vector2(s*0.57,s*0.14),
				origin+Vector2(s*0.57,s*0.56),origin+Vector2(s*0.43,s*0.56),origin+Vector2(s*0.43,s*0.14)])
			draw_colored_polygon(blade,metal)
			draw_line(origin+Vector2(s*0.50,s*0.06),origin+Vector2(s*0.50,s*0.54),metal_dark,maxf(1.0,s*0.02))
			draw_rect(Rect2(origin+Vector2(s*0.32,s*0.56),Vector2(s*0.36,s*0.06)),metal_dark)
			draw_rect(Rect2(origin+Vector2(s*0.46,s*0.62),Vector2(s*0.08,s*0.20)),wood)
			draw_circle(origin+Vector2(s*0.50,s*0.86),s*0.05,leather)

func _draw_handle(origin: Vector2, s: float, from: Vector2, to: Vector2) -> void:
	var wood := Color("6b4426")
	draw_line(origin+from*s,origin+to*s,wood,maxf(3.0,s*0.075))
	draw_circle(origin+to*s,s*0.045,Color("4a3a2a"))
