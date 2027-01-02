extends Node2D

# The two pairs flank the portrait. Real contact with both tassels in
# one flight rings a pair. No solid rail or forced turn on the road below.
signal pair_rung(pair: int)
const Land := preload("res://scripts/patrol/Relief.gd")
const Album := preload("res://scripts/systems/RidgeAlbum.gd")
const Glow := preload("res://scripts/effects/ReflectedLight.gd")
const Post := preload("res://scripts/effects/DoorLight.gd")
const SHEET := preload("res://assets/generated/foregrounds/solstice_camera.png")
const GATES := [5800, 8320]
const REACH := 129.0
const RIG := 0.506
const PIN := Vector2(627, 840)
const HIGH := Color("#fff2b5")
const COLD := Color("#9ee7ff")
const PAIR := "跃过双钟"
const SAIL := "长跳到镜前"
const Book := preload("res://scripts/patrol/PassBook.gd")
var _rider: CharacterBody2D
var _road: PackedVector2Array
var _feet := PackedVector2Array()
var _cords := PackedVector2Array()
var _bells: Array[Sprite2D] = []
var _peaks := PackedFloat32Array([0, 0, 0, 0])
var _impulse := PackedFloat32Array([0, 0, 0, 0])
var _lit := [false, false]
var _last := Vector2.INF
var _clock := 0.0
var _toward := 0
var _gate := -1
var _beat := 0
var _air := 0.0
var _speed := 0.0
var _target := Vector2.INF
var _mirror: Vector2
var _plate: Vector2
var _coffer: Vector2


func mount(wing, lens: Vector2) -> void:
	name = "BellGlide"
	_road = wing.ground
	_rider = wing.rider
	_mirror = lens
	var seat: Vector2 = wing.marks.plate_lune.position
	_plate = Land.foot(Book.support(wing.route, seat), seat.x - 19)
	_coffer = Land.foot(_road, wing.marks.twin_moon_eye.position.x + 48)
	process_physics_priority = _rider.process_physics_priority + 2
	z_index = -5
	wing.add_child(self)
	for i in GATES.size():
		_lit[i] = GameManager.has_story_flag(Album.CHIMES[i])
		var low := Land.foot(_road, GATES[i]) + Vector2.UP * 213.0
		_feet.append(low)
		var line := low + Vector2.UP * 221
		_hang(Rect2(6, 803, 1242, 54), PIN, line)
		for sign_x in [-1, 1]:
			var x: float = low.x + sign_x * 298
			var foot := Land.foot(_road, x) + Vector2.DOWN * 2
			var pole := Post.piece(self, Post.MAST, foot, (foot.y - line.y + 26) * 1.034)
			pole.scale.x *= sign_x * 0.49
			pole.modulate = Color("#8e9acd")
			var hinge := Vector2(372 if sign_x < 0 else 882, 856)
			var bell := _hang(Rect2(hinge.x - 171, 855, 342, 399), hinge, line)
			_bells.append(bell)
			_cords.append(low + Vector2(sign_x * REACH, -43))


func _hang(region: Rect2, pivot: Vector2, line: Vector2) -> Sprite2D:
	var item := Sprite2D.new()
	item.texture = SHEET
	item.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	item.region_enabled = true
	item.region_filter_clip_enabled = true
	item.region_rect = region
	item.centered = false
	item.offset = region.position - pivot
	item.scale = Vector2.ONE * RIG
	item.position = line + (pivot - PIN) * RIG
	add_child(item)
	return item


func _physics_process(dt: float) -> void:
	var foot := to_local(_rider.global_position) + Vector2.DOWN * 24
	var from := _last
	_last = foot
	if not _rider.can_link_trail_action(from, foot) or foot.x < 2850 or foot.x > 10120:
		_end()
		return
	if _rider.is_on_floor():
		if _target.is_finite() and not _rider._double_jump_used \
				and absf(_target.x - foot.x) < 113 and absf(_target.y - foot.y) < 24:
			_rider.velocity.x *= 0.11
		_end()
		_hint(foot)
	elif _rider.snow_takeoff:
		_start(from, foot, dt)
	elif _air > 0:
		_follow(foot, dt)
	if foot.x > 3890 and foot.x < 10320:
		_clock = fposmod(_clock + dt * 4.6, TAU)
		for i in _peaks.size():
			_peaks[i] = maxf(_peaks[i] - dt * 1.16, 0)
			# Swing from the eye on the fixed span. A fresh hit may
			# arrive from either direction before the other bell rests.
			var arc := sin((1.0 - _peaks[i]) * TAU * 2.15)
			_bells[i].rotation = _impulse[i] * arc * _peaks[i] * _peaks[i]
			var tint := Color.WHITE if _lit[i / 2] else Color("#96a6cc")
			_bells[i].modulate = tint.lerp(Color(1.5, 1.35, 1.04), _peaks[i])
		queue_redraw()


