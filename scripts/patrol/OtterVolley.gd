extends Node2D

# The otter serves from the lower bank. Parry the cork to ring the bell,
# then take off from its wake. There is no hitbox on the otter or the cork.
const Land := preload("res://scripts/patrol/Relief.gd")
const Blade := preload("res://scripts/systems/ChoirBrass.gd")
const Gifts := preload("res://scripts/patrol/ParcelGifts.gd")
const Rig := preload("res://scripts/effects/FloatBell.gd")
const BANKS := {"boot_point": 12770, "signal_hill": 9520, "rime_flume": 23265, "moor_line": 22996}
const SERVE := "挥回浮球"
const LEAP := "借水上桥"
enum { WAIT, TOSS, SKIP, SEND, RING, MISS, REST }

var _rider: CharacterBody2D
var _rig := Rig.new()
var _roof: PackedVector2Array
var _way := 1
var _next_side := 1
var _phase := WAIT
var _time := 0.0
var _last := Vector2.INF
var _orb := Vector2.INF
var _catch := Vector2.ZERO
var _launch := false
var _planted := false
var _float := false
var _descent := 0.0


static func dress(wing) -> void:
	if not BANKS.has(wing.route.id):
		return
	var x: float = BANKS[wing.route.id]
	for deck: Dictionary in wing.route.decks:
		var rail: PackedVector2Array = deck.surface
		if rail[0].x > x or rail[-1].x < x:
			continue
		var bank := new()
		bank.name = "OtterVolley"
		bank.position = Land.foot(wing.ground, x)
		bank._roof = rail
		bank._rider = wing.rider
		bank.z_index = -1
		bank.process_physics_priority = wing.rider.process_physics_priority + 2
		wing.add_child(bank)
		bank.add_child(bank._rig)
		bank._rig.stream(wing.ground, bank.position)
		bank._reset()
		return


func _ground(x: float) -> Vector2:
	return Land.foot(get_parent().ground, position.x + x) - position


func _set_phase(phase: int) -> void:
	_phase = phase
	_time = 0.0


func _reset() -> void:
	_set_phase(WAIT)
	_launch = false
	_planted = false
	_float = false
	_descent = 0.0
	_orb = Vector2.INF
	_rig.clear()


func _physics_process(dt: float) -> void:
	if not is_instance_valid(_rider):
		return
	var foot := to_local(_rider.global_position) + Vector2.DOWN * 24
	var live: bool = _rider.can_link_trail_action(_last, foot, 90)
	_last = foot
	visible = absf(foot.x) < 1720
	if not live or not visible or absf(foot.x) > 940:
		if _phase != WAIT or _descent > 0.0:
			_reset()
	if not visible:
		return
	if _descent > 0.0:
		if _rider.is_on_floor():
			_descent = 0.0
			var x := foot.x + position.x
			if _phase == RING and absf(position.y + foot.y - Land.foot(_roof, x).y) < 9:
				_rider.warm_runners()
		else:
			_descent -= dt
			_rider.ease_descent(535)
	var bottom := _ground(foot.x).y - foot.y
	_time = minf(_time + dt, 8.0)
	if _phase == WAIT and absf(foot.x) > 210:
		_way = 1 if foot.x < 0 else -1
		if live and bottom < 42 and absf(foot.x) < 670 and _rider.velocity.x * _way > 36:
			_set_phase(TOSS)
			SoundManager.play_clasp()
	if _phase != WAIT:
		_serve(foot)
		_spring(foot, bottom)
	_paint()


func _serve(foot: Vector2) -> void:
	var lesson = get_parent().world.lesson
	match _phase:
		TOSS:
			if _time >= 0.215:
				_orb = _ground(-167 * _way) + Vector2.UP * 54
				_set_phase(SKIP)
			else:
				lesson.suggest(self, "attack", SERVE)
		SKIP:
			var x := -(167.0 + 374.0 * _time) * _way
			var turn := fposmod(_time + 0.23, 0.52) / 0.52
			var rise := lerpf(39, 13, smoothstep(0.05, 0.44, _time))
			_orb = _ground(x) - Vector2(0, 15 + 4.0 * turn * (1.0 - turn) * rise)
			var gap := (_orb.x - foot.x) * _way
			if gap > 0.0:
				lesson.suggest(self, "attack", SERVE)
			if gap >= 14.0 and _rider._strike_facing == _way \
					and Blade.cut_reaches(_rider, to_global(_orb), Vector2(14,14)):
				_catch = _orb
				_rider.meet_steel(to_global(_orb), Vector2(_way, -0.28))
				lesson.learned(SERVE)
				_set_phase(SEND)
			elif gap < -35.0 or _time > 1.58:
				_catch = _orb
				_set_phase(MISS)
		SEND:
			var p := minf(_time / 0.235, 1.0)
			_orb = _catch.lerp(Rig.STRIKE, p) - Vector2(0, sin(p * PI) * 34)
			if p >= 1.0:
				_set_phase(RING)
				SoundManager.play_home_bell(false)
		RING:
			if _time < 0.42:
				_orb = Rig.STRIKE.lerp(_ground(_way * 86) + Vector2.UP * 15, _time / 0.42)
			else:
				var p := clampf((_time - 0.42) / 0.52, 0, 1)
				_orb = _ground(_way * lerpf(86, 210, p)) - Vector2(0, 15 + p * 29 + sin(PI * p) * 37)
			if _time > 2.9:
				_retrieve(foot)
		MISS:
			_orb = _catch.lerp(_ground(_catch.x - _way * 125), _time * 2.4) if _time < 0.415 else Vector2.INF
			if _time > 2.2:
				_retrieve(foot)
		REST:
			if _time > 0.84 and _descent <= 0.0:
				_way = _next_side
				_reset()


