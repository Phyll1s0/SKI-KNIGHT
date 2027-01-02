extends Node2D

# Press a pump through the meltwater, then push off the dry grate on
# the flue. A skier who jumped onto the flue can start at the second
# step. The original sling at the far end is always a separate route.
const Gear := preload("res://scripts/effects/SteamWheel.gd")
const Art := preload("res://scripts/effects/RamBellows.gd")
const Snow := preload("res://scripts/systems/UpperSnowfields.gd")
const Land := preload("res://scripts/patrol/Relief.gd")
const Gifts := preload("res://scripts/patrol/ParcelGifts.gd")
const Lesson := preload("res://scripts/ui/SlopeLesson.gd")
const RISE := "cast_bellows"
const BELOW := "压风箱"
const FIRST := "跳上炉轨"
const SECOND := "借气上桥"
const WELL := "松开方向起跳"
const CROSS := "向左借轮"
const ROOF := "向右借轮"
const PUMP := 2540.0
const DRAFT := 5325.0
const HEEL := 6640.0
const HEAD := 1212.0
enum { OFF, WET, DRY, MOUTH, TRAM, EAST, WEST }
var _rider: CharacterBody2D
var _lesson: Lesson
var _ground: PackedVector2Array
var _flue: PackedVector2Array
var _tram: PackedVector2Array
var _flow: PackedVector2Array
var _drum: PackedVector2Array
var _crown: PackedVector2Array
var _east: PackedVector2Array
var _west: PackedVector2Array
var _cinders: PackedVector2Array
var _pump: Art
var _vent: Art
var _heel := Gear.new()
var _head := Gear.new()
var _last := Vector2.INF
var _place := OFF
var _flight := OFF
var _charge := 0.0
var _pressing := false
var _vent_time := 0.0
var _from := Vector2.INF
var _heated := false
var _lean := 0.0


func mount(hall, lesson: Lesson) -> void:
	name = "FurnaceLift"
	_rider = hall.rider
	_lesson = lesson
	process_physics_priority = _rider.process_physics_priority + 2
	z_index = -2
	hall.add_child(self)
	_ground = hall.ground
	_flue = Snow.rail_edge(hall.get_node("Flue"))
	_tram = Snow.rail_edge(hall.get_node("Tram"))
	_flow = Snow.rail_edge(hall.get_node("Flow"))
	_drum = Snow.rail_edge(hall.get_node("Drum"))
	_crown = Snow.rail_edge(hall.get_node("SwingArc"))
	_east = Snow.rail_edge(hall.get_node("ColdFlue"))
	_west = Snow.rail_edge(hall.get_node("Refinery"))
	_cinders = Snow.rail_edge(hall.get_node("Cinders"))
	_pump = Art.new()
	add_child(_pump)
	_pump.fit(Land.foot(_ground, PUMP), _pitch(_ground, PUMP),
			Land.foot(_flue, PUMP), _pitch(_flue, PUMP))
	_vent = Art.new()
	add_child(_vent)
	_vent.fit(Land.foot(_ground, DRAFT), _pitch(_ground, DRAFT))
	add_child(_heel)
	_heel.fit(hall, Land.foot(_east, HEEL), -1)
	add_child(_head)
	_head.fit(hall, Land.foot(_west, HEAD), 1)


func _pitch(bed: PackedVector2Array, x: float) -> float:
	return (Land.foot(bed, x + 78) - Land.foot(bed, x - 78)).angle()


func _on(bed: PackedVector2Array, foot: Vector2) -> bool:
	return foot.x >= bed[0].x - 3 and foot.x <= bed[-1].x + 3 \
			and absf(foot.y - Land.foot(bed, foot.x).y) < 9


func _locate(foot: Vector2) -> int:
	if _heated and absf(foot.x - PUMP) < 270:
		if _on(_ground, foot):
			return WET
		if _on(_flue, foot):
			return DRY
	if absf(foot.x - DRAFT) < 233:
		if _on(_ground, foot):
			return MOUTH
		if _on(_tram, foot):
			return TRAM
	if _heated and absf(foot.x - HEEL) < 202 and _on(_east, foot):
		return EAST
	if absf(foot.x - HEAD) < 222 and _on(_west, foot) and _linked():
		return WEST
	return OFF


func _linked() -> bool:
	return GameManager.has_story_flag(RISE) or Gifts.active(Gifts.WHEEL)


func _physics_process(dt: float) -> void:
	if not is_instance_valid(_rider) or not get_parent().view.has_point(_rider.global_position):
		if _last.is_finite():
			_clear()
			_last = Vector2.INF
		return
	var foot := to_local(_rider.global_position) + Vector2.DOWN * 24
	var previous := _last
	_last = foot
	if not _rider.can_link_trail_action(previous, foot):
		_clear()
		return
	_pressing = _rider._brake_started or (_pressing and _rider._brake_held)
	_charge = maxf(0.0, _charge - dt)
	if _rider.is_on_floor():
		_vent_time = 0.0
		if _flight != OFF:
			_land(foot)
		_place = _locate(foot)
		_pedal()
	else:
		if _rider.snow_takeoff and not _rider._is_attacking:
			_takeoff(previous)
		_place = OFF
		if _vent_time > 0.0:
			_catch(dt, foot)
		if _flight == WET and _rider.velocity.y < 0.0:
			# Until the pressure clears the grate, leaning into the
			# jet must not push a quick skier off its far edge.
			var aim := Input.get_axis("move_left", "move_right")
			if aim * _lean < -0.18 or _rider._double_jump_used:
				_lean = 0.0
			if aim * _lean > 0.0:
				_rider.air_drift = _rider.velocity.x - signf(aim) * 256.0
		if _flight == WEST or _flight == EAST:
			# Forward input is relative to the jet. Reverse input,
			# braking and a second jump give steering back immediately.
			var way := 1.0 if _flight == WEST else -1.0
			if not _rider._brake_held and not _rider._double_jump_used \
					and Input.get_axis("move_left", "move_right") * way >= -0.18:
				_rider.air_drift = way * maxf(0.0, way * _rider.velocity.x - 271.0)
		# Warm air rises all the way through the gaps in the roof.
		# A missed jump can cost a tier, even two, but not half a life.
		var steam := (foot.x > 1550 and foot.x < 3940) or (foot.x > 4100 and foot.x < 6580)
		if _flight != OFF or (steam and foot.y > 565):
			_rider.ease_descent(664.0)
	_paint(dt, foot)


