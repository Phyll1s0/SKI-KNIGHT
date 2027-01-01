extends Node2D

const Land := preload("res://scripts/patrol/Relief.gd")
const Span := preload("res://scripts/systems/TrailUnderpass.gd")
const Crossing := preload("res://scripts/systems/SnowCrossing.gd")
const Cable := preload("res://scripts/patrol/PostCable.gd")
const Gear := preload("res://scripts/systems/TrailHardware.gd")
const Works := preload("res://scripts/patrol/RidgeDrive.gd")
const Patch := preload("res://scripts/patrol/SnowPatch.gd")
const Timber := preload("res://scripts/patrol/Timber.gd")
const Wash := preload("res://scripts/effects/ReflectedLight.gd")
const HALF := 99.0
const GEAR := "post_winch_gear"

# Bearings, paddle radius, direction, and the snow above the mill race.
# The return mill turns west. At the crane the second roof is a separate jump.
const MILLS := {
	"saw_cradle": [Vector2(12175, 804), 115, 1,
		[12340,710, 12680,681, 13085,703, 13410,751, 13980,812, 14270,759]],
	"saw_bridge": [Vector2(6730, 741), 111, 1,
		[6970,563, 7270,552, 7500,584, 7760,671, 8130,740, 8500,880]],
	"saw_apron": [Vector2(7640, 718), 113, -1,
		[6570,758, 6830,697, 7100,600, 7275,547, 7430,551]],
	"lantern_crane": [Vector2(10300, 733), 117, 1,
		[10530,564, 10850,531, 11140,535, 11530,602],
		[11830,617, 12160,555, 12460,577, 12840,654]],
}

class Paddle extends AnimatableBody2D:
	var axis: PackedVector2Array

	func survey_track() -> PackedVector2Array:
		return get_parent().global_transform * axis


var _rider: CharacterBody2D
var _rim := Sprite2D.new()
var _flow := ShaderMaterial.new()
var _cars: Array[Paddle] = []
var _pin: Vector2
var _radius: float
var _way: int
var _roof: PackedVector2Array
var _clock := 0.0
var _angle := 0.0
var _turn := -1.0
var _flash := 0.0
var _on_wood := false
var _jumping := false
var _reached := false
var _spraying := false
var _mouth := Vector2.ZERO
var _foam := PackedVector2Array()
var _froth := 0.0


static func lay(room: Dictionary) -> void:
	if not MILLS.has(room.id) or room.has("mill_roofs"):
		return
	var mill: Array = MILLS[room.id]
	var roofs: Array[PackedVector2Array] = []
	var views: PackedVector2Array = room.get("vistas", PackedVector2Array())
	for i in range(3, mill.size()):
		var rail := Land.shelf_at(room, Span.TIMBER, mill[i])
		roofs.append(rail)
		views.append(rail[0])
		views.append(rail[-1])
		views.append(rail[rail.size() / 2] + Vector2.UP * 117)
	room.mill_roofs = roofs
	room.vistas = views


static func dress(wing) -> void:
	if not wing.route.has("mill_roofs"):
		return
	var setup: Array = MILLS[wing.route.id]
	var wheel := new()
	wheel.name = "SawWheel"
	wheel._rider = wing.rider
	wheel._pin = setup[0]
	wheel._radius = setup[1]
	wheel._way = setup[2]
	wheel._roof = wing.route.mill_roofs[-1]
	wheel.process_physics_priority = wing.rider.process_physics_priority + 1
	wheel.z_index = -3
	wing.add_child(wheel)
	wheel._assemble(wing)


