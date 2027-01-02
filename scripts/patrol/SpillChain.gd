extends Node2D

# Jump to the red bar, hold across the fall and let go at any point.
# Only the rider's velocity is steered. The slope, recovery and every
# impact still go through the normal collision and damage code.
const Mouth := preload("res://scripts/effects/DragonSluice.gd")
const Patch := preload("res://scripts/patrol/SnowPatch.gd")
const Gifts := preload("res://scripts/patrol/ParcelGifts.gd")
const AXLE := Vector2(23075, 596)
const BELLS := [Vector2(-567, 102), Vector2(567, 102)]
const TONES := ["spill_west", "spill_east"]
const REST := 0.826
const LENGTH := 395.0

var _rider: CharacterBody2D
var _gate := Mouth.new()
var _angle := REST
var _length := LENGTH
var _rate := 0.0
var _bearing := 0
var _exit := 0
var _flight := 0.0
var _wait := 0.0
var _time := 0.0
var _last := Vector2.INF
var _primed := false
var _asked := false
var _lit := [false, false]


static func lay(room: Dictionary) -> void:
	if room.id == "gear_fall":
		var views: PackedVector2Array = room.get("vistas", PackedVector2Array())
		room.sluice = AXLE
		views.append(AXLE + Vector2.UP * 184)
		for bell in BELLS:
			views.append(AXLE + bell)
		room.vistas = views


# Keep the spillway lip and the wet snow in the picture through the
# downswing. Blend back to the regular uphill view on both approaches.
static func frame(at: Vector2, focus: Vector2, half: float) -> Vector2:
	var near := 1.0 - smoothstep(530, 1320, absf(at.x - AXLE.x))
	var center := clampf(AXLE.y + 187.0 - at.y, -half + 138.0, half - 150.0)
	return focus.lerp(Vector2(clampf((AXLE.x - at.x) * 0.22, -98, 98), center), near)


static func dress(wing) -> void:
	if wing.route.id != "gear_fall":
		return
	var line := new()
	line.name = "SpillChain"
	line._rider = wing.rider
	line.process_physics_priority = wing.rider.process_physics_priority + 1
	line.position = AXLE
	line.z_index = -4
	wing.add_child(line)
	line._hang(wing)


func _hang(wing) -> void:
	_lit = [GameManager.has_story_flag(TONES[0]), GameManager.has_story_flag(TONES[1])]
	add_child(_gate)
	_gate.hang(Patch.Land.foot(wing.ground, AXLE.x).y - AXLE.y, BELLS, _lit)
	_gate.pose(0.0, _bar(), false, false)
	if true in _lit:
		_drain()


# When the chain comes within sight, let the wet stone catch the
# headlamp. Follow the grip on approach and the far bell on release.
func glint(brass: float, target: bool) -> Vector4:
	var dx := to_local(_rider.global_position).x
	var reach := 1210.0 + brass * 214.0
	var glow := 1.0 - smoothstep(780.0, reach, absf(dx))
	if glow <= 0.0:
		return Vector4.ZERO
	var view := get_global_transform_with_canvas()
	var at := Vector2(0, -82)
	var radius := 286.0
	if target:
		var aim := _bearing if _bearing else _exit
		if not aim:
			aim = signi(roundi(dx)) if absf(dx) > 568 else 0
		at = _bar() if not aim else BELLS[0 if aim < 0 else 1] + Vector2.DOWN * 59
		radius = 156.0
	var pixel := view * at
	return Vector4(pixel.x, pixel.y, radius * view.x.length(), glow * (0.79 + 0.21 * brass))


func _bar() -> Vector2:
	return Vector2(sin(_angle), cos(_angle)) * _length


func _hand(foot: Vector2) -> Vector2:
	return foot + Vector2(10 * _bearing, -33)


func _physics_process(dt: float) -> void:
	if not is_instance_valid(_rider):
		return
	var foot := to_local(_rider.global_position) + Vector2.DOWN * 24
	var active: bool = _rider.can_link_trail_action(_last, foot, 118)
	_last = foot
	if not active:
		_bearing = 0
		_flight = 0.0
		_exit = 0
		_primed = false
		_angle = -REST if foot.x < 0 else REST
		_length = LENGTH
	visible = absf(foot.x) < 2180
	if not visible:
		return
	_time = fposmod(_time + dt, 10 * TAU)
	_wait = maxf(0.0, _wait - dt)
	if _bearing:
		_swing(foot, dt)
	elif active:
		_seek(foot, dt)
	if active and _flight > 0:
		_pass_bell(foot, dt)
	var tip := to_local(_rider.hold_bar()) if _bearing else _bar()
	_gate.pose(dt, tip, _bearing != 0, absf(tip.x - foot.x) < 274)


