extends Node2D

# A skip across the heated water. The chime from the far gallery can
# sustain a second jump, but only for a skier still holding the first.
const Mirror := preload("res://scripts/effects/WellMirror.gd")
const Hammer := preload("res://scripts/patrol/HammerRide.gd")
const Patch := preload("res://scripts/patrol/SnowPatch.gd")
const Gifts := preload("res://scripts/patrol/ParcelGifts.gd")
const JOB := "bronze_eclipse"
const WIN := "daybreak_swallow"
const PLATES := [Vector2(21617, 912), Vector2(22790, 738), Vector2(23835, 652)]
const HALF := 167.0

var _rider: CharacterBody2D
var _glass := Mirror.new()
var _bird: Sprite2D
var _steps: Array[CollisionShape2D] = []
var _level := 0.0
var _age := 0.0
var _seat := -1
var _through := -1
var _from := -1
var _reaching := 0.0
var _aloft := 0.0
var _banked := false
var _echo := false
var _held := false
var _hot := false
var _shown := false
var _won := false
var _wing := -1
var _flight := 0.0
var _start: Vector2
var _target: Vector2


static func lay(room: Dictionary) -> void:
	if room.id != "melt_nave":
		return
	var frames: PackedVector2Array = room.get("vistas", PackedVector2Array())
	frames.append(Mirror.CENTER + Vector2.UP * 356)
	for site in PLATES:
		frames.append(site + Vector2.UP * 105)
	room.vistas = frames


static func dress(wing) -> void:
	if wing.route.id != "melt_nave":
		return
	var pool := new()
	pool.name = "DawnSkip"
	pool._rider = wing.rider
	pool.process_physics_priority = wing.rider.process_physics_priority + 1
	pool.z_index = -6
	wing.add_child(pool)
	pool._build(wing)


func _build(wing) -> void:
	_hot = GameManager.has_story_flag(JOB)
	_echo = GameManager.has_story_flag(Hammer.WIN)
	_won = GameManager.has_story_flag(WIN)
	var wheel: Vector2 = wing.marks[JOB].position + Vector2.UP * 108
	add_child(_glass)
	_glass.frame(wing, wheel, PLATES, HALF)
	for at in PLATES:
		var bed := StaticBody2D.new()
		var top := CollisionShape2D.new()
		var deck := RectangleShape2D.new()
		deck.size = Vector2(HALF * 2, 14)
		top.shape = deck
		top.position.y = 7
		top.one_way_collision = true
		top.one_way_collision_margin = 6
		top.disabled = not _hot
		bed.position = at
		bed.add_child(top)
		add_child(bed)
		_steps.append(top)
	_bird = Mirror.sunbird(self, 131)
	_bird.position = _nest(0) if _hot else wheel
	_bird.visible = _hot
	_bird.z_index = 5
	if _hot:
		_level = 2.0
		_wing = 0
		_start = _bird.position
		_target = _start
		_flight = 1.0
	_glass.pose(0, _level, Mirror.CENTER + Vector2.DOWN * 405, _echo, _won)
	GameManager.story_flag_changed.connect(_changed)
	set_physics_process(_hot)


func _changed(key: String, active: bool) -> void:
	if key == JOB and active and not _hot:
		_hot = true
		set_physics_process(true)
	if key == Hammer.WIN:
		_echo = active


func survey_crossing(paper, id: String) -> void:
	for step in _steps:
		paper.add_ice(id, step)


func _standing(foot: Vector2) -> int:
	if not _rider.is_on_floor():
		return -1
	for i in PLATES.size():
		var d: Vector2 = PLATES[i] - foot
		if not _steps[i].disabled and absf(d.x) < HALF + 9 and absf(d.y) < 8:
			return i
	return -1


func _physics_process(dt: float) -> void:
	if not is_instance_valid(_rider):
		return
	var foot := to_local(_rider.global_position) + Vector2.DOWN * 24
	_clear_bow(foot)
	if _level < 2.0:
		_level = minf(2.0, _level + dt)
		if _wing < 0 and _level > 0.39:
			_lead(0)
		for i in _steps.size():
			if _steps[i].disabled and _level >= 0.65 + 0.23 * i:
				_steps[i].disabled = false
	if _level == 2.0 and absf(foot.x - Mirror.CENTER.x) > 2400 and _aloft == 0:
		return
	if _rider.can_take_trail_action():
		_skip(foot, _standing(foot), dt)
	else:
		_seat = -1
		_from = -1
		_aloft = 0.0
		_banked = false
		_held = false
	_age = fposmod(_age + dt, 20 * TAU)
	_fly(dt)
	_glass.pose(dt, _level, foot - Vector2.DOWN * 24, _echo, _won)
	queue_redraw()


# At the bow a fast ascent can brush the side of a one-way rectangle
# and count as a landing. Let only the rising skier pass that underside.
# Restore contact before the top of the arc, including on a short hop.
func _clear_bow(foot: Vector2) -> void:
	var rising := -1
	if _rider.velocity.y < 0 and not _rider.is_on_floor():
		for i in PLATES.size():
			var offset: Vector2 = foot - PLATES[i]
			if offset.y > -2 and offset.y < 178 and absf(offset.x) < HALF + 131:
				rising = i
				break
	if rising == _through:
		return
	if _through >= 0:
		_rider.remove_collision_exception_with(_steps[_through].get_parent())
	_through = rising
	if _through >= 0:
		_rider.add_collision_exception_with(_steps[_through].get_parent())


