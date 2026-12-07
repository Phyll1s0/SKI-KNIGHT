extends Node2D

const BED: Array[Vector2] = [Vector2(365,1240), Vector2(464,1270), Vector2(580,1310),
	Vector2(765,1395), Vector2(1010,1480), Vector2(1190,1518), Vector2(1450,1560),
	Vector2(1710,1590), Vector2(1930,1570), Vector2(2150,1585), Vector2(2370,1640),
	Vector2(2530,1650), Vector2(2740,1615), Vector2(3020,1530), Vector2(3230,1520),
	Vector2(3440,1520), Vector2(3520,1520)]
const CHAMBER := preload("res://assets/generated/backgrounds/rescue_iceworks.webp")
const IRON := Color("#354850")
const COPPER := Color("#bc8864")
const ICE := Color("#c2e3de")
const CLUTCH := "ice_cave_drum_coupled"
var _wheel_phase := 0.0
var _wheel: Node2D
var _hatch: StaticBody2D

func _ready() -> void:
	var floor_face := PackedVector2Array(BED)
	floor_face.append_array(PackedVector2Array([Vector2(3520,1930), Vector2(365,1930)]))
	_solid("Riverbed", floor_face)
	_solid("WestAbutment", PackedVector2Array([Vector2(354,1090),Vector2(380,1105),Vector2(380,1290),Vector2(354,1290)]))
	_solid("EastAbutment", PackedVector2Array([Vector2(3494,1090),Vector2(3520,1080),Vector2(3520,1360),Vector2(3494,1360)]))
	_hatch = _solid("SkipHatch",PackedVector2Array([Vector2(3250,1080),Vector2(3520,1080),Vector2(3520,1096),Vector2(3250,1096)]))
	var shutter := Line2D.new()
	shutter.points = PackedVector2Array([Vector2(3250,1085),Vector2(3520,1085)])
	shutter.width = 13
	shutter.default_color = COPPER
	_hatch.add_child(shutter)
	_wheel = Node2D.new()
	_wheel.position = Vector2(3338,1408)
	_wheel.draw.connect(_draw_drum)
	add_child(_wheel)
	_clutch_changed(CLUTCH,GameManager.has_story_flag(CLUTCH))
	GameManager.story_flag_changed.connect(_clutch_changed)

func _solid(id: String, points: PackedVector2Array) -> StaticBody2D:
	var body := StaticBody2D.new()
	body.name = id
	var face := CollisionPolygon2D.new()
	face.polygon = points
	body.add_child(face)
	add_child(body)
	return body

func _clutch_changed(id: String, active: bool) -> void:
	if id == CLUTCH:
		_hatch.visible = not active
		_hatch.get_child(0).set_deferred("disabled",active)
		if is_inside_tree() and active:
			var mini := get_parent().get_node_or_null("HUD/Minimap")
			if mini:
				mini.refresh()
		set_process(active)
		_wheel.queue_redraw()

func _process(delta: float) -> void:
	_wheel_phase = fmod(_wheel_phase + delta * 0.8, TAU)
	_wheel.queue_redraw()

func _draw_drum() -> void:
	_wheel.draw_circle(Vector2.ZERO, 53, IRON)
	_wheel.draw_arc(Vector2.ZERO, 49, 0, TAU, 48, COPPER, 6, true)
	for spoke in 6:
		var tip := Vector2.from_angle(_wheel_phase + TAU * spoke / 6.0) * 46
		_wheel.draw_line(Vector2.ZERO, tip, COPPER, 4, true)
	_wheel.draw_circle(Vector2.ZERO, 9, ICE)

func _draw() -> void:
	# Two opposite rock faces meet at the middle shaft; the floor lip follows the collision exactly.
	# Feather the chamber roof into the ice above, retaining the mirrored join.
	for side: float in [-1, 1]:
		for band in 2:
			var y := 1090.0 if band == 0 else 1210.0
			var bottom := 1210.0 if band == 0 else 1820.0
			var edge := 1945.0 + side * 1580
			var face := PackedVector2Array([Vector2(edge, y), Vector2(1945, y),
					Vector2(1945, bottom), Vector2(edge, bottom)])
			var uv := PackedVector2Array()
			for p in face:
				uv.append(Vector2(1.0 - absf(p.x - 1945)/1580, (p.y - 1090)/730))
			var ink := Color("#8ca4ac")
			var top := Color(ink, float(band))
			draw_polygon(face, PackedColorArray([top, top, ink, ink]), uv, CHAMBER)
	var rock := PackedVector2Array(BED)
	rock.append_array(PackedVector2Array([Vector2(3520,1940),Vector2(365,1940)]))
	draw_colored_polygon(rock, Color("#365662"))
	draw_colored_polygon(PackedVector2Array([Vector2(3504,1076),Vector2(3660,1050),Vector2(3790,1140),Vector2(3640,1250),Vector2(3520,1360),Vector2(3490,1320)]),Color("#314955"))
	for i in range(1,BED.size()):
		var a := BED[i-1]
		var b := BED[i]
		var depth_a := Vector2.DOWN * (24+10*sin(a.x/110))
		var depth_b := Vector2.DOWN * (24+10*sin(b.x/110))
		draw_colored_polygon(PackedVector2Array([a,b,b+depth_b,a+depth_a]), Color("#779fa1"))
		var seam_a := a+Vector2(0,75+23*sin(a.x/140))
		var seam_b := b+Vector2(0,75+23*sin(b.x/140))
		draw_colored_polygon(PackedVector2Array([seam_a,seam_b,seam_b+Vector2(0,7),seam_a+Vector2(0,7)]),Color("#51757c"))
		for j in 5:
			var flake := a.lerp(b,(j+0.3)/5.0)+Vector2.DOWN*(11+3*sin(j))
			draw_line(flake,flake+Vector2(12,-3),Color("#a1c6c4"),1.5,true)
	draw_polyline(BED, ICE, 5, true)
	for x: int in [1290,1580,1860,2420,2700,2940,3120]:
		var rail := ($InspectionGallery if x<2136 else $EastGallery) as StaticBody2D
		var top := Vector2(x,rail.position.y+rail.surface_y(x-rail.position.x)+8)
		var foot := Vector2(x,_bed_y(x))
		draw_line(top,foot,IRON,9,true)
		draw_line(top+Vector2(68,0),top+Vector2(0,56),IRON,5,true)
		draw_line(foot-Vector2(13,0),foot+Vector2(15,0),COPPER,5,true)
	for x: int in [378,3505]:
		var top := Vector2(x,1090)
		draw_line(top,Vector2(x,1360 if x==3505 else _bed_y(x)),IRON,21,true)

func _bed_y(x: float) -> float:
	for i in range(1,BED.size()):
		if x <= BED[i].x:
			return remap(x,BED[i-1].x,BED[i].x,BED[i-1].y,BED[i].y)
	return BED[-1].y
