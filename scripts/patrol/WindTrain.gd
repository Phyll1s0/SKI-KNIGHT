extends Node2D

# The flying line never sets a position or disables collisions. Jump up
# to the lower loop and keep holding to travel. The brake winds the line
# in for a high pass through the sun. Letting go drops to the road below.
const Kite := preload("res://scripts/effects/SunDragon.gd")
const Wash := preload("res://scripts/effects/ReflectedLight.gd")
const Gifts := preload("res://scripts/patrol/ParcelGifts.gd")
const Land := preload("res://scripts/patrol/Relief.gd")
const Goods := preload("res://scripts/patrol/SideGoods.gd")
# Ground spool, handover above a real shelf, belly of the line, sun position.
const SPANS := {
	"nunatak": [14106, Vector2(15982, 736), 93, 0.60],
	"lee_quarry": [6520, Vector2(8635, 626), 137, 0.43],
	"spun_walk": [13830, Vector2(15451, 414), 114, 0.69],
	"kite_yard": [9940, Vector2(8500, 637), 100, 0.58],
	"white_bow": [6220, Vector2(8610, 634), 126, 0.52]
}
const SUN := "sun_kite_threaded"
var _rider: CharacterBody2D
var _dragon := Kite.new()
var _spool: Vector2
var _end: Vector2
var _loop: Vector2
var _halo: Vector2
var _sag := 0.0
var _dir := 1
var _travel := 0.0
var _free := 0.0
var _away := Vector2.ZERO
var _held := false
var _trim := 0.0
var _saved := false
var _hit := false
var _flash := 0.0
var _clock := 0.0
var _fall := 0.0
var _last := Vector2.INF
var _guide := false
var _ridge := false
var _passing := 0.0
var _station := false
var _crest: PackedVector2Array
var _gallery: PackedVector2Array
var _close := false
var _catch_width := 150.0
var _long_loop := false
var _ring_offset := 0.0


static func lay(room: Dictionary) -> void:
	if not SPANS.has(room.id) or room.has("sun_line") or room.id == "white_bow":
		return
	var plan: Array = SPANS[room.id]
	var start := Land.foot(room.ground, plan[0]) + Vector2.UP * 155
	var arc: Vector2 = start.lerp(plan[1], plan[3]) + Vector2.UP * (plan[2] + 125)
	var views: PackedVector2Array = room.get("vistas", PackedVector2Array())
	views.append(arc)
	room.vistas = views
	room.sun_line = true


static func dress(wing) -> void:
	var key: String = wing.route.id
	if not SPANS.has(key):
		return
	if key == "white_bow" and not (GameManager.has_story_flag(SUN) or GameManager.has_story_flag("rescue_kite")):
		return
	rig(wing, SPANS[key])


static func rig(wing, plan: Array):
	var line := new()
	line.name = "WindTrain"
	line._rider = wing.rider
	line._close = wing.route.id == "white_bow"
	line.process_physics_priority = wing.rider.process_physics_priority + 2
	line.z_index = -1
	wing.add_child(line)
	line._string(wing.ground, plan)
	return line


# The highland descent introduces the paper train. Keep it untethered
# and clear of both the avalanche slope and the patrol below the bridge.
static func highland(world: Node2D, rider: CharacterBody2D) -> void:
	var gust := new()
	gust._ridge = true
	gust._rider = rider
	gust.z_index = -4
	var lee := world.get_node("LeeCrest")
	gust._crest = lee.transform * lee.profile
	gust._gallery = world.get_node("SurveyLake/ShelfWest/Col").polygon.slice(0, 5)
	gust._dragon.scale = Vector2.ONE * 0.51
	gust.add_child(gust._dragon)
	gust.hide()
	world.add_child(gust)


func _string(bed: PackedVector2Array, plan: Array) -> void:
	_spool = Land.foot(bed, plan[0])
	_end = plan[1]
	_sag = plan[2]
	_dir = int(signf(_end.x - _spool.x))
	_halo = _arc(plan[3]) + Vector2.UP * 117
	_saved = GameManager.has_story_flag(SUN)
	_dragon.scale = Vector2(_dir, 1) * (0.74 if _close else 0.89)
	add_child(_dragon)
	var stake := Land.foot(bed, _spool.x - _dir * 28)
	Goods.at(self, Goods.REEL, stake + Vector2.DOWN * 4, 61, -2)
	_loose(0.0)


