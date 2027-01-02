extends Node2D

# Play a duet with the echo of a run. Start at either end. The first impact
# returns after one crossing; meet it at the other bell with a fresh hit.
const Land := preload("res://scripts/patrol/Relief.gd")
const Gifts := preload("res://scripts/patrol/ParcelGifts.gd")
const Blade := preload("res://scripts/systems/ChoirBrass.gd")
const Horn := preload("res://scripts/effects/AnsweringHorn.gd")
const Shade := preload("res://scripts/effects/RiderEcho.gd")
const Light := preload("res://scripts/effects/ReflectedLight.gd")
const FORKS := {
	"hearth_bend": [10920, 11455, false, false, 1.10],
	"undertone": [10820, 11332, true, false, 1.24],
	"empty_cage": [13670, 14425, true, true, 1.44],
}
const STRIKE := "敲响双锣"
const RISE := "跳起碰锣"
const ANSWER := "合上回声"
const WINDOW := 0.39
var _rider: CharacterBody2D
var _horns: Array[Horn] = []
var _high: Array[bool] = []
var _ghost := Shade.new()
var _seal := ""
var _first := -1
var _played := [false, false]
var _delay := 0.0
var _age := 0.0
var _clock := 0.0
var _win := 0.0
var _second := false
var _answered := false
var _known := false
var _last := Vector2.INF


static func mark(key: String) -> String:
	return "echo_gong_" + key


static func near_stand(key: String, x: float) -> bool:
	if not FORKS.has(key):
		return false
	var pins: Array = FORKS[key]
	return minf(absf(x - pins[0]), absf(x - pins[1])) < 229


static func dress(wing) -> void:
	if not FORKS.has(wing.route.id):
		return
	var plan: Array = FORKS[wing.route.id]
	var duet := new()
	duet.name = "GongEcho"
	duet._rider = wing.rider
	duet._seal = mark(wing.route.id)
	duet._known = GameManager.has_story_flag(duet._seal)
	duet._delay = plan[4]
	duet.z_index = -1
	duet.position = Land.foot(wing.ground, (plan[0] + plan[1]) * 0.5)
	duet.process_physics_priority = wing.rider.process_physics_priority + 3
	wing.add_child(duet)
	for i in 2:
		var at := Land.foot(wing.ground, plan[i])
		var side := -1 if i == 0 else 1
		var stand := Land.foot(wing.ground, at.x + side * 87)
		var horn := Horn.new()
		horn.position = at - duet.position
		duet.add_child(horn)
		horn.mount(stand - at, plan[i + 2], side)
		duet._high.append(plan[i + 2])
		duet._horns.append(horn)
	duet.add_child(duet._ghost)


func _reset() -> void:
	_first = -1
	_second = false
	_answered = false
	_age = 0.0


func _physics_process(dt: float) -> void:
	if not is_instance_valid(_rider):
		return
	var foot := to_local(_rider.global_position) + Vector2.DOWN * 24
	var valid: bool = _rider.can_link_trail_action(_last, foot)
	_last = foot
	visible = absf(foot.x) < 1630
	if not valid or not visible:
		_reset()
		_win = 0.0
		_played.fill(false)
		_ghost.clear()
		if not visible:
			return
	_clock = fposmod(_clock + dt, 5 * TAU)
	_win = maxf(0.0, _win - dt * 0.69)
	if valid:
		_perform(dt, foot)
		var alpha := 0.74 if _first >= 0 else 0.74 * smoothstep(0.0, 0.45, _win)
		_ghost.trace(_rider, dt, _delay, alpha * (1.0 - smoothstep(890, 1480, absf(foot.x))))
	for i in 2:
		var level := clampf(_age / _delay, 0, 1) if _first == 1 - i else 0.0
		_horns[i].answer(dt, _clock, level, _known, _win)
	queue_redraw()


func _perform(dt: float, foot: Vector2) -> void:
	if _first >= 0:
		_age += dt
		if _age >= _delay and not _answered:
			_answered = true
			_horns[_first].strike(false)
			SoundManager.play_home_bell(true)
		if _age > _delay + WINDOW:
			_reset()
	for i in 2:
		var point := _horns[i].plate.global_position
		var gap := _rider.global_position - point
		if absf(gap.x) > 424:
			_played[i] = false
			continue
		var cut: bool = gap.x * _rider._strike_facing < -8 and Blade.cut_reaches(_rider, point, Vector2(24,26))
		var leap := _high[i] and not _rider.is_on_floor() and _brush(gap)
		var edge: bool = not _high[i] and absf(gap.x) < 69 and absf(gap.y) < 39 and _rider.is_on_floor() \
				and _rider._brake_started and Gifts.active(Gifts.WHEEL)
		var touch: bool = cut or leap or edge
		if not _played[i] and touch and _win <= 0:
			_strike(i)
		elif not touch and _first != i and _win <= 0:
			_cue(i, gap, foot)
		_played[i] = touch
	if _second and _answered:
		_ring()


# A long downhill takeoff can clear the rim with the rider's body
# while the nose of the ski still clips the brass.
static func _brush(gap: Vector2) -> bool:
	var runner := Vector2(maxf(absf(gap.x) - 34, 0), gap.y + 22)
	var body := Vector2(maxf(absf(gap.x) - 18, 0), maxf(absf(gap.y) - 21, 0))
	var reach := Horn.RAISED_RADIUS + 2
	return minf(runner.length_squared(), body.length_squared()) <= reach * reach


func _cue(i: int, gap: Vector2, foot: Vector2) -> void:
	if absf(gap.x) > (335.0 if _high[i] else 390.0) or not _rider.is_on_floor():
		return
	if absf(gap.x) > 105 and gap.x * _rider.velocity.x >= 0:
		return
	var x := position.x + foot.x
	if absf(Land.foot(get_parent().ground, x).y - position.y - foot.y) > 14:
		return
	var word := RISE if _high[i] else STRIKE
	get_parent().world.lesson.suggest(self, "jump" if _high[i] else "attack", ANSWER if _first >= 0 else word)


func _strike(i: int) -> void:
	_horns[i].strike(true)
	if _first == 1 - i and absf(_age - _delay) <= WINDOW:
		_second = true
		return
	_reset()
	_first = i
	SoundManager.play_home_bell(false)


func _ring() -> void:
	_reset()
	_win = 1.0
	var lesson = get_parent().world.lesson
	lesson.learned(ANSWER)
	for raised in _high:
		lesson.learned(RISE if raised else STRIKE)
	_rider.warm_runners()
	if _rider.edge_time <= 0:
		_rider.receive_first_edge()
	if not _known:
		_known = true
		GameManager.set_story_flag(_seal)
		SaveSystem.save_trail_mark(_seal)


func _draw() -> void:
	if _first < 0:
		return
	var start := to_local(_horns[_first].plate.global_position)
	var end := to_local(_horns[1 - _first].plate.global_position)
	for i in 15:
		var t := clampf(_age / _delay - 0.011 * i, 0, 1)
		var at := start.lerp(end, t) - Vector2.DOWN * sin(t * PI) * 114
		var power := 1.0 - i / 15.0
		draw_circle(at, 4.0 * power, Color(Horn.ICE.lerp(Color.WHITE, power), power))
		if i == 0:
			Light.glow(self, at, Vector2(45,45), Color(Horn.ICE,0.78))