func _retrieve(foot: Vector2) -> void:
	_next_side = -1 if foot.x > 0 else 1
	_set_phase(REST)


func _spring(foot: Vector2, bottom: float) -> void:
	# A refitted suit can skim even the small splash of a missed return.
	_float = _phase == MISS and Gifts.active(Gifts.FLOAT_RING)
	# A skier who anticipates the note can leave the snow a few ticks early.
	if _phase == SEND and _time >= 0.1 and _rider.is_on_floor():
		_planted = absf(bottom) < 18 and absf(foot.x) < 307
		return
	if _phase == SEND and _planted:
		return
	if _launch or (_phase != RING and not _float) or absf(foot.x) > (124.0 if _float else 265.0):
		_planted = false
		return
	if _rider.is_on_floor():
		_planted = absf(bottom) < 18
		if _planted:
			get_parent().world.lesson.suggest(self, "jump", LEAP)
		return
	if not _planted or not Input.is_action_pressed("jump") or _rider.velocity.y > -390.0:
		_planted = false
		return
	_launch = true
	_descent = 2.0
	get_parent().world.lesson.learned(LEAP)
	var over := Land.foot(_roof, position.x + foot.x).y
	# Let some forward speed turn into lift. Leave room to ski down the
	# bridge even on the shorter side after a late, full-speed takeoff.
	var x := position.x + foot.x
	var left := maxf(220, (x - _roof[0].x - 274) / 1.5)
	var right := maxf(220, (_roof[-1].x - x - 274) / 1.5)
	_rider.velocity.x = clampf(_rider.velocity.x, -left, right)
	var lift := position.y + foot.y - over + 58.0
	_rider.velocity.y = -sqrt(2.0 * _rider.gravity * lift)
	_rider._wind_foot = Vector2.INF
	SoundManager.play_landing_snow(0.9)


func _paint() -> void:
	var paw := 137.0
	var cel := 8
	var ball := _orb
	var spin := 0.0
	var skid := 0.0
	var height := 0.0
	var face := -_way
	if _phase == WAIT or _phase == TOSS:
		cel = 9 if _phase == TOSS else 8
		ball = _ground(-paw * _way) + Vector2(-25 * _way, -44 if cel == 9 else -29)
	elif _phase == SKIP and _time < 0.2:
		cel = 10
	elif _phase == RING or _phase == MISS or _phase == REST:
		# Slip under the bell, bound after the cork and paddle back with it.
		var t := 1.0 if _phase == REST else minf(_time, 1.0)
		var p := smoothstep(0.0, 0.93, t)
		face = _way
		paw = 137 - 372 * p
		skid = sin(PI * p)
		cel = mini(3, int(p * 4))
		if _phase == RING and t >= 0.26 and t < 0.87:
			var air := (t - 0.26) / 0.61
			height = 69.0 * 4 * air * (1.0 - air)
			skid *= 1.0 - height / 69.0
			cel = 4 + mini(3, int(air * 4))
		if t >= 0.94:
			cel = 9
			face = -_way
			if _phase == REST:
				var home := smoothstep(0, 0.84, _time)
				paw = lerpf(-235, 137 * _next_side * _way, home)
				cel = 8
			ball = _ground(-paw * _way) + Vector2(-25 * _way, -29 if cel == 8 else -44)
	else:
		cel = 11
	var at := _ground(-paw * _way)
	var tilt := (_ground(at.x + 20) - _ground(at.x - 20)).angle()
	if _phase in [SKIP, SEND, MISS, RING] and _time < 0.94:
		spin = _time * _way * (14 if _phase == SEND else -8)
	var echo := maxf(0.0, 1.0 - _time / 2.9) if _phase == RING else 0.0
	_rig.play(at, face, cel, tilt, ball, spin, 0.55 if _float else echo, echo, skid, height)
