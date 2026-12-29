extends Node2D

const Land := preload("res://scripts/patrol/Relief.gd")
const Span := preload("res://scripts/systems/TrailUnderpass.gd")
const Goods := preload("res://scripts/patrol/SideGoods.gd")
const Cabin := preload("res://assets/generated/foregrounds/foothill_cabin.webp")
const Powder := preload("res://assets/generated/terrain/snow_lips.webp")
const RIDGE := 2020.0
const AXLE := 16446.0
const PITCH := TAU / 5.0
const UPWASH := 490.0

var _rider: CharacterBody2D
var _beds: Array
var _falling := false
var _fan: Sprite2D
var _teeth: Array[Sprite2D] = []
var _lee := 0.0
var _cut := 0.0
var _drift: Sprite2D
var _slide := 0.0
var _settle := 0.0


static func lay(room: Dictionary) -> void:
	if room.chapter != 3 or room.id not in ["west_tooth", "boreal_porch"] or room.has("mill_beds"):
		return
	var views: PackedVector2Array = room.get("vistas", PackedVector2Array())
	if room.id == "west_tooth":
		# Only the upturned east end of the feed is within a jump of the
		# cutters. Their west lip empties straight onto the old stone arch.
		room.mill_beds = [
			Land.shelf_at(room, Span.TIMBER, [16665,517, 16940,493, 17160,428, 17300,426]),
			Land.shelf_at(room, Span.TRESTLE, [16630,334, 16720,314, 16940,304, 17195,319])]
		views.append(Vector2(AXLE, 243))
		views.append(Land.foot(room.mill_beds[1], 16944))
	else:
		room.mill_beds = [
			Land.shelf_at(room, Span.TIMBER, [1130,812, 1440,775, 1660,748, 1900,762]),
			Land.shelf_at(room, Span.TIMBER, [1650,650, 1840,601, 1990,526, 2080,538,
					2310,640, 2450,708, 2640,671]),
			Land.shelf_at(room, Span.TIMBER, [2815,747, 3010,743, 3260,797])]
		views.append(Vector2(RIDGE, 532))
		views.append(Land.foot(room.mill_beds[1], 2600))
	room.vistas = views


static func dress(wing) -> void:
	var room: Dictionary = wing.route
	if not room.has("mill_beds") or wing.has_node("CrosswindMill"):
		return
	var mill := new()
	mill.name = "CrosswindMill"
	mill.z_index = -2
	mill._beds = room.mill_beds
	mill._rider = wing.rider
	mill.process_physics_priority = wing.rider.process_physics_priority + 2
	wing.add_child(mill)
	if room.id == "west_tooth":
		mill._mill(room.sections[5].bridge)
	else:
		mill._porch(room.ground)


func _support(foot: Vector2) -> int:
	if _rider.is_on_floor():
		for i in _beds.size():
			var rail: PackedVector2Array = _beds[i]
			# The tail of the 28 px collider can still rest on a lip.
			if foot.x >= rail[0].x - 14 and foot.x <= rail[-1].x + 14 \
					and absf(Land.foot(rail, foot.x).y - foot.y) < 8:
				return i
	return -1


func _physics_process(dt: float) -> void:
	if not is_instance_valid(_rider):
		return
	var foot := to_local(_rider.global_position) + Vector2.DOWN * 24
	if absf(foot.x - (AXLE if _fan else RIDGE)) > 2180 or _rider._is_dead or _rider.is_traversing_depth() \
			or _rider._stagger_timer > 0 or _rider._hurt_control_timer > 0:
		_falling = false
		return
	var bed := _support(foot)
	if _fan:
		_grind(foot, bed, dt)
	else:
		_shed(foot, bed, dt)
	# The upwash catches a spill off a new roof, never a valley jump.
	# As on the kite, only unsupported descent counts as free fall.
	if _rider.is_on_floor():
		_falling = bed >= 0
	elif _falling and _rider.velocity.y > UPWASH:
		_rider.velocity.y = UPWASH
		var drop: float = UPWASH * UPWASH / (2.0 * _rider.gravity)
		_rider._airborne_peak_y = maxf(_rider._airborne_peak_y, _rider.global_position.y - drop)


func _mill(arch: PackedVector2Array) -> void:
	var base := Land.foot(arch, AXLE) + Vector2.DOWN * Goods.bury(Goods.SAIL)
	var mast := Goods.at(self, Goods.SAIL, base, 340, -2)
	mast.modulate = Color("#bcd1eb")
	_fan = mast.get_node("Rotor")
	# All three hubs lie on the same shaft; register the wheels to the
	# painted bearings, even where the ski surface curves away.
	var housing := Sprite2D.new()
	housing.texture = Span.WORKSHOP
	housing.region_enabled = true
	housing.region_rect = Rect2(31, 52, 712, 261)
	housing.offset = Vector2(-2, -16)
	housing.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	housing.scale = Vector2(0.62, 0.47)
	housing.position = Land.foot(_beds[1], 16822) + Vector2.DOWN * 67
	housing.rotation = -0.048
	housing.modulate = Color("#b5c8de")
	add_child(housing)
	for dx in [-195, 0, 194]:
		var axle := housing.transform * Vector2(dx, 0)
		var gear := Goods.at(self, Goods.GEAR, axle, 130)
		gear.offset = Vector2(2, 4)
		gear.modulate = Color("#b9bfd2")
		_teeth.append(gear)


