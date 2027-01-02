extends Node2D

# The three festival streamers leave their moorings in the order you cut
# them. Their destination is the low bowl between the two warming lamps.
# An address delivered on the flag run also answers a jump at that cord.
const Land := preload("res://scripts/patrol/Relief.gd")
const Floor := preload("res://scripts/patrol/SilkFloor.gd")
const Village := preload("res://scripts/patrol/VillageSignal.gd")
const Cut := preload("res://scripts/systems/ChoirBrass.gd")
const Reel := preload("res://scripts/effects/CarpMooring.gd")
const Carp := preload("res://scripts/effects/CarpLamp.gd")
const Lamp := preload("res://scripts/effects/DoorLight.gd")
const Star := preload("res://scripts/effects/StarChart.gd")
const HOOKS := [1660, 4010, 5810]
const FREE := ["river_post", "river_forge", "river_cabin"]
const WIN := "river_lights"
const STEPS := [
	[Vector2(11988, 983), Vector2(12910, 932)],
	[Vector2(11634, 744), Vector2(12678, 781)],
	[Vector2(11940, 565), Vector2(13227, 486)]]
const BOW := Vector2(13024, 416)

var _rider: CharacterBody2D
var _doors: Array[Reel] = []
var _base: Array[PackedVector2Array] = []
var _fish: Array[Carp] = []
var _awake: Array[bool] = []
var _order: Array[int] = []
var _burn: Array[float] = [0.0, 0.0, 0.0]
var _tops: Array[CollisionShape2D] = []
var _letter := Lamp.new()
var _seat := -1
var _clock := 0.0
var _towed := 0.0
var _current := 0.0
var _ready_again: Array[bool] = [true, true, true]
var _held := false
var _asked := false
var _turn := false
var _last := Vector2.INF
var _heat := 0.0
var _home := false


static func lay(room: Dictionary) -> void:
	if room.id != "last_orbit":
		return
	var views := PackedVector2Array()
	var ribbons := []
	for i in 3:
		var rope := PackedVector2Array(STEPS[i])
		ribbons.append({"group":FREE, "required":i+1, "surface":rope})
		var foot := Land.foot(room.ground, HOOKS[i])
		views.append(foot + Vector2.UP * [174, 267, 366][i])
	views.append(Vector2(12020, 595))
	views.append(Vector2(12560, 579))
	views.append(BOW)
	room.vistas = views
	room.ribbons = ribbons


static func dress(wing) -> void:
	if wing.route.id != "last_orbit":
		return
	var course := new()
	course.name = "LanternRiver"
	course._rider = wing.rider
	course.z_index = -2
	course.process_physics_priority = wing.rider.process_physics_priority + 2
	wing.add_child(course)
	course._put_out(wing)


func _put_out(wing) -> void:
	_tops = Floor.mount(self, wing.route.ribbons)
	_home = GameManager.has_story_flag(WIN)
	for i in 3:
		var earlier := GameManager.has_story_flag(preload("res://scripts/patrol/LampFerry.gd").FLAGS[i])
		_awake.append(earlier or GameManager.has_story_flag(Village.HOME[i]))
		var at := Land.foot(wing.ground, HOOKS[i])
		var roots := PackedVector2Array([at])
		if i == 1:
			# A second pull spans the lip of the gap from the high door.
			roots.append(at + Vector2.UP * 105)
		elif i == 2:
			for deck in wing.route.decks:
				if deck.has("fast") and deck.surface[0].x <= at.x and deck.surface[-1].x >= at.x:
					roots.append(Land.foot(deck.surface, at.x))
		_base.append(roots)
		var post := Reel.new()
		add_child(post)
		post.tie(roots, i, _awake[i], GameManager.has_story_flag(FREE[i]))
		_doors.append(post)
		var bridge := Carp.new()
		var width: Vector2 = STEPS[i][1] - STEPS[i][0]
		add_child(bridge)
		bridge.position = STEPS[i][0] + 0.5 * width
		bridge.rotation = width.angle()
		bridge.scale.x = -1 if i == 1 else 1
		bridge.cut(i, width.length(), true)
		bridge.visible = not _tops[i].disabled
		_fish.append(bridge)
	_letter.hang(self, -1, 83)
	_letter.position = BOW + Vector2.UP * 39
	_letter.light(1.0)
	_line_up(wing)


