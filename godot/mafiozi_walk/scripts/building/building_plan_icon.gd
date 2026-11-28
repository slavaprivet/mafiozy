extends Control
## Lightweight blueprint-style hut thumbnail for the construction selector.
func _draw()->void:
	var ink:=Color("e8c879"); var shade:=Color("9a6a38")
	draw_rect(Rect2(7,12,size.x-14,size.y-19),Color("202929"),true)
	draw_polyline(PackedVector2Array([Vector2(8,39),Vector2(size.x*0.5,10),Vector2(size.x-8,39)]),ink,6.0,true)
	draw_line(Vector2(14,38),Vector2(14,size.y-8),shade,6.0,true)
	draw_line(Vector2(size.x-14,38),Vector2(size.x-14,size.y-8),shade,6.0,true)
	draw_line(Vector2(12,size.y-9),Vector2(size.x-12,size.y-9),ink,5.0,true)
	draw_rect(Rect2(size.x*0.42,size.y-35,size.x*0.18,27),Color("151b1c"),true)
	draw_rect(Rect2(25,45,17,15),Color("9fc0c5"),true)
	draw_rect(Rect2(size.x-42,45,17,15),Color("9fc0c5"),true)
