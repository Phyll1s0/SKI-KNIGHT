extends Node2D

const Land := preload("res://scripts/patrol/Relief.gd")
const Span := preload("res://scripts/systems/TrailUnderpass.gd")
const Crossing := preload("res://scripts/systems/SnowCrossing.gd")
const Brass := preload("res://scripts/systems/ChoirBrass.gd")
const Silk := preload("res://scripts/patrol/ThreadShuttleSilk.gd")

const WEFT := "fray_shuttle_threaded"
const LOOM := 14275.0
const OUTER := 780.0
const INNER := 320.0
const REACH := 386.0
const TEETH := [7940.0, 8860.0]
enum { WEST, EAST, CROWN }


class Shuttle extends AnimatableBody2D:
	var track: PackedVector2Array
	var half: float

	# RidgeCircuit reads dashed lines and live markers separately. The
	# strokes belong to the mounted rig, not the next room's hoist plans.
	func _enter_tree() -> void:
		get_parent().route.lifts.append(Array(track))

	func _exit_tree() -> void:
		get_parent().route.lifts.erase(Array(track))

	func survey_track() -> PackedVector2Array:
		return get_parent().global_transform * track


var _rider: CharacterBody2D
var _beds: Array
var _silk: Silk
var _boats: Array[Shuttle] = []
var _aboard := -1
var _draw_in := 0.0
var _upper := 0.0
var _pace := 0.0
var _pass := 0
var _floating := false
var _last_bed := -1
var _comb := 0
var _breath := 0.0
var _sailing := false
var _time := 0.0


static func lay(room: Dictionary) -> void:
	if room.chapter != 3 or room.id not in ["fray_cliff", "red_card"] or room.has("thread_beds"):
		return
	room.thread_beds = []
	if not room.has("vistas"):
		room.vistas = PackedVector2Array()
	if room.id == "fray_cliff":
		# Three dry landings above the old unbroken trestle. Only these
		# sleepers, never an empty cable, are snow in the survey.
		_shelf(room, [13135,706, 13270,672, 13390,666])
		_shelf(room, [15160,666, 15280,672, 15415,706])
		_shelf(room, [14060,616, 14150,616, 14400,616, 14490,616])
		room.vistas.append(Vector2(LOOM, 448))
	else:
		_shelf(room, [7160,842, 7330,815, 7600,757, 7820,750, 8030,750])
		_shelf(room, [8770,704, 9060,704, 9310,668, 9490,670, 9630,695])
		_shelf(room, [8095,752, 8250,765, 8420,774, 8560,758, 8705,744])
		# The high comb and its loose fringe are visible even before weaving.
		room.vistas.append(Vector2(8400, 570))
		if GameManager.has_story_flag(WEFT):
			_tighten(room)


static func _shelf(room: Dictionary, coords: Array, vista := true) -> void:
	var rail := Land.shelf_at(room, Span.TIMBER, coords)
	room.thread_beds.append(rail)
	if vista:
		room.vistas.append(Land.foot(rail, (rail[0].x + rail[-1].x) * 0.5))


static func _tighten(room: Dictionary) -> void:
	if room.thread_beds.size() == 3:
		_shelf(room, [8050,644, 8210,630, 8490,613, 8660,615, 8760,620], false)


static func dress(wing) -> void:
	var room: Dictionary = wing.route
	if room.chapter != 3 or room.id not in ["fray_cliff", "red_card"] \
			or not room.has("thread_beds") or wing.has_node("ThreadShuttle"):
		return
	var loom := new()
	loom.name = "ThreadShuttle"
	loom.z_index = -2
	loom._rider = wing.rider
	loom._beds = room.thread_beds
	loom.process_physics_priority = wing.rider.process_physics_priority + 2
	wing.add_child(loom)
	loom._silk = Silk.new()
	loom.add_child(loom._silk)
	if room.id == "fray_cliff":
		for side: int in [-1, 1]:
			loom._boat(wing, Vector2(LOOM + side * OUTER, 666), Vector2(LOOM + side * INNER, 616), 110)
		loom._boat(wing, Vector2(LOOM - REACH, 511), Vector2(LOOM + REACH, 511), 120)
		loom._silk.loom(loom._beds, loom._boats, GameManager.has_story_flag(WEFT))
	else:
		loom._silk.card(loom._beds, TEETH)


