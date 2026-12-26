extends RefCounted

# The run-in belongs to the skis, not the stick or the sword. Keep it through
# light taps and partial braking; only the edge pressure needs rebuilding.
const SLOPE := 0.08
const RUN_IN := 140.0
# Allow an initial step below glide speed. Once sliding, keep the edge
# through this band until a real stop, including during a partial brake.
const ICE_STRIDE := 16.0
const SKID := 72.0

var incoming := 0.0
var icy := false
var pressure := 0.0
var _on_run := false
var _at_zero := false


func unload() -> void:
	pressure = 0.0
	_on_run = false
	_at_zero = false


func clear() -> void:
	unload()
	incoming = 0.0
	icy = false


func read(speed: float, normal_x: float, ice: bool) -> void:
	if incoming != 0.0 and (ice != icy or (not ice and normal_x * incoming <= SLOPE) \
			or (speed * incoming <= 0.0 and not _at_zero)):
		clear()
	icy = ice
	var running := absf(speed) >= RUN_IN and normal_x * signf(speed) > SLOPE
	if incoming == 0.0 and (running or (ice and absf(speed) >= ICE_STRIDE)):
		incoming = signf(speed)
	if normal_x * incoming <= SLOPE:
		_on_run = false


func steer(speed: float, stick: float, accel: float, assist: float, delta: float, on_run: bool) -> float:
	var carving := SkillManager.has_skill(SkillManager.Skill.CARVING)
	if not carving and (icy or not SkillManager.has_skill(SkillManager.Skill.PARALLEL_SKIING)):
		unload()
		var scrub := 138.0 if icy else accel
		return move_toward(speed, incoming * minf(SKID, absf(speed)), scrub * absf(stick) * delta)

	if pressure == 0.0:
		_on_run = on_run and absf(speed) >= RUN_IN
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
	if not _on_run or rider.velocity.x * incoming >= 0.0 or rider.get_floor_normal().x * incoming <= SLOPE:
		return false
	# Floor recovery can outweigh the first subpixel step uphill. Keep the
	# edge inside the collision margin, but wait for actual uphill travel.
	var travel := rider.get_position_delta().x * incoming
	_at_zero = absf(travel) <= rider.safe_margin
	return travel < 0.0
