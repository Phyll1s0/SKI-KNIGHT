extends RefCounted

# The run-in belongs to the skis, not the stick or the sword. Keep it through
# light taps and partial braking; only the edge pressure needs rebuilding.
const SLOPE := 0.08
const RUN_IN := 140.0
const SKID := 72.0
const STOP_HOLD := 0.51

var incoming := 0.0
var icy := false
var pressure := 0.0
var _downhill := false
var _recordable := false
var _at_zero := false
var _ice_descent := false
var _slow_hold := 0.0


func unload() -> void:
	_slow_hold = 0.0
	pressure = 0.0
	_recordable = false
	_at_zero = false


func clear() -> void:
	unload()
	incoming = 0.0
	icy = false
	_downhill = false
	_ice_descent = false


func read(speed: float, normal_x: float, ice: bool) -> void:
	# A change of grip unloads the edge, but the same bank can continue
	# under it. A slow stride on level ice is not a downhill run-in.
	if ice != icy:
		unload()
		_ice_descent = false
	if normal_x * incoming <= SLOPE:
		_downhill = false
		_recordable = false
	if incoming != 0.0 and ((not ice and not _downhill) or (speed * incoming <= 0.0 and not _at_zero)):
		clear()
	icy = ice
	if absf(speed) >= RUN_IN and normal_x * signf(speed) > SLOPE:
		_downhill = true
	if incoming == 0.0 and (_downhill or ice):
		incoming = signf(speed)


func steer(speed: float, coast: float, stick: float, accel: float, assist: float,
		delta: float, on_run: bool) -> float:
	var carving := SkillManager.has_skill(SkillManager.Skill.CARVING)
	if not carving and (icy or not SkillManager.has_skill(SkillManager.Skill.PARALLEL_SKIING)):
		# A long uphill push on snow used to trap a beginner in a slow
		# downhill skid until the end of the bank. Let them come fully to
		# rest before stepping back. No linked turn, edge charge or ice grip.
		_slow_hold = _slow_hold + delta if not icy and on_run and absf(stick) >= 0.65 \
				and absf(speed) <= SKID + 1.0 else 0.0
		pressure = 0.0
		_recordable = false
		_at_zero = false
		if _slow_hold >= STOP_HOLD:
			return move_toward(speed, 0.0, accel * 0.52 * delta)
		var scrub := 138.0 if icy else accel
		# A counterpress can only slow the skid. When the grade itself
		# carried us into an ice hollow, let a complete stop end that run.
		# An opposite hold on level ice alone still needs a fresh step.
		var cap := maxf(SKID, absf(speed) - scrub * absf(stick) * delta)
		_ice_descent = icy and (_ice_descent or on_run)
		_at_zero = coast == 0.0 and not _ice_descent
		return incoming * clampf(coast * incoming, 0.0, cap)

	if pressure == 0.0:
		_recordable = on_run and absf(speed) >= RUN_IN
	# Roll onto the new edge while still travelling. A small stick movement
	# loads it more gradually, without a second dead zone or a stopped timer.
	var load_time := (0.12 if icy else 0.08) / lerpf(0.4, 1.0, absf(stick))
	var remaining := (1.0 - pressure) * load_time
	pressure = minf(1.0, pressure + delta / load_time)
	var bite := accel + 0.65 * assist if carving else 0.72 * accel + 0.45 * assist
	if icy:
		bite *= 0.5
	bite *= lerpf(0.65, 1.0, pressure) * lerpf(0.35, 1.0, absf(stick))
	# When entering slowly, spread the last bit of speed over the roll.
	if remaining > delta:
		bite = minf(bite, absf(speed) / remaining)
	var next := move_toward(speed, stick * RUN_IN, bite * delta)
	_at_zero = next == 0.0
	return next


# Check the displacement after move_and_slide: walls, takeoffs and knockback
# are not a completed uphill turn, even if a velocity changed sign.
func confirm_turn(rider: CharacterBody2D) -> bool:
	if not _recordable or rider.velocity.x * incoming >= 0.0 or rider.get_floor_normal().x * incoming <= SLOPE:
		return false
	# Floor recovery can outweigh the first subpixel step uphill. Keep the
	# edge inside the collision margin, but wait for actual uphill travel.
	var travel := rider.get_position_delta().x * incoming
	_at_zero = absf(travel) <= rider.safe_margin
	return travel < 0.0
