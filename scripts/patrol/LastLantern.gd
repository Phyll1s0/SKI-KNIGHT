extends Node2D

# The last carrier follows a delayed recording of the ski line, including
# reversals and jumps. The old bell course underneath remains a speed run.
const Land := preload("res://scripts/patrol/Relief.gd")
const Span := preload("res://scripts/systems/TrailUnderpass.gd")
const Yard := preload("res://scripts/patrol/SpurLandmark.gd")
const House := preload("res://scripts/patrol/WindInstrument.gd")
const Lamp := preload("res://scripts/systems/PassLantern.gd")
const Sleigh := preload("res://scripts/patrol/MailCoach.gd")
const MILE := "lantern_last_mile"
const LAKE := "lantern_tarn_return"
const HOME := "lantern_last_runner"
const LAG := 1.24
const HITCH := 105.0

var _rider: CharacterBody2D
var _keeper: Sprite2D
var _post: House
var _garland: Sprite2D
var _glow: PointLight2D
var _start: Vector2
var _stop: Vector2
var _run: Array
var _stamp: String
var _trail := PackedVector3Array()
var _read := 0
var _aboard := false
var _home := false
var _mooring := false
var _side := 1
var _light := 0.0


static func lay(room: Dictionary) -> void:
	match room.id:
		"lantern_mile":
			# Step off the far lip of the old race bridge. The relay door
			# stays in the open, well before the new roof.
			_station(room, MILE, 19960, 21790, [
				[19730,713, 20020,659, 20400,665, 20780,726],
				[21040,651, 21430,606, 21820,653, 22270,771, 22660,946]],
				[20630,840, 20920,824, 21160,834, 21580,929])
		"lantern_tarn":
			# Take the low shelf west and fold back east over your own wake.
			_station(room, LAKE, 11630, 12850, [
				[11200,832, 11410,806, 11690,853, 11980,940],
				[11650,686, 11930,647, 12360,648, 12780,685, 13020,698,
						13420,794, 13640,879]])
		"short_rise":
			_station(room, HOME, 19680, 21170, [
				[19212,920, 19350,943, 19620,916, 19880,904, 20210,935],
				[20400,858, 20770,824, 21210,785, 21580,799, 22000,829, 22450,865]],
				[19940,1035, 20280,1043, 20560,1020, 21010,976, 21580,981, 21900,997])
		_:
			return
	for bed: PackedVector2Array in room.lantern_run.beds:
		room.vistas.append(bed[1])
		room.vistas.append(bed[-2])


static func _station(room: Dictionary, stamp: String, start: int, finish: int,
		shelves: Array, recovery: Array = []) -> void:
	var beds: Array[PackedVector2Array] = []
	var material := Span.POST
	if stamp == LAKE:
		material = Span.ICEBOW
	elif stamp == HOME:
		material = Span.LATTICE
	# The catch bank bears the arches above it, but is not a racing leg.
	# Build it first and keep it last in the signal's route.
	var lower := PackedVector2Array()
	if not recovery.is_empty():
		lower = Land.shelf_at(room, material, recovery)
	for points in shelves:
		beds.append(Land.shelf_at(room, material, points))
	if not lower.is_empty():
		beds.append(lower)
	room.lantern_run = {"beds": beds, "stamp": stamp, "start": start, "finish": finish}
	room.vistas = room.get("vistas", PackedVector2Array())


static func weave(book) -> void:
	var dusk: Dictionary = book.routes.short_rise
	var field: Dictionary = book.routes.night_green
	var run: Dictionary = dusk.lantern_run
	book.instrument_pass(dusk, Land.foot(run.beds[1], run.finish),
			field, Land.foot(field.ground, 1290), HOME, Yard.VOTIVE)


static func dress(wing) -> void:
	if not wing.route.has("lantern_run"):
		return
	var relay := new()
	relay.name = "LastLantern"
	relay.process_physics_priority = wing.rider.process_physics_priority + 1
	wing.add_child(relay)
	relay._mount(wing)


func _mount(wing) -> void:
	var line: Dictionary = wing.route.lantern_run
	_rider = wing.rider
	_run = line.beds
	_stamp = line.stamp
	_start = Land.foot(_run[0], line.start)
	_stop = Land.foot(_run[1], line.finish)
	_home = GameManager.has_story_flag(_stamp)
	_side = -1 if _stamp == LAKE else 1
	if _stamp == LAKE:
		# The light string hangs from the inside of the middle bay.
		var bed: PackedVector2Array = _run[1]
		var left := Land.foot(bed, 12464) + Vector2.DOWN * 64
		var right := Land.foot(bed, 12826) + Vector2.DOWN * 64
		_garland = Sprite2D.new()
		_garland.texture = Span.WORKSHOP
		_garland.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		_garland.region_enabled = true
		_garland.region_rect = Rect2(801, 48, 706, 291)
		_garland.offset = Vector2(-3, 118)
		_garland.position = (left + right) * 0.5
		_garland.scale = Vector2(left.distance_to(right) / 641.0, 0.40)
		_garland.rotation = (right - left).angle()
		_garland.z_index = -4
		add_child(_garland)
	if _stamp != HOME:
		_post = House.fit(self, _run[1], _stop.x, House.LAMP)
	_glow = Lamp.spill(self, _stop + Vector2.UP * 76, Vector2(294, 236), Lamp.AMBER, 0.0)
	_keeper = Sprite2D.new()
	_keeper.name = "Runner"
	_keeper.texture = Sleigh.COACH
	_keeper.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_keeper.offset = Vector2(0, -177)
	_keeper.scale = Vector2.ONE * 0.119
	_keeper.z_index = -1
	add_child(_keeper)
	_trail.resize(ceili(LAG * Engine.physics_ticks_per_second))
	if _home:
		_settle()
	else:
		_park(_run[0], _start.x, _side)
		preload("res://scripts/patrol/SleighLanyard.gd").hang(self, wing, _start)
	_show_flame(1.0 if _home else 0.0)