func _line_up(wing) -> void:
	# Keep the flags as the only persistent state. On each return the
	# school fills the steps from the bottom, in village address order.
	_order.clear()
	for i in 3:
		if GameManager.has_story_flag(FREE[i]):
			_order.append(i)
	for n in _tops.size():
		var afloat := n < _order.size()
		_tops[n].disabled = not afloat
		_fish[n].visible = afloat
		if afloat:
			_fish[n].paint(_order[n])
	Floor.support(wing, _tops)
	_letter.visible = not _tops[2].disabled


func survey_crossing(paper, id: String) -> void:
	for top in _tops:
		paper.add_ice(id, top)


func _physics_process(dt: float) -> void:
	if not is_instance_valid(_rider):
		return
	var foot := to_local(_rider.global_position) + Vector2.DOWN * 24
	var active: bool = _rider.can_take_trail_action() and _last.distance_to(foot) < 118.0
	_last = foot
	if not active:
		_seat = -1
		_held = false
		_towed = 0.0
	_clock = fposmod(_clock + dt, 20 * TAU)
	if foot.x < 8760:
		for i in 3:
			var dx := absf(foot.x - HOOKS[i])
			if dx < 1920 or _doors[i].visible:
				_doors[i].visible = dx < 1920
				_doors[i].pose(dt, 1.0 - smoothstep(250, 580, dx))
			if dx > 418:
				_ready_again[i] = true
			if active and _ready_again[i] and dx < 680:
				_cast_off(i, foot)
	if active and _towed > 0.0:
		_towed = maxf(0.0, _towed - dt)
		if _rider.is_on_floor() and _rider.velocity.y >= 0.0:
			_towed = 0.0
		else:
			# A key release cuts the skier's jump. The cord provides its
			# own lift, which can be cancelled deliberately with the brake.
			if Input.is_action_pressed("brake"):
				_current = 0.0
			if _current > 0.0:
				_current = maxf(0, _current - _rider.gravity * dt)
				_rider.velocity.y = minf(_rider.velocity.y, -_current)
			_rider.ease_descent(493.0)
	if foot.x > 9700 and foot.x < 15100:
		_bowl(foot, active, dt)


func _cast_off(i: int, foot: Vector2) -> void:
	if not _asked and i not in _order and foot.x < HOOKS[i] - 226:
		_asked = true
		_tip("跃起碰金扣，放飞灯鲤。" if _awake[i] else "挥剑解开金扣，借风过桥。")
	for j in range(_base[i].size() - 1, -1, -1):
		var toe := _base[i][j]
		var clasp := toe + Vector2(-28, -53)
		var slash := Cut.cut_reaches(_rider, to_global(clasp), Vector2(29, 35))
		if not slash:
			var ribbon := clasp + Vector2(Reel.PENNANT * 0.63, -11)
			slash = Cut.cut_reaches(_rider, to_global(ribbon), Vector2(41, 29))
		var gap := foot - toe
		var spring := _awake[i] and not _rider.is_on_floor() and Input.is_action_pressed("jump") \
				and gap.y < -24 and gap.y > -207 and gap.x > -(Reel.CORD + 28) and gap.x < 68.0
		if not slash and not spring:
			continue
		if slash and not _rider.is_on_floor():
			_rider._parcel_moves.find_foothold()
		_ready_again[i] = false
		_doors[i].loose()
		if i not in _order:
			GameManager.set_story_flag(FREE[i])
			_line_up(get_parent())
			SaveSystem.save()
		SoundManager.play_page()
		_release_wind(i, foot, toe)
		return