func _clear() -> void:
	_place = OFF
	_flight = OFF
	_charge = 0
	_pressing = false
	_vent_time = 0


func _pedal() -> void:
	if _place != WET:
		_charge = 0.0
	match _place:
		WET:
			if _pressing:
				_charge = 0.64
			if _charge > 0 or _rider._parcel_moves.skim_pool(_rider):
				_lesson.suggest(self, "jump", FIRST)
			else:
				_lesson.suggest(self, "brake", BELOW)
		DRY:
			_lesson.suggest(self, "jump", SECOND)
		MOUTH, TRAM:
			_lesson.suggest(self, "jump", WELL)
		EAST:
			_lesson.suggest(self, "jump", CROSS)
		WEST:
			_lesson.suggest(self, "jump", ROOF)


func _takeoff(foot: Vector2) -> void:
	var steer := Input.get_axis("move_left", "move_right")
	var goal: Vector2
	var extra := 65.0
	match _place:
		WET:
			if _charge <= 0.0 and not _rider._brake_started and _rider._parcel_moves.water_takeoff == 0:
				return
			_lean = steer
			goal = Land.foot(_flue, PUMP + steer * 30)
			_pump.hiss(false)
		DRY:
			# Lean west on the return trip to go straight to the
			# lift under the second lamp, east to meet the high bell.
			if steer < -0.2:
				goal = Land.foot(_drum, 1690)
			else:
				goal = Land.foot(_flow, clampf(foot.x + 344 * steer, 2680, 3090))
			_pump.hiss(true)
		MOUTH, TRAM:
			# Let the skier continue across the valley by holding a
			# direction. Releasing it early still catches the rising air.
			_vent_time = 0.23
			_from = foot
			return
		EAST:
			if steer > -0.2:
				return
			_heel.throw_steam()
			goal = Land.foot(_crown, 5440)
			extra = 242.0
		WEST:
			if steer < 0.2:
				return
			_head.throw_steam()
			goal = Land.foot(_cinders, 2660)
			extra = 259.0
		_:
			return
	_flight = _place
	_launch(goal, extra)


func _launch(goal: Vector2, extra: float) -> void:
	var gravity: float = _rider.gravity
	var lift := sqrt(2.0 * gravity * (maxf(_last.y - goal.y, 0.0) + extra))
	var air := (lift + sqrt(lift*lift - 2.0 * gravity * (_last.y - goal.y))) / gravity
	_rider.launch_from_sling(Vector2((goal.x - _last.x) / air, -lift))
	_rider.trail_imprint.take_wind(_rider)
	SoundManager.play_clasp()


func _catch(dt: float, foot: Vector2) -> void:
	_vent_time -= dt
	if _rider.velocity.y >= 0 or _rider._brake_held or absf(foot.x - DRAFT) > 256:
		_vent_time = 0.0
		return
	if absf(Input.get_axis("move_left", "move_right")) > 0.16:
		return
	_vent_time = 0.0
	_flight = MOUTH if _from.y > 2000 else TRAM
	_vent.hiss(false)
	_launch(Land.foot(_crown, DRAFT), 77)


func _land(foot: Vector2) -> void:
	match _flight:
		WET:
			if _on(_flue, foot):
				_lesson.learned(FIRST)
				_lesson.learned(BELOW)
		DRY:
			if _on(_flow, foot) or _on(_drum, foot):
				_lesson.learned(SECOND)
				_rider.warm_runners()
				if not GameManager.has_story_flag(RISE):
					GameManager.set_story_flag(RISE)
					SaveSystem.save_trail_mark(RISE)
					SoundManager.play_home_bell(true)
		EAST:
			if _on(_crown, foot):
				_lesson.learned(CROSS)
		WEST:
			if _on(_cinders, foot):
				_lesson.learned(ROOF)
		MOUTH, TRAM:
			if _on(_crown, foot):
				_lesson.learned(WELL)
	if absf(Input.get_axis("move_left", "move_right")) < 0.18:
		_rider.velocity.x = clampf(_rider.velocity.x, -96, 96)
	_flight = OFF


func _paint(dt: float, foot: Vector2) -> void:
	if foot.distance_squared_to(_heel.position) < 1380.0 * 1380.0:
		_heel.turn(dt, _heated, _place == EAST)
	if foot.distance_squared_to(_head.position) < 1380.0 * 1380.0:
		_head.turn(dt, _linked(), _place == WEST)
	if foot.distance_squared_to(_pump.position) < 1480.0 * 1480.0:
		var waiting := 0.39 if _heated else 0.0
		var hot := 1.0 if _charge > 0 else (0.63 if _place == WET else waiting)
		_pump.wake(dt, hot, 1.0 if _place == DRY else waiting)
	if foot.distance_squared_to(_vent.position) < 1480.0 * 1480.0:
		_vent.wake(dt, 0.83 if _place == MOUTH else 0.42, 0.0)
