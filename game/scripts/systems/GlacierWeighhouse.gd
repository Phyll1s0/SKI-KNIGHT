extends Node2D

const Structures := preload("res://scripts/systems/AlpineStructures.gd")
const DECK := preload("res://scripts/systems/SnowCrossing.gd")
const SCALE_CASE := preload("res://assets/generated/foregrounds/freight_gear.webp")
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
	Structures.stamp(self,Structures.WEIGH,Vector2(1540,377),Vector2(153,125),Color("#c5d3de"))
	draw_texture_rect_region(Structures.SHEET,Rect2(1654,407,169,173),Structures.TRESTLE,Color("#91aebe"))
	# The dial, arms and counterweight share one mechanical stroke.
	var pivot := Vector2(1678,425)
	Structures.stamp(self,Structures.WINCH,pivot+Vector2(0,22),Vector2(53,47))
	var meter := Vector2(1400,660)
	draw_line(meter+Vector2(-27,28),Vector2(1370,735),BEAM,6,true)
	draw_line(meter+Vector2(30,28),Vector2(1434,735),BEAM,6,true)
	draw_texture_rect_region(SCALE_CASE,Rect2(meter-Vector2(59,66),Vector2(116,126)),
		Rect2(12,130,682,740),Color("#d6dce4"))
	draw_line(meter,meter+Vector2.LEFT.rotated(0.34+_travel*2.5)*37,Color("#ae4938"),3.5,true)
	draw_circle(meter,4,BEAM,true,-1,true)
	var weight := Vector2(1588,496+64*_travel)
	draw_polyline(PackedVector2Array([weight,Vector2(1588,422),pivot]),BEAM,3,true)
	draw_colored_polygon(PackedVector2Array([weight+Vector2(-8,-4),weight+Vector2(8,-4),weight+Vector2(16,20),weight+Vector2(-16,20)]),OXIDE)
	for side in [-1,1]:
		var hinge := EAST if side==-1 else WEST
		var tip := hinge+Vector2(180.0*side,0).rotated(-side*(1.0-_travel)*1.05)
		if _travel<1.0:
			draw_set_transform(hinge,(tip-hinge).angle())
			draw_texture_rect_region(SCALE_CASE,Rect2(0,-11,180,25),Rect2(736,455,791,132))
			draw_set_transform(Vector2.ZERO)
		draw_circle(hinge,8,OXIDE,true,-1,true)
	for at: Vector2 in [Vector2(440,735), WEST, Vector2(2820,558)]:
		draw_texture_rect_region(Structures.SHEET,Rect2(at-Vector2(10,51),Vector2(44,55)),
			Structures.PENNANT,Color.WHITE if _travel==1.0 else Color("#89a4ba"))
