extends Node2D

# The four beats described on the hammer handle live in the valley.
# The chest can still be played directly, and only it dispenses the reward.
const Land := preload("res://scripts/patrol/Relief.gd")
const Brass := preload("res://scripts/systems/ChoirBrass.gd")
const Fittings := preload("res://scripts/effects/CrackedBell.gd")
const Car := preload("res://scripts/patrol/TideBalance.gd").Carrier
const Crossing := preload("res://scripts/systems/SnowCrossing.gd")
const Leap := preload("res://scripts/patrol/CarriageJump.gd")
const Coffer := preload("res://scripts/patrol/TrailCoffer.gd")
const Gifts := preload("res://scripts/patrol/ParcelGifts.gd")
const Print := preload("res://scripts/patrol/AfterlightArt.gd")
const CHEST := "twin_hammer_crypt"
const MARKS := ["crypt_tongue", "crypt_weight", "crypt_flipped"]
const NOTE := "forge_witness"
const CUP := "afterlight_forge"
const CRACK := 2980.0
const HEAD := 3710.0
const PIVOT := 5800.0
const FLUE := 6763.0
const WEST := Vector2(4810, 737)
const EAST := Vector2(7810, 753)
const HAMMER := 88.0
const HALF := 124.0
const STRIKE := "敲响裂钟"
const PRESS := "踩下锤头"
const FLIP := "敲灯翻面"
const RIDE := "跳上吊篮"
const LIFT := "借火越岗"
const LOWER := "压下吊篮"
const CALL := "召回吊篮"
var _rider: CharacterBody2D
var _box: Coffer
var _lantern: Node2D
var _snow: PackedVector2Array
var _lip: Vector2
var _stamp: Car
var _head: Vector2
var _basket: Car
var _iron := Fittings.new()
var _jump := Leap.new()
var _phase := 0
var _last := Vector2.INF
var _armed := false
var _moving := false
var _aboard := false
var _east := true
var _pressed := false
var _raised := 0.0
var _travel := 1.0
var _dwell := 0.0
var _duration := 5.4
var _speed := 0.0
var _target: Car
var _aim: Car
var _ease := 0.0
var _gust := false
var _jet_speed := 0.0
var _approach := 0.0


static func dress(wing) -> void:
	if wing.route.id != "hammer_crypt":
		return
	var works := new()
	works.name = "NightShift"
	works._rider = wing.rider
	works.process_physics_priority = wing.rider.process_physics_priority + 3
	wing.add_child(works)
	works._build(wing)


static func track(t: float) -> Vector2:
	# The counterweight lifts the seat clear of the furnace patrol
	# before the long return. Both ends lower within reach of the skis.
	return WEST.lerp(EAST, t) + Vector2.UP * (207.0 * sin(PI * t))


func _car(half: float, route: PackedVector2Array) -> Car:
	var car := Car.new()
	car.travel = route
	car.position = route[-1]
	car.z_index = -1
	Crossing.install_deck(car, PackedVector2Array([Vector2.LEFT * half, Vector2.RIGHT * half]), 15, 4)
	get_parent().add_child(car)
	return car


func _build(wing) -> void:
	_snow = wing.ground
	_lip = Land.foot(_snow, CRACK) + Vector2.UP * 56
	_head = Land.foot(_snow, HEAD) + Vector2.UP * 186
	_box = wing.marks[CHEST]
	for item in wing.activities:
		if item.kind == "return" and absf(item.pos.x - PIVOT) < 1:
			_lantern = item.obj
			_lantern.rung.connect(_flip)
			break
	_stamp = _car(HAMMER, PackedVector2Array([_head + Vector2.DOWN * 42, _head]))
	var line := PackedVector2Array()
	for i in 41:
		line.append(track(i / 40.0))
	_basket = _car(HALF, line)
	add_child(_iron)
	_iron.hang(_lip, _stamp, _basket, _snow, _lantern.position, FLUE)
	_phase = _heard()
	_raised = 1.0 if _phase else 0.0
	_stamp.position = _head + Vector2.DOWN * (42.0 * (1.0 - _raised))


func _heard() -> int:
	if _box._opened or _box._unlatched():
		return 4
	for i in MARKS.size():
		if not GameManager.has_story_flag(MARKS[i]):
			return i
	return 3


func _beat(index: int) -> void:
	if index != _phase:
		return
	_phase += 1
	_iron.flash(index)
	if index < MARKS.size():
		GameManager.set_story_flag(MARKS[index])
		SaveSystem.save_trail_mark(MARKS[index])
	else:
		_box.answer_from_snow("大大小大")
	if index != 2:
		SoundManager.play_pipe(0)


