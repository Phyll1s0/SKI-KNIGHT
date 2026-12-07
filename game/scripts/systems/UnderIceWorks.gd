extends Node2D

const Art := preload("res://scripts/systems/AlpineStructures.gd")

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
	Art.stamp(_wheel,Art.WINCH,Vector2(0,119),Vector2(180,174),Color("#a8bfd3"))
	var hub := Vector2(-33,26)
	for i in 3:
		var p := hub+Vector2.from_angle(_wheel_phase + i*TAU/3)*35
		_wheel.draw_circle(p,3.1,COPPER,true,-1,true)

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
	var texels := PackedVector2Array()
	for pt in rock:
		texels.append(Vector2(0.02+0.96*absf(fposmod(pt.x/615,2)-1),0.51+0.4*(pt.y-1240)/700))
	const firn := preload("res://scripts/systems/Firn.gd")
	draw_colored_polygon(rock,Color("#709db8"),texels,firn.SECTION)
	firn.crest(self,PackedVector2Array(BED),148,Color("#9fcbe2"))
	for x: int in [1290,1580,1860,2420,2700,2940,3120]:
		var rail := ($InspectionGallery if x<2136 else $EastGallery) as StaticBody2D
		var top := Vector2(x,rail.position.y+rail.surface_y(x-rail.position.x)+8)
		var foot := Vector2(x,_bed_y(x))
		draw_texture_rect_region(Art.SHEET,Rect2(top.x-43,top.y-3,86,foot.y-top.y+6),
			Art.TRESTLE,Color("#859db0"))
	for x: int in [378,3505]:
		var end := 1360.0 if x==3505 else _bed_y(x)
		draw_texture_rect_region(Art.SHEET,Rect2(x-46,1090,92,end-1090),
			Art.TRESTLE,Color("#778d9e"))

func _bed_y(x: float) -> float:
	for i in range(1,BED.size()):
		if x <= BED[i].x:
			return remap(x,BED[i-1].x,BED[i].x,BED[i-1].y,BED[i].y)
	return BED[-1].y
