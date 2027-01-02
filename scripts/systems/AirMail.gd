extends Node2D

# A fallen letter floats before it flies. A fresh jump can get the
# writer back to the post. Once the mill has made a swallow, the flock
# knows how to carry one gap further in the same row of rooftops.
const Banks := preload("res://scripts/systems/GalleryLandings.gd")
const Press := preload("res://scripts/patrol/PressLetter.gd")
const Flock := preload("res://scripts/effects/PostFlock.gd")
const Draft := preload("res://scripts/systems/WindColumn.gd")
const HOME := "踏燕回桥"
const NEXT := "踏燕过桥"
const EMPTY := Banks.FREE
var _banks := Banks.new()
var _lesson := Banks.Lesson.new()
var _rider: CharacterBody2D
var _birds: Flock
var _last := Vector2.INF
var _seat := Vector2.ZERO
var _takeoff := EMPTY
var _across := EMPTY
var _target := EMPTY
var _way := 1
var _carry := 0.0
var _beat := 0.0
var _tail := 0.0
var _steer := 0.0


func open(post, names: Array) -> void:
	name = "AirMail"
	_rider = post.rider
	_lesson.name = "PostLesson"
	post.world.add_child(_lesson)
	_banks.survey(post, names, _lesson)
	for child in post.get_children():
		if child is Draft:
			child.under_tow = _flying
	process_physics_priority = _rider.process_physics_priority + 4
	post.add_child(self)
	_birds = Flock.perch(self, 5, 1.16)
	_birds.hide()


func _flying(body: CharacterBody2D) -> bool:
	return _carry > 0.0 and _rider == body


func _clear() -> void:
	_takeoff = EMPTY
	_across = EMPTY
	_target = EMPTY
	_beat = 0.0
	_carry = 0.0


func _physics_process(dt: float) -> void:
	if not is_instance_valid(_rider) or not get_parent().view.has_point(_rider.global_position):
		if _last.is_finite():
			_last = Vector2.INF
			_tail = 0.0
			_clear()
			_birds.hide()
		return
	var foot := to_local(_rider.global_position) + Vector2.DOWN * 24
	var previous := _last
	var live: bool = _rider.can_link_trail_action(previous, foot)
	_last = foot
	if not live:
		_clear()
		_tail = 0
		_birds.hide()
		return
	if _rider.is_on_floor():
		var deck := _banks.at_foot(foot, previous)
		if _beat > 0:
			_touch_down(deck)
		_clear()
		_takeoff = deck
		_seat = foot
	elif _takeoff != EMPTY:
		if _beat <= 0 and _rider.velocity.y >= 0.0 and (foot.y > _seat.y + 127 or _rider.velocity.y > 610):
			_gather()
		if _beat > 0:
			_wing(foot, dt)
			return
	if _tail > 0:
		_tail = maxf(_tail - dt, 0)
		_birds.modulate.a = smoothstep(0, 0.47, _tail)
		_birds.wheel(dt, _birds.position + Vector2(_birds.turning * 326, -204) * dt, 1, -0.27)
		if _tail <= 0:
			_birds.hide()


func _gather() -> void:
	var rail := _banks.rails[_takeoff]
	_way = 1 if _seat.x >= (rail[0].x + rail[-1].x) * 0.5 else -1
	var lip := rail[-1] if _way > 0 else rail[0]
	var sent := GameManager.has_story_flag(Press.mark(get_parent().BRANCH))
	var next := _takeoff + _way
	if sent and next >= 0 and next < _banks.rails.size() and absf(_seat.y - lip.y) < 146:
		var edge := _banks.rails[next]
		var far := edge[0] if _way > 0 else edge[-1]
		if absf(far.x - lip.x) <= 385 and absf(far.y - lip.y) <= 150:
			_across = next
	_tail = 0
	_beat = 0.001
	_birds.show()
	_birds.turning = _way
	for i in _birds.get_child_count():
		_birds.get_child(i).visible = sent or i < 2


func _wing(foot: Vector2, dt: float) -> void:
	_beat += dt
	var lean := Input.get_axis("move_left", "move_right")
	# Give the skier time to step, then let the flock coast down to
	# the valley. Never hold the approach to a lower landing open.
	_rider.ease_descent(lerpf(402.0, 641.0, smoothstep(495.0, 760.0, foot.y - _seat.y)))
	var boarding := _target == EMPTY
	if boarding and foot.y < _seat.y + 540 and not _rider._is_attacking:
		var out: bool = _across != EMPTY and lean * _way >= -0.22 and not _rider._brake_held
		_lesson.suggest(self, "jump", NEXT if out else HOME)
		if Input.is_action_just_pressed("jump") or (_beat < 0.05 and _rider._jump_buffer_timer > 0.0):
			_take_wing(foot, lean, out)
	if _carry > 0:
		_carry -= dt
		if not boarding and (_rider._brake_started or (absf(lean) > 0.2 and lean * _steer <= 0)):
			_carry = 0
		elif absf(lean) > 0.2:
			_rider.air_drift = _rider.velocity.x - signf(lean) * 263.0
	var opened := smoothstep(0, 0.15, _beat)
	_birds.modulate.a = opened
	var toes := to_local(_rider.ski_binding()) + Vector2(-6 * _birds.turning, 7 + (1.0 - opened) * 54)
	_birds.carry(dt, toes, 0.5 + 0.5 * opened, clampf(_rider.velocity.y / 2570.0, -0.35, 0.14))


func _take_wing(foot: Vector2, lean: float, out: bool) -> void:
	_target = _across if out else _takeoff
	var way := _way if out else -_way
	var goal := _banks.clear_landing(_target, way, 216)
	var gravity: float = _rider.gravity
	var apex := minf(foot.y, goal.y) - 68.0
	var lift := sqrt(2.0 * gravity * (foot.y - apex))
	var time := (lift + sqrt(2.0 * gravity * (goal.y - apex))) / gravity
	_carry = time + 0.28
	_steer = lean
	_birds.turning = way
	_rider.launch_from_sling(Vector2((goal.x - foot.x) / time, -lift))
	SoundManager.play_page()


func _touch_down(deck: int) -> void:
	_tail = 0.5
	if deck == EMPTY or _target != deck:
		return
	_lesson.learned(NEXT if _target == _across else HOME)
	if absf(Input.get_axis("move_left", "move_right")) < 0.2:
		_rider.velocity.x = 0
		_rider.hold_at_station()
	if _target == _across:
		_rider.warm_runners()
