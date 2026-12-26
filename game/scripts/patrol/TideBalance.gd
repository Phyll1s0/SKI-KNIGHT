extends Node2D

const Land := preload("res://scripts/patrol/Relief.gd")
const Span := preload("res://scripts/systems/TrailUnderpass.gd")
const Crossing := preload("res://scripts/systems/SnowCrossing.gd")
const Gear := preload("res://scripts/systems/TrailHardware.gd")
const Brass := preload("res://scripts/systems/ChoirBrass.gd")
const Goods := preload("res://scripts/patrol/SideGoods.gd")
const Yard := preload("res://scripts/patrol/SpurLandmark.gd")
const Ferry := preload("res://scripts/patrol/FrozenFerryArt.gd")
const Patch := preload("res://scripts/patrol/SnowPatch.gd")
const Pennant := preload("res://scripts/systems/CoursePennant.gd")
const WOUND := "pendulum_wound"
const HOME := "ebb_chime_mooring"
const AXLE := Vector2(18690, 512)
const REACH := 190.0
const REST := 785.0
const THROW := 23.0
const WEST := Vector2(5050, 771)
const EAST := Vector2(5900, 800)
const HALF := 158.0
const MOLE := 173.0


# Direct children of the wing appear as live cabins on TerrainSurvey. The
# moving faces must not also leave a stationary collision line at the dock.
class Carrier extends AnimatableBody2D:
	var travel: PackedVector2Array

	func survey_track() -> PackedVector2Array:
		return get_parent().global_transform * travel


var _skier: CharacterBody2D
var _rail: PackedVector2Array
var _cars: Array[Carrier] = []
var _flag: String
var _lamp: Sprite2D
var _elapsed := 0.0
var _from_car := false
var _aboard := -1
var _swing: Node2D
var _gears: Array[Sprite2D] = []
var _bells: Array[Sprite2D] = []
var _tilt := 0.0
var _load := 0
var _beat := 0
var _travel := 1.0
var _course := 0
var _berth := 0.0
var _hull: Sprite2D
var _pennant: Pennant
var _buoys: Array[Sprite2D] = []
var _flume := PackedVector2Array()


static func lay(room: Dictionary) -> void:
	if room.chapter != 2 or room.has("tide_balance"):
		return
	var knots: PackedVector2Array
	var view: Vector2
	match room.id:
		"pendulum":
			knots = PackedVector2Array([Vector2(19100, 638), Vector2(19370, 622),
				Vector2(19680, 622), Vector2(20070, 663), Vector2(20320, 682),
				Vector2(20750, 772), Vector2(21000, 799)])
			view = AXLE
		"ebb_chime":
			knots = PackedVector2Array([Vector2(3980, 943), Vector2(4210, 841),
				Vector2(4440, 752), Vector2(4650, 706), Vector2(4810, 706)])
			view = EAST + Vector2.UP * 108
		_:
			return
	var tile := Span.PRISM if room.id == "pendulum" else Span.ICE
	room.tide_balance = Land.shelf(room, tile, knots)
	var views: PackedVector2Array = room.get("vistas", PackedVector2Array())
	views.append(view)
	views.append(Vector2(19510, 475) if room.id == "pendulum" else Vector2(4520, 583))
	room.vistas = views


static func dress(wing) -> void:
	if wing.route.chapter != 2 or not wing.route.has("tide_balance"):
		return
	var rig := new()
	rig.name = "TideBalance"
	rig._skier = wing.rider
	rig._rail = wing.route.tide_balance
	rig.z_index = -2
	rig.process_physics_priority = wing.rider.process_physics_priority + 1
	wing.add_child(rig)
	if wing.route.id == "pendulum":
		rig._clock(wing)
	else:
		rig._inlet(wing)
	rig._light()


func _deck(at: Vector2, a: Vector2, b: Vector2) -> Carrier:
	var car := Carrier.new()
	car.position = at
	car.travel = PackedVector2Array([a, b])
	car.z_index = -1
	Crossing.install_deck(car, PackedVector2Array([Vector2.LEFT * HALF, Vector2.RIGHT * HALF]))
	get_parent().add_child(car)
	_cars.append(car)
	return car


