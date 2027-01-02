extends Node2D

# A cart takes the weight of a grounded skier. The track always stays
# above the valley. On the return the two end wheels are safe to pass
# under, including a jump through an empty wagon.
const Land := preload("res://scripts/patrol/Relief.gd")
const Span := preload("res://scripts/systems/TrailUnderpass.gd")
const Patch := preload("res://scripts/patrol/SnowPatch.gd")
const Crossing := preload("res://scripts/systems/SnowCrossing.gd")
const Car := preload("res://scripts/patrol/TideBalance.gd").Carrier
const Cast := preload("res://scripts/patrol/BellCasting.gd")
const Mill := preload("res://scripts/patrol/SawWheel.gd")
const Iron := preload("res://scripts/effects/Foundry.gd")
const Brass := preload("res://scripts/systems/ChoirBrass.gd")
const Lamp := preload("res://scripts/systems/PassLantern.gd")
const Wash := preload("res://scripts/effects/ReflectedLight.gd")
const HALF := 93.0
const HEIGHT := 72.0
const PAYOUT := 548.0
const BOARD := "跳上矿车"
const STAY := "刹住随车"
# Dock, high point, takeoff direction, gong, receiving shelves.
const LOADS := {
	"gear_fall": [Vector2(11510, 854), Vector2(10658, 644), -1, 9260,
		[8140,620, 8390,545, 8870,456, 9270,413, 9660,437, 9990,506, 10420,567]],
	"cup_ring": [Vector2(16360, 1041), Vector2(17445, 722), -1, 17950,
		[16300,714, 16560,611, 16820,593, 17050,632, 17200,622],
		[16480,498, 16640,493, 16930,464, 17380,431, 17710,416, 18080,505, 18480,692, 18780,824]],
	"bent_pipe": [Vector2(19545, 971), Vector2(20660, 712), 1, 22060,
		[20900,655, 21100,623, 21260,638, 21440,704],
		[21635,709, 21880,650, 22040,641, 22290,675, 22490,758]],
}

var _rider: CharacterBody2D
var _car: Car
var _track: PackedVector2Array
var _direction: int
var _receiver: PackedVector2Array
var _wheels: Array[Sprite2D] = []
var _gong: Sprite2D
var _lead: PointLight2D
var _clock := 0.0
var _travel := 0.0
var _rolling := false
var _returning := false
var _aboard := false
var _clipped := false
var _taut := false
var _pause := 0.0
var _gleam := 0.0
var _ringing := 0.0
var _delivered := false
var _winch := false
var _tempered := false


static func lay(room: Dictionary) -> void:
	if not LOADS.has(room.id) or room.has("ore_runs"):
		return
	var plan: Array = LOADS[room.id]
	var ledges: Array[PackedVector2Array] = []
	var views: PackedVector2Array = room.get("vistas", PackedVector2Array())
	views.append(plan[0])
	views.append(plan[1] + Vector2.UP * 79)
	for i in range(4, plan.size()):
		var bed := Land.shelf_at(room, Span.FOUNDRY, plan[i])
		ledges.append(bed)
		views.append(bed[0])
		views.append(bed[-1])
	views.append(Land.foot(ledges[-1], plan[3]) + Vector2.UP * 118)
	room.ore_runs = ledges
	room.vistas = views
	if room.id == "cup_ring":
		# A lower return catches a missed turn without closing the valley.
		room.ore_catch = Land.shelf_at(room, Span.TRESTLE,
				[15650,981, 15830,912, 16030,914, 16201,948])


static func dress(wing) -> void:
	if not wing.route.has("ore_runs"):
		return
	var rig := new()
	rig.name = "InclineCart"
	rig._rider = wing.rider
	rig._receiver = wing.route.ore_runs[-1]
	rig.z_index = -2
	rig.process_physics_priority = wing.rider.process_physics_priority + 1
	wing.add_child(rig)
	rig._rig(wing, LOADS[wing.route.id])


