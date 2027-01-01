extends Node2D

# Ski the selvedge east, west, then out over the hollow. Catching a
# knot unfurls the next length; only fully tensioned cloth bears weight.
const Floor := preload("res://scripts/patrol/SilkFloor.gd")
const Loom := preload("res://scripts/effects/KiteLoom.gd")
const MARKS := ["hem_west", "hem_east", "swallow_train"]
const WIN := "swallow_train"
const LINES := [
	[Vector2(3882, 722), Vector2(5068, 646)],
	[Vector2(3875, 480), Vector2(5075, 505)],
	[Vector2(3882, 319), Vector2(5870, 437)]]
const TURN := [4650.0, 4270.0, 5590.0]
const SIDE := [1, -1, 1]
const PAYOUT := 0.47

var _rider: CharacterBody2D
var _tops: Array[CollisionShape2D] = []
var _steps: Array[float] = []
var _loom := Loom.new()
var _seat := -1
var _free := false
var _seen := false
var _shown := false
var _last := Vector2.INF
var _fastened := false
var _hem := false


static func lay(room: Dictionary) -> void:
	if room.id != "last_banner":
		return
	var vistas: PackedVector2Array = room.get("vistas", PackedVector2Array())
	var ribbons := []
	for i in 3:
		var ends := PackedVector2Array(LINES[i])
		ribbons.append({"surface":ends, "key":"" if i == 0 else MARKS[i - 1]})
	vistas.append(Vector2(4060, 401))
	vistas.append(Vector2(4720, 387))
	vistas.append(Vector2(5640, 345))
	room.vistas = vistas
	room.ribbons = ribbons


static func dress(wing) -> void:
	if wing.route.id != "last_banner":
		return
	var run := new()
	run.name = "SilkRelay"
	run._rider = wing.rider
	run.z_index = -2
	run.process_physics_priority = wing.rider.process_physics_priority + 2
	wing.add_child(run)
	run._mount(wing.route)


func _mount(room: Dictionary) -> void:
	_tops = Floor.mount(self, room.ribbons)
	for top in _tops:
		_steps.append(0.0 if top.disabled else 1.0)
	add_child(_loom)
	_loom.weave(room.ground, LINES, TURN, SIDE)
	_fastened = GameManager.has_story_flag(WIN)
	_hem = GameManager.has_story_flag("woven_shelter")
	_loom.pose(0, _steps, Vector2.ZERO, _fastened, false)


func survey_crossing(paper, id: String) -> void:
	for top in _tops:
		paper.add_ice(id, top)


func _physics_process(dt: float) -> void:
	if not is_instance_valid(_rider):
		return
	var foot := to_local(_rider.global_position) + Vector2.DOWN * 24
	var near := foot.x >= 2580 and foot.x < 7520
	var reset := _last.distance_to(foot) > 121
	_last = foot
	if not near or reset or not _rider.can_take_trail_action():
		_seat = -1
		_free = false
		if not near:
			return
	else:
		_ski(foot)
	for i in range(1, 3):
		if _steps[i] > 0 and _steps[i] < 1:
			_steps[i] = minf(1.0, _steps[i] + dt / PAYOUT)
			if _steps[i] == 1:
				_tops[i].disabled = false
				Floor.support(get_parent(), _tops)
				SoundManager.play_clasp()
	_loom.pose(dt, _steps, foot, _fastened, _free)


func _ski(foot: Vector2) -> void:
	var level := Floor.which(_tops, to_global(foot)) if _rider.is_on_floor() else -1
	if level < 0:
		if _rider.is_on_floor():
			_free = false
		elif _seat >= 0:
			_free = true
			if _seat < 2 and _rider.snow_takeoff and Input.is_action_pressed("jump") \
					and _steps[_seat + 1] > 0.0:
				_cast(_seat)
		if _free:
			_rider.ease_descent(395)
		if not _seen and not _fastened and foot.x > 3710 and foot.x < 4480 and _rider.is_on_floor():
			_seen = true
			_tip("跳上红绸，滑向金燕。")
	else:
		_free = true
		if not GameManager.has_story_flag(MARKS[level]):
			var distance: float = (TURN[level] - foot.x) * SIDE[level]
			# The weaving hall pays out both rolls early. At the west
			# edge the first return needs room for a full-length jump.
			var enough_room := level == 1 or level == 0 and foot.x >= 4330.0
			if distance < 59.0 or (_hem and enough_room):
				_unwind(level)
	_seat = level


func _cast(level: int) -> void:
	var steer := Input.get_axis("move_left", "move_right")
	_rider._wind_foot = Vector2.INF
	_rider.velocity.y = -716.0
	if steer * SIDE[level] < -0.36:
		var way: int = -SIDE[level]
		# A charged carving turn can travel nearly twice as far as
		# the early fold. Take the slack out before the west upright.
		var speed := maxf(278.0, way * _rider.velocity.x)
		if level == 0:
			var edge: Vector2 = LINES[1][0]
			var run := to_local(_rider.global_position).x - edge.x - 44.0
			speed = minf(speed, maxf(278.0, run / 1.18))
		_rider.velocity.x = way * speed
	_rider.trail_imprint.take_wind(_rider)


func _unwind(i: int) -> void:
	GameManager.set_story_flag(MARKS[i])
	if i < 2:
		_steps[i + 1] = 0.01
		if not _shown:
			_shown = true
			_tip("向左长跳，接住上一层。" if i == 0 else "向右长跳，追上金燕。")
		SoundManager.play_page()
	else:
		_fastened = true
		_rider.warm_runners()
		SoundManager.play_home_bell(true)
		var hud: Node = get_parent().world.get_node_or_null("HUD")
		if hud:
			hud.show_echo("旧旗雪脊　群燕等你下山")
	SaveSystem.save()


func _tip(message: String) -> void:
	if not TrailOptions.values.input_hints:
		return
	var hud: Node = get_parent().world.get_node_or_null("HUD")
	if hud:
		hud.show_echo(message)
