extends Node2D

# A line belongs to the deck the skis actually left. Missing a span
# can lose a tier, but the miner can still pull the brake to climb back.
const Banks := preload("res://scripts/systems/GalleryLandings.gd")
const Lesson := preload("res://scripts/ui/SlopeLesson.gd")
const Land := preload("res://scripts/patrol/Relief.gd")
const Grip := preload("res://scripts/effects/HaulGrip.gd")
const Iron := preload("res://scripts/effects/Foundry.gd")
const Glow := preload("res://scripts/effects/ReflectedLight.gd")
const Draft := preload("res://scripts/systems/WindColumn.gd")
const CUE := "收索回桥"
const CLEARANCE := 118.0
const PAYOUT := 490.0
const FREE := Banks.FREE
var _rider: CharacterBody2D
var _banks := Banks.new()
var _lesson: Lesson
var _last := Vector2.INF
var _launch := FREE
var _seat := Vector2.ZERO
var _pin := Vector2.INF
var _glove := Vector2.INF
var _drum: Sprite2D
var _pull := false
var _spent := false
var _brake := 0.0
var _direction := 1.0
var _hemp := false


static func rig(hall, decks: Array, haul_lesson: Lesson = null) -> void:
	var rope := new()
	rope._hemp = haul_lesson != null
	rope.name = "HaulBelay" if rope._hemp else "FurnaceBelay"
	rope._rider = hall.rider
	rope._lesson = haul_lesson if rope._hemp else hall.world.get_node("FurnaceLesson")
	rope.process_physics_priority = hall.rider.process_physics_priority + 4
	rope.z_index = -2 if rope._hemp else -4
	rope._banks.survey(hall, decks, rope._lesson)
	for child in hall.get_children():
		if child is Draft:
			child.under_tow = rope._under_tow
	hall.add_child(rope)
	if rope._hemp:
		rope._drum = Grip.pulley(rope, Vector2.ZERO)
	else:
		rope._drum = Iron.piece(rope, Iron.DRUM, Vector2.ZERO, 48)
	rope._drum.hide()


func _release() -> void:
	if _pin.is_finite():
		_pin = Vector2.INF
		_drum.hide()
		queue_redraw()
	_launch = FREE
	_pull = false
	_spent = false
	_brake = 0.0


func _under_tow(body: CharacterBody2D) -> bool:
	return _pull and _rider == body


func _physics_process(dt: float) -> void:
	if not is_instance_valid(_rider) or not get_parent().view.has_point(_rider.global_position):
		if _last.is_finite():
			_release()
			_last = Vector2.INF
		return
	var foot := to_local(_rider.global_position) + Vector2.DOWN * 24
	var previous := _last
	var live: bool = _rider.can_link_trail_action(previous, foot)
	_last = foot
	if not live:
		_release()
		return
	if _rider.is_on_floor():
		var current := _banks.at_foot(foot, previous)
		if _pull and current == _launch:
			_lesson.learned(CUE)
			if absf(Input.get_axis("move_left", "move_right")) < 0.18:
				_rider.velocity.x = 0
				_rider.hold_at_station()
			elif _rider._brake_held:
				_rider.velocity.x = clampf(_rider.velocity.x, -91, 91)
		_release()
		_launch = current
		_seat = foot
		return
	if _launch == FREE:
		return
	_brake = 0.24 if _rider._brake_started else maxf(0.0, _brake - dt)
	if not _pin.is_finite():
		var rail := _banks.rails[_launch]
		var left := _seat.x < (rail[0].x + rail[-1].x) * 0.5
		var lip := rail[0] if left else rail[-1]
		if _rider.velocity.y < 0.0:
			return
		# A high jump from a descending bucket can pass the normal
		# landing damage threshold before falling below the plank.
		if foot.y < _seat.y + CLEARANCE and _rider.velocity.y < 655.0:
			return
		_direction = 1.0 if left else -1.0
		_pin = Land.foot(rail, lip.x + _direction * 34.0)
		_drum.position = _pin + Vector2.DOWN * 27
		_drum.show()
	_clutch(foot, dt)


func _clutch(foot: Vector2, dt: float) -> void:
	_rider.ease_descent(PAYOUT)
	if not _spent and not _rider._is_attacking:
		_lesson.suggest(self, "brake", CUE)
		if _brake > 0.0:
			_haul(foot)
	if _pull:
		var push := Input.get_axis("move_left", "move_right")
		if push * _rider.velocity.x > 0.0:
			_rider.air_drift = _rider.velocity.x - signf(push) * 252.0
		elif absf(push) > 0.20 and not _rider._brake_held:
			_pull = false
	_glove = to_local(_rider.hold_bar() if not _rider._is_attacking else _rider.global_position)
	if not _hemp:
		_drum.rotation = wrapf(_drum.rotation + _direction * _rider.velocity.y * dt * 0.025, -PI, PI)
	queue_redraw()


func _haul(foot: Vector2) -> void:
	var goal := _banks.clear_landing(_launch, _direction, 228)
	var gravity: float = _rider.gravity
	var rise := maxf(0.0, foot.y - goal.y)
	var lift := sqrt(2.0 * gravity * (rise + 55.0))
	var time := (lift + sqrt(110.0 * gravity)) / gravity
	_pull = true
	_spent = true
	_rider.launch_from_sling(Vector2((goal.x - foot.x) / time, -lift))
	SoundManager.play_clasp()


func _draw() -> void:
	if not _pin.is_finite():
		return
	var light := Color("#ffe295") if _pull else (Color("#f76949") if _hemp else Color("#efa14a"))
	var start := _drum.position
	var bend := start.lerp(_glove, 0.5) + Vector2.DOWN * (0 if _pull else 9)
	var rope := PackedVector2Array([start,bend,_glove])
	draw_polyline(rope, Color("#221522"), 5.0, true)
	draw_polyline(rope, light, 1.9, true)
	Glow.glow(self, start, Vector2.ONE * 65, Color(light, 0.56))
	Glow.glow(self, _glove, Vector2.ONE * 51, Color(light, 0.44))
