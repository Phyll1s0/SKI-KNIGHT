extends Node2D

const BEAM := Color("#4d4a48")
const TIMBER := Color("#98785c")
const BRASS := Color("#d3ae75")
const CLOTH := Color("#bd715e")
var station := ""
var phase := 0.0

func _process(delta: float) -> void:
	if not get_viewport_rect().grow(240).has_point(get_global_transform_with_canvas().origin):
		return
	phase = fmod(phase+delta,TAU*4)
	queue_redraw()

func _draw() -> void:
	match station:
		"mail":
			_post(-94,114)
			_post(94,124)
			draw_polyline(PackedVector2Array([Vector2(-94,-112),Vector2(0,-86),Vector2(94,-122)]),BRASS,3,true)
			for i in 3:
				var p := Vector2(-64+i*58,-99+9*sin(PI*i/2))
				draw_set_transform(p,sin(phase+i)*0.035)
				draw_colored_polygon(PackedVector2Array([Vector2(-5,0),Vector2(6,0),Vector2(20,26),Vector2(16,51),Vector2(-19,55),Vector2(-23,34)]),[CLOTH,TIMBER,Color("#8ca69d")][i])
				draw_line(Vector2(-9,7),Vector2(9,7),BEAM,3)
				draw_polyline(PackedVector2Array([Vector2(-6,10),Vector2(-12,33),Vector2(-10,48)]),Color("#826f5e"),2,true)
				draw_rect(Rect2(0,23,11,8),Color("#d9c8aa"))
		"thaw":
			_post(4,70)
			draw_polyline(PackedVector2Array([Vector2(-88,0),Vector2(-88,-34),Vector2(4,-34),Vector2(4,-69),Vector2(91,-69)]),BRASS,8,true)
			draw_set_transform(Vector2(4,-69),phase*0.5)
			draw_circle(Vector2.ZERO,29,BEAM,false,5,true)
			for i in 6:
				draw_line(Vector2.ZERO,Vector2.RIGHT.rotated(i*TAU/6)*27,TIMBER,4,true)
		"sail":
			_post(-88,144)
			_post(96,102)
			var belly := sin(phase)*7
			var sail := PackedVector2Array([Vector2(-83,-139),Vector2(92,-98),Vector2(71+belly,-39),Vector2(2+belly,-53),Vector2(-52,-76)])
			draw_colored_polygon(sail,Color("#c2bba1"))
			draw_polyline(PackedVector2Array([sail[0],sail[3],sail[2]]),CLOTH,4,true)
		"echo":
			draw_line(Vector2(-85,-18),Vector2(82,-18),BEAM,10)
			for i in 5:
				var x := -62+i*31
				var top := -52-i*19
				draw_line(Vector2(x,-6),Vector2(x,top),[BRASS,TIMBER][i%2],13,true)
				draw_line(Vector2(x-9,top),Vector2(x+9,top),BEAM,4)
				draw_line(Vector2(x-3,top+4),Vector2(x-3,-14),Color("#d5c1a1"),2)
				draw_line(Vector2(x-7,-28),Vector2(x+7,-28),BEAM,3)
				if i == 2:
					var beat := fmod(phase,2.8)
					if beat < 1.0:
						draw_arc(Vector2(x,top-2),12+20*beat,PI*1.18,PI*1.82,18,Color(0.77,0.93,0.92,1-beat),2,true)
		"crown":
			var pivot := Vector2(0,-83)
			for x: int in [-55,5,47]:
				draw_line(Vector2(x,0),pivot,TIMBER,6,true)
			draw_set_transform(pivot,-0.38)
			draw_rect(Rect2(-48,-8,98,16),BEAM)
			draw_rect(Rect2(18,-12,46,24),BRASS)
			draw_line(Vector2(62,-13),Vector2(62,13),Color("#a6cdcf"),5,true)

func _post(x: float, height: float) -> void:
	draw_line(Vector2(x,0),Vector2(x,-height),BEAM,8,true)
	draw_line(Vector2(x-2,-height+3),Vector2(x-2,-12),TIMBER,2,true)