func _seek(foot: Vector2, dt: float) -> void:
	var side := 1 if foot.x > 0 else -1
	var toward := _rider.velocity.x * side < -45.0
	if absf(foot.x) > 170 and _wait <= 0.0:
		_angle = move_toward(_angle, side * REST + 0.037 * sin(_time * 3), dt * 4.6)
		_length = move_toward(_length, LENGTH, dt * 318)
	if absf(foot.x) > 614 or _rider.is_on_floor():
		_primed = true
	if not _asked and absf(foot.x) < 1210 and toward:
		_asked = true
		if false in _lit and TrailOptions.values.input_hints:
			var hud: Node = get_parent().world.get_node_or_null("HUD")
			if hud:
				hud.show_echo("跃起抓红环，按住跳跃荡过水帘。")
	if not _primed or _wait > 0 or _rider.is_on_floor() or not Input.is_action_pressed("jump"):
		return
	var gap := _hand(foot) - _bar()
	var float_line := Gifts.active(Gifts.FLOAT_RING)
	if not toward or absf(gap.x) > 91 or absf(gap.y) > (143 if float_line else 78):
		return
	_primed = false
	_bearing = -side
	var hand := _hand(foot)
	_length = hand.length()
	_angle = atan2(hand.x, hand.y)
	_rate = _bearing * clampf(absf(_rider.velocity.x) / LENGTH, 1.08, 1.91)
	_rider._wind_foot = Vector2.INF
	SoundManager.play_clasp()


func _swing(foot: Vector2, dt: float) -> void:
	var lean := Input.get_axis("move_left", "move_right")
	if _rider.is_on_floor() or not Input.is_action_pressed("jump") or lean * _bearing < -0.4:
		_leave(false)
		return
	# Integrate the pendulum and reel in the slack as the boot goes
	# through the trough. Use tangential motion on an early release.
	_rate -= sin(_angle) * _rider.gravity / _length * dt
	# A floating skier can take the much lower end of the chain.
	# Wind in the extra links before sweeping the bottom of the arc.
	var slack := smoothstep(18, 113, _length - LENGTH)
	_length = move_toward(_length, LENGTH, dt * (372 + 182 * slack))
	_angle += _rate * dt * (1.0 - 0.53 * slack)
	if _angle * _bearing > REST:
		_leave(true)
		return
	var motion := (_bar() - _hand(foot)) / dt
	_rider.velocity = motion.limit_length(1010)
	_rider.velocity.y -= _rider.gravity * dt


func _leave(complete: bool) -> void:
	_exit = _bearing if complete else 0
	_flight = 1.48
	_wait = 0.49
	if complete:
		_rider.launch_from_sling(Vector2(_bearing * 701, -487))
		_rider.trail_imprint.take_wind(_rider)
		SoundManager.play_player_jump()
	_bearing = 0


func _pass_bell(foot: Vector2, dt: float) -> void:
	if _rider.is_on_floor():
		_flight = 0
		return
	_flight = maxf(0.0, _flight - dt)
	_rider.ease_descent(468)
	if _exit == 0:
		return
	var i := 1 if _exit == 1 else 0
	var gap: Vector2 = foot - Vector2(0, 32) - BELLS[i] - Vector2(0, 76)
	if absf(gap.x) > 68 or absf(gap.y) > 73:
		return
	_exit = 0
	_gate.strike(i)
	_rider.warm_runners()
	SoundManager.play_home_bell(i == 1)
	if _lit[i]:
		return
	_lit[i] = true
	GameManager.set_story_flag(TONES[i])
	if TrailOptions.values.input_hints:
		var hud: Node = get_parent().world.get_node_or_null("HUD")
		if hud:
			hud.show_echo("水钟架上，刹车引水冷却热铜。" if false not in _lit else "回身再荡一程，敲响另一岸的鱼铃。")
	_drain()
	SaveSystem.save()


func _drain() -> void:
	var bank_start := 21100 if false not in _lit else 22600
	for bank in _rider.snow_patches:
		if bank.get_parent() == get_parent() and bank.kind == Patch.SLUSH \
				and bank.position.x > bank_start and bank.position.x < 23600:
			bank.kind = Patch.TRACK
			bank.queue_redraw()