func _rig(wing, plan: Array) -> void:
	_direction = plan[2]
	_track = PackedVector2Array([plan[0], plan[1]])
	_car = Car.new()
	_car.name = "OreSkip"
	_car.position = _track[0]
	_car.travel = _track
	_car.z_index = -1
	Crossing.install_deck(_car, PackedVector2Array([Vector2.LEFT * HALF, Vector2.RIGHT * HALF]))
	wing.add_child(_car)
	var body := Iron.piece(_car, Iron.CART, Vector2.DOWN * HEIGHT, HEIGHT + 5)
	body.scale.x *= 1.36
	_deck()
	for stop in _track:
		var wheel := Iron.piece(self, Iron.DRUM, stop + Vector2.DOWN * (HEIGHT + 17), 68, -1)
		_wheels.append(wheel)
	var lamp := Sprite2D.new()
	Lamp.fit(lamp, Lamp.PENDANT, 57, Vector2(156, 578))
	lamp.position = Vector2(-HALF + 11, 0)
	_car.add_child(lamp)
	wing.lamps.append(lamp)
	_lead = Lamp.spill(_car, Vector2(1, 27), Vector2(285, 166), Lamp.BLUE, 0.52, -6, -1)
	var pin := Land.foot(_receiver, plan[3])
	_gong = Brass.piece(self, Brass.CHIME, pin + Vector2.UP * 117, 106, Vector2(0.5, 0.05))
	var marker := Marker2D.new()
	marker.position = pin
	add_child(marker)
	wing.lamps.append(marker)
	_winch = GameManager.has_story_flag(Mill.GEAR)
	_tempered = Cast.complete()
	_delivered = GameManager.has_story_flag(_seal())
	for rail: PackedVector2Array in wing.route.ore_runs:
		if _tempered or _delivered:
			_run(rail)
	_paint()


func _run(rail: PackedVector2Array) -> void:
	var width := rail[-1].x - rail[0].x
	Patch.place(get_parent(), _rider, rail, rail[0].x + width / 2, width - 6, Patch.TRACK, true)


func _deck() -> void:
	var tones := [Color("#f8efe0"), Color("#805036"), Color("#d99451")]
	for i in tones.size():
		var level: int = [0, 4, 7][i]
		var bar := Line2D.new()
		bar.points = PackedVector2Array([Vector2(-HALF, level), Vector2(HALF, level)])
		bar.width = 4
		bar.default_color = tones[i]
		_car.add_child(bar)


func _seal() -> String:
	return "ore_bell_" + get_parent().route.id


func _paint() -> void:
	_gong.modulate = Color(1.38, 1.22, 0.94) if _delivered else Color("#e9c8a5")
	_lead.color = Lamp.AMBER if _tempered else Lamp.BLUE


func _seated(foot: Vector2) -> bool:
	var offset := foot - _car.position
	return _rider.is_on_floor() and absf(offset.x) < HALF + 14 and absf(offset.y) < 10


func _physics_process(dt: float) -> void:
	if not is_instance_valid(_rider):
		return
	var foot := to_local(_rider.global_position) + Vector2.DOWN * 24
	var nearby := absf(foot.x - _car.position.x) < 1570 or absf(foot.x - _gong.position.x) < 1410
	if not nearby and not _rolling:
		_aboard = false
		_clipped = false
		_taut = false
		return
	_clock += dt
	_gleam = maxf(0, _gleam - dt)
	_ringing = maxf(0, _ringing - dt)
	var live: bool = _rider.can_take_trail_action()
	var seated := live and _seated(foot)
	if live:
		_cue(foot, seated)
	if seated and not _rolling:
		_rolling = true
		_pause = 0.23
	elif live and _aboard and not seated and _rider.snow_takeoff:
		_unload()
	_belay(live, seated, foot)
	_aboard = seated
	if _rolling:
		_haul(dt)
	if not _delivered and live and _rider.is_on_floor() and absf(foot.x - _gong.position.x) < 84 \
			and absf(foot.y - Land.foot(_receiver, foot.x).y) < 9:
		_ring()
	_gong.rotation = sin(_clock * 6.42) * (0.045 + _ringing * 0.39)
	queue_redraw()


# The upper switchback in the cup goes back over the car. Make its
# departure side clear at the rim, without another mark on the map.
func _departure() -> String:
	if get_parent().route.id == "cup_ring":
		return "向左折回"
	return "向左跳出" if _direction < 0 else "向右跳出"


