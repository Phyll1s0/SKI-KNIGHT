extends Node2D

const Structures := preload("res://scripts/systems/AlpineStructures.gd")
const DECK := preload("res://scripts/systems/SnowCrossing.gd")
const SCALE_CASE := preload("res://assets/sprites/glacier_freight_scale.svg")
const FLAG := "glacier_weighbridge_lowered"
const WEST := Vector2(1270,582)
const EAST := Vector2(1630,582)
const BEAM := Color("#4d5558")
const OXIDE := Color("#ae5d44")
const FROST := Color("#d8edf0")
var _travel := 0.0

func _ready() -> void:
	if GameManager.has_story_flag(FLAG):
		_travel = 1.0
		_seat_bridge()
	$ReleaseBeam.completed.connect(_on_release)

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

func _draw() -> void:
	# Buttresses land on the moraine; the snow road stays visibly open between them.
	for pier in [[492,880],[874,837],[1140,878],[1270,880],[1630,796],[1545,716]]:
		var x := float(pier[0])
		var y := float(pier[1])
		var top := 375.0
		if x != 1545:
			var flume = $WestFlume if x <= WEST.x else $EastFlume
			top = flume.position.y + flume.surface_y(x - flume.position.x) + 7.0
		var width := 132.0 if x == 1545 else 73.0
		draw_texture_rect_region(Structures.SHEET, Rect2(x - width * 0.5, top, width, y - top + 5),
				Structures.TRESTLE, Color("#a9b6c1"))
	draw_colored_polygon(PackedVector2Array([Vector2(1475,351),Vector2(1511,332),Vector2(1578,334),Vector2(1579,369),Vector2(1475,369)]),Color("#50686a"))
	for x in [1521,1543,1566]:
		draw_rect(Rect2(x,341,13,16),Color("#c2a077"))
		draw_line(Vector2(x+6,340),Vector2(x+6,357),BEAM,2)
	for post: Vector2 in [Vector2(1678,390),Vector2(1798,409)]:
		draw_line(post,Vector2(post.x,586),BEAM,8,true)
	draw_polyline(PackedVector2Array([Vector2(1450,365),Vector2(1510,331),Vector2(1585,333)]),BEAM,6,true)
	draw_polyline(PackedVector2Array([Vector2(1654,401),Vector2(1690,379),Vector2(1833,401)]),OXIDE,9,true)
	draw_line(Vector2(1690,376),Vector2(1833,398),FROST,4,true)
	# The dial, arms and counterweight share one mechanical stroke.
	var pivot := Vector2(1678,425)
	draw_circle(pivot,15,BEAM,true,-1,true)
	draw_arc(pivot,11,0,TAU,20,OXIDE,3,true)
	var meter := Vector2(1400,660)
	draw_line(meter+Vector2(-27,28),Vector2(1370,735),BEAM,6,true)
	draw_line(meter+Vector2(30,28),Vector2(1434,735),BEAM,6,true)
	draw_texture(SCALE_CASE,meter-Vector2(80,65))
	draw_line(meter,meter+Vector2.LEFT.rotated(-0.22+_travel*2.7)*29,Color("#ae4938"),3.5,true)
	draw_circle(meter,4,BEAM,true,-1,true)
	var weight := Vector2(1588,496+64*_travel)
	draw_polyline(PackedVector2Array([weight,Vector2(1588,422),pivot]),BEAM,3,true)
	draw_colored_polygon(PackedVector2Array([weight+Vector2(-8,-4),weight+Vector2(8,-4),weight+Vector2(16,20),weight+Vector2(-16,20)]),OXIDE)
	for side in [-1,1]:
		var hinge := EAST if side==-1 else WEST
		var tip := hinge+Vector2(180.0*side,0).rotated(-side*(1.0-_travel)*1.05)
		if _travel<1.0:
			draw_line(hinge,tip,BEAM,12,true)
			draw_line(hinge+Vector2.UP*5,tip+Vector2.UP*5,FROST,3,true)
		draw_circle(hinge,8,OXIDE,true,-1,true)
	for at: Vector2 in [Vector2(440,735), WEST, Vector2(2820,558)]:
		draw_line(at,at-Vector2(0,37),BEAM,3,true)
		var fly := at-Vector2(0,36)
		var tip := Vector2(-23,6) if _travel==1.0 else Vector2(-7,20)
		draw_colored_polygon(PackedVector2Array([fly,fly+tip,fly+Vector2(0,12)]),Color("#edbc69") if _travel==1.0 else Color("#7d8b85"))
