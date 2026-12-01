extends Node2D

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
	for pier in [[492,725,880],[874,665,837],[1140,609,878],[1270,582,880],[1630,582,796],[1900,557,840],[2200,583,870],[2550,573,782],[2840,566,842]]:
		var top := Vector2(pier[0],pier[1])+Vector2.DOWN*12
		var foot := Vector2(pier[0],pier[2])
		draw_colored_polygon(PackedVector2Array([top-Vector2(8,0),top+Vector2(8,0),foot+Vector2(16,0),foot-Vector2(13,0)]),Color("#737f84"))
		var flume = $WestFlume if top.x<=WEST.x else $EastFlume
		var brace_x := top.x-52 if top.x==WEST.x else top.x+52
		var join := Vector2(brace_x,flume.position.y+flume.surface_y(brace_x-flume.position.x)+10.0)
		draw_line(top+Vector2.DOWN*47,join,BEAM,6,true)
		draw_line(foot-Vector2(20,3),foot+Vector2(21,-3),FROST,5,true)
	# The loft is bolted to the same trestle as the pan, not a floating jump block.
	for pair in [[Vector2(1490,376),Vector2(1528,715)],[Vector2(1600,377),Vector2(1560,716)]]:
		draw_line(pair[0],pair[1],Color("#667376"),8,true)
	draw_polyline(PackedVector2Array([Vector2(1496,426),Vector2(1588,483),Vector2(1509,542),Vector2(1573,608)]),Color("#647174"),4,true)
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
