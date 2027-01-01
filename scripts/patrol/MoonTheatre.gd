extends Node2D

# A lens is useful on the run to its mount. Let the ink escape the
# paper, then meet it again below the real mounting shelf. No alternate
# installation or exit: the last step is on skis at the same instrument.
const Screen := preload("res://scripts/effects/ShadowScreen.gd")
const Book := preload("res://scripts/patrol/PassBook.gd")
const Land := preload("res://scripts/patrol/Relief.gd")
const Gifts := preload("res://scripts/patrol/ParcelGifts.gd")
const Post := preload("res://scripts/patrol/SwallowPost.gd")
const Brass := preload("res://scripts/systems/ChoirBrass.gd")
const Patch := preload("res://scripts/patrol/SnowPatch.gd")
const PIECES := ["moon_dust", "polar_film"]
const PRINTS := ["moon_hare", "polar_swallow"]
const SEATS := ["sky_east", "sky_west"]
const STOPS := [
	[14505, 14905, 15325, 15720, 16130, 16480, 16870, 17250, 17670, 18030],
	[19065, 19510, 19980, 20460, 20930, 21400, 21800, 22270]
]

var _kind := 0
var _actor: CharacterBody2D
var _screen: Screen
var _prints: Array[Sprite2D] = []
var _base: Vector2
var _scope: Vector2
var _path := PackedVector2Array()
var _left := false
var _lit := false
var _known := false
var _age := 0.0
var _hop := 0.0
var _next := 0
var _held := 0.0
var _rest := 0.0
var _asked := false
var _guided := false
var _shining := 0.0
var _last := Vector2.INF


static func lay(room: Dictionary) -> void:
	if room.id not in ["return_glow", "lens_cell"]:
		return
	var kind := int(room.id == "lens_cell")
	var views: PackedVector2Array = room.get("vistas", PackedVector2Array())
	views.append(Land.foot(room.ground, STOPS[kind][0]) + Vector2.UP * Screen.HEIGHT[kind])
	room.vistas = views


static func dress(wing) -> void:
	var key: String = wing.route.id
	if key not in ["return_glow", "lens_cell", "white_bow", "snow_glass", "drift_quiet"]:
		return
	var play := new()
	play.name = "MoonTheatre"
	play._actor = wing.rider
	play.process_physics_priority = wing.rider.process_physics_priority + 2
	play.z_index = -2
	wing.add_child(play)
	play._kind = int(key in ["lens_cell", "snow_glass"])
	if key in ["return_glow", "lens_cell"]:
		play._mount(wing)
	else:
		play._meet(wing, key == "drift_quiet")


func _mount(wing) -> void:
	var stops: Array = STOPS[_kind]
	_base = Land.foot(wing.ground, stops[0])
	_screen = Screen.new()
	_screen.position = _base
	add_child(_screen)
	_lit = GameManager.has_story_flag(PIECES[_kind])
	_left = GameManager.has_story_flag(PRINTS[_kind])
	_known = GameManager.has_story_flag(Gifts.HARE_HOME) if not _kind else Post.stamps() > 0
	_screen.stand(_kind, _actor.sprite, _lit)
	_prints.append(Screen.cutout(self, _kind, 60 if _kind else 67))
	_path.append(_base + _screen.print_at)
	for i in range(1, stops.size()):
		var foot := Land.foot(wing.ground, stops[i])
		_path.append(foot + Vector2.UP * (34 if not _kind else 108 + 49 * (i % 3)))
	if _left:
		_pack()
		_screen.focus(1.0, Vector2.INF, _lit, true)
	_prints[0].position = _path[0]
	GameManager.story_flag_changed.connect(_unbox)


func _unbox(key: String, active: bool) -> void:
	if key == PIECES[_kind]:
		_lit = active
		_asked = false


func _meet(wing, together: bool) -> void:
	var seen := GameManager.has_story_flag(PRINTS[_kind])
	if together:
		if seen and GameManager.has_story_flag(PRINTS[1]):
			for door in wing.route.ports:
				if door.target == "moon_eye":
					_scope = door.place
					break
	elif seen:
		for job in wing.route.stops:
			if job.flag == SEATS[_kind]:
				_scope = Book.stop_seat(wing.route, job).origin
				break
	if _scope == Vector2.ZERO:
		queue_free()
		return
	_base = Land.foot(wing.ground, _scope.x)
	_prints.append(Screen.cutout(self, _kind, 55 if _kind else 50))
	if together:
		_prints.append(Screen.cutout(self, 1, 53))


func _physics_process(dt: float) -> void:
	if not is_instance_valid(_actor):
		return
	var toe := to_local(_actor.global_position) + Vector2.DOWN * 24
	var dx := toe.x - _base.x
	var far := _path[-1].x if _screen else _base.x
	visible = dx >= -1170 and toe.x < far + 1060 and absf(toe.y - _base.y) < 1320
	var available: bool = _actor.can_take_trail_action() and _last.distance_squared_to(toe) < 146 * 146
	_last = toe
	if not visible:
		_held = 0
		_rest = 0
		_shining = 0
		_guided = false
		return
	_age = fposmod(_age + dt, TAU * 30.0)
	if _screen:
		if not _left:
			_trace(dt, toe - _base, available)
		if absf(dx) < 1070:
			_screen.focus(dt, toe - _base, _lit, _left)
		if _left:
			_cross(dt, toe)
	else:
		_rise(dt, toe - _base, available)
	queue_redraw()


