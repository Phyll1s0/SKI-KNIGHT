extends Node2D

# The hammer frees the wheel at the foot of the anvil. Its low route
# remains skiable whether or not the foundry has been lit.
const Land := preload("res://scripts/patrol/Relief.gd")
const Gifts := preload("res://scripts/patrol/ParcelGifts.gd")
const Patch := preload("res://scripts/patrol/SnowPatch.gd")
const Flower := preload("res://scripts/patrol/LotusLift.gd")
const Hammer := preload("res://scripts/effects/SkyEngine.gd")
const Gong := preload("res://scripts/effects/RollingGong.gd")
const JOB := "sun_knocker"
const WIN := "sun_echo"
const SONG := ["sun_crest", "sun_trough"]
const WEST := 14839.0
const EAST := 18532.0
const RADIUS := 57.0
const HALF := 126.0
const NOTES := [Vector2(16060, -253), Vector2(17388, -271)]

var _rider: CharacterBody2D
var _snow: PackedVector2Array
var _wheel := AnimatableBody2D.new()
var _plate := CollisionShape2D.new()
var _art := Gong.new()
var _hop := preload("res://scripts/patrol/CarriageJump.gd").new()
var _taps := PackedVector2Array()
var _roll := WEST
var _speed := 0.0
var _rollout := -1.0
var _foot_x := 0.0
var _tether := 0.0
var _away := 0.0
var _wait := 0.0
var _running := false
var _returning := false
var _seat := false
var _hot := false
var _ember := false
var _asked := false
var _stop := -1
var _offered := [false, false]


static func lay(room: Dictionary) -> void:
	if room.id != "sun_tapper":
		return
	var frames: PackedVector2Array = room.get("vistas", PackedVector2Array())
	for note in NOTES:
		frames.append(Land.foot(room.ground, note.x) + Vector2(0, note.y - 125))
	room.vistas = frames


static func dress(wing) -> void:
	if wing.route.id != "sun_tapper":
		return
	var ride := new()
	ride.name = "HammerRide"
	ride._rider = wing.rider
	ride._snow = wing.ground
	ride.process_physics_priority = wing.rider.process_physics_priority + 1
	ride.z_index = -2
	wing.add_child(ride)
	ride._build(wing)


func _build(wing) -> void:
	_hot = GameManager.has_story_flag(JOB)
	_ember = GameManager.has_story_flag(Flower.WIN)
	var shape := RectangleShape2D.new()
	shape.size = Vector2(HALF * 2, 14)
	_plate.shape = shape
	_plate.position.y = 7
	_plate.one_way_collision = true
	_plate.one_way_collision_margin = 6
	_plate.disabled = not _hot
	_wheel.position = _position_at(WEST)
	_wheel.add_child(_plate)
	add_child(_art)
	add_child(_wheel)
	wing.lamps.append(_wheel)
	for note in NOTES:
		_taps.append(Land.foot(_snow, note.x) + Vector2(0, note.y))
	_art.fit(_wheel, RADIUS, HALF, _taps, wing.marks[JOB].position + Vector2.UP * 73)
	for i in SONG.size():
		_art.tune(i, GameManager.has_story_flag(SONG[i]))
	if GameManager.has_story_flag(WIN):
		_chill()
	_art.turn(1.0, _hot, 0.0, false, _ember)
	GameManager.story_flag_changed.connect(_changed)
	set_physics_process(_hot)


func _changed(key: String, active: bool) -> void:
	if key == JOB and active and not _hot:
		_rollout = 0.0
		set_physics_process(true)
	elif key == Flower.WIN:
		_ember = active


func survey_crossing(paper, id: String) -> void:
	paper.add_rocker(id, _plate, HALF)


func _position_at(x: float) -> Vector2:
	# The tyre follows the tangent, including the two shoulders of the
	# hollow. The footboard hangs from the axle and stays level.
	var y := Land.foot(_snow, x).y - RADIUS
	for dx in [-24.0, -12.0, 12.0, 24.0]:
		y = minf(y, Land.foot(_snow, x + dx).y - sqrt(RADIUS * RADIUS - dx * dx))
	return Vector2(x, y - RADIUS)


