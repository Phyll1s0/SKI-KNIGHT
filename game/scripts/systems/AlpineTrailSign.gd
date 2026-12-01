extends Node2D

# Paint on a timber fingerpost: shelter, fast piste, archived mail.
var kind := 0

func _draw() -> void:
	draw_line(Vector2(0,1),Vector2(0,-55),Color("#4b3f37"),6,true)
	draw_set_transform(Vector2(0,-44))
	draw_colored_polygon(PackedVector2Array([Vector2(-18,-10),Vector2(13,-10),Vector2(22,0),Vector2(13,10),Vector2(-18,10)]),Color("#344947"))
	draw_line(Vector2(-18,-10),Vector2(13,-10),Color("#dbece5"),3,true)
	var ink := Color("#ffdb95")
	match kind:
		0:
			draw_polyline(PackedVector2Array([Vector2(-10,6),Vector2(-1,-6),Vector2(8,6),Vector2(-10,6)]),ink,2,true)
			draw_line(Vector2(-1,-2),Vector2(2,6),ink,2,true)
		1:
			for x: float in [-7.0,1.0]:
				draw_polyline(PackedVector2Array([Vector2(x,-5),Vector2(x+5,0),Vector2(x,5)]),ink,2.5,true)
		2:
			draw_rect(Rect2(-9,-5,16,11),ink,false,2,true)
			draw_polyline(PackedVector2Array([Vector2(-9,-5),Vector2(-1,1),Vector2(7,-5)]),ink,2,true)