func _trace(dt: float, delta: Vector2, available: bool) -> void:
	var figure := _prints[0]
	figure.position = _path[0] + Vector2.UP * (4.0 * cos(_age * 3.5))
	figure.rotation = 0.054 * sin(_age * 3.5)
	figure.modulate = Color.WHITE if _lit else Color("#8a9fbb")
	if not available or not _lit or absf(delta.x) > (193 if _kind else 144):
		_held = 0
		_rest = 0
		return
	# The hare lives in the upper half of the moon. The prism's red
	# restraining thread reaches down to a cut at ski height.
	var leap := not _actor.is_on_floor() and delta.y < -61 and delta.y > -260 \
			and Input.is_action_pressed("jump")
	var stop: bool = _actor.is_on_floor() and _actor._brake_held and absf(_actor.velocity.x) < 82
	_held = _held + dt if stop else 0.0
	var opened := leap or (_held >= 0.33 and (_known or Gifts.active(Gifts.LAMP)))
	if _kind:
		opened = (_known and leap) or Brass.cut_reaches(_actor, to_global(_base + Screen.KNOT), Vector2(114, 32))
	if not opened:
		_hint(dt, "挥剑断线，放飞纸燕。" if _kind else "迎着兔影起跳。", delta.x)
		return
	_left = true
	_pack()
	GameManager.set_story_flag(PRINTS[_kind])
	SoundManager.play_home_bell(not _kind)
	SaveSystem.save()


func _pack() -> void:
	Patch.pack_drifts(get_parent(), _base.x - 290, _path[-1].x)


func _cross(dt: float, toe: Vector2) -> void:
	var ink := _prints[0]
	# When a save starts beyond the stage, meet the skier in the
	# correct bay rather than replaying offscreen from the beginning.
	while _next < _path.size() - 2 and toe.x > _path[_next + 1].x + 675:
		_next += 1
		_hop = 0
	if _next == _path.size() - 1:
		ink.modulate.a = move_toward(ink.modulate.a, 0, dt * 0.84)
		return
	var start := _path[_next]
	var target := _path[_next + 1]
	if _hop == 0 and _next > 0 and start.x > toe.x + 355:
		return
	_hop = minf(1, _hop + dt * (2.12 if _kind else 2.32))
	var arc := (82 if _kind else 117) + absf(target.y - start.y) * 0.37
	ink.position = start.lerp(target, _hop) + Vector2.UP * (arc * 4 * _hop * (1 - _hop))
	ink.rotation = 0.23 * (2 * _hop - 1) + clampf((target.y - start.y) * 0.0015, -0.2, 0.2)
	if _hop >= 1:
		_next += 1
		_hop = 0


func _rise(dt: float, delta: Vector2, available: bool) -> void:
	_shining = maxf(0.0, _shining - dt)
	# The last bank slopes forty pixels across the beam. Measure
	# takeoff from the actual snow, and aim at the offset tripod.
	var over := absf(delta.x) < 150 and available
	var start := Land.foot(get_parent().ground, _base.x + delta.x) if over else _base
	var near := over and absf(_base.y + delta.y - start.y) < 32
	if near and _actor.snow_takeoff and _actor._brake_held and Input.is_action_pressed("jump"):
		var climb := start.y - _scope.y
		_actor.velocity.y = -sqrt(2 * _actor.gravity * (climb + 54))
		_shining = 1.0
		_guided = true
		SoundManager.play_clasp()
	if _guided:
		var steer := Input.get_axis("move_left", "move_right")
		if not available or _shining <= 0 or _actor.velocity.y >= 0 or not _actor._brake_held \
				or not Input.is_action_pressed("jump") or absf(steer) > 0.25 or not over:
			_guided = false
		else:
			var target := clampf(-delta.x * 3.6, -235, 235)
			_actor.velocity.x = move_toward(_actor.velocity.x, target, 3500 * dt)
	_hint(dt, "按住刹车起跳，借光登台。", delta.x if near else INF)
	for i in _prints.size():
		var side := -1 if i == 0 else 1
		var t := smoothstep(0.0, 0.76, 1 - _shining)
		var p := _base + Vector2(side * 63, -39 if not _kind and not i else -75)
		var q := _scope + Vector2(side * 82, -87)
		var at := p.lerp(q, t) if _shining > 0 else p
		_prints[i].position = at + Vector2.UP * sin(_age * 3.2 + i) * 7
		_prints[i].flip_h = i == 1
		_prints[i].modulate.a = smoothstep(0.0, 0.2, _shining) if _shining > 0 else 1.0


func _hint(dt: float, message: String, dx: float) -> void:
	if _asked or not TrailOptions.values.input_hints:
		return
	if absf(dx) > 136 or not _actor.is_on_floor() or absf(_actor.velocity.x) > 35:
		_rest = 0
		return
	_rest += dt
	if _rest < 0.75:
		return
	var hud: Node = get_parent().world.get_node_or_null("HUD")
	if hud:
		hud.show_echo(message)
	_asked = true


func _draw() -> void:
	var tint: Color = Screen.LIGHT[_kind]
	if _screen:
		if not _left:
			return
		for k in range(1, _next + 1):
			for i in 2:
				var mark := _path[k] + Vector2(i * 18 - 9, 27 if not _kind else 0)
				Screen.Star.star(self, mark, 5.8, tint, _age + k)
	for piece in _prints:
		Screen.Glow.glow(self, piece.position, Vector2(85, 66), Color(tint, piece.modulate.a * 0.81))
	if not _screen:
		var span := _base.distance_to(_scope)
		var strength := 0.11 + _shining * 0.35
		Screen.Glow.glow(self, _base.lerp(_scope, 0.5), Vector2(106, span), Color(tint, strength))
		for i in 15:
			var t := fposmod(0.36 * _age + 0.63 * i, 1)
			var point := _base.lerp(_scope, t) + Vector2(sin(t * 7 + i) * 49, -13)
			Screen.Star.star(self, point, 4.6 + _shining * 4, Color(tint, sin(t * PI)), _age + i)