func _arc(t: float) -> Vector2:
	return (_spool + Vector2.UP * 135).lerp(_end, t) + Vector2.UP * (_sag * sin(t * PI))


# Sample only the remaining free line. Dropping the grip restores
# the snow route on the next map opening.
func flight() -> PackedVector2Array:
	var begin := clampf(_travel, 0, 1) if _held else 0.0
	var path := PackedVector2Array([_rider.global_position + Vector2.DOWN * 24 if _held else to_global(_spool)])
	for i in 25:
		path.append(to_global(_arc(lerpf(begin, 1.0, i / 24.0))))
	return path


func _physics_process(dt: float) -> void:
	if not is_instance_valid(_rider):
		return
	var foot := to_local(_rider.global_position) + Vector2.DOWN * 24
	if _ridge:
		_fly_past(dt, foot)
		return
	var teleported := _last.is_finite() and _last.distance_to(foot) > 100
	_last = foot
	var x := (foot.x - _spool.x) * _dir
	var length := absf(_end.x - _spool.x)
	visible = x > -1290 and x < length + 1030 and absf(foot.y - _spool.y) < 1270
	if not visible or not _rider.can_take_trail_action() or teleported:
		_drop()
		_fall = 0
		_ring_offset = 0
		_free = 0
		return
	_clock += dt
	_flash = maxf(0.0, _flash - dt)
	_fall = maxf(0.0, _fall - dt)
	var jumping := Input.is_action_pressed("jump")
	if _held:
		if not jumping or _rider.is_on_floor() or _rider.velocity.x * _dir < -110:
			_drop()
		else:
			_pull(foot, x / length, dt)
	if not _held:
		_loose(dt)
		if _rider.is_on_floor():
			_fall = 0
		elif _fall > 0:
			_rider.ease_descent(340)
		elif _free <= 0 and jumping and absf(x) < _catch_width and _rider.velocity.x * _dir > -25:
			var reach := 128 if Gifts.active(Gifts.KITE) else 88
			if (foot + Vector2.UP * 30).distance_to(_loop) <= reach and foot.y < _spool.y - 63:
				_catch(foot)
	queue_redraw()


func _catch(foot: Vector2) -> void:
	_free = 0
	_dragon.modulate.a = 1
	_held = true
	_hit = false
	_guide = Gifts.active(Gifts.KITE)
	_loop = foot + Vector2.UP * 39
	_rider._wind_foot = Vector2.INF
	_rider.trail_imprint.take_wind(_rider)
	SoundManager.play_clasp()


func _pull(foot: Vector2, t: float, dt: float) -> void:
	if t >= 1:
		_drop()
		return
	# The skier sets the pace. A reclaimed kite takes the weight early
	# and carries a braked jump farther up the line.
	var trim: bool = _rider._brake_held
	_trim = move_toward(_trim, 1 if trim else 0, dt * (3.6 if _guide else 2.1))
	var steer := Input.get_axis("move_left", "move_right") * _dir
	var speed := lerpf(414, 532, maxf(steer, 0.0))
	if steer < -0.55:
		_drop()
		return
	var limit := 1 - smoothstep(0.70, 1.0, t)
	speed *= lerpf(0.46, 1.0, limit)
	var pull := speed * (1 - _trim * 0.16)
	var p := _arc(clampf(t, 0, 1))
	var lift := (128 if _guide else 102) * _trim * limit
	var desired := clampf((p.y - lift - foot.y) * 7.0, -455, 375)
	_rider.velocity.x = move_toward(_rider.velocity.x, pull * _dir, 2100 * dt)
	_rider.velocity.y = move_toward(_rider.velocity.y, desired, 2580 * dt)
	_rider.ease_descent(266)
	_travel = t
	_loop = foot + Vector2(11 * _dir, -42)
	var up := Vector2(42 * _dir, -82 - (1 - _trim) * 50)
	_dragon.fly(_loop + up, dt, (0.07 * sin(t * PI * 3) - 0.14) * _dir, 1, _flash)
	if not _hit and (foot + Vector2.UP * 25).distance_to(_halo) < (73 if _guide else 52):
		_hit = true
		_flash = 1
		SoundManager.play_narrative_chime()
		if not _saved:
			_saved = true
			GameManager.set_story_flag(SUN)
			SaveSystem.save()


func _drop() -> void:
	if _held:
		_fall = 2.3
		_free = 1
		_away = _dragon.position
	_held = false
	_trim = 0
	_travel = 0