func _park(bed: PackedVector2Array, x: float, way: int) -> void:
	_keeper.position = Land.foot(bed, x)
	_keeper.rotation = (Land.foot(bed, x + 35) - Land.foot(bed, x - 35)).angle()
	_keeper.flip_h = way < 0


func _settle() -> void:
	_mooring = false
	_park(_run[1], _stop.x - HITCH, 1)
	_aboard = false
	_home = true


func _show_flame(amount: float) -> void:
	_light = amount
	_glow.energy = _light * 0.85
	if _post:
		_post.light(_light)
	if _garland:
		_garland.modulate = Color("#526581").lerp(Color.WHITE, amount)


func _physics_process(dt: float) -> void:
	if _home:
		_show_flame(move_toward(_light, 1.0, 2.7 * dt))
		if _light >= 1:
			set_physics_process(false)
		return
	if not is_instance_valid(_rider):
		return
	if _rider._is_dead or _rider.is_traversing_depth():
		_mooring = false
		_aboard = false
		_park(_run[0], _start.x, _side)
		_show_flame(0.0)
		return
	if _mooring:
		# Follow the last few ski lengths onto the siding before the light
		# opens the return path. Never teleport the carrier to its berth.
		var rail: PackedVector2Array = _run[1]
		var x := _keeper.position.x
		var distance := absf(_stop.x - HITCH - x)
		x = move_toward(x, _stop.x - HITCH, dt * clampf(distance * 7.0, 86, 570))
		_keeper.position = _keeper.position.move_toward(Land.foot(rail, x), dt * 710.0)
		_keeper.rotation = lerp_angle(_keeper.rotation,
				(Land.foot(rail, x + 35) - Land.foot(rail, x - 35)).angle(), 1.0 - exp(-dt * 19.0))
		if _keeper.position.distance_to(Land.foot(rail, _stop.x - HITCH)) < 1.5:
			_settle()
			GameManager.set_story_flag(_stamp)
			_rider.warm_runners()
			SoundManager.play_home_bell(false)
			SaveSystem.save()
		return
	var foot := to_local(_rider.global_position) + Vector2.DOWN * 24
	var invalid: bool = foot.x < _run[0][0].x - 165 \
			or foot.x > _run[1][-1].x + 90
	if invalid or (_aboard and _rider.is_on_floor() and not (_on(0, foot) or _on(1, foot))):
		if _aboard:
			_aboard = false
			_keeper.modulate.a = 0.0
			_park(_run[0], _start.x, _side)
			_show_flame(0.0)
		return
	_keeper.modulate.a = minf(1.0, _keeper.modulate.a + dt * 3.0)
	if not _aboard:
		if absf(_start.x - foot.x) > 265 or not _rider.is_on_floor() or not _on(0, foot):
			return
		_aboard = true
		_trail.fill(Vector3(_start.x, _start.y, _keeper.rotation))
		SoundManager.play_pipe(1)
	_follow(foot, dt)
	var here := _rider.is_on_floor() and _on(1, foot) and absf(foot.x - _stop.x) < 149
	var gap := _keeper.position.distance_to(_stop)
	var warmth := 1.0 - smoothstep(120.0, 700.0, gap)
	_show_flame(move_toward(_light, 0.08 + 0.55 * warmth, dt * 2.0))
	# A lamp left on one of the earlier crests answers from farther away.
	# It is never necessary to repeat a room to complete the final handoff.
	var reach := 180.0
	if _stamp == HOME:
		for key in [MILE, LAKE]:
			if GameManager.has_story_flag(key):
				reach += 65
	if here and gap < reach and absf(_keeper.position.y - _stop.y) < 73:
		_mooring = true


func _on(index: int, foot: Vector2) -> bool:
	var bed: PackedVector2Array = _run[index]
	return foot.x >= bed[0].x - 14 and foot.x <= bed[-1].x + 14 \
			and absf(foot.y - Land.foot(bed, foot.x).y) < 12.0


func _follow(foot: Vector2, dt: float) -> void:
	var angle := clampf(_rider.velocity.y * 0.00068, -0.35, 0.35) * signf(_rider.velocity.x)
	if _rider.is_on_floor():
		angle = _rider.get_floor_normal().angle() + PI * 0.5
	var sample := _trail[_read]
	_trail[_read] = Vector3(foot.x, foot.y, angle)
	_read = (_read + 1) % _trail.size()
	var next := Vector2(sample.x, sample.y)
	if absf(next.x - _keeper.position.x) > 1.5:
		_keeper.flip_h = next.x < _keeper.position.x
	_keeper.position = _keeper.position.move_toward(next, dt * 890.0)
	_keeper.rotation = lerp_angle(_keeper.rotation, sample.z, 1.0 - exp(-dt * 19.0))
