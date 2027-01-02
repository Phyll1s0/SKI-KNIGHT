extends Node2D

# A loose spar hangs between the two windmills. Jump from the hollow
# and choose a bank, then launch back from that wheel to thread the gap.
# Both spindles have to receive the silk on snow before it bears weight.
const Wing := preload("res://scripts/effects/CanvasWing.gd")
const Web := preload("res://scripts/effects/LoomWeb.gd")
const Glow := preload("res://scripts/effects/ReflectedLight.gd")
const Gifts := preload("res://scripts/patrol/ParcelGifts.gd")
const Land := preload("res://scripts/patrol/Relief.gd")
const Floor := preload("res://scripts/patrol/SilkFloor.gd")
const Wake := preload("res://scripts/patrol/TrailWake.gd")
const DYES := {"weather_tower": 0, "canvas_gully": 1, "singing_roof": 2, "wake_arch": 3}
const TAKE := "起跳接帆"
const TURN := "折返穿绸"
const STAY := -1
const LOW := 2
var _wing := Wing.new()
var _idle := Wing.new()
var _cloth := Web.new()
var _rider: CharacterBody2D
var _bed: PackedVector2Array
var _decks: Array
var _bridge: Array[CollisionShape2D]
var _wheels: Array[Sprite2D] = []
var _posts := PackedVector2Array()
var _ends := PackedVector2Array()
var _key := ""
var _seat := Vector2.ZERO
var _last := Vector2.INF
var _take := STAY
var _goal := STAY
var _flying := false
var _coast := false
var _reef := false
var _crossing := false
var _air := 0.0
var _age := 0.0
var _soft := 0.0
var _tick := 0.0
var _weave := 0.0
var _flash := 0.0
var _settle := 0.0
var _bank := STAY


static func mark(key: String, side: int) -> String:
	return ("mill_west_" if side == 0 else "mill_east_") + key


static func joined(key: String) -> bool:
	return GameManager.has_story_flag(mark(key, 0)) and GameManager.has_story_flag(mark(key, 1))


static func lay(room: Dictionary) -> void:
	if not DYES.has(room.id):
		return
	var banks: Array = room.run.banks
	var span := PackedVector2Array([banks[0][-1], banks[1][0]])
	# The inactive room's survey and the live moving cloth use the same ends.
	room.ribbons = [{"surface":span, "group":[mark(room.id, 0), mark(room.id, 1)], "required":2}]
	var views: PackedVector2Array = room.get("vistas", PackedVector2Array())
	views.append(span[0].lerp(span[1], 0.5) + Vector2.UP * 212.0)
	room.vistas = views


static func dress(wing) -> void:
	if not DYES.has(wing.route.id):
		return
	var sails := new()
	sails.name = "TwinSails"
	sails._rider = wing.rider
	sails._key = wing.route.id
	sails._bed = wing.ground
	sails._decks = wing.route.run.banks
	sails._seat = Land.foot(wing.ground, wing.route.run.center)
	sails.process_physics_priority = wing.rider.process_physics_priority + 3
	wing.add_child(sails)
	sails._mount(wing)
	preload("res://scripts/patrol/TowerLine.gd").rig(sails)
	preload("res://scripts/patrol/SailPost.gd").hang(sails)


func _mount(wing) -> void:
	# Only the two fast-line windmills feed this crossing. A workshop
	# elsewhere in the same room can have a driven mill of its own.
	for mill: Wake in wing.arch_mills:
		_wheels.append(mill._wheel)
		_posts.append(mill.position)
	_ends = wing.route.ribbons[0].surface
	_bridge = Floor.mount(self, wing.route.ribbons)
	_cloth.attach(self, _ends, DYES[_key])
	add_child(_idle)
	_idle.hoist()
	add_child(_wing)
	_wing.hoist()
	_reset_bridge()
	GameManager.story_flag_changed.connect(_turn)


func survey_crossing(paper, id: String) -> void:
	paper.add_ice(id, _bridge[0])


func _reset_bridge() -> void:
	_weave = 1.0 if joined(_key) else 0.0
	_cloth.visible = _weave == 1.0
	_cloth.scale.x = 1.0
	_bridge[0].disabled = not _cloth.visible
	Floor.support(get_parent(), _bridge)
	_dye()


func _dye() -> void:
	for i in _wheels.size():
		var lit := GameManager.has_story_flag(mark(_key, i))
		_wheels[i].modulate = Color(1.28,1.23,1.04) if lit else Color("#b2c2dc")
	queue_redraw()