func lower_ring() -> void:
	_long_loop = true
	_catch_width = 331


func _loose(dt: float) -> void:
	if _free > 0:
		_free = maxf(0, _free - dt * 0.93)
		var t := 1 - _free
		var fly := _away + Vector2(656 * _dir, -193 - 148 * t) * t
		_dragon.fly(fly, dt, -_dir * (0.15 + 0.48 * t), 0.85, _flash)
		_dragon.modulate.a = 1 - smoothstep(0.53, 1.0, t)
		_loop = fly + Vector2(-_dir * (38 + 73 * t), 78 + 15 * sin(12 * t))
		return
	_dragon.modulate.a = minf(1, _dragon.modulate.a + dt * 3)
	var ripple := 7 * sin(_clock * 2.5)
	_loop = _spool + Vector2((24 + 12 * sin(_clock * 1.65)) * _dir, -136 + ripple)
	if _long_loop:
		var run := to_local(_rider.global_position).x - _spool.x
		var pull := clampf(run - 14, -157.0, 236.0) if absf(run) < 362 and Input.is_action_pressed("jump") else 0.0
		_ring_offset = move_toward(_ring_offset, pull, dt * (1670 if pull > 0 else 855))
		_loop += Vector2(_ring_offset, absf(_ring_offset) * 0.14)
	var anchor := _loop + Vector2((37 + 26 * sin(_clock * 1.2)) * _dir, (-79 if _close else -111) + ripple * 0.82)
	_dragon.fly(anchor, dt, (-0.14 + 0.07 * sin(2.1 * _clock)) * _dir, 0.0, float(_saved) * 0.42)


func _fly_past(dt: float, foot: Vector2) -> void:
	# The upper pass climbs over the near gallery. The alternate pass
	# crosses the actual opening between the return lift and the wind lip.
	if _passing >= 1:
		return
	if _passing == 0:
		var crest := foot.x > 3820 and foot.x < 4480 and foot.y < 580
		_station = foot.x > 6880 and foot.x < 7490 and foot.y > 635
		if not (crest or _station) or not _rider.can_take_trail_action():
			return
		visible = true
	var wind: bool = get_parent()._tailwind_active
	_passing = minf(1, _passing + dt * (0.43 if wind else 0.33))
	var t := _passing
	var at := Vector2.ZERO
	var angle := -0.15 + 0.12 * sin(7 * t)
	if _station:
		at.x = lerpf(7160, 7656, t)
		at.y = lerpf(734, 678, t) - 17 * sin(PI * t)
		angle *= 0.61
	else:
		at.x = foot.x + lerpf(64, 452, t)
		# Bank the trailing fins uphill. The gallery stands above
		# the lake, so the train has to clear it even after a dive.
		angle = lerpf(0.39, -0.28, smoothstep(4360, 4950, at.x))
		var bank := Land.foot(_crest, at.x - 310)
		var roof := Land.foot(_gallery, at.x + 212)
		at.y = minf(foot.y - 167, minf(bank.y - 52, roof.y - 121))
		at.y -= sin(t * PI) * 21
	var lit := GameManager.has_story_flag("highland_wind_vane_calibrated")
	_dragon.fly(at, dt, angle, 0.67 if wind else 0.13, 0.63 if lit else 0.0)
	_dragon.modulate.a = smoothstep(0, 0.13, t) * (1 - smoothstep(0.72, 1, t))
	if _passing >= 1:
		hide()


func _draw() -> void:
	if _ridge:
		return
	var root := _dragon.position
	var anchor := _loop if _held or _free > 0 else _spool + Vector2(-28 * _dir, -30)
	for pair in [[root, _loop], [_loop, anchor]]:
		if pair[0] == pair[1]:
			continue
		draw_line(pair[0], pair[1], Color(Color("#502031"), _dragon.modulate.a), 3.5, true)
		draw_line(pair[0], pair[1], Color(Color("#ffcb70"), _dragon.modulate.a), 1.6, true)
	var twist := sin(_clock * 2.9) * 0.14
	Kite.ring(self, _loop, 18 if _held or _free > 0 else 39, twist, 0.85 if _held else 0.3, _dragon.modulate.a)
	if not _hit or _flash > 0:
		Kite.ring(self, _halo, 51 + 19 * _flash, twist * 0.54, _flash)
		Wash.glow(self, _halo, Vector2(154, 158), Color(1, 0.74, 0.19, _flash * 0.57))