func _skip(foot: Vector2, board: int, dt: float) -> void:
	if _rider.is_on_floor():
		if board >= 0 and board != _seat:
			_arrive(board)
		if board == -1:
			_banked = false
			if _wing > 0 and foot.x < PLATES[0].x + 340:
				_lead(0)
		_aloft = 0
		_seat = board
		_from = -1
		_held = false
		if not _shown and not _won and absf(foot.x - PLATES[0].x) < 363 and TrailOptions.values.input_hints:
			var hud: Node = get_parent().world.get_node_or_null("HUD")
			if hud:
				_shown = true
				hud.show_echo("上铜舟，向右长跳追金燕。")
		return
	if _seat >= 0:
		_aloft = 2.69
		if _seat < 2 and _rider.snow_takeoff:
			_from = _seat
			_reaching = 0.16
		_seat = -1
	elif _can_skip_water(foot):
		_from = 0
		_reaching = 0.16
		_aloft = 2.69
	if _aloft > 0:
		_aloft = maxf(0, _aloft - dt)
		_rider.ease_descent(546)
	if _from < 0:
		return
	if _reaching > 0:
		_reaching = maxf(0, _reaching - dt)
		if _rider.velocity.y < -345 and Input.is_action_pressed("jump") \
				and Input.get_axis("move_left", "move_right") > 0.22:
			_launch(foot)
		elif _reaching == 0.0:
			_from = -1
	elif _aloft > 0:
		# Releasing the direction leaves the launch intact. Turning
		# back always gives the steering to the player.
		var back := Input.get_axis("move_left", "move_right") < -0.20
		if back or not Input.is_action_pressed("jump") or _rider._double_jump_used:
			_held = false
		if not back:
			_rider.air_drift = maxf(0, _rider.velocity.x - 271.0)


func _can_skip_water(foot: Vector2) -> bool:
	if not _rider.snow_takeoff or _rider._brake_held or _rider.velocity.x < 170.0 \
			or foot.x < 21297 or foot.x > 21640 or not Gifts.active(Gifts.FLOAT_RING):
		return false
	for water in _rider.snow_patches:
		if water.get_parent() == get_parent() and water.kind == Patch.SLUSH \
				and water.get_instance_id() == _rider._parcel_moves.water_takeoff:
			return true
	return false


func _launch(foot: Vector2) -> void:
	_reaching = 0
	var goal: Vector2 = PLATES[_from + 1]
	var t := 1.36
	var speed: float = (_rider.gravity * t * 0.5) + (foot.y - goal.y) / t
	_rider.velocity = Vector2(clampf((goal.x - foot.x) / t, 585, 1090), -speed)
	_rider.air_drift = _rider.velocity.x - 271.0
	_rider._wind_foot = Vector2.INF
	_rider.trail_imprint.take_wind(_rider)
	_held = true
	_lead(_from + 1)
	_glass.splash(_from)
	SoundManager.play_clasp()


func _arrive(index: int) -> void:
	var catch: bool = _from == index - 1 and _from >= 0 and _reaching == 0
	_glass.splash(index)
	if catch:
		_rider.velocity.x = minf(_rider.velocity.x, 150.0)
	if index == 1:
		_banked = catch
		if _echo and catch and _held and not _rider._brake_held \
				and Input.get_axis("move_left", "move_right") > 0.22:
			_rider.echo_jump()
	elif index == 2 and catch and _banked:
		_lead(3)
		if not _won:
			_won = true
			GameManager.set_story_flag(WIN)
			GameManager.heal(21)
			SoundManager.play_narrative_chime()
			var hud: Node = get_parent().world.get_node_or_null("HUD")
			if hud:
				hud.show_echo("金燕衔着晨光，飞向上弦旗。", "井底的太阳")
			SaveSystem.save()
	if _wing != 3 and _wing != index:
		_lead(index)


func _nest(index: int) -> Vector2:
	if index == 3:
		return Vector2(24733, 505)
	return PLATES[index] + Vector2(142, -84)


func _lead(index: int) -> void:
	_wing = index
	_start = _bird.position
	_target = _nest(index)
	_flight = 0.0
	_bird.visible = true
	_bird.flip_h = _target.x < _start.x


func _fly(dt: float) -> void:
	if _wing < 0:
		return
	_flight = minf(1.0, _flight + dt / 1.17)
	var s := _flight
	var lift := 202.0 if _wing > 0 else 116.0
	var arc := _start.lerp(_target, s * (1.53 - 0.53 * s))
	_bird.position = arc + Vector2.UP * (lift * sin(PI * s) + 7 * sin(4 * _age))
	_bird.rotation = -cos(s * PI) * (1.0 - s) * 0.32 + sin(4.0 * _age) * 0.06
	_bird.self_modulate = Color(1.46, 1.21, 0.92)


func _draw() -> void:
	if _bird.visible:
		Mirror.Glow.glow(self, _bird.position, Vector2(227, 155), Color(Mirror.GOLD, 0.65))
