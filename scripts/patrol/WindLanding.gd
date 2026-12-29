extends Polygon2D

# A small facet of the existing snow painting, clipped to a solid landing.
# It belongs to one assisted flight, not to the rider's next jump.
const Veil := preload("res://scripts/effects/CaveVeil.gd")
const HALF := 36.0
var rider: CharacterBody2D
var _veil: Veil
var _ray := PhysicsRayQueryParameters2D.create(Vector2.ZERO, Vector2.DOWN, 1)


func _ready() -> void:
	hide()
	process_physics_priority = rider.process_physics_priority + 2
	_ray.exclude = [rider.get_rid()]
	_ray.hit_from_inside = true
	var scene := get_tree().current_scene
	if scene:
		for child in scene.get_children():
			if child is Veil:
				_veil = child
				break
	texture = preload("res://assets/generated/terrain/snow_beds.webp")
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	polygon = PackedVector2Array([Vector2(-HALF, 3), Vector2(-15, 1), Vector2(12, 1),
			Vector2(HALF, 3), Vector2(17, 10), Vector2(-8, 13), Vector2(-24, 9)])
	var coords := PackedVector2Array()
	var tint := PackedColorArray()
	for point in polygon:
		coords.append(Vector2(156, 3) + point * Vector2(3.5, 5.0))
		tint.append(Color(1.35, 1.24, 1.04, 0.95 if point.y == 1 else 0.0))
	uv = coords
	vertex_colors = tint


func _physics_process(dt: float) -> void:
	hide()
	var reach := EquipmentManager.reading_range()
	if reach <= 0 or not is_instance_valid(rider) or rider.is_on_floor() or rider._is_dead \
			or rider.is_traversing_depth() or rider._hurt_control_timer > 0:
		set_physics_process(false)
		queue_free()
		return
	var hit := _touchdown(dt, reach)
	if hit.is_empty() or hit.normal.y > -0.72 or not hit.collider is StaticBody2D:
		return
	var surface: StaticBody2D = hit.collider
	var owner_id := surface.shape_find_owner(hit.shape)
	if surface is AnimatableBody2D or not surface.is_visible_in_tree() \
			or not surface.shape_owner_get_owner(owner_id) is CollisionPolygon2D:
		return
	var point: Vector2 = hit.position
	var margin := reach - rider.global_position.distance_to(point)
	if margin < 16:
		return
	# Let the facet enter the lens progressively, never beyond its rim.
	var half := minf(HALF, margin - 3)
	var tangent := Vector2(-hit.normal.y, hit.normal.x)
	for offset: float in [-half, 0.0, half]:
		var at := point + tangent * offset
		# Fail closed at a broken edge or the junction of two different floors.
		var contact := _cast(at + Vector2.UP * 4, at + Vector2.DOWN * 4)
		if contact.is_empty() or contact.rid != hit.rid or contact.position.distance_to(at) > 1.0:
			return
		if not _in_sight(at):
			return
	global_position = point
	global_rotation = tangent.angle()
	scale.x = half / HALF
	self_modulate.a = smoothstep(12, 47, margin)
	show()


# Trace only the descending part within lens range. Short chords follow
# the same gravity-first integration as the player, including a new backflip.
func _touchdown(dt: float, reach: float) -> Dictionary:
	var v := rider.velocity
	var g: float = rider.gravity
	var foot := rider.global_position + Vector2.DOWN * 24
	var t := maxf(0.0, -v.y / g)
	var horizon := minf(1.25, reach / maxf(absf(v.x), 1))
	var at := foot + v * t + Vector2.DOWN * (0.5 * g * t * (t + dt))
	while t < horizon:
		t = minf(t + 0.08, horizon)
		var next := foot + v * t + Vector2.DOWN * (0.5 * g * t * (t + dt))
		var hit := _cast(at, next)
		if not hit.is_empty():
			return hit
		at = next
	return {}


func _in_sight(at: Vector2) -> bool:
	var canvas := get_canvas_transform()
	var screen := canvas * at
	var inset := 13 * canvas.y.length()
	if not get_viewport_rect().grow(-inset).has_point(screen):
		return false
	if is_instance_valid(_veil) and _veil.visible:
		# Use only the rider's clear aperture, not distant lamps or the feather.
		var center = _veil.shade.get_shader_parameter("center_uv")
		var span = _veil.shade.get_shader_parameter("half_size")
		if not center is Vector2 or not span is Vector2:
			return false
		var delta: Vector2 = (screen - center * get_viewport_rect().size).abs()
		if delta.x + inset + 10 > span.x or delta.y + inset + 10 > span.y:
			return false
	return _cast(rider.global_position, at + Vector2.UP * 3).is_empty()


func _cast(a: Vector2, b: Vector2) -> Dictionary:
	_ray.from = a
	_ray.to = b
	return get_world_2d().direct_space_state.intersect_ray(_ray)
