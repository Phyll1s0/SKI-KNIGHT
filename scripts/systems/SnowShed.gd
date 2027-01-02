extends Node2D

const Art := preload("res://scripts/systems/AlpineStructures.gd")
const Section := preload("res://scripts/systems/RidgeContour.gd")
const WALL := preload("res://assets/generated/foregrounds/snow_gallery.webp")
const Lantern := preload("res://scripts/systems/PassLantern.gd")
const PRINT := Rect2(1148, 386, 1064, 351)
const WEST := [Vector2(1230,585),Vector2(1300,579),Vector2(1440,515),Vector2(1550,447),Vector2(1620,412)]
const EAST := [Vector2(1743,418),Vector2(1850,453),Vector2(1950,511),Vector2(2070,565),Vector2(2160,585)]
const LOW := [Vector2(1230,680),Vector2(1290,680),Vector2(1400,702),Vector2(1490,697),Vector2(1610,678),
	Vector2(1740,682),Vector2(1850,710),Vector2(1940,717),Vector2(2070,695),Vector2(2170,680),Vector2(2200,680)]

func _ready() -> void:
	_cap("WestCap", WEST)
	_cap("EastCap", EAST)
	_drift()
	_brace("EaveBrace", $WestEave, 1140, 57)
	_brace("WestAbutment", $WestEave, 1218, 64)
	_brace("WestMezzanineFrame", $WestMezzanine, 1598, 139)
	_brace("EastMezzanineFrame", $EastMezzanine, 1708, 91)
	_brace("ApronBrace", $EastMezzanine, 1822, 69)
	_brace("EastAbutment", $EastApron, 2162, 88)
	_brace("RunoutBrace", $EastApron, 2255, 51)
	for u in [0.22, 0.782]:
		var wick := PRINT.position + Vector2(u, 0.69) * PRINT.size
		Lantern.spill(self, wick, Vector2(192, 232), Lantern.AMBER, 0.4)

func _height(path: Array, x: float) -> float:
	return Section.height_at(PackedVector2Array(path), x)

func _brace(id: String, deck: StaticBody2D, x: float, width: float) -> void:
	var foot := _height(LOW, x) + 8
	var top: float = deck.position.y + deck.surface_y(x - deck.position.x)
	var frame := Art.place(self, id, Art.TRESTLE, Vector2(x, foot),
		Vector2(width, foot - top), Color("#9ca9bc"))
	move_child(frame, 0)

# The eave and snow behind it form one skiable ridge. An upward jump
# under either edge must not find an invisible wall inside the drift.
func _cap(id: String, edge: Array) -> void:
	var cap := StaticBody2D.new()
	cap.name = id
	Section.install_deck(cap, PackedVector2Array(edge))
	add_child(cap)


func _drift() -> void:
	var face := PackedVector2Array(LOW)
	for i in range(LOW.size() - 1, -1, -1):
		var point: Vector2 = LOW[i]
		face.append(Vector2(point.x, 1160))
	var body := StaticBody2D.new()
	body.name = "PackedDrift"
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
	# Stop at the painted eaves; the open approaches are part of the outside road.
	var edge := PackedVector2Array()
	for point: Vector2 in WEST + EAST:
		edge.append(point + Vector2.DOWN * 19.0)
	edge.append(Vector2(EAST[-1].x, 904))
	edge.append(Vector2(WEST[0].x, 904))
	return edge

func _draw() -> void:
	var west := _roof_edge(true)
	var east := _roof_edge(false)
	# Clip one continuous painting to the rafters. Recess the wall across
	# the shaft so the gap stays open even when seen from the lookout.
	var face := PackedVector2Array([Vector2(1218, 590)]) + west.slice(3)
	# No horizontal wall edge across the vent: only the two snowy lips are rideable.
	var left := west[-1]
	var right := east[0]
	var shaft := PackedVector2Array([left + Vector2(0, 8), left + Vector2(3, 44),
			left.lerp(right, 0.58) + Vector2.DOWN * 70, right + Vector2(-3, 38), right + Vector2(0, 8)])
	face.append_array(shaft)
	face.append_array(east.slice(0, EAST.size() + 1))
	face.append_array(PackedVector2Array([Vector2(2160, 727), Vector2(1218, 727)]))
	var uv := PackedVector2Array()
	for p in face:
		uv.append((p - PRINT.position) / PRINT.size)
	var wall := Color("#dadfeb")
	draw_colored_polygon(face, wall, uv, WALL)
	# Let the sky taper into the same painted wall without a sharp cutout.
	var sky := left.lerp(right, 0.5) + Vector2.DOWN * 7
	var light := PackedColorArray([Color(wall, 0), wall, wall])
	for i in range(1, shaft.size()):
		var ray := PackedVector2Array([sky, shaft[i-1], shaft[i]])
		var tex := PackedVector2Array()
		for p in ray:
			tex.append((p - PRINT.position) / PRINT.size)
		draw_polygon(ray, light, tex, WALL)
	_draw_eave(west, west[-1].x)
	_draw_eave(east, east[0].x)

func _draw_eave(edge: PackedVector2Array, mouth: float) -> void:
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
		var heel_a := a + Vector2.DOWN * lerpf(11.0, 28.0, smoothstep(0, 36, absf(a.x - mouth)))
		var heel_b := b + Vector2.DOWN * lerpf(11.0, 28.0, smoothstep(0, 36, absf(b.x - mouth)))
		draw_colored_polygon(PackedVector2Array([a,b,heel_b,heel_a]),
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
