extends Node2D

# The red tail is visible against ice; the asymmetric double swing is the rescue call.
var swing := 0.0:
	set(value):
		if not is_equal_approx(swing,value):
			swing = value
			queue_redraw()
var latched := false

func _draw() -> void:
	draw_line(Vector2(-24,0),Vector2(-24,-72),Color("#53463e"),6,true)
	draw_line(Vector2(-27,-71),Vector2(10,-71),Color("#967352"),6,true)
	draw_line(Vector2(-23,-48),Vector2(-3,-69),Color("#69594c"),3,true)
	draw_set_transform(Vector2(4,-69),0.0 if latched else swing)
	draw_line(Vector2.ZERO,Vector2(0,12),Color("#ddd5b4"),2)
	var bronze := Color("#988676") if latched else Color("#ddb277")
	draw_colored_polygon(PackedVector2Array([Vector2(-5,12),Vector2(5,12),Vector2(7,21),Vector2(10,26),Vector2(-10,26),Vector2(-7,20)]),bronze)
	draw_line(Vector2(-10,26),Vector2(10,26),Color("#ffe6ae"),2,true)
	draw_circle(Vector2(1,29),3,bronze)
	draw_colored_polygon(PackedVector2Array([Vector2(-2,30),Vector2(3,30),Vector2(6,49),Vector2(1,45),Vector2(-2,50)]),Color("#c26954"))
