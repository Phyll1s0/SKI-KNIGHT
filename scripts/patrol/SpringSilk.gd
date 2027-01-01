extends Node2D

# Between the dyed cloth and the stonework the low piste stays open.
# The first frame at each loom carries tension. A last, sloping frame
# lets a skier run back out on the snow without a compulsory leap.
const Land := preload("res://scripts/patrol/Relief.gd")
const Span := preload("res://scripts/systems/TrailUnderpass.gd")
const Goods := preload("res://scripts/patrol/SideGoods.gd")
const Gifts := preload("res://scripts/patrol/ParcelGifts.gd")
const Web := preload("res://scripts/effects/LoomWeb.gd")
const Crane := preload("res://scripts/effects/CraneKite.gd")

# Thread colour, perch, then the frames from bottom to top.
const LOOMS := {
	"nunatak": [2, 4790,
		[3920,818, 4100,845, 4300,838, 4480,803],
		[4470,661, 4650,678, 4850,652, 5020,685, 5300,795]],
	"fray_cliff": [0, 9590,
		[8440,710, 8710,719, 8970,753, 9230,745, 9370,698],
		[9140,537, 9350,552, 9540,565, 9710,553, 9960,646]],
	"dyer_hall": [3, 6340,
		[6550,790, 6720,810, 6970,839, 7210,802, 7360,782],
		[6020,593, 6230,625, 6380,636, 6570,661, 6730,614]],
	"wind_mill": [1, 8530,
		[7970,809, 8200,832, 8510,841, 8650,814, 8800,800],
		[7440,611, 7670,627, 7930,649, 8090,634, 8300,604],
		[7900,426, 8100,446, 8320,457, 8540,467, 8760,578, 8990,715, 9180,824]],
	"storm_walk": [0, 11970,
		[12410,794, 12650,826, 12920,842, 13140,860, 13440,905],
		[11530,521, 11730,565, 11900,620, 12150,649, 12420,607]],
}

var _rider: CharacterBody2D
var _bed: PackedVector2Array
var _steps: Array[PackedVector2Array]
var _cloth: Array[Web] = []
var _bird := Crane.new()
var _perch: Vector2
var _heading := 1
var _standing := -1
var _planted := false
var _lit_hem := false
var _draft := false
var _pulse := 0.0
var _time := 0.0
var _flight := -1.0
var _last := Vector2.INF


static func lay(room: Dictionary) -> void:
	if not LOOMS.has(room.id) or room.has("silks"):
		return
	var setup: Array = LOOMS[room.id]
	var runs: Array[PackedVector2Array] = []
	var views: PackedVector2Array = room.get("vistas", PackedVector2Array())
	for i in range(2, setup.size()):
		var edge := Land.shelf_at(room, Span.LATTICE, setup[i])
		room.decks[-1].silk = true
		runs.append(edge)
		views.append(edge[0] + Vector2.UP * 55)
		views.append(edge[-1] + Vector2.UP * 55)
	views.append(Land.foot(runs[-1], setup[1]) + Vector2.UP * 135)
	room.silks = runs
	room.vistas = views


static func dress(wing) -> void:
	if not wing.route.has("silks"):
		return
	var silk := new()
	silk.name = "SpringSilk"
	silk._rider = wing.rider
	silk.process_physics_priority = wing.rider.process_physics_priority + 1
	silk._bed = wing.ground
	silk._steps = wing.route.silks
	silk.z_index = -1
	wing.add_child(silk)
	silk._warp(LOOMS[wing.route.id])


func _warp(setup: Array) -> void:
	for i in _steps.size():
		var line := _steps[i]
		var web := Web.new()
		web.attach(get_parent(), line, (setup[0] + i * 2) % Web.DYES.size())
		_cloth.append(web)
		for point: Vector2 in [line[0], line[-1]]:
			var anchor := Land.foot(_bed, point.x)
			for lower in _steps.slice(0, i):
				if point.x >= lower[0].x and point.x <= lower[-1].x:
					anchor = Land.foot(lower, point.x)
			var cord := Line2D.new()
			cord.points = PackedVector2Array([point + Vector2.DOWN * 12, anchor])
			cord.default_color = Color("#46304a")
			cord.width = 4
			cord.z_index = -2
			add_child(cord)
			Goods.at(self, Goods.SPOOL, anchor + Vector2.DOWN * 4, 46, -2)
	_perch = Land.foot(_steps[-1], setup[1])
	_heading = 1 if _perch.x > (_steps[0][0].x + _steps[0][-1].x) * 0.5 else -1
	Goods.at(self, Goods.REEL, _perch + Vector2.DOWN * 4, 69)
	add_child(_bird)
	_fly()


