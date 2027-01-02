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
var _fixed := 0


# Keep geometry, never a reference to a hill after it unloads.
func set_shelves(runs: Array, frame: Transform2D) -> void:
	_shelves.clear()
	_fixed = 0
	for rail: PackedVector2Array in runs:
		add_shelf(rail, frame)


# Unlike a scrolling patrol, a mountain has several permanent galleries
# at once. A later one must not discard the earlier one-way landings.
func add_shelf(rail: PackedVector2Array, frame: Transform2D) -> void:
	_shelves.insert(_fixed, frame * rail)
	_fixed += 1


# A new span replaces only the moving part of the support list. The
# ski still needs every fixed landing, including the original high road.
func set_spans(runs: Array, frame: Transform2D) -> void:
	_shelves.resize(_fixed)
	for rail: PackedVector2Array in runs:
		_shelves.append(frame * rail)


# The vertical seam between two faces of a one-way deck can catch the
# front ski mid-jump. Retry just this step from below, against every
# collider except that deck. A real wall or lintel must still stop us.
func pass_under_shelf(body: CharacterBody2D, start: Vector2, launch: Vector2) -> void:
	if launch.y >= 0.0 or not _only_one_way_contacts(body):
		return
	var contact := body.get_slide_collision(0)
	var roof := contact.get_collider() as StaticBody2D
	if not roof:
		return
	for owner in roof.get_shape_owners():
		if not roof.is_shape_owner_one_way_collision_enabled(owner):
			return
	var toe := start + Vector2.DOWN * 24
	# Use the contact x for the leading edge. At full speed the centre
	# can start a whole tick farther from the lip than the ski radius.
	var hit := contact.get_position()
	# A moving deck has no fixed line in the snow survey. A rising tip
	# can catch its lower corner for a tick, rearming the jump or ending
	# a lift. Only retry from below an actual level one-way rim. A car
	# overtaking the rider from below still counts as a landing.
	if roof is AnimatableBody2D:
		var edge := contact.get_collider_shape() as CollisionPolygon2D
		if not edge or edge.polygon.size() != 4 or launch.y >= contact.get_collider_velocity().y:
			return
		var a := edge.to_global(edge.polygon[0])
		var b := edge.to_global(edge.polygon[1])
		if is_equal_approx(a.y, b.y) and toe.y > a.y - 1 and toe.y < a.y + 48 \
				and absf(hit.y - a.y) <= 18:
			_retry_ascent(body, start, launch, roof)
		return
	for rail in _shelves:
		# Ice panels extend three pixels past their surveyed joints.
		if hit.x < rail[0].x - 5 or hit.x > rail[-1].x + 5:
			continue
		# At the top of a jump the skier can still be rising while the
		# uphill grade rises faster. If the boots already cleared this
		# slope and are moving into its top face, keep that real landing.
		if body.is_on_floor() and launch.dot(body.get_floor_normal()) < 0.0 \
				and toe.x >= rail[0].x and toe.x <= rail[-1].x \
				and toe.y <= Patch.Land.foot(rail, toe.x).y + 0.05:
			return
		var surface := Patch.Land.foot(rail, hit.x).y
		var depth := toe.y - surface
		if depth < -1.0 or depth > 48.0 or absf(hit.y - surface) > 18.0:
			continue
		_retry_ascent(body, start, launch, roof)
		return


func _retry_ascent(body: CharacterBody2D, start: Vector2, launch: Vector2, roof: StaticBody2D) -> void:
	body.add_collision_exception_with(roof)
	body.global_position = start
	body.velocity = launch
	body.move_and_slide()
	body.remove_collision_exception_with(roof)


# A fast landing can cross the skin of a one-way slope in a single
# step. Widening that skin also catches jumps that never cleared the
# underside. Only retry a downward crossing of the same fixed shelf.
func land_on_shelf(body: CharacterBody2D, approach: float) -> void:
	if _shelves.is_empty():
		return
	var end := body.global_position
	var toe := end + Vector2.DOWN * 24
	var last := toe - body.get_position_delta()
	if last.y >= toe.y:
		return
	for rail in _shelves:
		if minf(last.x, toe.x) < rail[0].x or maxf(last.x, toe.x) > rail[-1].x:
			continue
		var surface_y := Patch.Land.foot(rail, toe.x).y
		if toe.y < surface_y or last.y > Patch.Land.foot(rail, last.x).y:
			continue
		# Let the physics server confirm support. Never manufacture a
		# landing if the collider is gone or disabled.
		var reach := body.floor_snap_length
		body.floor_snap_length = 6.0
		body.global_position = Vector2(end.x, surface_y - 28)
		body.apply_floor_snap()
		body.floor_snap_length = reach
		if body.is_on_floor():
			body.velocity.y = 0.0
			# A seam hit side-on can consume all forward speed. Only
			# ignore that wall if the contact was a one-way snow face.
			if body.is_on_wall() and _only_one_way_contacts(body):
				body.velocity.x = approach
		else:
			body.global_position = end
		return


func _only_one_way_contacts(body: CharacterBody2D) -> bool:
	for i in body.get_slide_collision_count():
		var face := body.get_slide_collision(i).get_collider_shape()
		if not (face is CollisionPolygon2D or face is CollisionShape2D) or not face.one_way_collision:
			return false
	return body.get_slide_collision_count() > 0


# A long floor snap at a shallow one-way join can latch onto the side
# of the next face, several pixels below its top. Follow the measured
# descent here. Keep normal snap on ground, moving decks and real lips.
func glide_snap(body: CharacterBody2D, dx: float) -> float:
	var reach := body.floor_snap_length
	var toe := body.global_position + Vector2.DOWN * 24
	for rail in _shelves:
		var x := toe.x + dx
		if minf(toe.x, x) < rail[0].x or maxf(toe.x, x) > rail[-1].x:
			continue
		var before := Patch.Land.foot(rail, toe.x).y
		if absf(before - toe.y) < 3.0:
			var descent := maxf(0.0, Patch.Land.foot(rail, x).y - before)
			return minf(reach, descent + 2.0)
	return reach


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