func _assemble(wing) -> void:
	var sill := Land.foot(wing.ground, _pin.x)
	_mouth = Land.foot(wing.ground, _pin.x - 411 * _way)
	for i in 41:
		var offset := 252.0 * ((i * 7) % 41 / 41.0 - 0.5)
		_foam.append(Land.foot(wing.ground, _mouth.x + offset))
	var stone := Polygon2D.new()
	stone.texture = Works.ATLAS
	stone.position = sill
	stone.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	stone.z_index = -2
	add_child(stone)
	Land.fit_stonework(stone, sill, wing.ground, Works.MASONRY[0], (sill.y - _pin.y) * 2.18)
	stone.modulate = Color("#b0c1d1")
	var spill := _flow
	spill.shader = preload("res://scripts/effects/SluiceRun.gdshader")
	spill.set_shader_parameter("primed", true)
	spill.set_shader_parameter("pressure", 0.57)
	stone.material = spill
	_rim.position = _pin
	_rim.texture = Works.ATLAS
	_rim.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_rim.region_enabled = true
	_rim.region_filter_clip_enabled = true
	_rim.centered = false
	_rim.region_rect = Works.MOVER[0]
	_rim.offset = _rim.region_rect.position - Works.PIN[0]
	_rim.scale = Vector2.ONE * _radius / 169.0
	add_child(_rim)
	for i in 2:
		var car := Paddle.new()
		car.z_index = -1
		car.position = _at(i, 0)
		car.axis = PackedVector2Array([_pin + Vector2.DOWN * _radius, _pin + Vector2.UP * _radius])
		Crossing.install_deck(car, PackedVector2Array([Vector2.LEFT * HALF, Vector2.RIGHT * HALF]))
		wing.add_child(car)
		_cars.append(car)
		var board := Gear.new()
		board.part = Gear.Part.LIFT
		board.position.y = 20
		car.add_child(board)
		if i == 0:
			var bucket := Sprite2D.new()
			bucket.texture = Cable.CABLE
			bucket.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			bucket.region_enabled = true
			bucket.region_filter_clip_enabled = true
			bucket.region_rect = Rect2(1296, 846, 225, 138)
			bucket.position = Vector2(0, 29)
			bucket.scale = Vector2(0.37, 0.30)
			bucket.z_index = -1
			car.add_child(bucket)
		else:
			Timber.plant(car, Timber.LANTERN, Vector2(69, 0), 57)
	var end := lerpf(_roof[0].x, _roof[-1].x, 0.67 if _way > 0 else 0.33)
	Timber.lantern(self, _roof, end, 107, _way < 0, -1).name = "LandingLamp"
	Patch.place(wing, _rider, _roof, end, 434, Patch.TRACK)


func _at(i: int, angle: float) -> Vector2:
	var radial := Vector2.from_angle(0.75 * PI + i * PI + angle)
	return _pin + Vector2(radial.x * _way, radial.y) * _radius


func _standing(foot: Vector2) -> bool:
	for car in _cars:
		var gap := foot - car.position
		if absf(gap.x) < HALF + 11 and absf(gap.y) < 9:
			return true
	return false


func _physics_process(dt: float) -> void:
	if not is_instance_valid(_rider) or SceneManager.is_world_input_blocked():
		return
	var foot := to_local(_rider.global_position) + Vector2.DOWN * 24
	var near := absf(foot.x - _pin.x) < 1230
	if _rider._is_dead or _rider.aboard_balloon or _rider.is_traversing_depth():
		_on_wood = false
		_jumping = false
		_spraying = false
		return
	if _jumping and _rider.is_on_floor():
		_touch_down(foot)
	if not near and _turn < 0:
		_on_wood = false
		_spraying = false
		return
	_spout(foot, dt)
	_clock += dt
	_flow.set_shader_parameter("phase", _clock * 1.9)
	_flash = maxf(0, _flash - dt * 1.65)
	if _rider.is_on_floor():
		var aboard := _standing(foot)
		if aboard and _turn < 0:
			_turn = 0
			_clock = 0
		_on_wood = aboard
	elif _on_wood:
		_on_wood = false
		var aimed := _way * Input.get_axis("move_left", "move_right") >= 0
		if _turn > 1.14 and _turn < 2.56 and aimed and foot.y < _pin.y - _radius + 9 \
				and _rider.velocity.y < -420 and Input.is_action_pressed("jump"):
			_jumping = true
			_reached = false
			var kick := 411.0 if GameManager.has_story_flag(GEAR) else 328.0
			_rider.velocity.x = _way * maxf(kick, _rider.velocity.x * _way)
			_rider.trail_imprint.take_wind(_rider)
	if _turn < 0:
		_angle = 0.055 * sin(2.9 * _clock)
	else:
		var before := _turn
		_turn += dt
		# The loose tooth catches at the crest. The pause is long enough
		# to see the receiving bank and set up a jump in either direction.
		var advance := smoothstep(0, 1.38, _turn)
		var release := smoothstep(2.36, 4.14, _turn)
		_angle = PI * (0.75 * advance + 1.25 * release)
		if before < 1.38 and _turn >= 1.38 and near:
			SoundManager.play_clasp()
			_flash = 1
		if _turn >= 4.14:
			_turn = -1
			_clock = 0
	_rim.rotation = _angle * _way
	for i in 2:
		_cars[i].position = _at(i, _angle)
	queue_redraw()