func _under(foot: Vector2) -> bool:
	return foot.x >= _steps[0][0].x and foot.x <= _steps[0][-1].x \
			and absf(foot.y - Land.foot(_bed, foot.x).y) < 9


func _tier(foot: Vector2) -> int:
	for i in _steps.size():
		var rail := _steps[i]
		# A boot can still touch the lip with its centre one stride past it.
		var x := clampf(foot.x, rail[0].x, rail[-1].x)
		if absf(foot.x - x) < 18 and absf(foot.y - Land.foot(rail, x).y) < 11:
			return i
	return -1


func _physics_process(dt: float) -> void:
	if not is_instance_valid(_rider) or not _rider.can_take_trail_action():
		_clear()
		return
	var foot := to_local(_rider.global_position) + Vector2.DOWN * 24
	if absf(foot.x - _perch.x) > 2430:
		_clear()
		return
	if _last.distance_squared_to(foot) > 96 * 96:
		_clear()
	_time += dt
	_pulse = maxf(0, _pulse - dt * 1.45)
	if _rider.is_on_floor():
		_standing = _tier(foot)
		_draft = _standing >= 0
		_lit_hem = _standing < 0 and _under(foot) and _rider._brake_held and Gifts.active(Gifts.LAMP)
		if _standing >= 0:
			_pulse = 0.78
		elif _under(foot):
			_pulse = 0.86 if _lit_hem else 0.24
		if _flight < 0 and _standing == _steps.size() - 1 and absf(foot.x - _perch.x) < 87:
			_release()
	else:
		if _planted and _rider.velocity.y < -460 and Input.is_action_pressed("jump"):
			if _standing >= 0 and _standing < _steps.size() - 1:
				_bounce(false)
			# Brake and jump may arrive on adjacent ticks. Charge the lip
			# under the last grounded boot, never on an airborne pass.
			elif (_lit_hem or _rider._brake_held) and _under(_last) and Gifts.active(Gifts.LAMP):
				_bounce(true)
		_standing = -1
		if _draft:
			_ease(dt)
	_planted = _rider.is_on_floor()
	_last = foot
	for i in _cloth.size():
		_cloth[i].flutter(dt, foot.x, _pulse if i == maxi(0, _standing) else _pulse * 0.28)
	if _flight >= 0:
		_flight += dt
	_fly()
	queue_redraw()


func _clear() -> void:
	_standing = -1
	_last = Vector2.INF
	_planted = false
	_lit_hem = false
	_draft = false


func _bounce(through: bool) -> void:
	var steer := Input.get_axis("move_left", "move_right")
	_rider._wind_foot = Vector2.INF
	_rider.velocity.y = -837.0 if through else -696.0
	if absf(steer) > 0.45:
		var way := signf(steer)
		_rider.velocity.x = way * maxf(346, _rider.velocity.x * way)
	_draft = true
	_pulse = 1
	_rider.trail_imprint.take_wind(_rider)
	SoundManager.play_page()


func _ease(dt: float) -> void:
	# The suspended rig catches a missed leap. Absorb only the kinetic
	# energy taken out of this fall, exactly as on a handheld kite.
	var speed := _rider.velocity.y
	if speed <= 318:
		return
	_rider.velocity.y = move_toward(speed, 318, 2350 * dt)
	var lost: float = (speed * speed - _rider.velocity.y * _rider.velocity.y) / (2 * _rider.gravity)
	_rider._airborne_peak_y = minf(_rider.global_position.y, _rider._airborne_peak_y + lost)


func _release() -> void:
	_flight = 0
	_rider.warm_runners()
	SoundManager.play_clasp()
	var flag: String = "freed_crane_" + get_parent().route.id
	if not GameManager.has_story_flag(flag):
		GameManager.set_story_flag(flag)
		SaveSystem.save()


func _fly() -> void:
	var t := maxf(0, _flight)
	var launch := smoothstep(0, 1.2, t)
	var at := _perch + Vector2(_heading * (47 + 27 * sin(2.1 * _time) + 476 * t * launch),
			-122 + 14 * sin(2.6 * _time) - 155 * launch + 51 * sin(3.9 * t) * launch)
	_bird.glide(at, _heading, 3.7 * _time + 2.8 * t, -0.13 - 0.27 * sin(PI * launch),
			0.16 + 0.84 * launch)
	_bird.modulate.a = 1.0 - smoothstep(3.8, 4.7, t)


func _draw() -> void:
	if _flight >= 0:
		return
	var start := _perch + Vector2.UP * 33
	var end := _bird.position
	draw_polyline(PackedVector2Array([start, start.lerp(end, 0.52) + Vector2(-14, 4), end]),
			Color("#ffcb72"), 1.6, true)
