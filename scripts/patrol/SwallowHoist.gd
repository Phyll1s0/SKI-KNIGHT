extends Node2D

# A way back up from the bottom of the bowl. Catch a hanging strap on
# takeoff, hold through the haul and steer onto the existing bridge.
const Land := preload("res://scripts/patrol/Relief.gd")
const Letter := preload("res://scripts/patrol/PressLetter.gd")
const Rig := preload("res://scripts/effects/PostalHoist.gd")
# Bridge abscissa and the side of the hanging mailbag.
const BERTHS := {
	"fir_line": [11420, -1],
	"post_yard": [14440, -1],
	"forage": [21820, 1],
	"long_wick": [5960, 1],
	"lantern_mile": [18115, -1],
	"frost_hand": [22680, -1],
}
const LIP := 119.0
const CUE := "按住抓绳"
var _rider: CharacterBody2D
var _rig := Rig.new()
var _bottom := 0.0
var _handle := Vector2.ZERO
var _previous := Vector2.INF
var _pace := 0.0
var _toss := 396.0
var _time := 0.0
var _tension := 0.0
var _holding := false
var _primed := false
var _tether := 0.0
var _train := false
var _bird: Letter.Bird


static func dress(wing) -> void:
	if not BERTHS.has(wing.route.id):
		return
	var site: Array = BERTHS[wing.route.id]
	var x: float = site[0]
	for deck: Dictionary in wing.route.decks:
		var rail: PackedVector2Array = deck.surface
		if rail[0].x > x or rail[-1].x < x:
			continue
		var hoist := new()
		hoist.name = "SwallowHoist"
		hoist.position = Land.foot(rail, x)
		hoist._bottom = Land.foot(wing.ground, x).y - hoist.position.y
		hoist._rider = wing.rider
		# Leave room for the next jump on the middle medicine platform.
		if wing.route.id == "forage":
			hoist._toss = 258.0
		hoist._train = wing.route.id == "long_wick"
		hoist.process_physics_priority = wing.rider.process_physics_priority + 2
		hoist.z_index = -1
		wing.add_child(hoist)
		hoist.add_child(hoist._rig)
		hoist._rig.mount(site[1])
		if Letter.flies_to(wing.route.id):
			hoist._bird = Letter.Bird.new()
			hoist._bird.scale.x = site[1]
			hoist.add_child(hoist._bird)
		hoist._handle = hoist._rest()
		hoist._rig.pull(hoist._handle, 0, 0, 0)
		return


func _rest() -> Vector2:
	return Vector2(8 * sin(_time * 2.6), maxf(LIP + 14, _bottom - 106))


func _physics_process(dt: float) -> void:
	if not is_instance_valid(_rider):
		return
	var foot := to_local(_rider.global_position) + Vector2.DOWN * 24
	var live: bool = _rider.can_link_trail_action(_previous, foot, 90)
	_previous = foot
	if not live or absf(foot.x) > 740:
		_holding = false
		_primed = false
		_tether = 0.0
	if absf(foot.x) > 1630:
		return
	_time = fposmod(_time + dt, 5.0 * TAU)
	if _rider.is_on_floor():
		_tether = 0.0
		_primed = live and foot.y > LIP and absf(foot.x) < 390
		if _primed and (absf(foot.x) < 100 or foot.x * _rider.velocity.x < 0):
			get_parent().world.lesson.suggest(self, "jump", CUE)
		_holding = false
	elif _tether > 0.0:
		_tether -= dt
		_rider.ease_descent(555)
	var hand := foot + Vector2(13 * _rider._facing, -37)
	var jump: bool = Input.is_action_pressed("jump") and not _rider._is_attacking
	if live and _primed and jump and not _rider.is_on_floor() and _rider.velocity.y < -44 \
			and absf(hand.x - _handle.x) < 73 and absf(hand.y - _handle.y) < 38:
		_primed = false
		_holding = true
		get_parent().world.lesson.learned(CUE)
		_pace = absf(_rider.velocity.x)
		_rider._wind_foot = Vector2.INF
		SoundManager.play_clasp()
	if _holding:
		if not jump:
			_holding = false
		else:
			_haul(foot, dt)
	var rest := _rest()
	if _bird and _primed:
		# Let the bird draw the actual strap towards the glove. Keep the
		# same grip distance and the player's choice to release it.
		rest.x += clampf(foot.x + _rider.velocity.x * 0.11, -118, 118)
	_handle = to_local(_rider.hold_bar()) if _holding else _handle.move_toward(rest, dt * 375)
	_tension = move_toward(_tension, 1.0 if _holding else 0.0, dt * 4.0)
	var tail := maxf(0, rest.y - _handle.y)
	var near := 1.0 - smoothstep(160, 490, absf(foot.x))
	_rig.pull(_handle, tail, near * (0.8 + 0.2 * sin(4 * _time)), _tension)
	if _bird:
		# Keep the beak on the moving eyelet, opposite the counterweight.
		# The bird lets go to make room for the rider as the rope winds in.
		var way: float = -_bird.scale.x
		var grip := _rig._eye + Vector2(25 * way, 6)
		var away := Vector2(108 * way, 88 + 7 * sin(_time * 6))
		_bird.pose(grip.lerp(away, _tension), _time * 13, 0.14 * way * _tension, 0.48 + 0.5 * _tension)


func _haul(foot: Vector2, dt: float) -> void:
	_tether = 1.6
	if foot.y > LIP:
		_rider.velocity = Vector2(clampf(-foot.x * 9, -395, 395), -532 - _rider.gravity * dt)
		return
	# The sling ends below the deck. Release at the speed that clears
	# the bridge (or the mail car) and let normal collisions take over.
	_holding = false
	var steer := Input.get_axis("move_left", "move_right")
	var pace := 175.0 if _train else clampf(_pace, 225.0, _toss)
	var above := 174.0 if _train else 54.0
	_rider.launch_from_sling(Vector2(steer * pace, -sqrt(2.0 * _rider.gravity * (foot.y + above))))
	SoundManager.play_player_jump()