func _turn(key: String, enabled: bool) -> void:
	if key != mark(_key, 0) and key != mark(_key, 1):
		return
	if not enabled:
		_reset_bridge()
		return
	_dye()
	if joined(_key):
		_weave = 0.001
		_cloth.visible = true
		_cloth.scale.x = _weave


func _near(foot: Vector2) -> int:
	var reach := 238.0 if Gifts.active(Gifts.KITE) or GameManager.has_story_flag("well_vane_part") else 169.0
	if absf(foot.x - _seat.x) < reach and absf(foot.y - Land.foot(_bed, foot.x).y) < 10:
		return LOW
	for i in _posts.size():
		if absf(foot.x - _posts[i].x) < reach and absf(foot.y - Land.foot(_decks[i], foot.x).y) < 11:
			return i
	return STAY


func _physics_process(dt: float) -> void:
	if not is_instance_valid(_rider):
		return
	var foot := to_local(_rider.global_position) + Vector2.DOWN * 24
	var live: bool = _rider.can_link_trail_action(_last, foot)
	_last = foot
	var near := absf(foot.x - _seat.x) < 1590
	if _key == "weather_tower":
		$SailPost.rim(dt, foot, live)
	if not live or not near:
		_flying = false
		_take = STAY
		_soft = 0.0
		_settle = 0.0
	if not near and (_weave == 0 or _weave == 1):
		if _wing._spar.visible:
			_wing.fold()
		return
	_tick = fposmod(_tick + dt, TAU * 4.0)
	_flash = maxf(0.0, _flash - dt)
	var steer := Input.get_axis("move_left","move_right")
	if _rider.is_on_floor():
		_take = _near(foot) if live and near else STAY
		if _flying and _goal != STAY and _take == _goal:
			_tie(_goal, TURN if _crossing else TAKE)
			# Give the skier time to read the return stroke and reach
			# for the handle even with a direction still held at touchdown.
			if _key == "weather_tower" and GameManager.has_story_flag("wind_pivot_free"):
				_bank = _goal
				_settle = 0.47
		if _settle > 0.0:
			if _take != _bank or steer * (1 if _bank == 0 else -1) > 0.12:
				_settle = 0.0
			else:
				_settle -= dt
				_rider.velocity.x = clampf(_rider.velocity.x, -119.0, 119.0)
		if _flying and absf(steer) < 0.18:
			_rider.velocity.x = clampf(_rider.velocity.x, -96, 96)
		_flying = false
		_soft = 0.0
		if _take == LOW:
			get_parent().world.lesson.suggest(self, "jump", TAKE)
		elif _take != STAY and not joined(_key):
			get_parent().world.lesson.suggest(self, "jump", TURN)
	elif live and near:
		_settle = 0.0
		if _flying:
			_glide(dt, foot, steer)
		elif _take != STAY and _rider.snow_takeoff and not _rider._is_attacking:
			_rise(foot, steer)
		_take = STAY
		if _soft > 0.0:
			_soft -= dt
			_rider.ease_descent(455)
			if _reef and _rider._brake_held:
				_rider.velocity.x = move_toward(_rider.velocity.x, 0.0, 2760.0 * dt)
	_pose(dt, foot)


func _tie(side: int, move: String) -> void:
	var flag := mark(_key, side)
	get_parent().world.lesson.learned(move)
	if GameManager.has_story_flag(flag):
		return
	_flash = 0.68
	GameManager.set_story_flag(flag)
	if joined(_key):
		_rider.warm_runners()
		SoundManager.play_home_bell(true)
	else:
		SoundManager.play_clasp()
	SaveSystem.save_trail_mark(flag)


# Grant the map the same apex and flight time as the live crossing.
func _throw(rise: float, crossing: bool) -> Vector2:
	var margin := 188.0 if crossing else 138.0
	var g: float = _rider.gravity
	var lift := sqrt(2.0 * g * maxf(67.0, rise + margin))
	return Vector2(lift, (lift + sqrt(2.0 * g * margin)) / g)


func over_gap(bank: int) -> PackedVector2Array:
	var start := _posts[bank]
	var land := _posts[1 - bank]
	var arc := _throw(start.y - land.y, true)
	var path := PackedVector2Array()
	for i in 21:
		var t := arc.y * i / 20.0
		var at := Vector2(lerpf(start.x, land.x, i / 20.0), start.y + (0.5 * _rider.gravity * t - arc.x) * t)
		path.append(to_global(at))
	return path


