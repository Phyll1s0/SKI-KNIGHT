extends Node2D

# A drum, two flags and the matching pair of vanes in the well. Each turn
# is a fresh jump off the actual snow. A skier passing underneath keeps going.
const Land := preload("res://scripts/patrol/Relief.gd")
const Gifts := preload("res://scripts/patrol/ParcelGifts.gd")
const Wing := preload("res://scripts/effects/CanvasWing.gd")
const Lesson := preload("res://scripts/ui/SlopeLesson.gd")
const SPREAD := "起跳张帆"
const LOAD := "压住卷帆机"
const REEL := "起跳放帆"
const WEST := "向左乘风"
const EAST := "向右乘风"
const OUTER := 901
const INNER := 1996
enum { NONE, DRUM, SHAFT, CROSS, HOME, WELL, SKYLIGHT, SADDLE, BANK }
var _wing := Wing.new()
var _lesson: Lesson
var _rider: CharacterBody2D
var _decks: Array[PackedVector2Array]
var _tower := false
var _last := Vector2.INF
var _gate := NONE
var _sail := NONE
var _aim := 0.0
var _time := 0.0
var _cushion := 0.0
var _free := false
var _rising_from_bed := false
var _overhang := INF
var _gliding := false


static func spillway(valley, east: PackedVector2Array, waist: PackedVector2Array, loft: PackedVector2Array) -> void:
	var sail := new()
	sail._decks = [valley.ground, east, waist, loft]
	sail._place(valley, valley.world, 2544)


static func tower(well, map: Node2D) -> void:
	var sail := new()
	sail._tower = true
	sail._decks.append(PackedVector2Array(well.route.bed))
	for edge in well.route.ledges:
		sail._decks.append(PackedVector2Array(edge))
	sail._place(well, map, 1160)


func _place(host: Node2D, map: Node2D, x: float) -> void:
	_rider = map.get_node("Player")
	_lesson = map.get_node_or_null("WindLesson")
	if not _lesson:
		_lesson = Lesson.new()
		_lesson.name = "WindLesson"
		map.add_child(_lesson)
	name = "LiftSail"
	process_physics_priority = _rider.process_physics_priority + 3
	host.add_child(self)
	add_child(_wing)
	var bed := _decks[0]
	var tilt := (Land.foot(bed, x + 60) - Land.foot(bed, x - 60)).angle()
	_wing.rig(Land.foot(bed, x) + Vector2.DOWN * 2, tilt, _tower)


func _on_snow(at: Vector2, level: int) -> bool:
	var deck := _decks[level]
	return at.x >= deck[0].x - 12 and at.x <= deck[-1].x + 12 and absf(at.y - Land.foot(deck, at.x).y) < 12


func _gate_at(foot: Vector2) -> int:
	if _tower:
		if _on_snow(foot, 0) and foot.x >= 1040:
			return WELL
		if absf(foot.x - 400) <= 135 and _on_snow(foot, 1):
			return SKYLIGHT
	else:
		if _on_snow(foot, 0):
			if absf(foot.x - 2544) <= 136:
				return DRUM
			if absf(foot.x - 3060) <= 134:
				return SHAFT
		elif absf(foot.x - 2470) <= 144 and _on_snow(foot, 1):
			return CROSS
		elif absf(foot.x - 1360) <= 149 and _on_snow(foot, 2):
			return HOME
		elif get_parent().has_streamers:
			if absf(foot.x - OUTER) <= 150 and _on_snow(foot, 3):
				return SADDLE
			if absf(foot.x - INNER) <= 151 and _on_snow(foot, 2):
				return BANK
	return NONE


func _loaded() -> bool:
	return _rider._brake_held or GameManager.has_story_flag("well_vane_part") or Gifts.active(Gifts.KITE)


