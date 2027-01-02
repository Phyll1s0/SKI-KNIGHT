extends Node2D

# Light through two rows of old needle holes. Reach the shade from
# either ice lip or follow a struck lantern up the middle. A skier on
# the bronze rim can compress the bellows and pick a high exit.
const Land := preload("res://scripts/patrol/Relief.gd")
const Span := preload("res://scripts/systems/TrailUnderpass.gd")
const Screen := preload("res://scripts/effects/WhaleShade.gd")
const CALL := "挑亮灯芯"
const STEP := "踏光上灯罩"
const PRESS := "压下灯罩"
const SPOUT := "乘鲸起跳"
const HOME := 5350.0
const HIGH := 722.0
const EYE := "whale_lamplight"
const REST := Vector2(HOME, HIGH)
const REACH := 342.0
const PORTS := [4650, 6090]
const ICE := [
	[4335,818, 4500,803, 4670,804, 4860,842, 5080,856],
	[5610,855, 5770,825, 5975,788, 6180,790, 6360,810],
	[4290,718, 4430,658, 4610,609, 4740,601, 4930,613],
	[5780,612, 5940,595, 6140,598, 6350,625, 6650,665, 6900,727, 7140,803],
]

var _rider: CharacterBody2D
var _piece := Screen.new()
var _hook: Node2D
var _previous := Vector2.INF
var _charge := 0.0
var _lit := false
var _pressed := false
var _edge := 0
var _warm := false
var _air := false
var _jump := 0.0
var _bank := -1
var _crest := false
var _span := 0.0
var _age := -1.0
var _target := Vector2.ZERO


static func lay(room: Dictionary) -> void:
	if room.id != "lamp_well" or room.has("lampshade"):
		return
	var banks: Array[PackedVector2Array] = []
	var views: PackedVector2Array = room.get("vistas", PackedVector2Array())
	for knots in ICE:
		var side := Land.shelf_at(room, Span.ICE, knots)
		banks.append(side)
		views.append(side[side.size() / 2])
	var rim := Land.shelf_at(room, Span.ICE, [HOME - 204, HIGH, HOME + 204, HIGH])
	room.decks[-1].shade = true
	room.lampshade = {"banks":banks, "rim":rim}
	views.append(REST + Vector2.UP * 177)
	room.vistas = views


static func dress(wing) -> void:
	if not wing.route.has("lampshade"):
		return
	var lamp := new()
	lamp._rider = wing.rider
	lamp.name = "NeedleLight"
	lamp.z_index = -1
	lamp.process_physics_priority = wing.rider.process_physics_priority + 2
	wing.add_child(lamp)
	lamp.add_child(lamp._piece)
	lamp._piece.position = REST
	for check in wing.activities:
		if check.kind == "return" and absf(check.pos.x - HOME) < 1:
			lamp._hook = check.obj
			lamp._hook.rung.connect(lamp._wake)
			var ledges: Array = wing.route.lampshade.banks
			lamp._piece.tie(Land.foot(ledges[2], 4830) - REST, Land.foot(ledges[3], 5880) - REST,
					lamp._hook.position + Vector2.DOWN * 34 - REST)
			break


func _wake() -> void:
	_lit = true
	get_parent().world.lesson.learned(CALL)


func _reset() -> void:
	_lit = false
	_jump = 0.0
	_air = false
	_pressed = false
	_edge = 0
	_warm = false
	_bank = -1
	_crest = false
	_charge = 0
	_age = -1.0


func _physics_process(dt: float) -> void:
	if not is_instance_valid(_rider):
		return
	var foot := to_local(_rider.global_position) + Vector2.DOWN * 24
	var live: bool = _rider.can_link_trail_action(_previous, foot)
	visible = absf(foot.x - HOME) < 2200
	if not live or not visible:
		_reset()
	elif _rider.is_on_floor():
		_on_snow(foot, dt)
	else:
		_in_air(foot, dt)
	_previous = foot
	if visible:
		_piece.focus(dt, foot - REST, _lit, _charge, _age, _target - REST, _span,
				_hook.lit, GameManager.has_story_flag("pilot_signal"))


func _stands(foot: Vector2, edge: PackedVector2Array) -> bool:
	return foot.x >= edge[0].x - 10 and foot.x <= edge[-1].x + 10 \
			and absf(foot.y - Land.foot(edge, foot.x).y) < 10


