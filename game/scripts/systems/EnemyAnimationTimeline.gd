extends RefCounted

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
