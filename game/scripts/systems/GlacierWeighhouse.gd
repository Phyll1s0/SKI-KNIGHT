extends Node2D

const Structures := preload("res://scripts/systems/AlpineStructures.gd")
const DECK := preload("res://scripts/systems/SnowCrossing.gd")
const SCALE_CASE := preload("res://assets/generated/foregrounds/freight_gear.webp")
const FLAG := "glacier_weighbridge_lowered"
const WEST := Vector2(1270,582)
const EAST := Vector2(1630,582)
const BEAM := Color("#4d5558")
const BASKET := Rect2(1216,382,146,88)
const SILL := Rect2(649,35,216,39)
var _travel := 0.0

func _ready() -> void:
	if GameManager.has_story_flag(FLAG):
		_travel = 1.0
		_seat_bridge()
	$ReleaseBeam.completed.connect(_on_release)
	const Span := preload("res://scripts/systems/TrailUnderpass.gd")
	var roof := PackedVector2Array()
	for x in [436, 556, 720, 896, 936]:
		roof.append(_foot($WestFlume, x))
	Span.span(self, Span.TIMBER, roof, PackedVector2Array([Vector2(436,882),Vector2(936,846)]), -3)

func _on_release(_id: String) -> void:
	var motion := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	motion.tween_method(_set_travel, 0.0, 1.0, 1.1)
	motion.tween_callback(_seat_bridge)

func _set_travel(value: float) -> void:
	_travel = value
	queue_redraw()

func _seat_bridge() -> void:
	var crossing := DECK.new()
	crossing.name = "LatchedDeck"
	crossing.position = WEST
	crossing.profile = PackedVector2Array([Vector2.ZERO,EAST-WEST])
	add_child(crossing)
	queue_redraw()
	var mini := get_parent().get_node_or_null("HUD/Minimap")
	if mini != null:
		mini.refresh()

func _foot(surface: Node2D, x: float) -> Vector2:
	return Vector2(x,surface.position.y+surface.surface_y(x-surface.position.x))

# Use one cold shadow and seat the timber behind the snow lip, not on top of it.
func _pier(head: Vector2, shoe: Vector2, width: float) -> void:
	var span := Rect2(head.x-width*0.5,head.y-5.0,width,shoe.y-head.y+10.0)
	draw_texture_rect_region(Structures.PIERS,span,Structures.TIMBER_PIER,Color("#a3afb7"))
	draw_texture_rect_region(Structures.PIERS,Rect2(head-Vector2(width*0.53,5),Vector2(width*1.06,9)),SILL,Color("#9cabb4"))
	draw_line(shoe-Vector2(width*0.26,0),shoe+Vector2(width*0.24,0),Color("#748e9f96"),3,true)

func _draw() -> void:
	# Buttresses land on the moraine; the snow road stays visibly open between them.
	for pier in [[1140,878],[1270,880],[1630,796]]:
		var x := float(pier[0])
		var y := float(pier[1])
		var flume = $WestFlume if x <= WEST.x else $EastFlume
		_pier(_foot(flume,x)+Vector2.DOWN*7,Vector2(x,y),57.0)
	for x in [1505.0,1582.0]:
		_pier(_foot($SortingLoft,x)+Vector2.DOWN*6,_foot($CatchBed,x),42.0)
	for x in [1704.0,1794.0]:
		_pier(_foot($ClockBalcony,x)+Vector2.DOWN*6,_foot($EastFlume,x),34.0)
	# The hood shelters the clock balcony, never the open climb above the loft.
	Structures.stamp(self,Structures.WEIGH,_foot($ClockBalcony,1754)+Vector2.DOWN*5,Vector2(116,94),Color("#c5d3de"))
	_pier(Vector2(1644,282),_foot($SortingLoft,1644),31)
	_pier(Vector2(1786,282),_foot($ClockBalcony,1786),34)
	# A faded stretcher tie on both rails quietly links the outbound and return loads.
	for knot in [Vector2(1644,308),Vector2(1786,424)]:
		draw_polyline(PackedVector2Array([knot+Vector2(-8,1),knot+Vector2(6,-2),knot+Vector2(9,9),knot+Vector2(14,14)]),Color("#a2695c"),3.4,true)
	for x in [1835.0,1881.0]:
		_pier(_foot($BrakeApron,x)+Vector2.DOWN*4,_foot($EastFlume,x),15.0)
	# The drum sits on the sloping timber; the haul line runs over its axle.
	var bearing := _foot($SortingLoft,1652)+Vector2.DOWN*2
	var pivot := bearing-Vector2(0,22)
	Structures.stamp(self,Structures.WINCH,bearing,Vector2(53,47))
	var meter := Vector2(1400,660)
	for dx in [-30.0,30.0]:
		var shoe := _foot($CatchBed,meter.x+dx)
		_pier(meter+Vector2(dx,22),shoe,15.0)
	draw_texture_rect_region(SCALE_CASE,Rect2(meter-Vector2(59,66),Vector2(116,126)),
		Rect2(12,130,682,740),Color("#d6dce4"))
	draw_line(meter,meter+Vector2.LEFT.rotated(0.34+_travel*2.5)*37,Color("#ae4938"),3.5,true)
	draw_circle(meter,4,BEAM,true,-1,true)
	var weight := Vector2(1588,492+54*_travel)
	draw_polyline(PackedVector2Array([weight,Vector2(1588,pivot.y),pivot]),BEAM,2.8,true)
	for dx in [-10.0,10.0]:
		draw_line(weight,weight+Vector2(dx,13),BEAM,1.8,true)
	draw_texture_rect_region(Structures.WORKS,Rect2(weight+Vector2(-15,10),Vector2(30,19)),BASKET,Color("#b6c4cb"))
	# The sling hangs from both abutments, not from the moving bridge leaves.
	for hanger in [[WEST,1172.0],[WEST,1220.0],[EAST,1702.0]]:
		var pin: Vector2 = hanger[0]+Vector2.DOWN*7
		var hem := _foot($CatchBed,hanger[1])+Vector2.DOWN*9
		draw_line(pin,hem,Color("#474f59"),3,true)
		draw_texture_rect_region(Structures.PIERS,Rect2(hem-Vector2(12,3),Vector2(24,7)),SILL,Color("#b7c6cf"))
		draw_line(pin+Vector2.RIGHT,hem+Vector2.RIGHT,Color("#a29c8a"),0.9,true)
	for side in [-1,1]:
		var hinge := EAST if side==-1 else WEST
		var tip := hinge+Vector2(180.0*side,0).rotated(-side*(1.0-_travel)*1.05)
		if _travel<1.0:
			draw_set_transform(hinge,(tip-hinge).angle())
			draw_texture_rect_region(SCALE_CASE,Rect2(0,-11,180,25),Rect2(736,455,791,132))
			draw_set_transform(Vector2.ZERO)
		var pin: Vector2 = hinge+Vector2.DOWN*4
		draw_circle(pin,5.5,Color("#455563"),true,-1,true)
		draw_circle(pin-Vector2.ONE,2.3,Color("#bec8c9"),true,-1,true)
	for at: Vector2 in [_foot($WestFlume,440), WEST, _foot($EastFlume,2820)]:
		draw_texture_rect_region(Structures.SHEET,Rect2(at-Vector2(10,51),Vector2(44,55)),
			Structures.PENNANT,Color.WHITE if _travel==1.0 else Color("#89a4ba"))