func _on_snow(foot: Vector2, dt: float) -> void:
	var lesson = get_parent().world.lesson
	var plan: Dictionary = get_parent().route.lampshade
	var on_top := _stands(foot, plan.rim)
	var push := Input.get_axis("move_left", "move_right")
	if _air and on_top:
		_rider.velocity.x = 0 if absf(push) < 0.1 else push * 88
		_rider.hold_at_station()
	if _bank >= 0 and _stands(foot, plan.banks[2 + _bank]):
		_rider.warm_runners()
		if absf(push) < 0.1:
			_rider.velocity.x = 0
			_rider.hold_at_station()
		if not GameManager.has_story_flag(EYE):
			GameManager.set_story_flag(EYE)
			SaveSystem.save_trail_mark(EYE)
	_air = false
	_jump = 0.0
	_bank = -1
	# A ski length short of the rim can still leave a long way to the
	# floor. Cushion a miss off any of the four ice lips or the shade.
	_crest = on_top or _stands(foot, plan.banks[2]) or _stands(foot, plan.banks[3])
	_edge = 0
	for i in 2:
		var lip: PackedVector2Array = plan.banks[i]
		if _stands(foot, lip):
			_crest = true
			var inner := lip[-1] if i == 0 else lip[0]
			if absf(foot.x - inner.x) <= 198:
				_edge = 1 if i == 0 else -1
			break
	_pressed = on_top
	if _age >= 0:
		_age += dt
		if _age > _span + 0.7:
			_age = -1
	if on_top:
		_lit = false
		if not _warm and _rider._brake_held:
			var paired: bool = _hook.lit and GameManager.has_story_flag("pilot_signal")
			_charge = 1.0 if paired else minf(1, _charge + dt * 4.8)
			if _charge >= 1.0:
				_warm = true
				lesson.learned(PRESS)
				SoundManager.play_clasp()
		if _warm:
			lesson.suggest(self, "jump", SPOUT)
		else:
			lesson.suggest(self, "brake", PRESS)
		return
	_charge = 0
	_warm = false
	var dx := absf(foot.x - HOME)
	if dx > 418 or not _stands(foot, get_parent().ground):
		_lit = false
		return
	if _lit and dx <= REACH:
		lesson.suggest(self, "jump", STEP)
	elif not _lit and (HOME - foot.x) * _rider._facing > 0 and dx < 232:
		lesson.suggest(self, "attack", CALL)


func _in_air(foot: Vector2, dt: float) -> void:
	if _age >= 0:
		_age += dt
	if _rider.snow_takeoff:
		var lesson = get_parent().world.lesson
		if _pressed and _warm:
			var push := Input.get_axis("move_left", "move_right")
			var side: int = _rider._facing if absf(push) < 0.1 else int(signf(push))
			_bank = 0 if side < 0 else 1
			var edge: PackedVector2Array = get_parent().route.lampshade.banks[2 + _bank]
			_target = Land.foot(edge, PORTS[_bank])
			_span = clampf(absf(_target.x - foot.x) / 626, 1.08, 1.39)
			_age = 0.0
			_cast(foot, _target, _span, dt)
			lesson.learned(SPOUT)
			SoundManager.play_home_bell(true)
		elif _edge and Input.get_axis("move_left", "move_right") * _edge > 0.1:
			# Jump into the rising air from the inner lip. A short tap
			# or a standing start should also reach the bronze rim.
			_air = true
			_cast(foot, REST, 0.91, dt)
		elif absf(_previous.x - HOME) <= REACH and _stands(_previous, get_parent().ground):
			# A pressed jump can leave the snow one beat before the blade
			# meets the hanging lamp. Require both contacts on this flight.
			_jump = 0.13
		_pressed = false
		_edge = 0
		_charge = 0
		_warm = false
	if _jump > 0:
		_jump -= dt
		if _lit and _rider.velocity.y < 0:
			_air = true
			_lit = false
			_jump = 0.0
			_cast(foot, REST, 1.03, dt)
			get_parent().world.lesson.learned(STEP)
			SoundManager.play_player_jump()
	if _air and _rider.velocity.y < 132:
		# The rising air converges on the needle. Steer freely again
		# above the rim without fighting the original downhill input.
		var draw := clampf((HOME - foot.x) * 5.2, -464, 464)
		_rider.velocity.x = move_toward(_rider.velocity.x, draw, dt * 2360)
	# A miss from a high rim blows back over the original snow line.
	if _air or _crest or _bank >= 0:
		_rider.ease_descent(589)


func _cast(foot: Vector2, target: Vector2, time: float, dt: float) -> void:
	var speed: Vector2 = (target - foot) / time + Vector2.UP * _rider.gravity * (time + dt) * 0.5
	_rider.launch_from_sling(speed)