func _end() -> void:
	_gate = -1
	_beat = 0
	_air = 0
	_target = Vector2.INF


func _entry(foot: Vector2, way: int) -> int:
	if absf(foot.y - Land.foot(_road, foot.x).y) < 13:
		for i in GATES.size():
			var dx: float = (GATES[i] - foot.x) * way
			if dx > 282 and dx < 832:
				return i
	return -1


func _hint(foot: Vector2) -> void:
	var gate := _entry(foot, _rider._facing)
	if gate < 0:
		return
	var lesson = get_parent().world.lesson
	var toward_lens: bool = (_mirror.x - foot.x) * _rider._facing > 0
	var message := SAIL if _lit[gate] and toward_lens else PAIR
	lesson.suggest(self, "jump", message)


func _start(from: Vector2, foot: Vector2, dt: float) -> void:
	var axis := Input.get_axis("move_left", "move_right")
	_toward = int(signf(axis)) if absf(axis) > 0.1 else int(_rider._facing)
	_gate = _entry(from, _toward)
	if _gate == -1:
		return
	var entry := _feet[_gate] - Vector2.RIGHT * REACH * _toward
	_throw(foot, entry, clampf(absf(foot.x - entry.x) / 844.0, 0.49, 0.85), dt)
	_air = 4.0


func _throw(from: Vector2, to: Vector2, time: float, dt: float) -> void:
	var push: Vector2 = (to - from) / time + Vector2.UP * (_rider.gravity * (time + dt) * 0.5)
	_rider.launch_from_sling(push)
	_speed = push.x


func _follow(foot: Vector2, dt: float) -> void:
	_air -= dt
	_rider.ease_descent(555)
	if _gate < 0:
		return
	# Lean away or kick again to leave the line at either bell.
	if Input.get_axis("move_left", "move_right") * _toward < -0.1 or _rider._double_jump_used:
		_gate = -1
		_target = Vector2.INF
		return
	_rider.velocity.x = _speed
	if _beat >= 2:
		# A long arc opens at the last bell. The downhill limit can
		# stretch its descent, so ease the last few strides into the seat.
		if _target.is_finite():
			var room := maxf(0, (_target.x - foot.x) * _toward)
			_rider.velocity.x = _toward * minf(absf(_speed), room * 7.5)
		return
	var index := _gate * 2 + (_beat if _toward > 0 else 1 - _beat)
	var delta := foot - _cords[index]
	if delta.x * _toward > 30:
		_gate = -1
		return
	if delta.x * _toward < -14 or absf(delta.y - 39) > 70:
		return
	_peaks[index] = 1.0
	_impulse[index] = -0.42 * _toward
	SoundManager.play_pipe(0)
	_beat += 1
	if _beat == 1:
		var exit := _feet[_gate] + Vector2.RIGHT * REACH * _toward
		_throw(foot, exit, 0.37, dt)
	else:
		_release(foot, dt)


func _release(foot: Vector2, dt: float) -> void:
	get_parent().world.lesson.learned(PAIR)
	if Input.is_action_pressed("jump"):
		var inward := (_mirror.x - foot.x) * _toward > 0
		if inward:
			_target = _mirror
			get_parent().world.lesson.learned(SAIL)
		elif _toward < 0:
			_target = _coffer
		else:
			_target = _plate
		_throw(foot, _target, absf(_target.x - foot.x) / 893, dt)
	else:
		_speed = _toward * 590
		_rider.launch_from_sling(Vector2(_speed, 0))
	_lit[_gate] = true
	pair_rung.emit(_gate)


func _draw() -> void:
	for i in _cords.size():
		var p := _bells[i].position + (_cords[i] - _bells[i].position).rotated(_bells[i].rotation)
		var strength := _peaks[i]
		var tint := HIGH if _lit[i / 2] or strength > 0 else COLD
		var glow := 0.30 + 0.09 * sin(_clock + i) + strength * 0.68
		Glow.glow(self, p, Vector2(84, 125), Color(tint, glow))
		if strength > 0:
			draw_arc(_cords[i], 38 + 108 * (1.0 - strength), 0, TAU, 37, Color(HIGH, strength), 2.8, true)
		for j in 4:
			var t := fposmod(_clock / TAU + 0.25 * j, 1.0)
			var drop := p + Vector2(12 * sin(i + j * 6.61 + 3 * t), 34 + t * 57)
			draw_circle(drop, 2.3 * sin(t * PI), tint, true, -1, true)
