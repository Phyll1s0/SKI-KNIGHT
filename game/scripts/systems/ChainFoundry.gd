extends Node2D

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
	for i in 2:
		c.draw_set_transform(Vector2(3490+1590*(i+1 if i==1 else i),1070),0,Vector2(-1 if i==1 else 1,1))
		c.draw_texture_rect(WALL,Rect2(0,0,1590,860),false,Color("#a1a2ab"))
	c.draw_set_transform(Vector2.ZERO)
	for beam in [[4850,1533,1686],[5110,1450,1710],[5800,1350,1703],[6125,1387,1649],[6310,1480,1618]]:
		var a := Vector2(beam[0],beam[1])
		c.draw_line(a,Vector2(a.x+6,beam[2]),IRON,11,true)
		c.draw_line(a+Vector2(2,58),a+Vector2(66,-5),IRON,6,true)
		c.draw_line(a+Vector2(-10,9),a+Vector2(11,10),BRASS,4,true)
	for pair in [[5370,1427],[5648,1361]]:
		var head := Vector2(pair[0],pair[1]-94)
		c.draw_line(head,head+Vector2.DOWN*108,IRON,8,true)
		c.draw_circle(head,13,IRON,true,-1,true)
		c.draw_circle(head,7,BRASS,false,3,true)
	c.draw_line(Vector2(5370,1333),Vector2(5648,1267),IRON,3,true)
	# The three bars cast into the die repeat the giant's counterweight insignia.
	var origin := Vector2(6060,1364)
	c.draw_set_transform(origin)
	for foot in [-64,54]:
		c.draw_colored_polygon(PackedVector2Array([Vector2(foot,4),Vector2(foot+14,4),
			Vector2(foot+11,-110),Vector2(foot+3,-110)]),IRON)
		c.draw_line(Vector2(foot+4,-105),Vector2(foot+4,-10),BRASS,2,true)
	c.draw_rect(Rect2(-69,-117,143,15),IRON)
	c.draw_rect(Rect2(-36,-100,60,20),Color("#344953"))
	c.draw_line(Vector2(-6,-84),Vector2(-6,-54),BRASS,8,true)
	c.draw_rect(Rect2(-29,-59,48,20),IRON)
	for i in 3:
		c.draw_line(Vector2(-18+i*11,-55),Vector2(-21+i*11,-44),BRASS,3,true)
	var wheel := Vector2(61,-71)
	c.draw_circle(wheel,16,BRASS,false,3,true)
	for i in 5:
		c.draw_line(wheel,wheel+Vector2.from_angle(TAU*i/5.0)*15,BRASS,2,true)
	c.draw_set_transform(Vector2.ZERO)
	for i in 10:
		var link := Vector2(3700+i*285,1290+26*sin(i))
		for j in 4:
			c.draw_arc(link+Vector2.DOWN*j*15,9,0,TAU,18,BRASS if j==3 else IRON,3,true)
	var uv := PackedVector2Array()
	for p in shape:
		uv.append(p/Vector2(790,610))
	c.draw_colored_polygon(shape,Color("#adbfc2"),uv,STRATA)
	c.draw_colored_polygon(shape,Color(0.12,0.22,0.24,0.34))
	c.draw_polyline(PackedVector2Array(BED),RIM,3,true)
	for i in range(1,BED.size()):
		var a: Vector2 = BED[i-1]
		var b: Vector2 = BED[i]
		var chips := ceili(a.distance_to(b)/13)
		for j in chips:
			var s := a.lerp(b,float(j)/chips)
			var seed := sin(i*18.7+j*4.6)
			var end := a.lerp(b,(j+1.0)/chips)
			c.draw_colored_polygon(PackedVector2Array([s,end,end+Vector2(-1,2),s+Vector2(2,4+3*seed)]),Color("#9fbfc1"))
	c.draw_rect(Rect2(6640,1100,30,525),IRON)