func _flip() -> void:
	# The regular lantern strike, including the westbound reply to
	# the mine rule, still sounds and gives its usual running start.
	if _phase == 2 and _rider.can_take_trail_action():
		var foot := to_local(_rider.global_position) + Vector2.DOWN * 24
		if _rider.can_link_trail_action(_last, foot) and absf(foot.x - PIVOT) < 195 \
				and absf(foot.y - Land.foot(_snow, foot.x).y) < 89:
			_beat(2)
			get_parent().world.lesson.learned(FLIP)


func _physics_process(dt: float) -> void:
	if not is_instance_valid(_rider):
		return
	var foot := to_local(_rider.global_position) + Vector2.DOWN * 24
	var live: bool = _rider.can_link_trail_action(_last, foot)
	_last = foot
	if not _moving and (foot.x < 1190 or foot.x > EAST.x + 1780):
		_target = null
		_aim = null
		_aboard = false
		_armed = false
		_ease = 0.0
		return
	if _phase < 4 and (_box._opened or _box._unlatched()):
		_phase = 4
	if _aboard and live:
		_jump.check_seam(_rider, _basket, HALF * 2)
	var on_head := live and _standing(_stamp, foot, HAMMER)
	var seated := live and _standing(_basket, foot, HALF)
	if live:
		_follow(dt, foot, on_head, seated)
	else:
		_target = null
		_aim = null
		_ease = 0.0
		_armed = false
	_stamp_down(dt, on_head)
	_run(dt, seated)
	_jump.follow(_rider, _speed, live and _ease > 0, _aboard, seated)
	_aboard = seated
	_iron.pose(dt, _phase, foot, _speed, _east, _moving, Print.complete(CUP))


func _standing(item: Car, foot: Vector2, radius: float) -> bool:
	var offset := foot - item.position
	return _rider.is_on_floor() and absf(offset.x) < radius + 9 and absf(offset.y) < 10


func _follow(dt: float, foot: Vector2, on_head: bool, seated: bool) -> void:
	var lesson = get_parent().world.lesson
	var on_snow: bool = _rider.is_on_floor() and absf(foot.y - Land.foot(_snow, foot.x).y) < 10
	if _phase == 0 and absf(foot.x - CRACK) < 380:
		if Brass.cut_reaches(_rider, to_global(_lip), Vector2(42, 36)):
			_beat(0)
			lesson.learned(STRIKE)
		elif on_snow and (CRACK - foot.x) * _rider._facing > 0:
			lesson.suggest(self, "attack", STRIKE)
	if _phase == 1:
		# The wheel takes the counterweight on the lower pedal.
		var wheel: bool = on_snow and absf(foot.x - HEAD) < HAMMER and _rider._brake_held and Gifts.active(Gifts.WHEEL)
		if on_head or wheel:
			_beat(1)
			lesson.learned(PRESS)
			_pressed = true
		elif on_snow and absf(foot.x - HEAD) < 370:
			lesson.suggest(self, "jump", PRESS)
	if _phase == 2 and on_snow and absf(foot.x - PIVOT) < 325 and (PIVOT - foot.x) * _rider._facing > 0:
		lesson.suggest(self, "attack", FLIP)
	if _phase >= 3 and not _moving:
		_station(foot, seated, on_snow)
	_board(dt, foot, seated, on_head, on_snow)


func _station(foot: Vector2, seated: bool, on_snow: bool) -> void:
	var lesson = get_parent().world.lesson
	# A skier can still be airborne when the basket reaches its stop.
	# The same brake hold must not turn that landing into a return trip.
	if on_snow or not _rider._brake_held:
		_armed = true
	if seated:
		_aim = null
		if _armed and _rider._brake_held:
			_armed = false
			if _phase == 3 and _east:
				_beat(3)
			lesson.learned(LOWER)
			_depart(true)
		elif _armed:
			lesson.suggest(self, "brake", LOWER)
	elif on_snow and _east and _rider._facing > 0 and _in_jet(foot.x):
		lesson.suggest(self, "jump", LIFT)
	elif on_snow and absf(foot.x - _basket.position.x) < 385:
		lesson.suggest(self, "jump", RIDE)
	elif on_snow and _phase == 4:
		var gap := foot.x - _iron.call_bell(_east).x
		if absf(gap) > 351:
			return
		var eye := _iron.call_bell(_east)
		if Brass.cut_reaches(_rider, to_global(eye), Vector2(37, 30)) or \
				(Print.complete(CUP) and absf(gap) < 131 and _rider._brake_held):
			lesson.learned(CALL)
			_depart(false)
		elif gap * _rider._facing < 0:
			lesson.suggest(self, "attack", CALL)