func _cue(foot: Vector2, seated: bool) -> void:
	var lesson = get_parent().world.lesson
	if seated:
		lesson.learned(BOARD)
		if _travel >= (0.72 if _winch else 0.92):
			lesson.learned(STAY)
			lesson.suggest(self, "jump", _departure())
		elif not _rider._brake_held and absf(_rider.velocity.x) > 40.0:
			lesson.suggest(self, "brake", STAY)
	elif not _rolling and _rider.is_on_floor():
		var gap := foot - _car.position
		if gap.y > 32.0 and absf(gap.x) < 415.0 and (absf(gap.x) < 220 or gap.x * _rider.velocity.x < 0):
			lesson.suggest(self, "jump", BOARD)


# A slip off the moving skip pays out its safety line until the next
# landing. Ordinary jumps and falls off the hillside do not catch it.
func _belay(live: bool, seated: bool, foot: Vector2) -> void:
	_taut = false
	if seated or not live or _rider.is_on_floor():
		_clipped = seated
		return
	if not _clipped or _rider.velocity.y <= PAYOUT:
		return
	var hitch := _car.position
	if absf(foot.x - hitch.x) > 1210:
		_clipped = false
		return
	_taut = true
	_rider.ease_descent(PAYOUT)


func _haul(dt: float) -> void:
	if _pause > 0:
		_pause -= dt
		return
	if _returning:
		_travel = maxf(0, _travel - dt * 0.55)
		if _travel <= 0:
			_rolling = false
			_returning = false
	elif _travel < 1:
		_travel = minf(1, _travel + dt / (1.98 if _tempered else 2.52))
		if _travel >= 1:
			_pause = 0.48
			_gleam = 1
			if _aboard:
				SoundManager.play_clasp()
	elif not _aboard:
		_pause = 0.67
		_returning = true
	var progress := smoothstep(0.0, 1.0, _travel)
	_car.position = _track[0].lerp(_track[1], progress)
	for drum in _wheels:
		drum.rotation = progress * signf(_track[1].x - _track[0].x) * 17.0


func _unload() -> void:
	var steer := Input.get_axis("move_left", "move_right")
	if _travel < (0.72 if _winch else 0.92) or _direction * steer <= 0.12:
		return
	# The top wheel throws the skier to the landing. Tapping the jump
	# key must not cut the lift halfway across the gap.
	get_parent().world.lesson.learned(_departure())
	var kick := 468.0 if _winch else 366.0
	var vx := _direction * maxf(_direction * _rider.velocity.x, kick)
	_rider.launch_from_sling(Vector2(vx, minf(_rider.velocity.y, _rider.jump_force)))
	_rider.trail_imprint.take_wind(_rider)
	_gleam = 1


func _ring() -> void:
	_delivered = true
	_ringing = 1.5
	_paint()
	if not _tempered:
		for rail: PackedVector2Array in get_parent().route.ore_runs:
			_run(rail)
	GameManager.set_story_flag(_seal())
	SoundManager.play_home_bell(true)
	SaveSystem.save()


func _draw() -> void:
	var west := _wheels[0].position
	var east := _wheels[1].position
	for dy: float in [-25, 25]:
		var shift := Vector2.DOWN * dy
		draw_line(west + shift, east + shift, Color("#201a2f"), 8, true)
		draw_line(west + shift, east + shift, Color("#986340"), 4, true)
		draw_line(west + shift, east + shift, Color("#db9a69"), 1.4, true)
	for wheel in _wheels:
		var foot := Land.foot(get_parent().ground, wheel.position.x)
		if wheel.position.y < foot.y - 8:
			Iron.chain(self, wheel.position, foot)
	if _taut and is_instance_valid(_rider):
		var clip := to_local(_rider.global_position)
		var spool := _car.position + Vector2.UP * 10
		draw_line(spool, clip, Color("#4b251f"), 3.7, true)
		draw_line(spool, clip, Color("#ffa840"), 1.8, true)
		Wash.glow(self, clip, Vector2(35, 31), Color(Lamp.AMBER, 0.72))
	var pin := _gong.position
	Iron.chain(self, pin + Vector2.UP * 339, pin)
	Wash.glow(self, pin + Vector2.DOWN * 74, Vector2(92, 91),
			Color(Lamp.AMBER, 0.42 + 0.3 * sin(_clock * 3.7) + 0.2 * _ringing))
	var glow := Lamp.AMBER if _tempered else Lamp.BLUE
	Wash.glow(self, _car.position + Vector2.DOWN * 20, Vector2(118, 77), Color(glow, 0.44 + 0.44 * _gleam))
