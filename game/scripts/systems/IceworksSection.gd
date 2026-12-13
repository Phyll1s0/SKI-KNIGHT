extends RefCounted

const WALL := preload("res://assets/generated/backgrounds/rescue_iceworks.webp")
const FLOOR := preload("res://assets/generated/terrain/cave_blue_wall_surface.png")
const FIRN := preload("res://scripts/systems/Firn.gd")

# Both rooms use the same world-space samples, including at the hoist threshold.
static func wall(c: Node2D, west: float, east: float) -> void:
	var x := west
	while x < east:
		var end := minf(east,minf(x+72.0,(floorf(x/1440)+1)*1440))
		for band in 2:
			var y := 1070 if band==0 else 1220
			var bottom := 1220 if band==0 else 1940
			var rect := PackedVector2Array([Vector2(x,y),Vector2(end,y),Vector2(end,bottom),Vector2(x,bottom)])
			var uv := PackedVector2Array()
			for pt in rect:
				uv.append(Vector2(0.01+0.98*absf(fposmod(pt.x/1440,2)-1),(pt.y-1070)/870))
			var inks := PackedColorArray()
			for pt in rect:
				var shore := smoothstep(365,665,pt.x)*(1.0-smoothstep(6350,6670,pt.x))
				var alpha := shore*smoothstep(1070,1220,pt.y)
				inks.append(Color(Color("#879fae"),alpha))
			c.draw_polygon(rect,inks,uv,WALL)
		x = end

static func floor_face(c: Node2D, bed: PackedVector2Array) -> void:
	for i in range(1,bed.size()):
		var a := bed[i-1]
		var b := bed[i]
		# Mirror only the painted interior. Hardware repeat also repeats
		# the white border along the right and top edges of this plate.
		var left := a
		while left.x < b.x:
			var fold := (floorf(left.x / 790.0) + 1.0) * 790.0
			var right := b if b.x <= fold else Vector2(fold,remap(fold,a.x,b.x,a.y,b.y))
			var quad := PackedVector2Array([left,right,Vector2(right.x,1940),Vector2(left.x,1940)])
			var uv := PackedVector2Array()
			for pt in quad:
				var u := absf(fposmod(pt.x/790.0,2.0)-1.0)
				uv.append(Vector2(0.02 + u*0.94,remap(pt.y,1200,1940,0.06,0.98)))
			c.draw_colored_polygon(quad,Color("#819eaf"),uv,FLOOR)
			left = right
	FIRN.crest(c,bed,148,Color("#accfe4"))
