extends "res://scripts/effects/BellMetal.gd"

# Two ways to play the same bridge. Each half of the bell has its own
# tread on the deck and a swinging tassel within reach on the wet road.
const Peal := preload("res://scripts/effects/SplitPeal.gd")
const Brass := preload("res://scripts/systems/ChoirBrass.gd")
const Gifts := preload("res://scripts/patrol/ParcelGifts.gd")
const Land := preload("res://scripts/patrol/Relief.gd")
const TONES := ["sun_pedal", "moon_pedal"]
const HALF := 279.0

var _rider: CharacterBody2D
var _peals: Array[Peal] = []
var _pressed := [false, false]
var _lit := [false, false]
var _wheel: Sprite2D
var _head: Sprite2D
var _jet: ColorRect
var _rise := 0.0
var _spray := 0.0
var _clock := 0.0
var _spin := 0.0
var _rest := 0.0
var _hint := false
var _previous := Vector2.INF
var _held := false
var _last_hit := [0.0, 0.0]


static func paired() -> bool:
	return GameManager.has_story_flag(TONES[0]) and GameManager.has_story_flag(TONES[1])


static func lay(room: Dictionary) -> void:
	if room.id != "strike_walk":
		return
	var crown: Vector2 = room.sections[4].landing
	room.chimes = crown
	var views: PackedVector2Array = room.get("vistas", PackedVector2Array())
	views.append(crown + Vector2.UP * 140)
	room.vistas = views


static func dress(wing) -> void:
	if not wing.route.has("chimes"):
		return
	var score := new()
	score.name = "SplitChimes"
	score.process_physics_priority = wing.rider.process_physics_priority + 1
	score._rider = wing.rider
	score.position = wing.route.chimes
	score.z_index = -2
	wing.add_child(score)
	score._build(wing)


func _build(wing) -> void:
	_rise = Land.foot(wing.ground, position.x).y - position.y
	for i in 2:
		var bell := Peal.new()
		var x := position.x + (2 * i - 1) * HALF
		bell.position = Land.foot(wing.route.sections[4].bridge, x) - position
		_lit[i] = GameManager.has_story_flag(TONES[i])
		add_child(bell)
		bell.hang(i, Land.foot(wing.ground, x).y - position.y - bell.position.y, _lit[i])
		_peals.append(bell)
	_wheel = cast(SUN, 131, Vector2(0, _rise - 78))
	_head = cast(SPOUT, 82, _wheel.position, Vector2(0.50, 0.59))
	_jet = fountain(_wheel.position, Vector2(163, _rise - 22), 0.066)
	_pose(0.0)


# On either road the other half of the machine should stay visible.
# Leave room above the skier for a normal jump off the top plate.
func frame(at: Vector2, focus: Vector2, half: float) -> Vector2:
	var near := 1.0 - smoothstep(HALF + 140, HALF + 900, absf(at.x - position.x))
	var y := clampf(position.y + _rise * 0.31 - at.y, -half + 142, half - 173)
	return focus.lerp(Vector2(clampf((position.x - at.x) * 0.23, -80, 80), y), near)


func _physics_process(dt: float) -> void:
	var foot := to_local(_rider.global_position) + Vector2.DOWN * 24
	var live: bool = _rider.can_take_trail_action() and _previous.distance_to(foot) < 132
	_previous = foot
	if not live or absf(foot.x) > 1170:
		_held = false
		_spray = 0
		_rest = 0
		if absf(foot.x) > 1240:
			return
	_clock += dt
	for i in 2:
		_peals[i].advance(dt)
		_last_hit[i] = maxf(0.0, _last_hit[i] - dt)
		if live:
			_strike(i, foot)
	if live:
		_lift(dt, foot)
	_pose(dt)


