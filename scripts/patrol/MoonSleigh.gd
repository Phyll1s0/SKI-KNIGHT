extends Node2D

# Park just off either snow bank. On the crossing the hand brake trims
# height instead of stopping the sleigh. Both original routes stay open.
const Album := preload("res://scripts/systems/RidgeAlbum.gd")
const Glow := preload("res://scripts/effects/MoonRunner.gd")
const Land := preload("res://scripts/patrol/Relief.gd")
const Gifts := preload("res://scripts/patrol/ParcelGifts.gd")
# Both pairs of runners share the level ice at 920 at their docks.
const START := 11255.0
const END := 15190.0
const QUAY := 851.0
const HALF := 144.0
const SPEED := 442.0
const STARS := [12245.0, 13225.0, 14170.0]
const DROP := 185.0

var _rider: CharacterBody2D
var _car := AnimatableBody2D.new()
var _roof := CollisionShape2D.new()
var _sky := Glow.new()
var _stars := PackedVector2Array()
var _lit := [false, false, false]
var _air := preload("res://scripts/patrol/CarriageJump.gd").new()
var _docked := true
var _direction := 1
var _occupied := false
var _away := 0.0
var _safety := 0.0
var _pace := 0.0
var _weight := 1.0
var _x := START
var _dwell := 0.0
var _hinted := false
var _last := Vector2.INF


static func lay(room: Dictionary) -> void:
	if room.id != "wane_dock":
		return
	# Leave a launch on both sides of the quay. Keep the original
	# patrol and its clearance flag, between the landing and the drive.
	for stop in room.stops:
		if stop.kind == "patrol" and stop.section == 4 and stop.place.x < END + 800:
			stop.at = 0.23
			var bend: Dictionary = room.sections[4]
			stop.place = Land.foot(room.ground, bend.start + bend.length * stop.at)
	room.sections[3].tailwind = Album.WIND
	room.sleigh = true
	var views: PackedVector2Array = room.get("vistas", PackedVector2Array())
	for i in 3:
		views.append(_target(i) + Vector2.UP * 86)
	room.vistas = views


# Give the lower rider the two banks. From the sleigh, leave
# enough of the far sky visible to anticipate the next change.
static func frame(at: Vector2, focus: Vector2, half: float) -> Vector2:
	var distance := maxf(START - at.x, at.x - END)
	var near := 1.0 - smoothstep(0.0, 741.0, distance)
	var low := smoothstep(713, 895, at.y)
	var view := Vector2(focus.x * 0.48, maxf(focus.y, 205.0 - half))
	return focus.lerp(view, near * low)


static func _height(x: float, weight: float) -> float:
	var rim := minf(x - START, END - x)
	return QUAY - smoothstep(0, 1010, rim) * (QUAY - 639 + DROP * (1 - weight)) \
			- smoothstep(1000, 1860, rim) * 41.0


static func _target(i: int) -> Vector2:
	var x: float = STARS[i]
	return Vector2(x, _height(x, 1.0 if i == 1 else 0.0) - 39.0)


static func dress(wing) -> void:
	if not wing.route.has("sleigh") or not Album.lit():
		return
	var run := new()
	run.name = "MoonSleigh"
	run._rider = wing.rider
	run.process_physics_priority = wing.rider.process_physics_priority + 1
	run.z_index = -2
	wing.add_child(run)
	run._build()


func _build() -> void:
	var shape := RectangleShape2D.new()
	shape.size = Vector2(HALF * 2, 12)
	_roof.shape = shape
	_roof.one_way_collision = true
	_roof.one_way_collision_margin = 3.5
	_roof.position.y = 6
	_car.add_child(_roof)
	if to_local(_rider.global_position).x > STARS[1]:
		_direction = -1
		_x = END
	_car.position = Vector2(_x, _height(_x, 1.0))
	for i in 3:
		_stars.append(_target(i))
		_lit[i] = GameManager.has_story_flag(Album.WINDOWS[i])
	add_child(_car)
	add_child(_sky)
	_sky.light(_car, _stars, _lit, QUAY)


