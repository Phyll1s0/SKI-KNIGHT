extends Node2D

const Art := preload("res://scripts/systems/AlpineStructures.gd")

const BED: Array[Vector2] = [Vector2(365,1240), Vector2(464,1270), Vector2(580,1310),
	Vector2(765,1395), Vector2(1010,1480), Vector2(1190,1518), Vector2(1450,1560),
	Vector2(1710,1590), Vector2(1930,1570), Vector2(2150,1585), Vector2(2370,1640),
	Vector2(2530,1650), Vector2(2740,1615), Vector2(3020,1530), Vector2(3230,1520),
	Vector2(3440,1520), Vector2(3520,1520)]
const Cable := preload("res://scripts/systems/CableCar.gd")
const SECTION := preload("res://scripts/systems/IceworksSection.gd")
const CLUTCH := "ice_cave_drum_coupled"
const Lantern := preload("res://scripts/systems/PassLantern.gd")
const Hardware := preload("res://scripts/systems/TrailHardware.gd")
var _signals: Array[Sprite2D] = []
var _hatch: StaticBody2D
var _catch: CollisionPolygon2D
var _boards: Sprite2D
@onready var _west: Cable = $WestCounterweight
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
	# At the west shaft the two galleries are a deck width apart. A hinged
	# landing catches a missed descent without blocking a rider on the cage.
	var tip: Vector2 = $InspectionGallery.position + $InspectionGallery.profile[-1]
	var width: float = $EastGallery.position.x - tip.x
	var shelf := _solid("InspectionLeaf", PackedVector2Array([tip, tip + Vector2(width, 0),
		tip + Vector2(width, 12), tip + Vector2(0, 12)]))
	_catch = shelf.get_child(0)
	_catch.one_way_collision = true
	_boards = Art.place(shelf, "Boards", Art.PLANK, tip, Vector2(width, 16), Color("#a3c2cf"), 1)
	_boards.offset = Art.PLANK.size * 0.5
	_solid("WestAbutment", PackedVector2Array([Vector2(354,1090),Vector2(380,1105),Vector2(380,1290),Vector2(354,1290)]))
	_solid("EastAbutment", PackedVector2Array([Vector2(3494,1090),Vector2(3520,1080),Vector2(3520,1360),Vector2(3494,1360)]))
	# The cover belongs at the lip, not 300 px down an inescapable shaft.
	_hatch = _solid("SkipHatch", PackedVector2Array([Vector2(3291,780),Vector2(3400,780),
		Vector2(3400,796),Vector2(3291,796)]))
	_hatch.get_child(0).one_way_collision = true
	Art.place(_hatch,"Shutter",Art.PLANK,Vector2(3345,799),Vector2(112,20),Color("#bacbd6"))
	for side in [-1, 1]:
		var footing := Vector2(3345 + side * 89, 1122)
		var post := Art.place(self, "SkipGuide", Art.TIMBER_PIER, footing,
			Vector2(70, 346), Color("#75869e"), -3)
		post.flip_h = side < 0
		Art.place(self, "GuideCap", Art.PLANK, Vector2(footing.x,801),
			Vector2(78,22),Color("#96adc8"),-1)
	# The same lamp on the cantilever and the lower arch brackets the open shaft.
	for hook in [Vector2(3452,1299), Vector2(3388,672)]:
		var lamp := Hardware.new()
		lamp.part = Hardware.Part.PENDANT
		lamp.position = hook
		lamp.z_index = -1
		add_child(lamp)
		Lantern.fit(lamp, Lantern.PENDANT, 58, Vector2(158, 10))
		Lantern.spill(lamp, Lantern.glass(lamp), Vector2(215,185), Lantern.AMBER, 0.58, -6, 0)
		_signals.append(lamp)
	preload("res://scripts/effects/HoistWire.gd").new().connect_pit(self, $DrumClutch, _skip)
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
		for lamp in _signals:
			lamp.set_lit(active)
			lamp.get_node("ReflectedLight").enabled = active
		_set_cover(true)
		if is_inside_tree() and active:
			var mini := get_parent().get_node_or_null("HUD/Minimap")
			if mini:
				mini.refresh()

func _physics_process(_delta: float) -> void:
	var gap := _west.position.y - 10.0 - _boards.position.y
	_boards.rotation = PI * 0.5 * (1.0 - smoothstep(7.0, 68.0, absf(gap + 9.0)))
	var open := gap > -42.0 and gap < 24.0
	if _catch.disabled != open:
		_catch.set_deferred("disabled", open)
	if not _skip.is_active():
		return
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

func _draw() -> void:
	SECTION.floor_face(self,PackedVector2Array(BED))
	draw_texture_rect_region(Art.SHEET,Rect2(332,1090,92,_bed_y(378)-1082),
		Art.TRESTLE,Color("#778d9e"))

func _bed_y(x: float, _top := 0.0) -> float:
	for i in range(1,BED.size()):
		if x <= BED[i].x:
			return remap(x,BED[i-1].x,BED[i].x,BED[i-1].y,BED[i].y)
	return BED[-1].y