func _light() -> void:
	var open := GameManager.has_story_flag(_flag)
	_lamp.modulate = Color(1.5, 1.25, 0.94) if open else Color("#50657b")
	if open and _flag == WOUND:
		Patch.place(get_parent(), _skier, _rail, 20050, 1730, Patch.TRACK, true)


func _land() -> void:
	if GameManager.has_story_flag(_flag):
		return
	GameManager.set_story_flag(_flag)
	_light()
	SoundManager.play_home_bell(false)
	SaveSystem.save()


func _physics_process(dt: float) -> void:
	if not is_instance_valid(_skier):
		return
	_elapsed += dt
	var foot := to_local(_skier.global_position) + Vector2.DOWN * 24.0
	var center := AXLE.x if _flag == WOUND else (WEST.x + EAST.x) * 0.5
	var near := absf(foot.x - center) < 1680
	var standing: bool = _skier.is_on_floor() and not _skier._is_dead and not _skier.is_traversing_depth()
	var seated := -1
	if standing and near:
		for i in _cars.size():
			var gap := foot - _cars[i].position
			# The rounded sole can still have floor contact a few pixels
			# past the lip, immediately before a coyote jump.
			if absf(gap.x) <= HALF + 14.0 and absf(gap.y) <= 14.0:
				seated = i
		if seated < 0:
			if _from_car and foot.x >= _rail[0].x and foot.x <= _rail[-1].x \
					and absf(foot.y - Land.foot(_rail, foot.x).y) < 3.0:
				_land()
			_from_car = false
	if not near or _skier._is_dead or _skier.is_traversing_depth():
		_from_car = false
	if _flag == WOUND:
		_tick(dt, seated)
	else:
		_float(dt, seated, foot.x)
	_aboard = seated
	if near:
		queue_redraw()


func _clock(wing) -> void:
	const Drive := preload("res://scripts/patrol/RidgeDrive.gd")
	_flag = WOUND
	var dial := Polygon2D.new()
	dial.texture = Drive.ATLAS
	dial.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	dial.position = Land.foot(wing.ground, AXLE.x)
	dial.modulate = Color("#b5cbe2")
	dial.z_index = -3
	Land.fit_stonework(dial, dial.position, wing.ground, Drive.MASONRY[Drive.ORBIT], 432)
	add_child(dial)
	for side: float in [-1, 1]:
		var seat := Vector2(AXLE.x + side * REACH, REST)
		var car := _deck(seat, seat + Vector2.DOWN * THROW, seat + Vector2.UP * THROW)
		var board := Gear.new()
		board.part = Gear.Part.LIFT
		board.position.y = 17
		car.add_child(board)
		board.scale.x *= HALF * 2.0 / Gear.SIZES[Gear.Part.LIFT].x
		board.scale.y *= 0.8
		_gears.append(Brass.piece(self, Brass.WHEEL, Vector2(seat.x, AXLE.y), 51))
		var bell := Brass.piece(self, Brass.CHIME, AXLE + Vector2(side * 116, 99), 64, Vector2(0.5, 0.12))
		_bells.append(bell)
	_swing = Node2D.new()
	_swing.position = AXLE
	add_child(_swing)
	Brass.piece(_swing, Brass.STRIKER, Vector2(0, 152), 91)
	Brass.piece(self, Brass.WHEEL, AXLE, 68)
	Yard.plant(wing, _rail, 19510, Yard.CLOCK)
	_lamp = Goods.at(self, Goods.LAMP, Land.foot(_rail, 19160) + Vector2.DOWN * 4, 61)