func _in_jet(x: float) -> bool:
	return x > FLUE - 257 and x < FLUE + 206


func _board(dt: float, foot: Vector2, seated: bool, on_head: bool, on_snow: bool) -> void:
	if _rider.is_on_floor():
		if seated or on_head:
			var center := _basket.position.x if seated else _stamp.position.x
			var rim := HALF if seated else HAMMER
			var edge := rim - 14
			if _target or _rider._brake_held or absf(Input.get_axis("move_left", "move_right")) < 0.1:
				var speed := move_toward(_rider.velocity.x, 0, 4950 * dt)
				_rider.velocity.x = clampf(speed, (center - edge - foot.x) * 12, (center + edge - foot.x) * 12)
			_ease = 2.6
		else:
			_ease = 0.0
		_aim = null
		_target = null
		_gust = false
		if on_snow and _phase == 1 and absf(foot.x - HEAD) < 370:
			_aim = _stamp
		elif on_snow and _phase >= 3 and not _moving:
			_gust = _east and _in_jet(foot.x)
			if _gust or absf(foot.x - _basket.position.x) < 385:
				_aim = _basket
		return
	if _rider.snow_takeoff and _aim:
		var dx := _aim.position.x - foot.x
		var steer := Input.get_axis("move_left", "move_right")
		_approach = signf(steer if absf(steer) > 0.1 else dx)
		if _gust and steer > 0.1:
			# The flipped lantern feeds one visible vent on the next rise.
			# A skier can still stay below and take on the patrol.
			_target = _basket
			var span := clampf(dx / 805, 1.28, 1.56)
			var lift: Vector2 = (_basket.position - foot) / span + Vector2.UP * (_rider.gravity * (span + dt) * 0.5)
			_jet_speed = lift.x
			_rider.launch_from_sling(lift)
			_ease = 2.6
			get_parent().world.lesson.learned(LIFT)
			SoundManager.play_pipe(4)
		elif not _gust and (absf(dx) < 98 or steer * dx >= 0):
			_target = _aim
			var high := maxf(75.0, foot.y - _target.position.y + 63)
			_rider.launch_from_sling(Vector2(clampf(dx * 1.25, -525, 525), -sqrt(2 * _rider.gravity * high)))
			_ease = 2.6
	_aim = null
	if _target and _gust:
		# A forward lean normally trims a jump to the board's speed
		# limit. Don't erase the faster air current above the sentry.
		if Input.get_axis("move_left", "move_right") < -0.1 or _rider._double_jump_used:
			_target = null
		elif foot.x < EAST.x and foot.y < EAST.y + 190:
			_rider.velocity.x = _jet_speed
	elif _target and (_rider._double_jump_used or _approach * Input.get_axis("move_left", "move_right") < -0.1):
		_target = null
	elif _target and _rider.velocity.y < 172:
		var pace := clampf((_target.position.x - foot.x) * 4.5, -540, 540)
		_rider.velocity.x = move_toward(_rider.velocity.x, pace, dt * 2760)
	if _ease > 0:
		_ease -= dt
		_rider.ease_descent(554)


func _stamp_down(dt: float, occupied: bool) -> void:
	# Keep the entire striking block solid through the downstroke.
	var loaded := _pressed and _phase >= 2
	var before := _raised
	_raised = move_toward(_raised, 0.0 if loaded or _phase == 0 else 1.0, dt * (3.7 if loaded else 2.3))
	if _raised == 0 and loaded:
		if before > 0:
			SoundManager.play_clasp()
		if not occupied:
			_pressed = false
	_stamp.position = _head + Vector2.DOWN * (42.0 * (1.0 - _raised))


func _depart(loaded: bool) -> void:
	# Use the loaded rate for the full trip, including a jump on deck.
	_duration = 5.4 if loaded else 4.7
	_moving = true
	_dwell = 0.34
	SoundManager.play_clasp()


func _run(dt: float, seated: bool) -> void:
	_speed = 0
	if not _moving:
		return
	if _dwell > 0:
		_dwell -= dt
		return
	_travel = move_toward(_travel, 0 if _east else 1, dt / _duration)
	var aim := track(smoothstep(0, 1, _travel))
	_speed = (aim.x - _basket.position.x) / dt
	_basket.position = aim
	if _travel == 0 or _travel == 1:
		_moving = false
		_east = not _east
		_armed = false
		if seated:
			SoundManager.play_clasp()