func _physics_process(dt: float) -> void:
	if not is_instance_valid(_rider):
		return
	var foot := to_local(_rider.global_position) + Vector2.DOWN * 24
	if not _hot:
		_rollout += dt
		var launch := clampf((_rollout - Hammer.STRIKE) / 0.75, 0, 1)
		_art.fly(launch)
		if launch == 1.0:
			_hot = true
			_plate.disabled = false
	if not _running and _hot and (foot.x < WEST - 1510 or foot.x > EAST + 1170):
		return
	var live: bool = _hot and _rider.can_take_trail_action()
	if _seat and live:
		_hop.check_seam(_rider, _wheel, HALF * 2.0)
	var left := _wheel.position
	var gap := foot - left
	var on: bool = live and _rider.is_on_floor() and absf(gap.x) < HALF + 9 and absf(gap.y) < 10.0
	if on:
		_foot_x = clampf(gap.x, -HALF, HALF)
		_tether = 2.36
		if not _running and not _seat:
			_running = true
			_wait = 0.51
			SoundManager.play_clasp()
		_away = 0
	elif not live or _rider.is_on_floor():
		_tether = 0
	elif _tether > 0:
		_tether = maxf(0, _tether - dt)
		_rider.ease_descent(515)
	if _running and not on:
		_away += dt
	if live and not _asked and not _running and absf(gap.x) < 485 and TrailOptions.values.input_hints:
		_asked = true
		var hud: Node = get_parent().world.get_node_or_null("HUD")
		if hud and not GameManager.has_story_flag(WIN):
			hud.show_echo("跳上铜轮，松开方向。遇红钟再跳。")
	var spin := 0.0
	if _running:
		_roll_on(dt, on)
		var next := _position_at(_roll)
		spin = left.distance_to(next) / dt * signf(next.x - left.x)
		_wheel.position = next
	_hop.follow(_rider, _speed, _tether > 0, _seat, on)
	_seat = on
	if live and _hop.aloft:
		_chime()
	_art.turn(dt, _hot, spin, _stop >= 0, _ember)


func _roll_on(dt: float, aboard: bool) -> void:
	# Park for the exit. Do not take a resting passenger back down the
	# hill. A lean west while braking asks for the return trip.
	if not _returning and _roll >= EAST and aboard:
		if not _rider._brake_held or Input.get_axis("move_left", "move_right") > -0.55:
			return
	if not _returning and (_away > 1.56 or _roll >= EAST):
		_returning = true
		_stop = -1
		_wait = 0.59
		_speed = 0
	if _wait > 0:
		_wait -= dt
		return
	_stop = -1
	var left := _roll - WEST if _returning else EAST - _roll
	var pace := 412.0
	var extra := -1
	for i in _taps.size():
		var ahead := _taps[i].x - _roll - _foot_x
		if not _returning and absf(ahead) < 410.0:
			pace = minf(pace, 325)
			if _ember and not _offered[i] and ahead >= 0 and not GameManager.has_story_flag(SONG[i]):
				left = minf(left, ahead)
				extra = i
	if aboard and _rider._brake_held and Gifts.active(Gifts.WHEEL):
		pace = minf(pace, 211)
	var way := -1.0 if _returning else 1.0
	var target := minf(pace, sqrt(2.0 * 617 * maxf(0, left)))
	_speed = move_toward(_speed, way * target, dt * 617.0)
	var step := minf(left, absf(_speed) * dt)
	_roll += way * step
	if step < left:
		return
	_speed = 0
	if _returning:
		_roll = WEST
		_returning = false
		_running = false
		_offered.fill(false)
	elif extra >= 0:
		_stop = extra
		_offered[extra] = true
		_wait = 0.88


func _chime() -> void:
	for i in _taps.size():
		var gap: Vector2 = _rider.global_position + Vector2.UP * 9 - _art.mouth(i)
		if absf(gap.x) > 65 or absf(gap.y) > 58 or not _art.ready_to_strike(i):
			continue
		_art.call_bell(i)
		SoundManager.play_home_bell(i == 1)
		if _stop == i:
			_wait = minf(_wait, 0.19)
		if GameManager.has_story_flag(SONG[i]):
			continue
		GameManager.set_story_flag(SONG[i])
		if GameManager.has_story_flag(SONG[1 - i]):
			GameManager.set_story_flag(WIN)
			_rider.warm_runners()
			_chill()
			var hud: Node = get_parent().world.get_node_or_null("HUD")
			if hud:
				hud.show_echo("回声沿着水道传到火轮中轴。", "两声钟")
		SaveSystem.save()


func _chill() -> void:
	for bank in _rider.snow_patches:
		if bank.get_parent() == get_parent() and bank.kind == Patch.SLUSH \
				and bank.position.x > WEST and bank.position.x < EAST:
			bank.kind = Patch.TRACK
			bank.queue_redraw()
