extends RefCounted

static func ensure_beacon(parent: Node, beacon_name: String, color: Color, ring_radius: float, marker_y: float, z_index: int = 20) -> void:
	if parent == null or parent.has_node(beacon_name):
		return
	var beacon := Node2D.new()
	beacon.name = beacon_name
	beacon.z_index = z_index
	parent.add_child(beacon)

	var ring := Line2D.new()
	ring.name = "Ring"
	ring.points = _make_ellipse_points(ring_radius, ring_radius * 0.32, 36)
	ring.width = 2.0
	ring.default_color = Color(color.r, color.g, color.b, 0.34)
	ring.joint_mode = Line2D.LINE_JOINT_ROUND
	ring.begin_cap_mode = Line2D.LINE_CAP_ROUND
	ring.end_cap_mode = Line2D.LINE_CAP_ROUND
	beacon.add_child(ring)

	var marker := Polygon2D.new()
	marker.name = "Marker"
	marker.position = Vector2(0.0, marker_y)
	marker.set_meta("base_y", marker_y)
	marker.polygon = PackedVector2Array([
		Vector2(0.0, -8.0),
		Vector2(8.0, 0.0),
		Vector2(0.0, 8.0),
		Vector2(-8.0, 0.0),
	])
	marker.color = color
	beacon.add_child(marker)

	var stem := Line2D.new()
	stem.name = "Stem"
	stem.points = PackedVector2Array([
		Vector2(0.0, marker_y + 11.0),
		Vector2(0.0, -8.0),
	])
	stem.width = 1.6
	stem.default_color = Color(color.r, color.g, color.b, 0.32)
	stem.begin_cap_mode = Line2D.LINE_CAP_ROUND
	stem.end_cap_mode = Line2D.LINE_CAP_ROUND
	beacon.add_child(stem)

static func animate_beacon(parent: Node, beacon_name: String, time: float) -> void:
	var beacon := parent.get_node_or_null(beacon_name) as Node2D if parent != null else null
	if beacon == null:
		return
	var pulse := 0.5 + 0.5 * sin(time * 3.2)
	var ring := beacon.get_node_or_null("Ring") as Line2D
	if ring != null:
		ring.scale = Vector2.ONE * (1.0 + pulse * 0.08)
		ring.modulate.a = 0.52 + pulse * 0.22
	var marker := beacon.get_node_or_null("Marker") as Polygon2D
	if marker != null:
		marker.position.y = float(marker.get_meta("base_y", marker.position.y)) + sin(time * 2.7) * 2.6
		marker.modulate.a = 0.76 + pulse * 0.24
	var stem := beacon.get_node_or_null("Stem") as Line2D
	if stem != null:
		stem.modulate.a = 0.32 + pulse * 0.22

static func expand_collision_shape(parent: Node, min_radius: float, min_rect_size: Vector2 = Vector2.ZERO) -> void:
	var collision := parent.get_node_or_null("CollisionShape2D") as CollisionShape2D if parent != null else null
	if collision == null or collision.shape == null:
		return
	if collision.shape is CircleShape2D:
		var circle := collision.shape as CircleShape2D
		circle.radius = maxf(circle.radius, min_radius)
	elif collision.shape is RectangleShape2D:
		var rect := collision.shape as RectangleShape2D
		rect.size = Vector2(
			maxf(rect.size.x, maxf(min_rect_size.x, min_radius * 2.0)),
			maxf(rect.size.y, maxf(min_rect_size.y, min_radius * 1.15))
		)

static func _make_ellipse_points(radius_x: float, radius_y: float, segments: int) -> PackedVector2Array:
	var points := PackedVector2Array()
	for index in range(segments + 1):
		var angle := TAU * float(index) / float(segments)
		points.append(Vector2(cos(angle) * radius_x, sin(angle) * radius_y))
	return points
