extends RefCounted

const SYMBOLS := preload("res://assets/sprites/ui/trail_chart_symbols.svg")
const CELLS := {"savepoint":0,"portal":1,"supply":2,"shop":3,"repair":4,"cache":5,"shortcut":6,"equipment":7,"skill":8,"story":9,"lock":10}
const INK := Color("#b9e9df")
const FADED := Color("#879caa")
const PAPER := Color("#222930")
const CABLE := Color("#f0bf75")
const RIDER := Color("#ff9277")
const TRAIL := Color("#ff9e86ae")

static func terrain(canvas: Control, survey, offset: Vector2, scale: float, clip: Rect2, scene: String, current: String) -> void:
	for id: String in survey.runs:
		if not id.is_empty() and not GameManager.is_room_discovered(scene,id):
			continue
		var local := id == current or id.is_empty()
		for run: Array in survey.inked_runs(scene,id):
			var a: Vector2 = offset + run[0] * scale
			var b: Vector2 = offset + run[1] * scale
			var span: Vector2 = survey.clip_interval(a,b,clip)
			if span.y <= span.x:
				continue
			var l := a.lerp(b,span.x)
			var r := a.lerp(b,span.y)
			if run[2]:
				canvas.draw_dashed_line(l,r,CABLE,1.7,4.0,true)
				continue
			var depth: Vector2 = run[3]
			var dl := clampf(lerpf(depth.x,depth.y,span.x)*scale,1.0,20.0)
			var dr := clampf(lerpf(depth.x,depth.y,span.y)*scale,1.0,20.0)
			var lb := Vector2(l.x,minf(l.y+dl,clip.end.y))
			var rb := Vector2(r.x,minf(r.y+dr,clip.end.y))
			if absf(l.x-r.x)>0.2 and (lb.y-l.y + rb.y-r.y)>1.0:
				canvas.draw_colored_polygon(PackedVector2Array([l,r,rb,lb]), Color("#405d64") if local else Color("#343f49"))
				if dl+dr > 12:
					canvas.draw_line(lb,rb,Color("#719394") if local else Color("#65727b"),0.9,true)
					# Anchor the engraving to the world, so it does not shimmer as the chart pans.
					var left := l if l.x<r.x else r
					var right := r if l.x<r.x else l
					var first := ceilf((left.x-offset.x)/14.0)*14.0+offset.x
					var x := first
					while x+3.5<right.x:
						var t := inverse_lerp(l.x,r.x,x)
						var y := lerpf(l.y,r.y,t)
						if lerpf(lb.y,rb.y,t)-y>7.0:
							canvas.draw_line(Vector2(x,y+5.5),Vector2(x+3.5,y+2.5),Color("#7fa49e99"),0.9,true)
						x += 14.0
			canvas.draw_line(l,r,INK if local else FADED,2.8 if local else 1.9,true)
	for draft: PackedVector2Array in survey.drafts:
		var last := Vector2.INF
		for i in 21:
			var at := draft[0].lerp(draft[1],i/20.0)
			var p := offset + at*scale
			if not clip.grow(-5).has_point(p) or not GameManager.chart_shows(scene,survey.room_at(at),at):
				last = Vector2.INF
				continue
			if not last.is_finite() or p.distance_to(last) >= 18:
				canvas.draw_polyline(PackedVector2Array([p+Vector2(-4,3),p,p+Vector2(4,3)]),Color("#85d6e5"),1.5,true)
				last = p
	for cabin: Node2D in survey.cabins:
		if not is_instance_valid(cabin):
			continue
		var pos := offset + cabin.global_position * scale
		if clip.grow(-5).has_point(pos) and (survey.rooms.is_empty() or GameManager.chart_shows(scene,survey.room_at(cabin.global_position),cabin.global_position)):
			canvas.draw_rect(Rect2(pos-Vector2(5,2.5),Vector2(10,5)),CABLE)

static func glyph(canvas: Control, kind: String, p: Vector2) -> void:
	var cell: int = CELLS[kind]
	var pigment := INK
	if kind in ["savepoint","supply"]:
		pigment = Color("#91e4c2")
	elif kind in ["shop","cache","repair","shortcut","lock"]:
		pigment = Color("#f0bf75")
	canvas.draw_circle(p,8.8,PAPER,true,-1,true)
	canvas.draw_texture_rect_region(SYMBOLS,Rect2(p-Vector2(9,9),Vector2(18,18)),
		Rect2((cell%5)*24,floori(cell/5.0)*24,24,24),pigment)

static func rider(canvas: Control,p: Vector2,facing: float) -> void:
	canvas.draw_set_transform(p,0.0,Vector2(facing,1))
	canvas.draw_colored_polygon(PackedVector2Array([Vector2(12,0),Vector2(-9,-9),Vector2(-6,0),Vector2(-9,9)]),PAPER)
	canvas.draw_colored_polygon(PackedVector2Array([Vector2(9,0),Vector2(-7,-6.5),Vector2(-4.5,0),Vector2(-7,6.5)]),RIDER)
	canvas.draw_colored_polygon(PackedVector2Array([Vector2(9,0),Vector2(-4.5,0),Vector2(-7,6.5)]),Color("#da705d"))
	canvas.draw_set_transform(Vector2.ZERO)

static func fork(canvas: Control,p: Vector2,dir: Vector2,at_edge: bool) -> void:
	canvas.draw_set_transform(p,dir.angle())
	var ink := Color("#b3c5cc")
	canvas.draw_circle(Vector2.ZERO,7.8,PAPER,true,-1,true)
	canvas.draw_dashed_line(Vector2(-7,0),Vector2(2,0),ink,1.7,2.3,true)
	canvas.draw_polyline(PackedVector2Array([Vector2(-1,-4),Vector2(4,0),Vector2(-1,4)]),ink,1.9,true)
	if at_edge:
		canvas.draw_line(Vector2(7,-4),Vector2(7,4),ink,1.5,true)
	canvas.draw_set_transform(Vector2.ZERO)