func _boat(wing, a: Vector2, b: Vector2, half: float) -> void:
	var boat := Shuttle.new()
	boat.name = ["WestShuttle", "EastShuttle", "CrownShuttle"][_boats.size()]
	boat.track = PackedVector2Array([a, b])
	boat.half = half
	boat.position = (a + b) * 0.5 if _boats.size() == CROWN else a
	boat.z_index = -1
	Crossing.install_deck(boat, PackedVector2Array([Vector2.LEFT * half, Vector2.RIGHT * half]))
	wing.add_child(boat)
	_boats.append(boat)


func _physics_process(dt: float) -> void:
	if not is_instance_valid(_rider):
		return
	var foot := to_local(_rider.global_position) + Vector2.DOWN * 24
	var near := absf(foot.x - (8400.0 if _boats.is_empty() else LOOM)) < 2270
	if not near or _rider._is_dead or _rider.is_traversing_depth() or _rider._hurt_control_timer > 0 \
			or _rider._stagger_timer > 0:
		_floating = false
		_sailing = false
		_breath = 0
		_aboard = -1
		_last_bed = -1
		_pass = 0
		_pace = 0
		return
	_time = fposmod(_time + dt * 3.4, TAU)
	var way := Input.get_axis("move_left", "move_right")
	var bed := _support(foot)
	if _boats.is_empty():
		_card(foot, bed, way, dt)
	else:
		_weave(foot, bed, way, dt)
	# Only a fall from this rig catches the loose wool. Like the kite,
	# count free fall since the last point actually supported by the wind.
	if _rider.is_on_floor():
		_floating = bed >= 0 or _aboard >= 0
	elif _floating and _rider.velocity.y > 435:
		_rider.velocity.y = 435
		_rider._airborne_peak_y = _rider.global_position.y - 435.0 * 435.0 / (2.0 * _rider.gravity)
	_last_bed = bed
	_silk.flutter(_time, foot)


func _support(foot: Vector2) -> int:
	return _bed_at(foot) if _rider.is_on_floor() else -1


func _bed_at(foot: Vector2) -> int:
	for i in _beds.size():
		var edge: PackedVector2Array = _beds[i]
		if foot.x >= edge[0].x and foot.x <= edge[-1].x and absf(foot.y - Land.foot(edge, foot.x).y) < 4:
			return i
	return -1


func _contact(foot: Vector2) -> int:
	if _rider.is_on_floor():
		for j in _rider.get_slide_collision_count():
			var hit := _rider.get_slide_collision(j)
			if hit.get_collider() is Shuttle and hit.get_normal().y < -0.5:
				return _boats.find(hit.get_collider())
		# Floor snapping can support the skis without a slide collision.
		for i in _boats.size():
			var gap := foot - _boats[i].position
			if absf(gap.y) < 4 and absf(gap.x) < _boats[i].half - 4:
				return i
	return -1