func survey_crossing(paper, id: String) -> void:
	paper.add_rocker(id, _roof, HALF)


func _physics_process(dt: float) -> void:
	var foot := to_local(_rider.global_position) + Vector2.DOWN * 24
	var live: bool = _rider.can_take_trail_action() and foot.distance_to(_last) < 134
	_last = foot
	if _occupied and live:
		_air.check_seam(_rider, _car, HALF * 2)
	var gap := foot - _car.position
	var aboard: bool = live and _rider.is_on_floor() and absf(gap.x) <= HALF + 8 and absf(gap.y) < 9
	if aboard:
		_away = 0.0
		_safety = 2.7
		# Snow on the roof takes up excess speed as the skier lets go.
		# An explicit lean can still leave the car at any time.
		if _rider._brake_held or absf(Input.get_axis("move_left", "move_right")) < 0.15:
			# At the rounded tip a capsule can touch the top while
			# its centre is still a few pixels over the lip.
			var speed := move_toward(_rider.velocity.x, 0, 4900 * dt)
			var room := HALF - 15.0
			_rider.velocity.x = clampf(speed, (-room - gap.x) * 12.0, (room - gap.x) * 12.0)
		if _docked and not _occupied:
			_depart()
		_load_stars()
	elif not live or _rider.is_on_floor():
		_safety = 0.0
	elif _safety > 0:
		_safety = maxf(0, _safety - dt)
		_rider.ease_descent(564)
	if not aboard:
		_away += dt
	_travel(dt, aboard, foot.x)
	_air.follow(_rider, _pace * _direction, live and _safety > 0, _occupied, aboard)
	_occupied = aboard
	_sky.fly(foot, dt, aboard, _pace * _direction, _weight)


func _depart() -> void:
	_docked = false
	_dwell = 0.5
	SoundManager.play_clasp()
	if _hinted or not TrailOptions.values.input_hints:
		return
	var hud: Node = get_parent().world.get_node_or_null("HUD")
	if hud:
		hud.show_echo("按住刹车下降，松开升高。")
	_hinted = true


func _travel(dt: float, aboard: bool, x: float) -> void:
	if _docked:
		# Bring an empty car across when the skier reaches the other
		# shore by the lower road. Never return it out from under a jump.
		if not aboard and _away > 2.6 and (x - _x) * _direction > END - START - 810:
			_docked = false
			_dwell = 0.0
		else:
			return
	if _dwell > 0:
		_dwell -= dt
		return
	if aboard:
		var lower := Input.is_action_pressed("brake")
		_weight = move_toward(_weight, float(lower), dt * 1.79)
	var end := END if _direction > 0 else START
	var remaining := absf(_x - end)
	_pace = move_toward(_pace, minf(SPEED, sqrt(2.0 * 542 * remaining)), 545.0 * dt)
	_x = move_toward(_x, end, _pace * dt)
	_car.position = Vector2(_x, _height(_x, _weight))
	if _x == end:
		_docked = true
		_direction *= -1
		_pace = 0.0
		_weight = 1.0
		_away = 0.0


func _load_stars() -> void:
	var radius := Vector2(173, 83) if Gifts.active(Gifts.KITE) else Vector2(128, 56)
	for i in 3:
		if _lit[i]:
			continue
		var offset := _stars[i] - (_car.position + Vector2.UP * 39)
		if absf(offset.x) > radius.x or absf(offset.y) > radius.y:
			continue
		_lit[i] = true
		GameManager.set_story_flag(Album.WINDOWS[i])
		_sky.catch_light(i)
		var full := false not in _lit
		if full:
			GameManager.set_story_flag(Album.WIND)
		SoundManager.play_home_bell(full)
		SaveSystem.save_ridge_album()
