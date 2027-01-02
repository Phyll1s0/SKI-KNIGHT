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
var _pan_load := 0.0
var _held := false
var _last := Vector2.INF

func _ready() -> void:
	process_physics_priority = get_parent().get_node("Player").process_physics_priority + 1
	if GameManager.has_story_flag(FLAG):
		_travel = 1.0
		_seat_bridge()
	$ReleaseBeam.completed.connect(_on_release)
	const Span := preload("res://scripts/systems/TrailUnderpass.gd")
	var roof := PackedVector2Array()
	for x in [436, 556, 720, 896, 936]:
		roof.append(_foot($WestFlume, x))
	Span.span(self, Span.TIMBER, roof, PackedVector2Array([Vector2(436,882),Vector2(936,846)]), -3)
	var approach := PackedVector2Array([_foot($WestFlume,923), _foot($WestFlume,1060), WEST])
	Span.span(self, Span.TRESTLE, approach, PackedVector2Array([Vector2(923,847),Vector2(1270,879)]), -4)
	# The gauge, the swinging arms and the snow lip must remain in front of the supports.
	var far_bank: PackedVector2Array = $EastFlume.transform * $EastFlume.valley_floor
	Span.span(self,Span.ICE,($EastFlume.transform * $EastFlume.profile).slice(0,5),far_bank,-4,true)

func on_pan(foot: Vector2) -> bool:
	var pan := $CatchBed
	return foot.x >= pan.position.x - 10 and foot.x <= pan.position.x + pan.profile[-1].x + 10 \
			and absf(foot.y - _foot(pan, foot.x).y) < 12.0


# The scale responds to a skier in the catch pan, not someone passing
# directly above on the walkway or below on the moraine.
func _physics_process(delta: float) -> void:
	var rider := get_parent().get_node_or_null("Player") as CharacterBody2D
	if not is_instance_valid(rider): return
	if $ReleaseBeam.is_completed():
		_kick(rider)
		return
	var pressed: bool = rider.is_on_floor() and $ReleaseBeam.can_focus()
	if pressed:
		var shoe := to_local(rider.global_position) + Vector2.DOWN * 24.0
		pressed = on_pan(shoe)
		# The sling takes up speed while it measures a load. Leave both
		# exits open and let go as soon as the lever has been pulled.
		if pressed and rider.can_take_trail_action():
			rider.velocity.x = clampf(rider.velocity.x, -175, 175)
	var next := move_toward(_pan_load, 1.0 if pressed else 0.0, delta * (6.0 if pressed else 3.0))
	if next != _pan_load:
		_pan_load = next
		queue_redraw()


# A jump against the moving counterweight clears the eastern hinge.
# Never push a rider who coasts off, brakes or changes their mind.
func _kick(rider: CharacterBody2D) -> void:
	var foot := to_local(rider.global_position) + Vector2.DOWN * 24
	var takeoff: bool = _held and rider.snow_takeoff and rider.can_link_trail_action(_last, foot)
	_held = rider.is_on_floor() and on_pan(foot)
	_last = foot
	if not takeoff or rider.velocity.y >= 0 or rider.velocity.x < -30 \
			or Input.get_axis("move_left", "move_right") <= 0.1 or Input.is_action_pressed("brake"):
		return
	var rise := sqrt(2 * rider.gravity * (maxf(0, foot.y - EAST.y) + 39))
	rider.launch_from_sling(Vector2(maxf(rider.velocity.x, 368), -rise))
	rider.trail_imprint.take_wind(rider)
	SoundManager.play_clasp()


func _on_release(_id: String) -> void:
	var rider := get_parent().get_node("Player")
	_last = to_local(rider.global_position) + Vector2.DOWN * 24
	_held = rider.is_on_floor() and on_pan(_last)
	var motion := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	motion.tween_method(_set_travel, 0.0, 1.0, 1.1)
	motion.tween_callback(_seat_bridge)

func _set_travel(value: float) -> void:
	_travel = value
	queue_redraw()

func _seat_bridge() -> void:
	var crossing := DECK.new()
	set_physics_process(false)
	crossing.name = "LatchedDeck"
	crossing.externally_skinned = true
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
	# The drum sits on the sloping timber; the haul line runs over its axle.
	var bearing := _foot($SortingLoft,1652)+Vector2.DOWN*2
	var pivot := bearing-Vector2(0,22)
	Structures.stamp(self,Structures.WINCH,bearing,Vector2(53,47))
	var meter := _foot($CatchBed, 1400) + Vector2.UP * 72
	for dx in [-30.0,30.0]:
		var shoe := _foot($CatchBed,meter.x+dx)
		_pier(meter+Vector2(dx,22),shoe,15.0)
	draw_texture_rect_region(SCALE_CASE,Rect2(meter-Vector2(59,66),Vector2(116,126)),
		Rect2(12,130,682,740),Color("#d6dce4"))
	var loaded := smoothstep(0.0, 1.0, _pan_load)
	var reading := lerpf(0.34 + loaded * 1.23, 2.84, _travel)
	var needle := Color("#ac3c32").lerp(Color("#0d6976"), _travel)
	draw_line(meter, meter + Vector2.LEFT.rotated(reading) * 37, needle, 3.5, true)
	draw_circle(meter,4,BEAM,true,-1,true)
	var weight := Vector2(1588, lerpf(492 + 9 * loaded, 546, _travel))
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
		# Keep the snow facing up on both leaves, right through the latch.
		draw_set_transform(hinge, ((tip - hinge) * side).angle())
		draw_texture_rect_region(SCALE_CASE,Rect2(0 if side == 1 else -180,-3,180,25),Rect2(736,455,791,132))
		draw_set_transform(Vector2.ZERO)
		var pin: Vector2 = hinge+Vector2.DOWN*4
		draw_circle(pin,5.5,Color("#455563"),true,-1,true)
		draw_circle(pin-Vector2.ONE,2.3,Color("#bec8c9"),true,-1,true)

func return_route() -> Array[Vector2]:
	return [_foot($EastFlume,2820), Vector2(1410, WEST.y), _foot($WestFlume,440)]