func _physics_process(dt: float) -> void:
	if not is_instance_valid(_rider):
		return
	var foot := to_local(_rider.global_position) + Vector2.DOWN * 24
	var live: bool = _rider.can_link_trail_action(_last, foot)
	_last = foot
	var near := foot.x > 0 and foot.x < _decks[0][-1].x and foot.y > -80 and foot.y < 1250
	if not live or not near:
		_gate = NONE
		_sail = NONE
		_cushion = 0.0
		_overhang = INF
		_rising_from_bed = false
		if not near:
			if _wing.is_visible():
				_wing.fold()
				_wing.hide()
			return
	_wing.show()
	var steer := Input.get_axis("move_left", "move_right")
	if _rider.is_on_floor():
		_ready_to_fall(foot, live)
		if _sail != NONE and absf(steer) < 0.18:
			_rider.velocity.x = 0
			_rider.hold_at_station()
		if (_sail == SADDLE and _on_snow(foot, 2)) or (_sail == BANK and _on_snow(foot, 1)):
			_rider.warm_runners()
		_sail = NONE
		_cushion = 0.0
		_gate = _gate_at(foot) if live else NONE
		_rising_from_bed = _gate == WELL
		if _gate == DRUM:
			if _loaded():
				_lesson.suggest(self, "jump", REEL)
			else:
				_lesson.suggest(self, "brake", LOAD)
		elif _gate in [SHAFT, WELL]:
			_lesson.suggest(self, "jump", SPREAD)
		elif _gate != NONE:
			_lesson.suggest(self, "jump", EAST if _gate in [SKYLIGHT, SADDLE, BANK] else WEST)
	elif live:
		if _sail != NONE:
			_trim(dt, steer, foot)
		elif not _rider._is_attacking:
			if _gate != NONE and _rider.snow_takeoff:
				_launch(_gate, foot, steer)
			# The open well can lift the skis off the floor one tick before
			# the jump. Catch it on the way up only; a fall is never a launch.
			elif _rising_from_bed and absf(foot.x - 1440) < 157 and foot.y > 762 and _rider.velocity.y < 0 \
					and Input.is_action_just_pressed("jump"):
				_launch(WELL, foot, steer)
		if _sail != NONE or _rider.velocity.y >= 0 or foot.y <= 762 or _rider.snow_takeoff:
			_rising_from_bed = false
		_gate = NONE
		if _cushion > 0.0:
			_cushion -= dt
			_rider.ease_descent(467)
	var open := _sail != NONE or (live and not _rider.is_on_floor() and _spill(foot))
	var hand := to_local(_rider.hold_bar()) if open else Vector2.INF
	_wing.trim(dt, hand, _rider.velocity, _gate in [DRUM, WELL] and _loaded(), _rider._facing)


func _ready_to_fall(foot: Vector2, live: bool) -> void:
	# Only the high boards sit above the spillway. Never take the
	# ground jumps or the updraft in the other room for an open sail.
	_gliding = false
	_overhang = foot.y if live and not _tower and foot.y < 600 else INF


func _spill(foot: Vector2) -> bool:
	if not is_finite(_overhang) or _rider.velocity.y < 0.0:
		return false
	if not _gliding and foot.y < _overhang + 104 and _rider.velocity.y < 605.0:
		return false
	_gliding = true
	_rider.ease_descent(438.0)
	# Give the skier's own kite (and the sword) the hands first.
	return not _rider._is_attacking and not (_rider._brake_held and Gifts.active(Gifts.KITE))


func _launch(gate: int, foot: Vector2, steer: float) -> void:
	var level := 1
	var headroom := 68.0
	match gate:
		DRUM:
			if not _loaded():
				return
			_lesson.learned(LOAD)
			_lesson.learned(REEL)
			_aim = 2670 + 116 * steer
		SHAFT:
			_aim = 2970 + 122 * steer
		CROSS, HOME:
			if steer > -0.18 and (steer > 0.18 or _rider.velocity.x > -55):
				return
			level = 2 if gate == CROSS else 3
			headroom = 126
			_aim = 1930 if gate == CROSS else 840
		SADDLE, BANK:
			if steer < 0.18:
				return
			level = 2 if gate == SADDLE else 1
			headroom = 98
			_aim = 1496 if gate == SADDLE else 2675
		WELL:
			_aim = 1390 + 103 * steer
		SKYLIGHT:
			if steer < 0.18:
				return
			level = 2
			_aim = 606
	_lesson.learned(WEST if gate in [CROSS,HOME] else EAST if gate in [SKYLIGHT, SADDLE, BANK] else SPREAD)
	_sail = gate
	_free = not _rider._brake_held
	var lift := maxf(0.0, foot.y - Land.foot(_decks[level], _aim).y)
	var g: float = _rider.gravity
	var rise := sqrt(2.0 * g * (lift + headroom))
	_time = (rise + sqrt(2.0 * g * headroom)) / g
	_cushion = _time + 1.75
	_rider.launch_from_sling(Vector2((_aim - foot.x) / _time, -rise))
	_rider.trail_imprint.take_wind(_rider)
	SoundManager.play_clasp()


func _trim(dt: float, steer: float, foot: Vector2) -> void:
	_time -= dt
	_free = _free or not _rider._brake_held
	var reverse := (_sail in [CROSS, HOME] and steer > 0.22) or (_sail in [SKYLIGHT, SADDLE, BANK] and steer < -0.22)
	if reverse or (_free and _rider._brake_held) or _rider._is_attacking \
			or Input.is_action_just_pressed("jump") or _time < -0.36:
		_sail = NONE
		return
	# Keep the sail in its run of wind. Steering can move the touchdown
	# along the bank. Never move the skier or simulate a floor contact.
	_aim += steer * 56.0 * dt
	var wind := clampf((_aim - foot.x) / maxf(_time, 0.14), -739, 739)
	_rider.velocity.x = move_toward(_rider.velocity.x, wind, 2170.0 * dt)
