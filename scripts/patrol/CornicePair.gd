extends Node2D

# A passage counts only from one high bank to the other. The lower
# current can carry a missed skier back to either lip for another try.
const Art := preload("res://scripts/effects/CorniceRig.gd")
const Land := preload("res://scripts/patrol/Relief.gd")
const DAWN := preload("res://scripts/patrol/DawnSkip.gd").WIN

var path: PackedVector2Array
var rider: CharacterBody2D
var key: String
var _art := Art.new()
var _bank := 0
var _airborne := false
var _last := Vector2.INF
var _pool: Vector2
var _lower := false
var _rising := false
var _won := false
var _sails := false
var _line := false
var _shown := false


func _ready() -> void:
	z_index = -1
	process_physics_priority = rider.process_physics_priority + 2
	_pool = Land.foot(get_parent().ground, (path[2].x + path[3].x) * 0.5)
	_won = GameManager.has_story_flag(key)
	_sails = key == "rise_three" and GameManager.has_story_flag(DAWN)
	var feet := PackedVector2Array()
	for point in [2, 3]:
		var side := 1.0 if point == 2 else -1.0
		var foot := Land.foot(path, path[point].x - 64 * side)
		feet.append(foot + Vector2.DOWN * 4 - _pool)
	_art.position = _pool
	add_child(_art)
	_art.rig(key, feet, _won)
	GameManager.story_flag_changed.connect(_changed)


func _changed(flag: String, on: bool) -> void:
	if flag == key:
		_won = on
	if flag == DAWN and key == "rise_three":
		_sails = on


func _clear_bank() -> void:
	_bank = 0
	_airborne = false


func _physics_process(dt: float) -> void:
	if not is_instance_valid(rider):
		return
	var foot := to_local(rider.global_position) + Vector2.DOWN * 24
	_step(dt, foot)
	_art.visible = absf(foot.x - _pool.x) < 1690
	if _art.visible:
		_art.pose(dt, foot - _pool, _bank, _won, _sails, _rising, _line)


func _step(dt: float, foot: Vector2) -> void:
	var reset := _last.distance_to(foot) > 123
	_last = foot
	var on_course := foot.x >= path[0].x - 52 and foot.x <= path[5].x + 52
	if reset or not on_course or not rider.can_take_trail_action():
		_clear_bank()
		_line = false
		_lower = false
		_rising = false
		return
	if not rider.is_on_floor():
		_fly(dt, foot)
		return
	_rising = false
	_lower = false
	var bank := 1 if foot.x <= path[2].x + 14 else (2 if foot.x >= path[3].x - 14 else 0)
	if not bank or absf(Land.foot(path, foot.x).y - foot.y) > 18:
		_clear_bank()
		if absf(foot.x - _pool.x) > 1010:
			_line = false
		_lower = absf(foot.x - _pool.x) <= 194 or _line
		if _line and not _shown and not _won and TrailOptions.values.input_hints:
			var hud: Node = get_parent().world.get_node_or_null("HUD")
			if hud:
				_shown = true
				hud.show_echo("绳索接住了你，长跳回桥。")
		return
	_line = false
	if _airborne and _bank != 0 and bank != _bank and not _won:
		GameManager.set_story_flag(key)
		SoundManager.play_home_bell(true)
		SaveSystem.save()
	_airborne = false
	_bank = bank


func _fly(dt: float, foot: Vector2) -> void:
	if _lower and rider.snow_takeoff and Input.is_action_pressed("jump"):
		# Reserve this impulse for a real takeoff from the snow at the spool.
		# The skier chooses the side. An air jump under a bank can't claim it.
		_rising = true
		var turn := Input.get_axis("move_left", "move_right")
		var swing := smoothstep(255.0, 710.0, (_pool.x - foot.x) * turn)
		var height := maxf(190, foot.y - minf(path[2].y, path[3].y) + 105 + swing * 128)
		rider.velocity.y = -sqrt(2.0 * rider.gravity * height)
		rider._wind_foot = Vector2.INF
		rider.trail_imprint.take_wind(rider)
	_lower = false
	var steer := Input.get_axis("move_left", "move_right")
	if _rising and absf(steer) >= 0.4 and rider.velocity.y < 0:
		# Lean on the rising air. Farther ice asks for a longer push.
		var dir := signf(steer)
		var lip := path[3] if dir > 0 else path[2]
		var distance := (lip.x - foot.x) * dir
		var reach := maxf(0.5, (451 - rider.velocity.y) / rider.gravity)
		var drift := clampf((distance + 106) / reach, 0.0, minf(rider.trail_speed(), 694.0))
		if rider.velocity.x * dir < drift:
			rider.velocity.x = move_toward(rider.velocity.x, dir * drift, (2600 if _line else 1180) * dt)
	# Fast skis can clear the rim and land well down the far slope.
	# Judge a miss against the snow below those skis, not the lip behind.
	var floor_y := maxf(path[2].y, path[3].y)
	if foot.x < path[2].x or foot.x > path[3].x:
		floor_y = Land.foot(path, foot.x).y
	if foot.y > floor_y + 32:
		if _bank and _airborne and absf(foot.x - _pool.x) <= 816:
			_line = true
		_clear_bank()
	if _rising or _line or (foot.x > path[2].x - 414 and foot.x < path[3].x + 414):
		rider.ease_descent(456)
	elif _airborne:
		# The line still cushions a long jump towards the downhill runout.
		rider.ease_descent(634)
	if _bank == 0:
		return
	if not _airborne and foot.y < path[_bank + 1].y - 27:
		_airborne = true
	var way := 1 if _bank == 1 else -1
	if _sails and _airborne and absf(foot.x - _pool.x) < 390 \
			and steer * way > 0 and rider.velocity.x * way > 0 \
			and Input.is_action_pressed("jump") and not Input.is_action_pressed("brake"):
		rider.velocity.x = way * move_toward(absf(rider.velocity.x), maxf(555, absf(rider.velocity.x)), 928 * dt)
		rider.ease_descent(219)