func _release_wind(i: int, foot: Vector2, toe: Vector2) -> void:
	# A cut made while stopped opens the line without pulling the skier
	# away from the post. A skier already jumping keeps the same apex.
	var steer := Input.get_axis("move_left", "move_right")
	if absf(steer) < 0.34 and absf(_rider.velocity.x) < 91.0:
		return
	var side := signf(steer) if absf(steer) >= 0.34 else signf(_rider.velocity.x)
	var rise: float = [226, 236, 167][i]
	if i == 0 and foot.x < 1510 and side > 0.0:
		# The uphill lip absorbs speed before the launch. The extended
		# thread has to reach the near edge of the first arcade too.
		rise += 86
		_rider.warm_runners()
	if i == 2 and toe == _base[i][0]:
		rise += 170
	var high := maxf(90.0, rise + foot.y - toe.y)
	_rider.velocity.y = -sqrt(2 * _rider.gravity * high)
	var runup := 804 if i == 0 and foot.x < 1510 else 673
	_rider.velocity.x = side * clampf(absf(_rider.velocity.x), runup, 850)
	_rider._wind_foot = Vector2.INF
	_rider.trail_imprint.take_wind(_rider)
	_current = -_rider.velocity.y
	_towed = 2.46


func _bowl(foot: Vector2, active: bool, dt: float) -> void:
	var level := Floor.which(_tops, to_global(foot)) if active and _rider.is_on_floor() else -1
	if level >= 0:
		_held = true
		if not _turn and level == 0:
			_turn = true
			if _order.size() == 3:
				_tip("刹车，向左跳上红鲤。")
			else:
				var lost := ["冰坡", "断桥", "风口"]
				for i in 3:
					if i not in _order:
						_tip("%s还有灯鲤，挥剑解开金扣。" % lost[i])
						break
		if level == 2 and not _home and foot.x > BOW.x - 68:
			_arrive()
	elif active and _rider.is_on_floor():
		_held = false
	elif active and _held:
		if _seat >= 0 and _seat < 2 and _rider.snow_takeoff and not _tops[_seat+1].disabled:
			_bound(_seat)
		_rider.ease_descent(417)
	_seat = level
	for i in 3:
		if _tops[i].disabled:
			continue
		_burn[i] = move_toward(_burn[i], float(level == i), dt * 4)
		_fish[i].swim(dt, 1.0 if _awake[_order[i]] else 0.48, 0.59 * _burn[i], _fish[i].to_local(_rider.global_position))
	if _letter.visible:
		_heat = move_toward(_heat, float(_home), dt * 1.4)
		_letter.position = BOW + Vector2(0, -39 + sin(_clock * 2.0) * 12 - _heat * 88)
		_letter.light(1.0 + sin(_clock*2) * 0.14 + 0.35 * _heat)
		queue_redraw()


func _bound(level: int) -> void:
	var steer := Input.get_axis("move_left", "move_right")
	_rider._wind_foot = Vector2.INF
	_rider.velocity.y = -864.0 if level == 1 else -771.0
	if absf(steer) > 0.36:
		_rider.velocity.x = signf(steer) * 272.0
	_rider.trail_imprint.take_wind(_rider)


func _arrive() -> void:
	_home = true
	_rider.warm_runners()
	GameManager.heal(21)
	GameManager.set_story_flag(WIN)
	SoundManager.play_home_bell(true)
	SaveSystem.save()


func _tip(message: String) -> void:
	if not _home and TrailOptions.values.input_hints:
		var hud: Node = get_parent().world.get_node_or_null("HUD")
		if hud:
			hud.show_echo(message)


func _draw() -> void:
	if not _letter.visible:
		return
	var point := _letter.position + Vector2.DOWN * 31
	for j in 16:
		var angle := j * TAU / 16 + _clock
		var at := point + Vector2.from_angle(angle) * (63 + 10 * sin(angle*3))
		Star.star(self, at, 4.0, Lamp.GILT, angle)
