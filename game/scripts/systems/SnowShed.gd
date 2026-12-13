extends Node2D

const Art := preload("res://scripts/systems/AlpineStructures.gd")
const Section := preload("res://scripts/systems/RidgeContour.gd")
const WEST := [Vector2(1230,585),Vector2(1300,579),Vector2(1440,515),Vector2(1550,447),Vector2(1620,412)]
const EAST := [Vector2(1743,418),Vector2(1850,453),Vector2(1950,511),Vector2(2070,565),Vector2(2160,585)]
const LOW := [Vector2(1230,680),Vector2(1290,680),Vector2(1400,702),Vector2(1490,697),Vector2(1610,678),
	Vector2(1740,682),Vector2(1850,710),Vector2(1940,717),Vector2(2070,695),Vector2(2170,680),Vector2(2200,680)]

func _ready() -> void:
	_mass("WestCap",WEST)
	_mass("EastCap",EAST)
	_mass("PackedDrift",LOW)
	Art.place(self,"EaveBrace",Art.TRESTLE,Vector2(1140,690),Vector2(52,79),Color("#a1afbf"),-1)
	Art.place(self,"WestAbutment",Art.TRESTLE,Vector2(1265,694),Vector2(100,105),Color("#b6c2cb"))
	for deck in [$WestMezzanine, $EastMezzanine]:
		var width := 96.0 if deck == $EastMezzanine else 147.0
		var base := Vector2(deck.position.x + 10.0 + width * 0.5, 0)
		base.y = _height(LOW,base.x) + 8.0
		Art.place(self, str(deck.name)+"Frame", Art.TRESTLE, base,
			Vector2(width,base.y-deck.position.y),Color("#bdc4cb"))
		move_child(get_child(-1),0)

func _height(path: Array, x: float) -> float:
	return Section.height_at(PackedVector2Array(path), x)

func _mass(id: String, edge: Array) -> void:
	var face := PackedVector2Array(edge)
	for i in range(edge.size()-1,-1,-1):
		var point: Vector2 = edge[i]
		face.append(Vector2(point.x, 1160) if id == "PackedDrift" else point + Vector2.DOWN*32)
	var body := StaticBody2D.new()
	body.name = id
	var shape := CollisionPolygon2D.new()
	shape.polygon = face
	body.add_child(shape)
	add_child(body)

# The eaves are one-way underneath; the visible snowcap spans the physical joint.
func _roof_edge(west: bool) -> PackedVector2Array:
	var eave = $WestEave if west else $EastApron
	var extension := PackedVector2Array()
	for p: Vector2 in eave.profile:
		extension.append(eave.position+p)
	if west:
		extension.append_array(PackedVector2Array(WEST).slice(1))
		extension.append($VentGrate.position + $VentGrate.profile[-1])
		return extension
	return PackedVector2Array([$EastVentLip.position])+PackedVector2Array(EAST)+extension.slice(1)

func shelter_outline() -> PackedVector2Array:
	# Stop at the solid eaves; the open approaches are part of the outside road.
	var edge := PackedVector2Array()
	for point: Vector2 in WEST + EAST:
		edge.append(point + Vector2.DOWN * 19.0)
	edge.append(Vector2(EAST[-1].x, 904))
	edge.append(Vector2(WEST[0].x, 904))
	return edge

func _draw() -> void:
	var west := _roof_edge(true)
	var east := _roof_edge(false)
	# Recess the back wall slightly; only the two solid lips carry snow.
	var roof := west + PackedVector2Array([west[-1] + Vector2(9,10),east[0] - Vector2(9,0)]) + east
	var bed := PackedVector2Array(LOW)
	bed.append_array(PackedVector2Array([Vector2(2270,680),Vector2(2310,677),Vector2(2350,680)]))
	Section.draw_wall(self, roof, bed, Section.Stone.TIMBER, Color("#c6ced3"))
	for edge in [west, east]:
		_draw_eave(edge)

func _draw_eave(edge: PackedVector2Array) -> void:
	# Bend the painted rafters along the same profile as the ski surface.
	var underside := PackedVector2Array()
	for i in range(1, edge.size()):
		var a := edge[i-1]
		var b := edge[i]
		# Keep texel density constant on short lip segments.
		var x := Art.PLANK.position.x + 16.0
		var right := x + a.distance_to(b)*3.3
		var uv := PackedVector2Array([Vector2(x,757),Vector2(right,757),
			Vector2(right,808),Vector2(x,808)])
		for j in uv.size(): uv[j] /= Art.SHEET.get_size()
		draw_colored_polygon(PackedVector2Array([a,b,b+Vector2(0,28),a+Vector2(0,28)]),
			Color("#98a1ab"),uv,Art.SHEET)
		var steps := ceili((b.x-a.x)/9.0)
		for k in steps:
			var p := a.lerp(b,float(k)/steps)
			var inset := minf(p.x-edge[0].x,edge[-1].x-p.x)
			underside.append(p+Vector2.DOWN*(8+smoothstep(0,46,inset)*(12+3*sin(p.x/24)+sin(p.x/7))))
	underside.append(edge[-1]+Vector2(0,8))
	underside.reverse()
	var light := PackedColorArray()
	for p in edge: light.append(Color("#f8fcff"))
	for p in underside: light.append(Color("#85a4c2"))
	draw_polygon(edge+underside,light)
	preload("res://scripts/systems/Firn.gd").crest(self,edge,24.0,Color("#f1f7ff"))
