extends Node2D

const Art := preload("res://scripts/systems/AlpineStructures.gd")

const WALL := preload("res://assets/generated/backgrounds/rescue_iceworks.webp")
const STRATA := preload("res://assets/generated/terrain/cave_blue_wall_surface.png")
const RIM := Color("#a1c9c6")
const IRON := Color("#46585b")
const BRASS := Color("#c29570")
const BED := [Vector2(3490,1520),Vector2(3750,1520),Vector2(4020,1578),Vector2(4250,1590),Vector2(4490,1646),
	Vector2(4770,1680),Vector2(4980,1694),Vector2(5270,1731),Vector2(5520,1740),Vector2(5800,1703),
	Vector2(6030,1665),Vector2(6280,1620),Vector2(6480,1610),Vector2(6670,1620)]

func _ready() -> void:
	var shape := PackedVector2Array(BED)
	shape.append_array(PackedVector2Array([Vector2(6670,1940),Vector2(3490,1940)]))
	_solid("CastFloor",shape)
	_solid("EndWall",PackedVector2Array([Vector2(6640,1090),Vector2(6670,1090),Vector2(6670,1710),Vector2(6640,1710)]))
	var backdrop := Node2D.new()
	backdrop.texture_repeat = CanvasItem.TEXTURE_REPEAT_MIRROR
	backdrop.z_index = -5
	backdrop.draw.connect(_paint.bind(backdrop,shape))
	add_child(backdrop)

func _solid(id: String, shape: PackedVector2Array) -> void:
	var hull := StaticBody2D.new()
	hull.name = id
	var col := CollisionPolygon2D.new()
	col.polygon = shape
	hull.add_child(col)
	add_child(hull)

func _paint(c: Node2D, shape: PackedVector2Array) -> void:
	# Fade the vault into the upper cavern instead of a hard rectangular cut.
	for i in 2:
		for band in 2:
			var y := 1070 if band==0 else 1250
			var lower := 1250 if band==0 else 1930
			var x := 3490+1590*i
			var face := PackedVector2Array([Vector2(x,y),Vector2(x+1590,y),Vector2(x+1590,lower),Vector2(x,lower)])
			var uv := PackedVector2Array()
			for p in face: uv.append(Vector2(absf(p.x-5080)/1590.0,(p.y-1070)/860.0))
			var ink := Color("#839eaf")
			var top := Color(ink,float(band))
			c.draw_polygon(face,PackedColorArray([top,top,ink,ink]),uv,WALL)
	for beam in [[4850,1533,1686],[5110,1450,1710],[5800,1350,1703],[6125,1387,1649],[6310,1480,1618]]:
		var a := Vector2(beam[0],beam[1])
		c.draw_line(a,Vector2(a.x+6,beam[2]),IRON,11,true)
		c.draw_line(a+Vector2(2,58),a+Vector2(66,-5),IRON,6,true)
		c.draw_line(a+Vector2(-10,9),a+Vector2(11,10),BRASS,4,true)
	Art.stamp(c,Art.PRESS,Vector2(6060,1370),Vector2(154,151),Color("#b7cfdb"))
	for i in 10:
		var link := Vector2(3700+i*285,1290+26*sin(i))
		for j in 4:
			c.draw_arc(link+Vector2.DOWN*j*15,9,0,TAU,18,BRASS if j==3 else IRON,3,true)
	var uv := PackedVector2Array()
	for p in shape:
		uv.append(p/Vector2(790,610))
	c.draw_colored_polygon(shape,Color("#adbfc2"),uv,STRATA)
	c.draw_colored_polygon(shape,Color(0.12,0.22,0.24,0.34))
	preload("res://scripts/systems/Firn.gd").crest(c,PackedVector2Array(BED),148,Color("#9fcbe2"))
	c.draw_rect(Rect2(6640,1100,30,525),IRON)