func _grind(foot: Vector2, bed: int, dt: float) -> void:
	_fan.rotation = fposmod(_fan.rotation - dt * 0.94, TAU)
	# The first red panel is centred 34 degrees above the outlet. The
	# snow stream and the force on the skis use the same shutter.
	var angle := wrapf(_fan.rotation - deg_to_rad(34), -PITCH * 0.5, PITCH * 0.5)
	_lee = 1.0 - smoothstep(0.25, 0.49, absf(angle))
	for i in _teeth.size():
		_teeth[i].rotation = _fan.rotation * (4 if i != 1 else -4)
	_cut = move_toward(_cut, 0, dt * 4)
	if bed == 1 and foot.x < 17010 and not _rider._brake_held:
		# In the lee the cutters bite west. Between blades the crosswind
		# can push a slow skier back; an edged ski holds its place.
		var target := lerpf(215.0, -485.0, _lee)
		if target > _rider.velocity.x or Input.is_action_pressed("move_left"):
			_rider.velocity.x = move_toward(_rider.velocity.x, target, dt * 1380)
		_cut = maxf(_cut, _lee)
	queue_redraw()


func _draw() -> void:
	if not _fan or (_lee == 1.0 and _cut == 0):
		return
	for i in 17:
		var t := fposmod(i * 0.382 - _fan.rotation * 2, 1.0)
		var at := Vector2(AXLE + 157 + 442 * t, 294 - i * 11 % 68 + 8 * sin(i + t * TAU))
		var tint := Color(0.82, 0.94, 1.0, (1.0 - _lee) * sin(t * PI) * 0.85)
		draw_line(at, at + Vector2(17 + i % 5 * 6, -3), tint, 1.8, true)
	if _cut > 0:
		for i in 16:
			var t := fposmod(i * 0.53 - _fan.rotation * 3, 1.0)
			var point := _teeth[i % 3].position + Vector2(29 - t * 84, -61 - (19 + i % 4 * 8) * sin(t * PI))
			draw_circle(point, 1.5 + i % 3, Color(1, 0.95, 0.76, _cut * (1.0 - t)))


func _porch(ground: PackedVector2Array) -> void:
	var hut := Polygon2D.new()
	hut.texture = Cabin
	hut.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	hut.position = Land.foot(ground, 2145)
	hut.z_index = -2
	hut.modulate = Color("#acd0ed")
	Land.fit_stonework(hut, hut.position, ground, Rect2(Vector2.ZERO, Cabin.get_size()), 482)
	hut.scale.x = 990.0 / (482.0 * Cabin.get_size().aspect())
	add_child(hut)
	_drift = Sprite2D.new()
	_drift.texture = Powder
	_drift.region_enabled = true
	_drift.region_rect = Rect2(788, 323, 736, 157)
	_drift.offset.y = -70
	_drift.scale = Vector2(0.29, 0.26)
	_drift.position = Land.foot(_beds[1], RIDGE)
	add_child(_drift)


func _shed(foot: Vector2, bed: int, dt: float) -> void:
	var roof: PackedVector2Array = _beds[1]
	if _settle > 0:
		_settle = maxf(0, _settle - dt)
		var t := 1.3 - _settle
		if t < 0.5:
			var way := 1 if _drift.flip_h else -1
			var lip := roof[-1] if way > 0 else roof[0]
			_drift.position = lip + Vector2(way * t * 244, t * t * 480)
			_drift.rotation = way * t * 2.6
			_drift.modulate.a = 1.0 - smoothstep(0.1, 0.5, t)
		else:
			_drift.position = Land.foot(roof, RIDGE)
			_drift.rotation = 0
			_drift.modulate.a = smoothstep(0.5, 1.3, t)
		return
	if _slide == 0:
		if bed != 1 or absf(foot.x - RIDGE) > 15 or absf(_rider.velocity.x) < 55 or _rider._brake_held:
			return
		_slide = signf(_rider.velocity.x) * clampf(absf(_rider.velocity.x), 185, 580)
		_drift.flip_h = _slide > 0
	var way := signf(_slide)
	_slide = move_toward(_slide, way * 580, 680 * dt)
	var x := _drift.position.x + _slide * dt
	var left := roof[0].x
	var right := roof[-1].x
	if x < left or x > right:
		_slide = 0
		_settle = 1.3
		return
	_drift.position = Land.foot(roof, x)
	_drift.rotation = (Land.foot(roof, x + 35) - Land.foot(roof, x - 35)).angle()
	# The slab runs on without the rider. Dig in and it spills through
	# the open eave; keep contact and it carries speed over the last lip.
	if bed == 1 and absf(foot.x - x) < 108 and not _rider._brake_held and _rider.velocity.x * way >= 0:
		_rider.velocity.x = move_toward(_rider.velocity.x, _slide, 2240 * dt)