func _tick(dt: float, seated: int) -> void:
	# Weight winds the escapement. Only a strike reverses a loaded beam;
	# keep it running through a transfer, but let it idle over an empty road.
	const STROKE := 1.72
	var phase := _elapsed / STROKE
	var beat := floori(phase)
	_swing.rotation = cos(PI * phase) * 0.63
	if seated >= 0:
		_from_car = true
		if _load == 0:
			_load = -1 if seated == 0 else 1
	elif not _from_car:
		_load = 0
	if beat != _beat and _load != 0:
		_load *= -1
		SoundManager.play_pipe(beat % 2)
	_beat = beat
	var aim := float(_load) if _load != 0 else sin(PI * phase) * 0.18
	_tilt = move_toward(_tilt, aim, dt * 1.53)
	var offset := sin(PI * 0.5 * _tilt) * THROW
	for i in 2:
		var side := 2.0 * i - 1.0
		_cars[i].position.y = REST + side * offset
		_gears[i].position.y = AXLE.y + side * offset
		_gears[i].rotation = offset / 23.0
		var echo := phase - floorf(phase)
		if i != beat % 2:
			echo += 1.0
		_bells[i].rotation = -side * sin(echo * 22.0) * 0.35 * exp(-echo * 4.2)
		_bells[i].modulate = Color.WHITE.lerp(Color(1.6, 1.3, 0.83), exp(-echo * 5.0))
		_gears[i].modulate = Color("#94b5d2").lerp(Color(1.5, 1.3, 0.88), 0.5 - side * _tilt * 0.5)


func _draw() -> void:
	if _flag == HOME:
		_ripples()
		if not _bells.is_empty():
			_rod(_bells[0].position + Vector2.UP * 24, _bells[0].position, 4)
		return
	_rod(_gears[0].position, _gears[1].position, 14.0)
	_rod(AXLE, AXLE + Vector2(0, 127).rotated(_swing.rotation), 8.0)
	for i in 2:
		for side: float in [-1, 1]:
			_rod(_gears[i].position + Vector2(side * 15, 7), _cars[i].position + Vector2(side * 135, 7), 4.0)
		var hook := absf(_bells[i].position.x - AXLE.x) / REACH
		_rod(AXLE.lerp(_gears[i].position, hook), _bells[i].position, 4.0)


func _rod(a: Vector2, b: Vector2, width: float) -> void:
	draw_line(a, b, Color("#362739"), width, true)
	draw_line(a, b, Color("#d99753"), width * 0.56, true)
	draw_line(a, b, Color("#ffedc0"), width * 0.22, true)


func _inlet(wing) -> void:
	_flag = HOME
	if GameManager.has_story_flag(HOME) and to_local(_skier.global_position).x < (WEST.x + EAST.x) * 0.5:
		_travel = 0.0
	var boat := _deck(WEST.lerp(EAST, _travel), EAST, WEST)
	_hull = Ferry.piece(boat, Ferry.HULL, Vector2.ZERO, 77, 0, Vector2(0.5, 0.45))
	var lip := Sprite2D.new()
	lip.texture = Ferry.RIG
	lip.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	lip.region_enabled = true
	lip.region_filter_clip_enabled = true
	lip.region_rect = Rect2(107, 147, 764, 39)
	lip.scale = Vector2.ONE * 0.39
	boat.add_child(lip)
	_pennant = Pennant.new()
	_pennant.position = Vector2(110, 1)
	_pennant.scale = Vector2(-1.18, 1.18)
	boat.add_child(_pennant)
	Yard.plant(wing, _rail, 4520, Yard.BOAT)
	_lamp = Goods.at(self, Goods.LAMP, Land.foot(_rail, 4755) + Vector2.DOWN * 4, 65)
	# The trough is set back under the hull, without a skiable snow lip.
	for i in 85:
		var x := lerpf(WEST.x - MOLE, EAST.x + MOLE, i / 84.0)
		_flume.append(_channel(x) + Vector2.DOWN * 31.0)
	for i in 3:
		Span.span(wing, Span.TIMBER, _flume.slice(i * 28, i * 28 + 29), wing.ground, -6,
				i == 1, i > 0, i < 2)
	for pier: Vector2 in [WEST + Vector2.LEFT * MOLE, EAST + Vector2.RIGHT * MOLE]:
		var at := Land.foot(wing.ground, pier.x)
		var post := Ferry.piece(self, Ferry.POST, at + Vector2.DOWN * 7, at.y - pier.y + 39, -3)
		post.scale.x *= 0.56
		post.flip_h = pier.x < WEST.x
		_buoys.append(Goods.at(self, Goods.BUOY, pier + Vector2.DOWN * 4, 53))
	# The clock can be heard here, but it never powers the boat.
	if GameManager.has_story_flag(WOUND):
		var chime := Brass.piece(self, Brass.CHIME, Vector2(4780, 740), 43, Vector2(0.5, 0.12))
		_bells.append(chime)


