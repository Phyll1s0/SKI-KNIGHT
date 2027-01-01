extends Node2D

# The middle leaf is a pressure plate. The lower road passes under it.
# Stay aboard while the calyx opens, then take the left and right leaves.
const Flower := preload("res://scripts/effects/CopperLotus.gd")
const Lamp := preload("res://scripts/systems/PassLantern.gd")
const Land := preload("res://scripts/patrol/Relief.gd")
const Gifts := preload("res://scripts/patrol/ParcelGifts.gd")
const WIN := "lotus_spark"
const ROOT := 22375.0
const LOW := Vector2(0, -87)
const STEPS := [Vector2(0, -240), Vector2(-366, -347), Vector2(7, -456)]
const HALF := [158, 151, 157]
const TOUCH := 68.0
const SEED := Vector2(431, -504)

var _rider: CharacterBody2D
var _bud := Flower.new()
var _rails: Array[AnimatableBody2D] = []
var _tops: Array[CollisionShape2D] = []
var _lamp: PointLight2D
var _press := 0.0
var _first := 0.0
var _last := 0.0
var _charged := false
var _turned := false
var _third := false
var _away := 0.0
var _air := false
var _edge := -1
var _push := 0.0
var _pulse := 0.0
var _taken := false
var _hinted := false
var _lit := 0.0


static func lay(room: Dictionary) -> void:
	if room.id != "ore_petal":
		return
	var sights: PackedVector2Array = room.get("vistas", PackedVector2Array())
	var ground := Land.foot(room.ground, ROOT)
	for point in STEPS:
		sights.append(ground + point + Vector2.UP * 35)
	sights.append(ground + SEED + Vector2.UP * 66)
	room.vistas = sights


static func dress(wing) -> void:
	if wing.route.id != "ore_petal":
		return
	var press := new()
	press.name = "LotusLift"
	press._rider = wing.rider
	press.position = Land.foot(wing.ground, ROOT)
	press.z_index = -2
	press.process_physics_priority = wing.rider.process_physics_priority + 1
	wing.add_child(press)
	press._fit(wing)


func _fit(wing) -> void:
	_taken = GameManager.has_story_flag(WIN)
	add_child(_bud)
	for i in STEPS.size():
		var rail := AnimatableBody2D.new()
		var top := CollisionShape2D.new()
		var leaf := RectangleShape2D.new()
		leaf.size = Vector2(HALF[i] * 2, 12)
		top.shape = leaf
		top.one_way_collision = true
		top.one_way_collision_margin = 5
		top.position.y = 6
		top.disabled = i > 0
		rail.position = LOW if i == 0 else STEPS[i]
		rail.add_child(top)
		add_child(rail)
		_rails.append(rail)
		_tops.append(top)
	_bud.fit(_rails, HALF, SEED)
	_lamp = Lamp.spill(self, LOW, Vector2(528, 431), Lamp.BLUE, 0.58, -6, -1)
	wing.lamps.append(self)
	_bud.pose(0, 0, 0, 0, 0, _taken)


func survey_crossing(paper, id: String) -> void:
	for i in _tops.size():
		paper.add_rocker(id, _tops[i], HALF[i])


func _standing(foot: Vector2) -> int:
	if not _rider.is_on_floor():
		return -1
	for i in _rails.size():
		var d := foot - _rails[i].position
		if not _tops[i].disabled and absf(d.x) < HALF[i] + 9 and absf(d.y) < 9:
			return i
	return -1


func _physics_process(dt: float) -> void:
	if not is_instance_valid(_rider):
		return
	var foot := to_local(_rider.global_position) + Vector2.DOWN * 24
	var live: bool = _rider.can_take_trail_action()
	if not live:
		_air = false
		_edge = -1
	var near := absf(foot.x) < 1280
	if not near and not _charged and _first <= 0.0 and not _air:
		return
	_pulse = maxf(0.0, _pulse - dt * 1.04)
	var board := _standing(foot) if live else -1
	if live:
		_skis(foot, board, dt)
	# Once back on the valley floor the first leaf is reachable again.
	# A skier waiting or in midair can never lose a ledge to a timer.
	if _charged:
		if board < 0 and _rider.is_on_floor():
			_away += dt
		else:
			_away = 0.0
		if _away > 0.42:
			_charged = false
			_turned = false
			_third = false
			_press = 0.0
	_lift(dt)


