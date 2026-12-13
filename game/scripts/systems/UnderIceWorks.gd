extends Node2D

const Art := preload("res://scripts/systems/AlpineStructures.gd")

const BED: Array[Vector2] = [Vector2(365,1240), Vector2(464,1270), Vector2(580,1310),
	Vector2(765,1395), Vector2(1010,1480), Vector2(1190,1518), Vector2(1450,1560),
	Vector2(1710,1590), Vector2(1930,1570), Vector2(2150,1585), Vector2(2370,1640),
	Vector2(2530,1650), Vector2(2740,1615), Vector2(3020,1530), Vector2(3230,1520),
	Vector2(3440,1520), Vector2(3520,1520)]
const Cable := preload("res://scripts/systems/CableCar.gd")
const SECTION := preload("res://scripts/systems/IceworksSection.gd")
const IRON := Color("#354850")
const COPPER := Color("#bc8864")
const ICE := Color("#c2e3de")
const CLUTCH := "ice_cave_drum_coupled"
var _wheel_phase := 0.0
var _wheel: Node2D
var _hatch: StaticBody2D
@onready var _skip: Cable = $EastSkip

func _ready() -> void:
	texture_repeat = CanvasItem.TEXTURE_REPEAT_MIRROR
	const Span := preload("res://scripts/systems/TrailUnderpass.gd")
	Span.beneath($InspectionGallery, Span.TRESTLE, 1185, 1600, _bed_y, -2)
	Span.beneath($InspectionGallery, Span.FOUNDRY, 1584, 2088, _bed_y, -2)
	Span.beneath($EastGallery, Span.FOUNDRY, 2182, 2670, _bed_y, -2, true)
	Span.beneath($EastGallery, Span.TRESTLE, 2650, 3140, _bed_y, -2, true)
	# A full doorway under the upper abutment, with a clear floor to the foundry.
	Span.span(self, Span.FOUNDRY, PackedVector2Array([Vector2(3428,1296),Vector2(3826,1296)]),
		PackedVector2Array([Vector2(3428,1520),Vector2(3826,1538)]), -2)
	Art.place(self, "ShaftButtress", Art.CRAG, Vector2(3540,1318),
		Vector2(221,538), Color("#5e8baa"), -3)
	var spur := Art.place(self, "HatchRime", Art.SERAC, Vector2(3240,1118),
		Vector2(132,316), Color("#608eaf"), -1)
	spur.flip_v = true
	var floor_face := PackedVector2Array(BED)
	floor_face.append_array(PackedVector2Array([Vector2(3520,1930), Vector2(365,1930)]))
	_solid("Riverbed", floor_face)
	_solid("WestAbutment", PackedVector2Array([Vector2(354,1090),Vector2(380,1105),Vector2(380,1290),Vector2(354,1290)]))
	_solid("EastAbutment", PackedVector2Array([Vector2(3494,1090),Vector2(3520,1080),Vector2(3520,1360),Vector2(3494,1360)]))
	# The cover belongs at the lip, not 300 px down an inescapable shaft.
	_hatch = _solid("SkipHatch", PackedVector2Array([Vector2(3291,780),Vector2(3400,780),
		Vector2(3400,796),Vector2(3291,796)]))
	_hatch.get_child(0).one_way_collision = true
	Art.place(_hatch,"Shutter",Art.PLANK,Vector2(3345,799),Vector2(112,20),Color("#bacbd6"))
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
		set_physics_process(active)
		_set_cover(true)
		if is_inside_tree() and active:
			var mini := get_parent().get_node_or_null("HUD/Minimap")
			if mini:
				mini.refresh()
		set_process(active)
		_wheel.queue_redraw()

func _physics_process(_delta: float) -> void:
	# Open only when the car is flush, then allow headroom for a descending rider.
	var clearance := _skip.position.y - 790.0
	if clearance < 0.5:
		_set_cover(false)
	elif clearance > 88.0:
		_set_cover(true)

func _set_cover(closed: bool) -> void:
	if _hatch.visible == closed:
		return
	_hatch.visible = closed
	_hatch.get_child(0).set_deferred("disabled", not closed)

func _process(delta: float) -> void:
	_wheel_phase = fmod(_wheel_phase + delta * 0.8, TAU)
	_wheel.queue_redraw()

func _draw_drum() -> void:
	var coupled := _skip.is_active()
	Art.stamp(_wheel,Art.WINCH,Vector2(0,119),Vector2(180,174),Color("#f3d5b1") if coupled else Color("#91abc2"))
	var hub := Vector2(-33,26)
	for i in 3:
		var p := hub+Vector2.from_angle(_wheel_phase + i*TAU/3)*35
		_wheel.draw_circle(p,3.1,Color("#ffce77") if coupled else IRON,true,-1,true)

func _draw() -> void:
	SECTION.floor_face(self,PackedVector2Array(BED))
	draw_texture_rect_region(Art.SHEET,Rect2(332,1090,92,_bed_y(378)-1082),
		Art.TRESTLE,Color("#778d9e"))

func _bed_y(x: float, _top := 0.0) -> float:
	for i in range(1,BED.size()):
		if x <= BED[i].x:
			return remap(x,BED[i-1].x,BED[i].x,BED[i-1].y,BED[i].y)
	return BED[-1].y
