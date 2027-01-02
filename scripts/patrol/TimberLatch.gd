extends StaticBody2D

# The lash is on the near trestle. On the crane, the next log hinges
# on the opposite side. Jumping off the first tip trips the return arm.
const Land := preload("res://scripts/patrol/Relief.gd")
const Snow := preload("res://scripts/systems/SnowCrossing.gd")
const Blade := preload("res://scripts/systems/ChoirBrass.gd")
const Stand := preload("res://scripts/effects/Sawhorse.gd")
const Mill := preload("res://scripts/patrol/SawWheel.gd")
const CUT := "斩绳落木"
const TURN := "从木梢折回"
const BRAKE := "齿轮放桥"
const CRANE := "lantern_crane"
const TRIP := 0.423
# West/east edges in ski coordinates. The last log starts on the old
# high step. Leaving a gap ahead of each lip preserves the low road.
const EDGES := {
	"wind_fir": [[Vector2(1545, 724), Vector2(1936, 690)]],
	"turn_basin": [[Vector2(18120, 646), Vector2(19226, 643)]],
	"short_rise": [[Vector2(9550, 647), Vector2(10602, 672)]],
	"lantern_crane": [[Vector2(17510, 811), Vector2(18482, 778)],
			[Vector2(17920, 622), Vector2(18880, 693)]],
}
var _rider: CharacterBody2D
var _rail: PackedVector2Array
var _latch := Vector2.ZERO
var _face: CollisionShape2D
var _frame := Stand.new()
var _mark: String
var _clock := 0.0
var _amount := 0.0
var _age := -1.0
var _fallen := false
var _float := 0.0
var _dust := 0.0
var _last := Vector2.INF
var _return: StaticBody2D


static func mark(key: String, i: int) -> String:
	return "sawhorse_" + key + str(i)


static func dress(wing) -> void:
	var key: String = wing.route.id
	if not EDGES.has(key):
		return
	var first
	for i in EDGES[key].size():
		var cross := new()
		cross._rider = wing.rider
		cross._rail = PackedVector2Array(EDGES[key][i])
		cross._mark = mark(key, i)
		cross.name = "TimberLatch" if i == 0 else "TurnLatch"
		cross.process_physics_priority = wing.rider.process_physics_priority + 1
		cross.z_index = -2
		wing.add_child(cross)
		cross._build(i == 1, key in ["turn_basin", CRANE])
		if i == 0:
			first = cross
		else:
			first._return = cross


func _build(back: bool, dressed: bool) -> void:
	var wing := get_parent()
	var heel := _rail[-1 if back else 0]
	var toe := _rail[0 if back else -1]
	var base := Land.foot(wing.ground, heel.x)
	if back:
		for deck in wing.route.decks:
			var line: PackedVector2Array = deck.surface
			if heel.x >= line[0].x and heel.x <= line[-1].x:
				base = Land.foot(line, heel.x)
	_latch = base + Vector2.UP * 44
	_face = Snow.ice_faces(self, _rail)[0]
	add_child(_frame)
	_frame.rig(heel, toe, base, Land.foot(wing.ground, toe.x), dressed)
	if GameManager.has_story_flag(_mark):
		_settle(false)
	_frame.set_arm(_amount, 0, 0, 0)


func survey_crossing(paper, key: String) -> void:
	paper.add_ice_span(key, _face, to_global(_rail[0]), to_global(_rail[-1]))


func _drop() -> void:
	if _age >= 0 or _fallen:
		return
	_age = 0.0
	SoundManager.play_clasp()


func _settle(record: bool) -> void:
	_fallen = true
	_amount = 1.0
	_face.disabled = false
	_rider.snow_contact.add_shelf(_rail, global_transform)
	if record:
		_dust = 1.0
		SoundManager.play_landing_snow(0.84)
		GameManager.set_story_flag(_mark)
		SaveSystem.save_trail_mark(_mark)


func _physics_process(dt: float) -> void:
	if not is_instance_valid(_rider):
		return
	var foot := to_local(_rider.global_position) + Vector2.DOWN * 24
	var live: bool = _rider.can_link_trail_action(_last, foot)
	var previous := _last
	_last = foot
	if SceneManager.is_world_input_blocked():
		return
	if not live or _rider.is_on_floor():
		_float = 0.0
	if _float > 0:
		_float -= dt
		_rider.ease_descent(515)
	if _fallen:
		if live and _return and not _return._fallen:
			_turn(foot, previous)
		if _dust <= 0:
			return
		_dust = maxf(0.0, _dust - dt * 1.74)
		_frame.set_arm(_amount, _clock, _dust, 0.0)
		return
	var dx := absf(_latch.x - foot.x)
	if _age < 0.0 and dx > 1300:
		return
	_clock = fposmod(_clock + dt, TAU * 4)
	if _age < 0.0 and live:
		_unlash(foot, previous, dx)
	if _age >= 0.0:
		_age += dt
		_amount = pow(minf(1.0, _age / TRIP), 1.86)
		if _amount >= 1.0:
			_settle(true)
	_frame.set_arm(_amount, _clock, _dust, (1 - smoothstep(96, 435, dx)) * (0.7 + 0.22 * sin(_clock * 4)))


func _unlash(foot: Vector2, previous: Vector2, dx: float) -> void:
	if dx > 430 or absf(foot.y - _latch.y - 44) > 118:
		return
	var lesson = get_parent().world.lesson
	if GameManager.has_story_flag(Mill.GEAR) and _rider.is_on_floor() and absf(foot.y - _latch.y - 44) < 29:
		lesson.suggest(self, "brake", BRAKE)
		if _rider._brake_held and dx < 164:
			lesson.learned(BRAKE)
			_drop()
			return
	elif foot.x * _rider.velocity.x < _latch.x * _rider.velocity.x or dx < 115:
		lesson.suggest(self, "attack", CUT)
	# At speed the skis can cross the knot on the first active blade tick.
	var facing: int = _rider._strike_facing
	var ahead := maxf((_latch.x - foot.x) * facing, (_latch.x - previous.x) * facing)
	if ahead >= -3 and Blade.cut_reaches(_rider, to_global(_latch), Vector2(25, 24)):
		lesson.learned(CUT)
		_drop()


func _turn(foot: Vector2, before: Vector2) -> void:
	var jump: bool = _rider.snow_takeoff
	var p := before if jump else foot
	if not jump and not _rider.is_on_floor():
		return
	if p.x < _rail[-1].x - 490 or p.x > _rail[-1].x + 12 or absf(p.y - Land.foot(_rail, p.x).y) > 16:
		return
	var lesson = get_parent().world.lesson
	lesson.suggest(self, "jump", TURN)
	if not jump or _rider.velocity.y >= -40 or p.x < _rail[-1].x - 308:
		return
	lesson.learned(TURN)
	_return._drop()
	# Keep a short tap over the low steps. Holding jump at takeoff
	# leaves just enough room to land and turn on the return timber.
	var target := clampf(foot.x + _rider.velocity.x, _return._rail[0].x + 122, _return._rail[-1].x - 137)
	var rise := p.y - Land.foot(_return._rail, target).y + 71
	var vy := sqrt(2 * rise * _rider.gravity)
	var span: float = (vy + sqrt(142 * _rider.gravity)) / _rider.gravity
	_rider.velocity = Vector2((target - foot.x) / span, -vy)
	_float = 1.62