func _skis(foot: Vector2, board: int, dt: float) -> void:
	if _rider.is_on_floor():
		_air = board >= 0
	elif _air:
		_rider.ease_descent(505)
	_rebound(board, foot, dt)
	if board == 0 and not _charged:
		if _rider._brake_held or Gifts.active(Gifts.WHEEL):
			_press += dt
		else:
			_press = 0.0
		if _press >= (0.065 if Gifts.active(Gifts.WHEEL) else 0.18):
			_charged = true
			_away = 0.0
			SoundManager.play_clasp()
	elif not _charged:
		_press = 0.0
	if board == 1 and not _turned:
		_turned = true
		SoundManager.play_home_bell(false)
	if board == 2 and _turned and not _third:
		_third = true
		SoundManager.play_clasp()
	if not _taken and _third and _air and (foot + Vector2.UP * 29).distance_to(SEED) <= TOUCH:
		_collect()
	if not _hinted and not _taken and not _charged and absf(foot.x) < 517 \
			and _rider.is_on_floor() and TrailOptions.values.input_hints:
		var hud: Node = get_parent().world.get_node_or_null("HUD")
		if hud:
			_hinted = true
			hud.show_echo("跳上蓝叶，刹住等花开。")


func _rebound(board: int, foot: Vector2, dt: float) -> void:
	if _rider.is_on_floor():
		_edge = board
		_push = 0.0
		return
	if _edge >= 0:
		_push += dt
		if _push > 0.16 or _rider.velocity.y > -335 or not Input.is_action_pressed("jump"):
			_edge = -1
			return
		if (_edge == 0 and _first < 0.83) or (_edge == 1 and not _turned):
			_edge = -1
			return
		var next: Vector2 = SEED if _edge == 2 else STEPS[_edge + 1]
		var way := signf(next.x - foot.x)
		# A standing jump can turn either way after letting go of the
		# brake. Only a lean into the spring gets the push from the leaf.
		if Input.get_axis("move_left", "move_right") * way < 0.16:
			return
		var flight := (1.055 if _edge == 2 else 0.86) - _push
		var impulse := clampf(absf(next.x - foot.x) / flight, 246.0, 558.0)
		_rider.velocity.x = way * maxf(impulse, _rider.velocity.x * way)
		_rider._wind_foot = Vector2.INF
		_rider.trail_imprint.take_wind(_rider)
		_edge = -1


func _lift(dt: float) -> void:
	_first = move_toward(_first, 1 if _charged else 0, dt / (0.79 if _charged else 0.43))
	_last = move_toward(_last, 1 if _turned else 0, dt / 0.36)
	var rise := smoothstep(0.0, 1.0, _first)
	var spread := smoothstep(0.0, 1.0, _last)
	_rails[0].position = LOW.lerp(STEPS[0], rise)
	# Unfold high ledges into place before they bear weight.
	_rails[1].position = STEPS[1] + Vector2(159, 134) * (1.0 - rise)
	_rails[2].position = STEPS[2] + Vector2(-177, 144) * (1.0 - spread)
	_tops[1].disabled = rise < 1.0
	_tops[2].disabled = spread < 1.0
	_lit = move_toward(_lit, 1 if _third else 0, 4.0 * dt)
	_lamp.position = _rails[0].position.lerp(SEED, _lit)
	_lamp.color = Lamp.BLUE.lerp(Lamp.AMBER, rise)
	_lamp.energy = 0.58 + rise * 0.26 + _pulse * 0.74
	_bud.pose(dt, rise, spread, _lit, _pulse, _taken)


func _collect() -> void:
	_bud.give(_rider)
	_taken = true
	_pulse = 1.0
	GameManager.set_story_flag(WIN)
	_rider.warm_runners()
	SoundManager.play_narrative_chime()
	var hud: Node = get_parent().world.get_node_or_null("HUD")
	if hud:
		hud.show_echo("莲心的火，能在守锣台多留一拍。", "铜莲")
	SaveSystem.save()
