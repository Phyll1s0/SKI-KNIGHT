extends StaticBody2D

# Each pane owns one pressure clock. Bounds are surveyed at ski height,
# not at the ends of the rider's collision capsule or an Area2D sensor.
signal load_started(world_point: Vector2)
signal crossed(direction: int)
signal collapsed(world_point: Vector2)

const IceSkin := preload("res://scripts/patrol/ThinIceSkin.gd")
const WHITEN := 0.28
const SPLIT := 0.50
const BREAK := 0.75
const REFREEZE := 2.4
const SEAM := 46.0
enum Phase { CLEAR, WHITE, CRACKED, OPEN }

var phase := Phase.CLEAR
var pressure := 0.0
var span: float
var collision := CollisionShape2D.new()
var _rider: CharacterBody2D
var _place: String
var _skin := IceSkin.new()
var _last := Vector2.INF
var _supported := false
var _loaded := false
var _direction := 0
var _recover := 0.0
var _sole: Vector2


# Supply the two ends of a level opening in the parent's local profile.
# The floor underneath and both permanent banks belong to the caller.
static func place(parent: Node2D, rider: CharacterBody2D, left: Vector2, right: Vector2,
		room_title: String) -> StaticBody2D:
	assert(right.x > left.x and is_equal_approx(left.y, right.y))
	var pane := new()
	pane.name = "ThinIce"
	pane.position = left
	pane.span = right.x - left.x
	pane._rider = rider
	pane._place = room_title
	pane._sole = rider.get_node("CollisionShape2D").shape.get_rect().end
	pane.process_physics_priority = rider.process_physics_priority + 1
	var block := RectangleShape2D.new()
	block.size = Vector2(pane.span, 14)
	pane.collision.shape = block
	pane.collision.position = block.size * 0.5
	pane.collision.one_way_collision = true
	pane.add_child(pane.collision)
	pane._skin.span = pane.span
	pane._skin.z_index = -2
	pane.add_child(pane._skin)
	parent.add_child(pane, true)
	return pane


func _physics_process(dt: float) -> void:
	if not is_instance_valid(_rider):
		return
	var foot := to_local(_rider.global_position) + Vector2.DOWN * _sole.y
	if phase == Phase.OPEN:
		_refreeze(dt, foot)
		return
	var active: bool = not _rider._is_dead and not _rider.is_traversing_depth() and not _rider.aboard_balloon
	var grounded := active and _rider.is_on_floor() and absf(foot.y) < 2.0
	var on_pane := grounded and foot.x > 0 and foot.x < span and _bearing(foot.x)
	var stride := absf(_rider.velocity.x) * dt + 2.0
	var continuous := grounded and _supported and absf(foot.x - _last.x) <= stride
	if on_pane:
		if not _loaded:
			_direction = 0
			if continuous:
				if _last.x <= 0: _direction = 1
				if _last.x >= span: _direction = -1
			if _direction:
				_cross_seam()
			load_started.emit(to_global(Vector2(foot.x, 0)))
			_note("")
		elif not continuous:
			_direction = 0
		_press(dt, foot.x)
	else:
		if _loaded and continuous and _direction * _rider.velocity.x > 0.0 and (
				(_direction == 1 and foot.x >= span) or (_direction == -1 and foot.x <= 0)):
			crossed.emit(_direction)
			_note("cross")
		if pressure > 0.0:
			pressure = move_toward(pressure, 0.0, dt * 1.45)
			_update_phase()
	if absf(foot.x - span * 0.5) < span * 0.5 + 390 or _skin.glint > 0:
		_skin.read_tracks(_rider, foot)
	_loaded = on_pane and phase != Phase.OPEN
	_supported = grounded
	_last = foot


func _note(event: String) -> void:
	if StoryLogManager.has_method("record_terrain"):
		StoryLogManager.call("record_terrain", "thin_ice", _place, event)


func _bearing(x: float) -> bool:
	for i in _rider.get_slide_collision_count():
		if _rider.get_slide_collision(i).get_collider() == self:
			return true
	# Floor snapping can hold stationary skis without a slide collision.
	var center := to_global(Vector2(x, 0))
	var probe := PhysicsRayQueryParameters2D.create(center + Vector2.UP * 2, center + Vector2.DOWN * 2,
			collision_layer, [_rider.get_rid()])
	return get_world_2d().direct_space_state.intersect_ray(probe).get("collider") == self


func _cross_seam() -> void:
	if _rider._brake_held or _rider._hurt_control_timer > 0 or _rider._stagger_timer > 0:
		return
	var speed := absf(_rider.velocity.x)
	if speed > 145:
		var wax := EquipmentManager.refit_rank(EquipmentManager.Slot.SNOWBOARD)
		var loss := SEAM * (1.0 - wax * 0.15)
		_rider.velocity.x = signf(_rider.velocity.x) * maxf(145, speed - loss)


func _press(dt: float, x: float) -> void:
	var previous := pressure
	pressure = minf(pressure + dt, BREAK)
	# Thirty 60 Hz steps sum to just under 0.5 in binary.
	if is_equal_approx(pressure, SPLIT):
		pressure = SPLIT
	if previous < WHITEN:
		_skin.origin = x
	if previous < SPLIT and pressure >= SPLIT:
		SoundManager.play_ice_crack()
	if pressure >= BREAK:
		phase = Phase.OPEN
		_recover = REFREEZE
		collision.disabled = true
		SoundManager.play_ice_strike()
		_skin.shatter(x)
		collapsed.emit(to_global(Vector2(x, 0)))
	else:
		_update_phase()


func _update_phase() -> void:
	phase = Phase.CRACKED if pressure >= SPLIT else (Phase.WHITE if pressure >= WHITEN else Phase.CLEAR)
	_skin.stress(inverse_lerp(WHITEN, SPLIT, pressure), inverse_lerp(SPLIT, BREAK, pressure))


func _refreeze(dt: float, foot: Vector2) -> void:
	_recover = maxf(0, _recover - dt)
	if _recover < 0.75:
		_skin.freeze(1.0 - _recover / 0.75)
	if _recover > 0:
		return
	# A jump from the lower lane may still be crossing the freezing plane.
	if foot.x > -_sole.x and foot.x < span + _sole.x and foot.y > 0 and foot.y < 2 * _sole.y + 15:
		return
	pressure = 0
	_direction = 0
	_supported = false
	collision.disabled = false
	_update_phase()