func _rise(foot: Vector2, steer: float) -> void:
	_crossing = _take != LOW
	if _crossing:
		if (1.0 if _take == 0 else -1.0) * steer < 0.2:
			return
		_goal = 1 - _take
	else:
		_goal = STAY if absf(steer) < 0.18 else int(steer > 0)
		if _goal == STAY and absf(_rider.velocity.x) > 120:
			_goal = int(_rider.velocity.x > 0)
	_flying = true
	_coast = not _rider._brake_held
	_reef = false
	_age = 0.0
	var target := _posts[_goal] if _goal != STAY else _ends[0].lerp(_ends[1], 0.5)
	# Crossing hands below the arch should still leave enough height for
	# the taller bank, even if the first push was toward the lower wheel.
	if not _crossing:
		target.y = minf(_posts[0].y, _posts[1].y)
	var arc := _throw(foot.y - target.y, _crossing)
	_air = arc.y
	_soft = _air + 1.66
	_rider.launch_from_sling(Vector2((target.x - foot.x) / _air, -arc.x))
	_rider.trail_imprint.take_wind(_rider)
	SoundManager.play_clasp()


func _glide(dt: float, foot: Vector2, steer: float) -> void:
	_age += dt
	_coast = _coast or not _rider._brake_held
	# Only a jump from below gets to choose either landing. On the
	# return trip a countersteer, fresh brake or second jump lets go.
	if not _crossing and _age < (0.65 if _goal == STAY else 0.41) and absf(steer) > 0.22:
		var next := int(steer > 0)
		if next != _goal and steer * _rider.velocity.x < 0.0:
			_rider.velocity.x *= 0.38
		_goal = next
	var backwards := _goal != STAY and (1 if _goal == 0 else -1) * steer > 0.23
	_reef = _coast and _rider._brake_held
	if _reef or backwards or Input.is_action_just_pressed("jump") \
			or _rider._is_attacking or _age >= _air + 0.4:
		if backwards:
			_rider.velocity.x *= 0.32
		_flying = false
		return
	var aim: float = _seat.x if _goal == STAY else _posts[_goal].x
	var run := clampf((aim - foot.x) / maxf(0.14, _air - _age), -850, 850)
	_rider.velocity.x = move_toward(_rider.velocity.x, run, 3480 * dt)


func _pose(dt: float, foot: Vector2) -> void:
	if _weave > 0 and _weave < 1:
		_weave = minf(_weave + dt / 0.46, 1.0)
		_cloth.scale.x = smoothstep(0.0, 1.0, _weave)
		if _weave == 1:
			_bridge[0].disabled = false
			Floor.support(get_parent(), _bridge)
	if _cloth.visible:
		var crossing := _rider.is_on_floor() and Floor.which(_bridge, to_global(foot)) >= 0
		_cloth.flutter(dt, foot.x, maxf(_flash, 0.8 if crossing else 0.0))
	# Let the suspended canopy furl while the handheld one fills. A
	# landing on a distant bank should not snap the rig back to the gap.
	var rest := _seat + Vector2(10 * sin(_tick * 2), -91 + 6 * cos(_tick * 3))
	_idle.modulate.a = move_toward(_idle.modulate.a, 0.0 if _flying else 1.0, dt * 6.3)
	_idle.trim(dt, rest if _idle.modulate.a > 0.0 else Vector2.INF, Vector2.ZERO, false, 0)
	var hand := to_local(_rider.hold_bar()) if _flying else Vector2.INF
	_wing.trim(dt, hand, _rider.velocity, false, _rider._facing)
	queue_redraw()


func _draw() -> void:
	for i in _posts.size():
		var hub := to_local(_wheels[i].global_position)
		if GameManager.has_story_flag(mark(_key, i)):
			Glow.glow(self, hub, Vector2(81,81), Color(1.0,0.69,0.23,0.24 + _flash * 0.54))
			var edge := _ends[i]
			var rope := PackedVector2Array([hub, hub.lerp(edge, 0.5) + Vector2.DOWN * 31, edge])
			draw_polyline(rope, Color("#564156"), 4.0, true)
			draw_polyline(rope, Color("#ffd58d"), 1.7, true)
		elif _flying and i == _goal:
			Glow.glow(self, hub, Vector2(91,91), Color("#9cfff599"))
	if _idle._spar.visible:
		var eye := _idle._spar.position + Vector2.UP * 26
		for side in _ends:
			draw_line(side, eye, Color(Color("#835337"), _idle.modulate.a), 2.2, true)
			draw_line(side, eye, Color(Color("#ffcf86"), _idle.modulate.a), 1.0, true)