func _touch_down(foot: Vector2) -> void:
	# The crane's last roof is beyond the wheel's culling distance.
	# Keep the launch only while the skis are on one of its two runs.
	_jumping = false
	for track: PackedVector2Array in get_parent().route.mill_roofs:
		if foot.x >= track[0].x - 8 and foot.x <= track[-1].x + 8 \
				and absf(foot.y - Land.foot(track, foot.x).y) < 9:
			if track == _roof:
				_reached = true
				_rider.warm_runners()
			else:
				_jumping = true
			return


# A skier coming round the bend at speed can see the spray before the
# low bucket. Use the water to clear the wheel, or brake and ride it.
func _spout(foot: Vector2, dt: float) -> void:
	_froth = maxf(0, _froth - dt)
	if _rider._hurt_control_timer > 0 or _rider._stagger_timer > 0:
		_jumping = false
		_spraying = false
		return
	if _spraying:
		if _rider.is_on_floor():
			_spraying = false
		else:
			_rider.ease_descent(509)
		return
	if _rider.velocity.x * _way < 360 or _rider.velocity.y > -453 or not Input.is_action_pressed("jump") \
			or _rider._brake_held or Input.get_axis("move_left", "move_right") * _way <= 0:
		return
	var step := to_local(_rider._wind_foot)
	if not step.is_finite() or absf(step.x - _mouth.x) > 159 or foot.distance_to(step) > 76 \
			or absf(Land.foot(get_parent().ground, step.x).y - step.y) > 6:
		return
	var deck: PackedVector2Array = get_parent().route.mill_roofs[0]
	var target := Land.foot(deck, _pin.x + _way * 412)
	var lift := sqrt(2.0 * _rider.gravity * (step.y - target.y + 100))
	var arc: float = (lift + sqrt(200 * _rider.gravity)) / _rider.gravity
	var kick := absf(target.x - step.x) / arc
	_rider._wind_foot = Vector2.INF
	_rider.velocity = Vector2(_way * maxf(kick, absf(_rider.velocity.x)), -lift)
	_rider.trail_imprint.take_wind(_rider)
	_spraying = true
	_froth = 1
	_jumping = true
	_reached = false


func _spray() -> void:
	if _spraying and _froth > 0 and is_instance_valid(_rider):
		var step := to_local(_rider.global_position) + Vector2.DOWN * 24
		for i in 27:
			var t := fposmod(_clock * 2.7 + i * 0.137, 1.0)
			var p := step - _rider.velocity * (t * 0.23)
			p += Vector2(sin(i * 2.2), cos(i)) * (7 + t * 39) + Vector2.DOWN * (29 * t * t)
			var ink := Color(0.69, 0.95, 1.0, _froth * (1 - t))
			draw_line(p, p - _rider.velocity.normalized() * (4 + i % 9), ink, 2.8, true)
	Wash.glow(self, _mouth + Vector2.UP * 31, Vector2(212, 97), Color(0.35, 0.93, 1, 0.33 + _froth * 0.39))
	for i in _foam.size():
		var t := fposmod(_clock * 1.44 + i * 0.292, 1.0)
		var spawn := _foam[i]
		var dist := spawn.x - _mouth.x
		var lift := 95.0 + 29 * (i % 4) + _froth * 191
		var delta := Vector2((32 + 0.9 * (129 - absf(dist))) * _way, -lift)
		var tip := spawn + delta * t + Vector2.DOWN * t * t * lift * 0.52
		var tint := Color(0.5, 0.88, 1.0, (1.0 - t) * 0.91)
		draw_line(tip, tip + delta.normalized() * (7 + i % 8), tint, 2.7 + (i % 3), true)
		draw_circle(tip, 2.7, Color(0.95, 0.99, 1.0, tint.a))


func _draw() -> void:
	_spray()
	for i in 2:
		var at := _at(i, _angle)
		var mount := at + Vector2.DOWN * 17
		for dir in [-1, 1]:
			draw_line(mount, at + Vector2(62 * dir, 1), Color("#45291f"), 6, true)
			draw_line(mount, at + Vector2(62 * dir, 0), Color("#f3bb60"), 1.6, true)
		if i == 1:
			Wash.glow(self, at + Vector2(73, -32), Vector2(65, 72), Color(1, 0.5, 0.1, 0.58))
	if _flash > 0:
		Wash.glow(self, _pin, Vector2(131, 122), Color(1, 0.58, 0.1, _flash * 0.87))
	for i in 18:
		var t := fposmod(i * 0.31 + _clock * 1.6, 1)
		var offset := Vector2(_way * (12 + 120 * t), _radius + 16 - (79 + i % 6 * 14) * t * (1 - t))
		draw_line(_pin + offset, _pin + offset + Vector2(3 * _way, 6 * t),
				Color(0.71, 0.92, 1, 0.66 * sin(t * PI)), 2, true)
