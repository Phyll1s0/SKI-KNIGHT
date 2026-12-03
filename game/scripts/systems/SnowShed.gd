extends Node2D

const TIMBER := Color("#684f44")
const Section := preload("res://scripts/systems/RidgeContour.gd")
const WEST := [Vector2(1230,585),Vector2(1300,579),Vector2(1440,515),Vector2(1550,447),Vector2(1620,412)]
const EAST := [Vector2(1743,412),Vector2(1850,453),Vector2(1950,511),Vector2(2070,565),Vector2(2160,585)]
const LOW := [Vector2(1230,680),Vector2(1290,680),Vector2(1400,702),Vector2(1490,697),Vector2(1610,678),
	Vector2(1740,682),Vector2(1850,710),Vector2(1940,717),Vector2(2070,695),Vector2(2170,680),Vector2(2200,680)]

func _ready() -> void:
	_mass("WestCap",WEST,32,Color("#889ea6"))
	_mass("EastCap",EAST,32,Color("#91a8af"))
	_mass("PackedDrift",LOW,190,Color("#68848a"))

func _mass(id: String, edge: Array, thickness: float, tint: Color) -> void:
	var face := PackedVector2Array(edge)
	for i in range(edge.size()-1,-1,-1):
		var point: Vector2 = edge[i]
		face.append(Vector2(point.x, 1160) if id == "PackedDrift" else point + Vector2.DOWN*thickness)
	var body := StaticBody2D.new()
	body.name = id
	var shape := CollisionPolygon2D.new()
	shape.polygon = face
	body.add_child(shape)
	var skin := Polygon2D.new()
	skin.name = "Visual"
	if id == "PackedDrift":
		skin.polygon = face
	else:
		var outer := _roof_edge(id == "WestCap")
		var front := outer.duplicate()
		for i in range(outer.size()-1,-1,-1):
			front.append(outer[i]+Vector2.DOWN*thickness)
		skin.polygon = front
	skin.color = tint
	body.add_child(skin)
	add_child(body)

# The eaves are one-way underneath; the visible snowcap spans the physical joint.
func _roof_edge(west: bool) -> PackedVector2Array:
	var eave = $WestEave if west else $EastApron
	var extension := PackedVector2Array()
	for p: Vector2 in eave.profile:
		extension.append(eave.position+p)
	if west:
		extension.append_array(PackedVector2Array(WEST).slice(1))
		return extension
	return PackedVector2Array(EAST)+extension.slice(1)

func _draw() -> void:
	var roof := _roof_edge(true)
	roof.append_array(PackedVector2Array([Vector2(1647,433),Vector2(1677,475),Vector2(1713,437)]))
	roof.append_array(_roof_edge(false))
	var bed := PackedVector2Array(LOW)
	bed.append_array(PackedVector2Array([Vector2(2270,680),Vector2(2310,677),Vector2(2350,680)]))
	Section.draw_wall(self, roof, bed, Section.Stone.TIMBER, Color("#c6ced3"))
	for support: Vector2 in [Vector2(1540,609),Vector2(1670,609),Vector2(1682,522),Vector2(1800,522)]:
		var foot := Vector2(support.x,_height(LOW,support.x))
		draw_line(support,foot,TIMBER,6,true)
		var dx := 27 if support.x < 1600 or support.x == 1682 else -27
		draw_line(support+Vector2(dx,0),support+Vector2(0,28),TIMBER,4,true)
	for x: float in [1290,2085]:
		var hook := Vector2(x,_height(WEST if x<1680 else EAST,x)+31)
		draw_line(hook,hook+Vector2(0,10),TIMBER,3,true)
		draw_rect(Rect2(hook+Vector2(-7,9),Vector2(14,14)),Color("#edbc70"))
		draw_line(hook+Vector2(-9,24),hook+Vector2(9,24),TIMBER,3,true)
	# The warning fence breaks at the skylight, above the two reachable service balconies.
	for x: int in [1388,1445,1502,1840,1897,1954]:
		var edge := WEST if x<1680 else EAST
		var post := Vector2(x,_height(edge,x))
		draw_line(post,post+Vector2(-4,-32),TIMBER,4,true)
		if x not in [1502,1954]:
			draw_line(post+Vector2(-3,-24),Vector2(x+54,_height(edge,x+57)-24),TIMBER,3,true)

func _height(path: Array,x: float) -> float:
	for i in range(1,path.size()):
		if x<=path[i].x:
			return remap(x,path[i-1].x,path[i].x,path[i-1].y,path[i].y)
	return path[-1].y
