extends Node2D
## A short length of doubled hemp. Only the skier can take up slack.
## Stops draw the hanging loop, without driving the load any further.
const Land := preload("res://scripts/patrol/Relief.gd")
const REACH := 194.0
const HOOK := 87.0
const FLOAT := 0.11
var _last_boot := Vector2.INF
var _towards := 1.0
var _taut := 0.0
var _eye := Vector2.ZERO
var _belt := Vector2.ZERO
var _curve := PackedVector2Array()
var _decks: Array[PackedVector2Array] = []
var _trace := PackedVector3Array()
var _takeoff := INF
var _rider: CharacterBody2D
var _height := 0.0
var _rise := 0.0
var _pitch := 0.0
var _direction := 0.0


func attach(hill, wagon: Sprite2D) -> void:
	name = "MailHarness"
	z_index = -1
	hill.add_child(self)
	for deck in hill.route.decks:
		if deck.has("fracture") or deck.has("ferry"): continue
		_decks.append(deck.surface)
	_rider = hill.rider
	_last_boot = hill.to_local(_rider.global_position)
	update_rope(wagon, _last_boot)


# A turn pays out the entire loose length before the opposite hook pulls.
func follow(wagon: Sprite2D, boot: Vector2, dt: float) -> float:
	var motion := boot.x - _last_boot.x
	var sole := boot.y + 24.0
	if _rider.is_on_floor() or not is_finite(_takeoff) or absf(motion) > 90.0:
		_takeoff = sole
	if absf(motion) > 0.01:
		if _direction * motion < 0.0 or absf(motion) > 90.0:
			_trace.clear()
		_direction = signf(motion)
		if _trace.is_empty() or absf(boot.x - _trace[-1].x) > 2.0:
			# Keep the actual shelf crossing (y) separate from the lower
			# flight of the load (z). Only the skis sail over the crest.
			var drag := minf(maxf(_takeoff - sole, 0.0) * 0.54, 97.0)
			_trace.append(Vector3(boot.x, sole, sole + drag))
		while _trace.size() > 2 and absf(boot.x - _trace[1].x) > REACH + 30.0:
			_trace.remove_at(0)
	_last_boot = boot
	var gap := boot.x - wagon.position.x
	var work := 0.0
	if absf(gap) > REACH and motion * gap > 0:
		work = signf(gap) * minf(absf(motion), absf(gap) - REACH)
	_taut = move_toward(_taut, minf(absf(work) / maxf(0.5, dt * 132), 1.0), dt / FLOAT)
	return work


# Track the skier's passage at the runner's own x. A stopped skier
# cannot tow a sled vertically. If they brake or drop through a gap,
# the runners settle on the first shelf below, then on the valley floor.
func trace_snow(wagon: Sprite2D, dt: float, work: float) -> void:
	var base := wagon.position
	var desired := 0.0
	var crossing := 0.0
	if absf(work) > 0.01 and _trace.size() > 1:
		for i in range(_trace.size() - 1):
			var a := _trace[i]
			var b := _trace[i + 1]
			if _direction * (base.x - a.x) >= 0 and _direction * (b.x - base.x) >= 0:
				var along := inverse_lerp(a.x, b.x, base.x)
				crossing = maxf(0, base.y - lerpf(a.y, b.y, along) - 4.0)
				desired = maxf(0, base.y - lerpf(a.z, b.z, along) - 4.0)
				break
		# The curved nose crosses a lip before the middle of the runner.
		# Only lift it for a jump already made by the skier on this line.
		for sample in _trace:
			var ahead := (sample.x - base.x) * _direction
			if ahead > HOOK: break
			if ahead > 0 and sample.z > sample.y + 1:
				desired = maxf(desired, base.y - sample.z - 4.0 - ahead * 0.18)
	var rest := 0.0
	var grade := wagon.rotation
	for deck in _decks:
		if base.x < deck[0].x or base.x > deck[-1].x: continue
		var height := base.y - Land.foot(deck, base.x).y - 3.0
		if height > rest and height <= maxf(crossing, _height) + 16.0:
			rest = height
			grade = (Land.foot(deck, base.x + 38) - Land.foot(deck, base.x - 38)).angle()
	# The boot trace pulls up on launch. It cannot pull the sled
	# through the bridge or suspend it midair once the line goes slack.
	_rise = maxf(-900, _rise - 1850 * dt)
	if _rise > 0.0 and desired <= _height + 0.5:
		_rise = 0.0
	if desired > _height + 0.5:
		_rise = clampf((desired - _height) / dt, 0, 720)
	_height += _rise * dt
	if _height <= rest + 4:
		_height = rest
		_rise = 0
		_pitch = grade
	else:
		_pitch = move_toward(_pitch, -clampf(_rise * _direction * 0.0006, -0.35, 0.35), dt * 3)
	wagon.position.y -= _height
	wagon.rotation = _pitch


func update_rope(wagon: Sprite2D, boot: Vector2) -> void:
	var gap := boot.x - wagon.position.x
	if absf(gap) > HOOK * 0.78:
		_towards = signf(gap)
	_eye = wagon.position + Vector2(HOOK * _towards, -24).rotated(wagon.rotation)
	_belt = boot + Vector2(-9 * _towards, -2)
	var drop := 3 + (1.0 - _taut) * 16.0
	var reach := absf(gap)
	drop += 8 * (1 - smoothstep(88.0, REACH, reach))
	var pivot := _eye.lerp(_belt, 0.5) + Vector2.DOWN * drop * 2.0
	_curve.resize(13)
	for i in 13:
		var f := i / 12.0
		_curve[i] = _eye.lerp(pivot, f).lerp(pivot.lerp(_belt, f), f)
	queue_redraw()


func _draw() -> void:
	if _curve.is_empty(): return
	draw_polyline(_curve, Color("#401f1b"), 4.8, true)
	draw_polyline(_curve, Color("#faba69"), 2.3, true)
	for at: Vector2 in [_eye, _belt]:
		draw_circle(at, 4.0, Color("#63301c"), true, -1, true)
		draw_circle(at, 2.4, Color("#ffda92"), true, -1, true)
