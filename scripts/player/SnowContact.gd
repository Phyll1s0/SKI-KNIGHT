extends RefCounted

# Local to the skier. A moving strip or two levels at the same x must not
# share a timer, and unloading a hillside must not leave a reference to it.
const Patch := preload("res://scripts/patrol/SnowPatch.gd")
const STRIDE := 182.0
const JOINT_CLEARANCE := 24.0
var surface := -1
var wet := 0.0
var _skim := 0.0
var shoulder := 0.0
var _last := 0
var _strike := 0
var _joint := 0
var _side := 0.0
var _last_foot := Vector2.INF
var _span := Vector2.ZERO
var _shelves: Array[PackedVector2Array] = []


# Keep geometry, never a reference to a hill after it unloads.
func set_shelves(runs: Array, frame: Transform2D) -> void:
	_shelves.clear()
	for rail: PackedVector2Array in runs:
		_shelves.append(frame * rail)


# Only retry a grounded glide with both samples on one continuous
# shelf. Clearing a real lip, a gap, or jumping must end contact.
func rejoin_shelf(body: CharacterBody2D) -> void:
	if _shelves.is_empty():
		return
	var toe := body.global_position + Vector2.DOWN * 24
	var last := toe - body.get_position_delta()
	for rail in _shelves:
		if minf(last.x, toe.x) < rail[0].x or maxf(last.x, toe.x) > rail[-1].x:
			continue
		var before := Patch.Land.foot(rail, last.x).y
		var after := Patch.Land.foot(rail, toe.x).y
		# The centre of the board can clear four pixels on a fast descent
		# while its uphill edge still grazes the snow. Allow one step of
		# this particular grade, without increasing the reach on level ice.
		var tolerance := clampf(absf(after - before) + 1.0, 4.0, 6.0)
		if absf(after - toe.y) > tolerance or absf(before - last.y) > tolerance:
			continue
		var reach := body.floor_snap_length
		var skin := body.safe_margin
		# Let Godot resolve the actual one-way floor. A broad margin
		# alone can push through the shallower slopes, so use it only
		# if the first subpixel check still found no support.
		body.floor_snap_length = minf(reach, tolerance)
		body.safe_margin = 0.18
		body.apply_floor_snap()
		if not body.is_on_floor():
			body.safe_margin = 1.0
			body.apply_floor_snap()
		body.safe_margin = skin
		body.floor_snap_length = reach
		return


func reset() -> void:
	surface = -1
	wet = 0.0
	_skim = 0.0
	shoulder = 0.0
	_last = 0
	_strike = 0
	_joint = 0
	_span = Vector2.ZERO
	_last_foot = Vector2.INF


# A jump onto powder carries the existing glide. Walking onto it, touching
# a second surface or stopping the skis must not store a boost for later.
func land(patch: Patch, descent: float) -> void:
	if patch and patch.kind == Patch.POWDER and descent >= 60 and GameManager.has_story_flag(EquipmentManager.PINE_WAX):
		_skim = 0.5


func ride(body: CharacterBody2D, patch: Patch, dt: float, direction: float, incoming: float) -> void:
	shoulder = move_toward(shoulder, 0.0, dt * 4.5)
	wet = move_toward(wet, 0.0, dt)
	var id := patch.get_instance_id() if patch else 0
	var x := body.global_position.x - patch.global_position.x if patch else 0.0
	var gap := body.global_position.distance_to(_last_foot)
	# Don't charge again for a one-frame bounce or a short hop over the
	# same stone. Coming back from outside the bank is another crossing.
	if gap > 72.0 or body.global_position.x < _span.x or body.global_position.x > _span.y:
		_strike = 0
		_joint = 0
	if patch and id != _last:
		var reach := patch.half_width + 24.0
		_span = Vector2(patch.global_position.x - reach, patch.global_position.x + reach)
	# Clear the seam, not the whole strip, before a return crossing counts.
	# Landing or spawning at its centre isn't a crossing.
	if _joint == id and absf(x) > JOINT_CLEARANCE:
		_joint = 0
	var crossed := id == _last and _side != 0.0 and _side * x <= 0 and gap < 72.0
	_last = id
	_last_foot = body.global_position
	_side = x
	surface = patch.kind if patch else -1
	if body._hurt_control_timer > 0 or body._stagger_timer > 0 or body._carving_dash_timer > 0:
		_skim = 0.0
		return
	if _skim > 0.0:
		if surface == Patch.POWDER and not body._brake_held and incoming * direction > 145:
			_skim = move_toward(_skim, 0.0, dt)
			return
		_skim = 0.0
	if surface == Patch.SLUSH:
		wet = EquipmentManager.thaw_seconds()
	if patch and not body._brake_held:
		patch.carry_speed(dt, direction, incoming)
	var speed := absf(body.velocity.x)
	var before := absf(incoming)
	# A counterpress can cancel the tow, not the ground already crossed.
	# Never carry a loss through a stop or into a fresh step.
	if incoming * body.velocity.x <= 0:
		return
	if surface == Patch.SLUSH:
		# On a flat trough a full crossing at 480 sheds 180 before waxing.
		# A jump only pays for the submerged part, and a slow stride can exit.
		var loss := 180.0 * before * dt / (patch.half_width * 2.0)
		var skim := 1.0 - 0.24 * smoothstep(500.0, 790.0, before)
		var cap := before - loss * skim * EquipmentManager.runner_drag()
		body.velocity.x = signf(incoming) * minf(speed, maxf(STRIDE, cap))
	elif surface == Patch.SCREE and _strike != id and before > STRIDE:
		_strike = id
		var shock := EquipmentManager.knockback_received_multiplier()
		var loss := minf(184.0, before * 0.42) * shock
		body.velocity.x = signf(incoming) * minf(speed, maxf(STRIDE, before - loss))
		shoulder = shock
	elif surface == Patch.TRACK and patch.joint and _joint != id and crossed:
		_joint = id
		var loss := 116.0 * EquipmentManager.runner_drag()
		body.velocity.x = signf(incoming) * minf(speed, maxf(STRIDE, speed - loss))
	elif wet > 0 and surface < 0 and body.is_on_floor() and speed > before and direction * incoming > 0:
		body.velocity.x = signf(incoming) * lerpf(before, speed, 0.52)