func _strike(i: int, foot: Vector2) -> void:
	var bell := _peals[i]
	var gap := foot - bell.position
	var sole := _rider.is_on_floor() and absf(gap.y) < 12 and absf(gap.x) < 50
	var step: bool = sole and not _pressed[i]
	_pressed[i] = sole
	var brake: bool = sole and _rider._brake_held and (step or _rider._brake_started) and Gifts.active(Gifts.WHEEL)
	if _last_hit[i] > 0 and not brake:
		return
	var knot := bell.knot()
	var cut := gap.y > 96 and Brass.cut_reaches(_rider, to_global(knot), Vector2(23, 29))
	if not step and not cut and not brake:
		return
	var way := signf(_rider.velocity.x) if sole else signf(_rider._strike_facing)
	if is_zero_approx(way):
		way = 1 - 2 * i
	var gained := _ring(i, way) if _last_hit[i] <= 0 else false
	# The weighted helmet on a braked tread and the flag's airborne
	# stroke can also drive the opposite hammer through the linkage.
	if brake or (cut and not _rider.is_on_floor() and Gifts.active(Gifts.FLAG)):
		if _last_hit[1 - i] <= 0:
			gained = _ring(1 - i, -way) or gained
	if gained:
		SaveSystem.save()


func _ring(i: int, way: float) -> bool:
	_last_hit[i] = 0.54
	_peals[i].ring(way)
	SoundManager.play_home_bell(i == 1)
	if _lit[i]:
		return false
	_lit[i] = true
	GameManager.set_story_flag(TONES[i])
	return true


func _lift(dt: float, foot: Vector2) -> void:
	if true not in _lit:
		return
	var under := absf(foot.x) < 126 and absf(foot.y - _rise) < 32
	var launch: bool = _rider._brake_held or Gifts.active(Gifts.FLOAT_RING)
	if under and launch and _rider.snow_takeoff and Input.is_action_pressed("jump"):
		_rider.velocity.y = -sqrt(2 * _rider.gravity * (_rise + 51))
		_held = true
		_spray = 1.2
		SoundManager.play_clasp()
	_spray = maxf(0, _spray - dt)
	if _held:
		if _spray <= 0 or _rider.velocity.y >= 0 or not _rider._brake_held \
				or absf(Input.get_axis("move_left", "move_right")) > 0.2:
			_held = false
		else:
			_rider.velocity.x = move_toward(_rider.velocity.x, -foot.x * 3.6, 3700 * dt)
	if _hint or not TrailOptions.values.input_hints:
		return
	if not under or not _rider.is_on_floor() or absf(_rider.velocity.x) > 48:
		_rest = 0
		return
	_rest += dt
	if _rest >= 0.78:
		var hud: Node = get_parent().world.get_node_or_null("HUD")
		if hud:
			hud.show_echo("按住刹车起跳，借水上桥。")
		_hint = true


func _pose(dt: float) -> void:
	var power := int(_lit[0]) + int(_lit[1])
	var opening := 1.0 - smoothstep(0.0, 0.38, 1.2 - _spray)
	_spin = fposmod(_spin + dt * (power * 0.49 + opening * 5.7), TAU)
	_wheel.rotation = _spin
	_wheel.modulate = Color.WHITE if power else Color("#8594af")
	_head.modulate = Color.WHITE if power else Color("#6f8aae")
	var idle := 0.135 * power * (1.0 + 0.26 * sin(_clock * 5.6))
	pour(_jet, _clock, lerpf(idle, 1.04, maxf(opening, smoothstep(0.0, 0.55, _spray))))
	queue_redraw()


func _draw() -> void:
	if not _wheel:
		return
	for i in 2:
		var side := (2 * i - 1)
		var start := _peals[i].position + Vector2.DOWN * 25
		var path := PackedVector2Array([start, Vector2(side * 78, 24), Vector2(side * 39, 55), _wheel.position])
		draw_polyline(path, Color("#372939"), 7, true)
		draw_polyline(path, Color("#926044"), 4, true)
		draw_polyline(path, Color("#d19461"), 1.2, true)
		for joint in [path[1], path[2]]:
			draw_circle(joint, 6.2, Color("#362936"))
			draw_circle(joint, 4.5, Color("#965930"))
			draw_circle(joint + Vector2(-0.8, -0.9), 2.7, Color("#e9bb78"))
			draw_circle(joint, 1.35, Color("#574037"))
		if _lit[i]:
			draw_polyline(path, TINT[i], 1.6, true)
			var point := start.lerp(path[1], fposmod(_clock * 0.98, 1.0))
			Glow.glow(self, point, Vector2.ONE * 28, Color(TINT[i], 0.74))
			draw_circle(point, 2.3, Color("#ffe8ab"))
	if true in _lit:
		Glow.glow(self, _wheel.position, Vector2.ONE * 115, Color(1, 0.65, 0.22, 0.43))