func _weave(foot: Vector2, bed: int, way: float, dt: float) -> void:
	var last := _aboard
	_aboard = _contact(foot)
	if _rider.is_on_floor():
		if _aboard == CROWN and _pass != 0:
			_tie()
		_pass = 0
	elif last in [WEST, EAST] and _rider._wind_foot.is_finite() and _rider.velocity.y < 0:
		_pass = 1 if last == WEST else -1
	elif _rider._double_jump_used:
		_pass = 0

	var gust := sin(_time - foot.x * 0.003)
	if _aboard >= 0:
		var side := 1 if _aboard == WEST else -1
		var at_stop := absf(_upper) >= REACH and _upper * way > 0
		if _aboard != CROWN:
			at_stop = (_draw_in >= OUTER - INNER and way * side > 0) or (_draw_in <= 0 and way * side < 0)
		# Edging winds the two lower bobbins in opposite directions. At
		# either stop, let the skis run off the nose without another input.
		var pull := 0.0 if _rider._brake_held or at_stop else way * (382.0 + 38 * gust)
		_pace = move_toward(_pace if last == _aboard else 0.0, pull, dt * 2070)
		if not at_stop:
			var slip := foot.x - _boats[_aboard].position.x
			_rider.velocity.x = clampf(-slip * 4.2, -160, 160)
		else:
			_pace = 0
		if _aboard == CROWN:
			_upper = clampf(_upper + _pace * dt, -REACH, REACH)
			_draw_in = move_toward(_draw_in, (OUTER - INNER) * (1.0 - absf(_upper) / REACH), dt * 335)
		else:
			_draw_in = clampf(_draw_in + side * _pace * dt, 0, OUTER - INNER)
			_upper = move_toward(_upper, -side * minf(195, _draw_in * 0.8), 405 * dt)
	else:
		_pace = 0
		if _pass != 0:
			_upper = clampf(_upper + _pass * dt * 85, -REACH, REACH)
		elif bed == 2:
			_draw_in = move_toward(_draw_in, OUTER - INNER, 560 * dt)
		elif _rider.is_on_floor() and (bed >= 0 or foot.y > 703):
			_draw_in = move_toward(_draw_in, 0, 470 * dt)
			_upper = move_toward(_upper, 0, 345 * dt)
	for i in 2:
		var boat := _boats[i]
		boat.position = boat.track[0].lerp(boat.track[1], _draw_in / (OUTER - INNER))
	_boats[CROWN].position = Vector2(LOOM + _upper, 511)
	_silk.tension(_aboard, _pace, _draw_in / (OUTER - INNER), _pass)


func _tie() -> void:
	if GameManager.has_story_flag(WEFT):
		return
	GameManager.set_story_flag(WEFT)
	_silk.tie()
	# The chart owns inactive rooms as well. Add the real landing to the
	# already-open book before the player can revisit it from either door.
	var wing := get_parent()
	if wing.book:
		_tighten(wing.book.routes.red_card)
	if wing.world:
		wing.world.get_node("HUD/Minimap").refresh.call_deferred()
	SaveSystem.save()


func _card(foot: Vector2, bed: int, way: float, dt: float) -> void:
	_breath = maxf(0.0, _breath - dt)
	# A simultaneous stroke and jump puts the blade into the wool a few
	# frames after takeoff. Use the actual launch bed, not the nearest lip.
	var launch: Vector2 = _rider._wind_foot
	var rising := not _rider.is_on_floor() and launch.is_finite() and _rider.velocity.y < 0
	var bank := _bed_at(to_local(launch)) if rising else bed
	if _rider.is_on_floor():
		_sailing = false
		if bed == 3 and _last_bed != 3:
			_rider.warm_runners()
	if bank in [WEST, EAST] and _breath == 0 and not _sailing:
		var side := 1 if bank == WEST else -1
		var tuft := Land.foot(_beds[bank], TEETH[bank]) + Vector2.UP * 39
		if _rider._strike_facing == side and Brass.cut_reaches(_rider, to_global(tuft), Vector2(23, 29)):
			_comb = side
			_breath = 0.94
	if rising and _breath > 0 and bank == (WEST if _comb > 0 else EAST) and way * _comb > 0:
		_sailing = true
		_breath = 0
	if (_sailing and _rider._brake_held) or _rider._double_jump_used or way * _comb < 0:
		_sailing = false
		_breath = 0
	if _sailing:
		var far: float = TEETH[1 if _comb > 0 else 0]
		if (far - foot.x) * _comb <= 0:
			_sailing = false
		else:
			_rider.velocity.x = move_toward(_rider.velocity.x, _comb * _rider.trail_speed(), dt * 2240)
			_rider.velocity.y = minf(_rider.velocity.y, 18)
	_silk.comb(_comb, _breath, _sailing, foot)