func _channel(x: float) -> Vector2:
	var t := clampf(inverse_lerp(WEST.x, EAST.x, x), 0.0, 1.0)
	return Vector2(x, lerpf(WEST.y, EAST.y, t) - sin(PI * t) * 34.0)


func _float(dt: float, seated: int, x: float) -> void:
	# A braced skier drifts back upstream. A fly-by doesn't send an empty
	# boat away. Once moored on the high bank either shore can call it home.
	var returning := GameManager.has_story_flag(HOME)
	if seated == 0:
		if _aboard != 0:
			_berth = 0.0
		if _berth < 0.18:
			_berth = _berth + dt if absf(_skier.velocity.x) < 95.0 else 0.0
			if _berth >= 0.18 and _course == 0:
				if _travel == 1.0:
					_course = -1
				elif returning:
					_course = 1
		if _course < 0:
			_from_car = true
	else:
		if _aboard == 0:
			_berth = 0.0
		_berth += dt
		if _berth > 0.68:
			var west := returning and x < (WEST.x + EAST.x) * 0.5
			_course = int(signf((0.0 if west else 1.0) - _travel))
	if _course != 0:
		_travel = clampf(_travel + dt * _course / 2.32, 0.0, 1.0)
		if _travel == 0.0 or _travel == 1.0:
			_course = 0
			if seated == 0 and _travel == 0.0 and not _bells.is_empty():
				SoundManager.play_pipe(1)
				var echo := create_tween()
				echo.tween_property(_bells[0], "rotation", 0.63, 0.14)
				echo.tween_property(_bells[0], "rotation", 0.0, 0.87).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	var fraction := smoothstep(0.0, 1.0, _travel)
	var at := _channel(lerpf(WEST.x, EAST.x, fraction))
	at.y += sin(_elapsed * 3.0) * 3.0
	_cars[0].position = at
	_hull.rotation = 0.014 * sin(_elapsed * 3.0 + 0.5)
	_pennant.rotation = _hull.rotation * 2
	if seated == 0 and _aboard != 0:
		_pennant.cross_gate(true)
	elif seated < 0 and _aboard == 0:
		_pennant.reset()
	_pennant.scale.x = 1.18 if _course > 0 or (_travel == 0 and returning) else -1.18
	for buoy in _buoys:
		var wake := 1.0 - smoothstep(MOLE, MOLE + 255, absf(at.x - buoy.position.x))
		buoy.rotation = sin(_elapsed * 4.0 + buoy.position.x) * (0.04 + wake * 0.19)
		buoy.modulate = Color("#94b6c8").lerp(Color(1.32, 1.19, 0.96), wake)


func _ripples() -> void:
	var hull := _cars[0].position
	var way := -1.0 if _course <= 0 else 1.0
	var edge := _flume.duplicate()
	for i in edge.size():
		edge[i].y += 2.8 * sin(i * 0.56 - way * _elapsed * 3.0) - 6.0
	draw_polyline(_flume, Color("#113556de"), 19, true)
	draw_polyline(edge, Color("#329abbe0"), 13, true)
	# Broken specular highlights, never a dashed path across the trough.
	for i in 22:
		var u := fposmod(i * 0.618 + way * _elapsed * 0.17, 1.0)
		var p := int(u * 81)
		var glint := sin(_elapsed * 3.8 + i * 13.4)
		draw_line(edge[p], edge[p + 1 + i % 2], Color("#b5eeff", 0.42 + 0.35 * glint), 1.8, true)
		var q := 81 - p
		draw_line(_flume[q] + Vector2.DOWN * 3, _flume[q + 1] + Vector2.DOWN * 3, Color("#5ec7dacc"), 2, true)
	for i in 9:
		var t := fposmod(_elapsed * 1.42 + i * 0.113, 1.0)
		var foam := hull + Vector2(way * (151.0 - 227.0 * t), 23.0 - sin(t * PI) * 12.0)
		draw_line(foam, foam - Vector2(way * 17, -4), Color(0.83, 1.0, 1.0, 1.0 - t), 3, true)
