extends RefCounted

# Each actor keeps its own smoothed pitch. The physics body and attack areas
# stay upright; only the painted pose follows the snow under its centre.
var _pitch := 0.0
var _action := 0.0
var _contact := Vector2.ZERO
var stride := 0.0

# A short compression and a softer return. The animation samples the offset
# before planting the foot; the physics body and the attack clock never move.
class Recoil:
	var _time := 1.0
	var _force := 0.0

	func kick(away: float, strength: float) -> void:
		_time = 0.0
		_force = signf(away) * strength

	func step(dt: float) -> float:
		if _time >= 0.22:
			return 0.0
		_time += dt
		var push := 1.0 - smoothstep(0.035, 0.119, _time)
		var spring := smoothstep(0.07, 0.135, _time) * (1.0 - smoothstep(0.135, 0.22, _time))
		return _force * (push - 0.28 * spring)

var recoil := Recoil.new()

# The older combat atlases use a different pixel density and layout from
# the eight-cell pose sheets. Keep the contact point when a hit interrupts either.
var _key_page: Texture2D
var _key_grid: Vector2i
var _key_pose: int
var _step_ratio: float
var _step_row: float

func step_pose(sprite: Sprite2D, sheet: Texture2D, soles: Array, ratio: float, key: int) -> void:
	planted_pose(sprite, sheet, soles, ratio, key, roundi(stride * 8.0) % 8)

func planted_pose(sprite: Sprite2D, sheet: Texture2D, soles: Array, ratio: float, key: int, cell: int) -> void:
	if _key_page == null:
		_key_page = sprite.texture
		_key_grid = Vector2i(sprite.hframes, sprite.vframes)
		_step_ratio = ratio
		sprite.frame = 0
		sprite.texture = sheet
		sprite.hframes = 4
		sprite.vframes = 2
		sprite.scale *= ratio
	_key_pose = key
	sprite.frame = cell
	var foot: Vector2 = soles[sprite.frame]
	sprite.offset.x = (foot.x - sprite.get_rect().size.x * 0.5) * (1 if sprite.flip_h else -1)
	_step_row = foot.y

func end_step(sprite: Sprite2D, key_row: float) -> void:
	if _key_page == null: return
	var contact := sprite.transform * (Vector2.DOWN * (sprite.get_rect().position.y + _step_row))
	sprite.frame = 0
	sprite.texture = _key_page
	sprite.hframes = _key_grid.x
	sprite.vframes = _key_grid.y
	sprite.scale /= _step_ratio
	sprite.offset.x = 0.0
	sprite.frame = _key_pose
	sprite.position = contact - sprite.transform.basis_xform(Vector2.DOWN * (sprite.get_rect().position.y + key_row))
	_key_page = null

# Integrate travel along the snow, not time in a particular AI state. A
# change of pace preserves the planted foot; a wall cannot drive a walk loop.
func walk(body: CharacterBody2D, walking: bool, cycle_length: float, dt: float) -> void:
	if not walking:
		stride = 0.0
		return
	if not body.is_on_floor():
		return
	var travel := absf(body.get_position_delta().dot(body.get_floor_normal().orthogonal()))
	if travel < 0.05:
		stride = move_toward(stride, roundf(stride), dt * 4.0)
	else:
		stride = fposmod(stride + travel / cycle_length, 1.0)

func sample_ground(body: PhysicsBody2D, col: CollisionShape2D) -> void:
	var rect := col.shape.get_rect()
	var foot := col.to_global(Vector2.DOWN * rect.end.y)
	var reach := rect.size.x * absf(col.global_scale.x) * 0.55 + 3.0
	_contact = Vector2.ZERO
	if body is CharacterBody2D and not body.is_on_floor():
		return
	var query := PhysicsRayQueryParameters2D.create(foot + Vector2.UP * 3.0,
			foot + Vector2.DOWN * reach, 1, [body.get_rid()])
	var hit := body.get_world_2d().direct_space_state.intersect_ray(query)
	if hit.is_empty() or hit.normal.y > -0.65: return
	_contact.x = body.to_local(hit.position).y - body.to_local(foot).y
	_contact.y = Vector2.UP.angle_to(hit.normal)

func plant_on_snow(sprite: Sprite2D, col: CollisionShape2D, row: float, base: Vector2,
		lean: float, load: float, dt: float, stance: float) -> void:
	if _key_page != null:
		row = _step_row
		base *= _step_ratio
	_pitch = lerp_angle(_pitch, _contact.y, 1.0 - exp(-28.0 * dt))
	# Let the ankles take more of the grade than the torso.
	var blend := 1.0 - exp(-18.0 * dt)
	var kick := recoil.step(dt)
	load += 0.34 * absf(kick)
	_action = lerp_angle(_action, lean + kick, blend)
	sprite.rotation = _action + _pitch * 0.91
	sprite.skew = -_pitch * (0.91 - stance)
	sprite.scale = sprite.scale.lerp(base * Vector2(1.0 + load * 0.35, 1.0 - load), blend)
	var foot := col.transform * (Vector2.DOWN * col.shape.get_rect().end.y)
	var painted := Vector2.DOWN * (sprite.get_rect().position.y + row)
	sprite.position = foot + Vector2.DOWN * _contact.x - sprite.transform.basis_xform(painted)

# Pose sheets have transparent gutters. Register the painted soles, not the canvas edge.
static func align_soles(sprite: Sprite2D, collider: CollisionShape2D, sole_row: float) -> void:
	var foot := collider.transform * Vector2(0.0, collider.shape.get_rect().end.y)
	sprite.position.y = foot.y - (sprite.get_rect().position.y + sole_row) * sprite.scale.y

# Rotate about the painted contact point, rather than the centre of a padded frame.
static func plant_pose(sprite: Sprite2D, collider: CollisionShape2D, row: float, base: Vector2, lean: float, load: float, dt: float) -> void:
	var blend := 1.0-exp(-18.0*dt)
	sprite.rotation = lerp_angle(sprite.rotation, lean, blend)
	sprite.scale = sprite.scale.lerp(base*Vector2(1.0+load*0.35,1.0-load), blend)
	var painted_foot := Vector2.DOWN*(sprite.get_rect().position.y+row)*sprite.scale.y
	sprite.position = collider.transform*(Vector2.DOWN*collider.shape.get_rect().end.y) - painted_foot.rotated(sprite.rotation)

static func frame_at(frames: Array, elapsed: float, duration: float, loop: bool = false) -> int:
	if frames.is_empty():
		return 0
	if frames.size() == 1:
		return int(frames[0])
	var safe_duration := maxf(duration, 0.001)
	var progress := elapsed / safe_duration
	if loop:
		progress = fposmod(progress, 1.0)
	else:
		progress = clampf(progress, 0.0, 0.9999)
	var index := mini(int(floor(progress * frames.size())), frames.size() - 1)
	return int(frames[index])

static func apply(sprite: Sprite2D, frames: Array, elapsed: float, duration: float, loop: bool = false) -> void:
	if sprite == null or frames.is_empty():
		return
	sprite.frame = frame_at(frames, elapsed, duration, loop)

static func progress(elapsed: float, duration: float) -> float:
	return clampf(elapsed / maxf(duration, 0.001), 0.0, 1.0)
