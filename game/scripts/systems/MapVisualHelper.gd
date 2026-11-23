extends RefCounted

const _HIGHLIGHT_SUFFIX := "EdgeHighlight"
const _PANEL_FEATHER := preload("res://scripts/effects/TerrainPanelFeather.gdshader")
const _BLIZZARD_STREAK_TEXTURE := preload("res://assets/generated/effects/blizzard_streak_effect.png")

static func ensure_canvas_backdrop(root: Node, sky_color: Color, fog_color: Color) -> void:
	if root == null or root.has_node("GeneratedBackdrop"):
		return
	var layer := CanvasLayer.new()
	layer.name = "GeneratedBackdrop"
	layer.layer = -20
	root.add_child(layer)

	var sky := ColorRect.new()
	sky.name = "Sky"
	sky.anchor_right = 1.0
	sky.anchor_bottom = 1.0
	sky.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sky.color = sky_color
	layer.add_child(sky)

	var lower_fog := TextureRect.new()
	lower_fog.name = "LowerFog"
	lower_fog.anchor_top = 0.58
	lower_fog.anchor_right = 1.0
	lower_fog.anchor_bottom = 1.0
	lower_fog.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fade := GradientTexture2D.new()
	fade.gradient = Gradient.new()
	fade.gradient.colors = PackedColorArray([Color(fog_color, 0.0), fog_color])
	fade.fill_from = Vector2(0.5, 0.0)
	fade.fill_to = Vector2(0.5, 1.0)
	lower_fog.texture = fade
	lower_fog.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	layer.add_child(lower_fog)

static func add_painterly_backdrop(parent: Node, image_path: String, sprite_name: String, map_width: float, center_y: float, target_height: float, tint: Color = Color(1, 1, 1, 0.42), z_index: int = -30) -> void:
	if parent == null or parent.has_node(sprite_name):
		return
	var texture := _load_png_texture(image_path)
	if texture == null:
		return
	var texture_size := texture.get_size()
	if texture_size.x <= 0.0 or texture_size.y <= 0.0:
		return
	var sprite := Sprite2D.new()
	sprite.name = sprite_name
	sprite.texture = texture
	sprite.centered = true
	sprite.position = Vector2(map_width * 0.5, center_y)
	sprite.scale = Vector2((map_width + 520.0) / texture_size.x, target_height / texture_size.y)
	sprite.modulate = tint
	sprite.z_index = z_index
	parent.add_child(sprite)

static func add_handpainted_panel(
		parent: Node,
		panel_name: String,
		image_path: String,
		position: Vector2,
		target_size: Vector2,
		tint: Color = Color(1, 1, 1, 0.55),
		z_index: int = -8,
		rotation: float = 0.0
) -> Sprite2D:
	if parent == null:
		return null
	var existing := parent.get_node_or_null(panel_name) as Sprite2D
	if existing != null:
		return existing
	var texture := _load_png_texture(image_path)
	if texture == null or texture.get_size().x <= 0.0 or texture.get_size().y <= 0.0:
		return null
	var sprite := Sprite2D.new()
	sprite.name = panel_name
	sprite.texture = texture
	sprite.position = position
	sprite.rotation = rotation
	var soft_edge := ShaderMaterial.new()
	soft_edge.shader = _PANEL_FEATHER
	sprite.material = soft_edge
	sprite.scale = target_size / texture.get_size()
	sprite.modulate = tint
	sprite.z_index = z_index
	parent.add_child(sprite)
	return sprite

static func add_region_foreground_set(
		parent: Node,
		set_name: String,
		image_path: String,
		placements: Array[Dictionary],
		particle_style: int,
		particle_rect: Rect2,
		particle_color: Color
) -> Node2D:
	if parent == null:
		return null
	var existing := parent.get_node_or_null(set_name) as Node2D
	if existing != null:
		return existing
	var texture := _load_png_texture(image_path)
	if texture == null:
		return null
	var root := Node2D.new()
	root.name = set_name
	parent.add_child(root)
	for index in range(placements.size()):
		var definition: Dictionary = placements[index]
		var sprite := Sprite2D.new()
		sprite.name = "Foreground%d" % index
		sprite.texture = texture
		sprite.position = definition.get("position", Vector2.ZERO)
		var scale_value: float = float(definition.get("scale", 1.0))
		sprite.scale = Vector2(scale_value, scale_value)
		sprite.modulate = definition.get("tint", Color.WHITE)
		sprite.flip_h = bool(definition.get("flip_h", false))
		sprite.z_index = int(definition.get("z_index", -2))
		root.add_child(sprite)
	_add_region_particles(root, particle_style, particle_rect, particle_color)
	return root

static func _add_region_particles(
		parent: Node,
		particle_style: int,
		particle_rect: Rect2,
		particle_color: Color
) -> void:
	var particles := CPUParticles2D.new()
	particles.name = "RegionParticles"
	particles.position = particle_rect.get_center()
	particles.amount = 30
	particles.lifetime = 4.0
	particles.randomness = 0.45
	particles.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	particles.emission_rect_extents = particle_rect.size * 0.5
	particles.local_coords = false
	particles.direction = Vector2(0.0, 1.0)
	particles.spread = 140.0
	particles.initial_velocity_min = 8.0
	particles.initial_velocity_max = 22.0
	particles.gravity = Vector2(8.0, 20.0)
	particles.scale_amount_min = 0.18
	particles.scale_amount_max = 0.48
	particles.z_index = -1
	match particle_style:
		1:
			particles.amount = 22
			particles.lifetime = 2.8
			particles.direction = Vector2(0.0, -1.0)
			particles.spread = 180.0
			particles.initial_velocity_min = 2.0
			particles.initial_velocity_max = 10.0
			particles.gravity = Vector2(0.0, -4.0)
			particles.scale_amount_min = 0.10
			particles.scale_amount_max = 0.30
		2:
			particles.amount = 84
			particles.lifetime = 2.2
			particles.direction = Vector2(-1.0, 0.12)
			particles.spread = 16.0
			particles.initial_velocity_min = 150.0
			particles.initial_velocity_max = 250.0
			particles.gravity = Vector2(-24.0, 8.0)
			particles.scale_amount_min = 0.10
			particles.scale_amount_max = 0.26
		3:
			particles.amount = 28
			particles.lifetime = 5.4
			particles.direction = Vector2(0.0, -1.0)
			particles.spread = 115.0
			particles.initial_velocity_min = 3.0
			particles.initial_velocity_max = 12.0
			particles.gravity = Vector2(0.0, -1.5)
			particles.scale_amount_min = 0.08
			particles.scale_amount_max = 0.24
		4:
			particles.amount = 34
			particles.lifetime = 4.6
			particles.direction = Vector2(0.25, -1.0)
			particles.spread = 90.0
			particles.initial_velocity_min = 6.0
			particles.initial_velocity_max = 18.0
			particles.gravity = Vector2(4.0, -3.0)
			particles.scale_amount_min = 0.12
			particles.scale_amount_max = 0.34
	var particle_texture := GradientTexture2D.new()
	var particle_gradient := Gradient.new()
	particle_gradient.offsets = PackedFloat32Array([0.0, 0.54, 1.0])
	particle_gradient.colors = PackedColorArray([
		Color(1.0, 1.0, 1.0, 0.0),
		Color(1.0, 1.0, 1.0, 1.0),
		Color(1.0, 1.0, 1.0, 0.0),
	])
	particle_texture.gradient = particle_gradient
	particle_texture.width = 12
	particle_texture.height = 12
	particle_texture.fill = GradientTexture2D.FILL_RADIAL
	particle_texture.fill_from = Vector2(0.5, 0.5)
	particle_texture.fill_to = Vector2(1.0, 0.5)
	particles.texture = _BLIZZARD_STREAK_TEXTURE if particle_style == 2 else particle_texture
	var color_ramp := Gradient.new()
	color_ramp.offsets = PackedFloat32Array([0.0, 0.72, 1.0])
	color_ramp.colors = PackedColorArray([
		Color(particle_color.r, particle_color.g, particle_color.b, 0.0),
		particle_color,
		Color(particle_color.r, particle_color.g, particle_color.b, 0.0),
	])
	particles.color_ramp = color_ramp
	parent.add_child(particles)

static func add_missing_collision_visuals(root: Node, palette: Dictionary = {}) -> void:
	if root == null:
		return
	for node in root.find_children("*", "StaticBody2D", true, false):
		var body := node as StaticBody2D
		if body == null or _has_polygon_visual(body):
			continue
		for child in body.get_children():
			var collision := child as CollisionShape2D
			if collision == null or collision.shape == null:
				continue
			var polygon := _shape_to_polygon(collision.shape)
			if polygon.is_empty():
				continue
			var visual := Polygon2D.new()
			visual.name = "%sVisual" % collision.name
			visual.position = collision.position
			visual.rotation = collision.rotation
			visual.scale = collision.scale
			visual.polygon = polygon
			visual.color = _pick_terrain_color(body.name, palette)
			visual.z_index = -1
			body.add_child(visual)

static func add_existing_polygon_highlights(root: Node) -> void:
	if root == null:
		return
	for node in root.find_children("*", "Polygon2D", true, false):
		var polygon := node as Polygon2D
		if polygon == null or polygon.polygon.size() < 2 or not _is_collision_terrain_polygon(polygon):
			continue
		var parent := polygon.get_parent()
		if parent == null or parent.has_node("%s%s" % [polygon.name, _HIGHLIGHT_SUFFIX]):
			continue
		_add_polygon_highlight(parent, polygon)

static func add_snow_texture_to_collision_terrain(root: Node, texture_path: String, texture_scale: Vector2 = Vector2(0.42, 0.42), color_lift: float = 0.045) -> void:
	if root == null:
		return
	var texture := _load_png_texture(texture_path)
	if texture == null:
		return
	for node in root.find_children("*", "Polygon2D", true, false):
		var polygon := node as Polygon2D
		if polygon == null or not _is_collision_terrain_polygon(polygon):
			continue
		var parent := polygon.get_parent()
		var profile := _get_terrain_snow_profile(String(parent.name), String(polygon.name), Color(0.86, 0.96, 1.0, 0.97), 0.35, 26.0)
		polygon.texture = texture
		polygon.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
		polygon.texture_scale = texture_scale * float(profile["texture_scale_mult"])
		polygon.texture_offset = -polygon.global_position * float(profile["texture_offset_strength"]) + Vector2(float(profile["texture_offset_x"]), float(profile["texture_offset_y"]))
		polygon.color = polygon.color.lightened(color_lift * float(profile["light_mult"]))

static func apply_snow_covered_collision_terrain(root: Node, texture_path: String, texture_scale: Vector2 = Vector2(0.42, 0.42), color_lift: float = 0.07, snow_tint: Color = Color(0.86, 0.96, 1.0, 0.97), snow_amount: float = 0.42, cap_thickness: float = 26.0) -> void:
	add_snow_texture_to_collision_terrain(root, texture_path, texture_scale, color_lift)
	apply_terrain_snow_profiles(root, snow_tint, snow_amount, 0.98, cap_thickness)
	add_collision_surface_snow(
		root,
		Color(0.96, 0.995, 1.0, 0.98),
		Color(0.72, 0.91, 1.0, 0.78),
		cap_thickness
	)

static func soften_collision_terrain_colors(root: Node, target_color: Color, amount: float = 0.28, max_alpha: float = 0.96) -> void:
	if root == null:
		return
	for node in root.find_children("*", "Polygon2D", true, false):
		var polygon := node as Polygon2D
		if polygon == null or not _is_collision_terrain_polygon(polygon):
			continue
		polygon.color = polygon.color.lerp(target_color, amount)
		polygon.color.a = minf(polygon.color.a, max_alpha)

static func apply_terrain_snow_profiles(root: Node, target_color: Color, amount: float = 0.42, max_alpha: float = 0.98, cap_thickness: float = 26.0) -> void:
	if root == null:
		return
	for node in root.find_children("*", "Polygon2D", true, false):
		var polygon := node as Polygon2D
		if polygon == null or not _is_collision_terrain_polygon(polygon):
			continue
		var parent := polygon.get_parent()
		if parent == null:
			continue
		var profile := _get_terrain_snow_profile(String(parent.name), String(polygon.name), target_color, amount, cap_thickness)
		var base_tint: Color = profile["base_tint"]
		var base_amount: float = float(profile["base_amount"])
		var terrain_alpha: float = minf(float(profile["max_alpha"]), max_alpha)
		polygon.color = polygon.color.lerp(base_tint, base_amount)
		polygon.color.a = minf(polygon.color.a, terrain_alpha)

static func add_collision_surface_snow(root: Node, cap_color: Color = Color(0.96, 0.995, 1.0, 0.98), lip_color: Color = Color(0.72, 0.91, 1.0, 0.78), thickness: float = 26.0) -> void:
	if root == null:
		return
	for node in root.find_children("*", "Polygon2D", true, false):
		var polygon := node as Polygon2D
		if polygon == null or not _is_collision_terrain_polygon(polygon):
			continue
		var parent := polygon.get_parent()
		if parent == null or not _should_add_surface_snow(parent.name):
			continue
		var edges := _find_surface_edges(polygon.polygon)
		if edges.is_empty():
			continue
		var base_name := "%sSurfaceSnow" % polygon.name
		if parent.has_node(base_name):
			continue
		var snow_layer := Node2D.new()
		snow_layer.name = base_name
		parent.add_child(snow_layer)
		var profile := _get_terrain_snow_profile(String(parent.name), String(polygon.name), cap_color, 0.42, thickness)
		var edge_thickness: float = float(profile["cap_thickness"])
		var terrain_cap_color: Color = profile["cap_color"]
		var terrain_lip_color: Color = profile["lip_color"]
		for index in range(edges.size()):
			var edge: Array = edges[index]
			var cap := Polygon2D.new()
			cap.name = "Cap%d" % index
			cap.position = polygon.position
			cap.rotation = polygon.rotation
			cap.scale = polygon.scale
			cap.polygon = _make_surface_snow_polygon(edge[0], edge[1], edge_thickness)
			cap.color = terrain_cap_color
			cap.z_index = polygon.z_index + 2
			snow_layer.add_child(cap)

			var lip := Line2D.new()
			lip.name = "Lip%d" % index
			lip.position = polygon.position
			lip.rotation = polygon.rotation
			lip.scale = polygon.scale
			lip.points = _make_surface_lip_points(edge[0], edge[1])
			lip.width = float(profile["lip_width"])
			lip.default_color = terrain_lip_color
			lip.z_index = polygon.z_index + 3
			lip.joint_mode = Line2D.LINE_JOINT_ROUND
			lip.begin_cap_mode = Line2D.LINE_CAP_ROUND
			lip.end_cap_mode = Line2D.LINE_CAP_ROUND
			snow_layer.add_child(lip)
			_add_surface_snow_marks(snow_layer, polygon, edge[0], edge[1], index, profile)

static func add_route_line(parent: Node, line_name: String, points: PackedVector2Array, color: Color, width: float = 3.0) -> void:
	if parent == null or points.size() < 2 or parent.has_node(line_name):
		return
	var route := Node2D.new()
	route.name = line_name
	route.z_index = 1
	parent.add_child(route)
	var dash_length := clampf(18.0 + width * 4.0, 24.0, 34.0)
	var spacing := clampf(70.0 + width * 7.0, 82.0, 98.0)
	var dash_color := Color(color.r, color.g, color.b, color.a * 0.72)
	var dash_index := 0
	for segment_index in range(points.size() - 1):
		var start := points[segment_index]
		var end := points[segment_index + 1]
		var segment := end - start
		var segment_length := segment.length()
		if segment_length < 2.0:
			continue
		var direction := segment / segment_length
		var first_distance := minf(spacing * 0.32, segment_length * 0.5)
		var distance := first_distance
		while distance < segment_length:
			var half_dash := minf(dash_length * 0.5, segment_length * 0.22)
			var dash := Line2D.new()
			dash.name = "Dash%d" % dash_index
			dash.points = PackedVector2Array([
				start + direction * maxf(distance - half_dash, 0.0),
				start + direction * minf(distance + half_dash, segment_length),
			])
			dash.width = maxf(width * 0.72, 1.25)
			dash.default_color = dash_color
			dash.begin_cap_mode = Line2D.LINE_CAP_ROUND
			dash.end_cap_mode = Line2D.LINE_CAP_ROUND
			route.add_child(dash)
			dash_index += 1
			distance += spacing

static func add_waypoint_diamond(parent: Node, marker_name: String, position: Vector2, color: Color, radius: float = 9.0) -> void:
	if parent == null or parent.has_node(marker_name):
		return
	var marker := Polygon2D.new()
	marker.name = marker_name
	marker.position = position
	marker.polygon = PackedVector2Array([
		Vector2(0.0, -radius),
		Vector2(radius, 0.0),
		Vector2(0.0, radius),
		Vector2(-radius, 0.0),
	])
	marker.color = color
	marker.z_index = 1
	parent.add_child(marker)

static func add_world_label(
		parent: Node,
		label_name: String,
		position: Vector2,
		label_text: String,
		color: Color,
		width: float = 220.0,
		font_size: int = 15,
		z_index: int = 5
) -> Label:
	if parent == null:
		return null
	var existing := parent.get_node_or_null(label_name) as Label
	if existing != null:
		return existing
	var label := Label.new()
	label.name = label_name
	label.position = position - Vector2(width * 0.5, 24.0)
	label.size = Vector2(width, 48.0)
	label.text = label_text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color(0.035, 0.075, 0.12, 0.94))
	label.add_theme_constant_override("outline_size", 4)
	label.z_index = z_index
	parent.add_child(label)
	return label

static func add_mountain_layer(parent: Node, layer_name: String, map_width: float, base_y: float, ridge_points: PackedVector2Array, color: Color, z_index: int = -10, highlight_color: Color = Color(0.86, 0.96, 1.0, 0.34)) -> void:
	if parent == null or ridge_points.size() < 2 or parent.has_node(layer_name):
		return
	var polygon_points := PackedVector2Array()
	polygon_points.append(Vector2(-420.0, base_y))
	for point in ridge_points:
		polygon_points.append(point)
	polygon_points.append(Vector2(map_width + 420.0, base_y))
	polygon_points.append(Vector2(map_width + 420.0, base_y + 520.0))
	polygon_points.append(Vector2(-420.0, base_y + 520.0))

	var mountain := Polygon2D.new()
	mountain.name = layer_name
	mountain.polygon = polygon_points
	mountain.color = Color(color.r, color.g, color.b, color.a * 0.62)
	mountain.z_index = z_index
	parent.add_child(mountain)

	var ridge := Line2D.new()
	ridge.name = "%sRidgeLight" % layer_name
	ridge.points = ridge_points
	ridge.width = 2.2
	ridge.default_color = Color(highlight_color.r, highlight_color.g, highlight_color.b, highlight_color.a * 0.38)
	ridge.z_index = z_index + 1
	ridge.joint_mode = Line2D.LINE_JOINT_ROUND
	ridge.begin_cap_mode = Line2D.LINE_CAP_ROUND
	ridge.end_cap_mode = Line2D.LINE_CAP_ROUND
	parent.add_child(ridge)

static func add_peak_snow_cap(parent: Node, cap_name: String, peak: Vector2, half_width: float, depth: float, color: Color, z_index: int = -8) -> void:
	if parent == null or parent.has_node(cap_name):
		return
	var cap := Polygon2D.new()
	cap.name = cap_name
	cap.position = peak
	cap.polygon = PackedVector2Array([
		Vector2(0.0, 0.0),
		Vector2(-half_width, depth),
		Vector2(-half_width * 0.24, depth * 0.72),
		Vector2(half_width * 0.18, depth * 0.92),
		Vector2(half_width, depth),
	])
	cap.color = color
	cap.z_index = z_index
	parent.add_child(cap)

static func add_snow_drift(parent: Node, drift_name: String, position: Vector2, width: float, height: float, color: Color, z_index: int = -2) -> void:
	if parent == null or parent.has_node(drift_name):
		return
	var half_width := width * 0.5
	var points := PackedVector2Array()
	points.append(Vector2(-half_width, height * 0.45))
	for index in range(9):
		var t := float(index) / 8.0
		var x := lerpf(-half_width, half_width, t)
		var crest := -sin(t * PI) * height * 0.54
		var ripple := sin(t * PI * 4.0) * height * 0.07
		points.append(Vector2(x, crest + ripple))
	points.append(Vector2(half_width, height * 0.45))
	points.append(Vector2(-half_width, height * 0.45))

	var drift := Polygon2D.new()
	drift.name = drift_name
	drift.position = position
	drift.polygon = points
	drift.color = color
	drift.z_index = z_index
	parent.add_child(drift)

	var lip := Line2D.new()
	lip.name = "%sLip" % drift_name
	var lip_points := PackedVector2Array()
	for index in range(1, 10):
		lip_points.append(points[index])
	lip.position = position
	lip.points = lip_points
	lip.width = 1.7
	lip.default_color = Color(0.94, 0.99, 1.0, 0.52)
	lip.z_index = z_index + 1
	lip.joint_mode = Line2D.LINE_JOINT_ROUND
	parent.add_child(lip)

static func add_ice_spire(parent: Node, spire_name: String, position: Vector2, width: float, height: float, color: Color, z_index: int = -4) -> void:
	if parent == null or parent.has_node(spire_name):
		return
	var half_width := width * 0.5
	var spire := Polygon2D.new()
	spire.name = spire_name
	spire.position = position
	spire.polygon = PackedVector2Array([
		Vector2(-half_width, 0.0),
		Vector2(-half_width * 0.45, -height * 0.72),
		Vector2(0.0, -height),
		Vector2(half_width * 0.52, -height * 0.66),
		Vector2(half_width, 0.0),
	])
	spire.color = color
	spire.z_index = z_index
	parent.add_child(spire)

	var shine := Line2D.new()
	shine.name = "%sShine" % spire_name
	shine.position = position
	shine.points = PackedVector2Array([
		Vector2(-half_width * 0.12, -height * 0.88),
		Vector2(half_width * 0.12, -height * 0.18),
	])
	shine.width = 1.6
	shine.default_color = Color(0.88, 0.98, 1.0, 0.48)
	shine.z_index = z_index + 1
	parent.add_child(shine)

static func add_crystal_cluster(parent: Node, cluster_name: String, position: Vector2, scale_factor: float = 1.0, color: Color = Color(0.58, 0.86, 1.0, 0.42), z_index: int = -3) -> void:
	if parent == null or parent.has_node(cluster_name):
		return
	var cluster := Node2D.new()
	cluster.name = cluster_name
	cluster.position = position
	cluster.z_index = z_index
	parent.add_child(cluster)
	for index in range(5):
		var x_offset := float(index - 2) * 16.0 * scale_factor
		var height := (54.0 + float((index * 19) % 34)) * scale_factor
		var width := (16.0 + float((index * 7) % 12)) * scale_factor
		add_ice_spire(
			cluster,
			"Shard%d" % index,
			Vector2(x_offset, 0.0),
			width,
			height,
			color,
			z_index
		)

static func add_wind_streaks(parent: Node, layer_name: String, map_width: float, top_y: float, bottom_y: float, count: int, slant: Vector2, color: Color, z_index: int = -1) -> void:
	if parent == null or parent.has_node(layer_name):
		return
	var layer := Node2D.new()
	layer.name = layer_name
	layer.z_index = z_index
	parent.add_child(layer)
	var height: float = bottom_y - top_y
	var denominator: float = maxf(float(count - 1), 1.0)
	for index in range(count):
		var t: float = float(index) / denominator
		var wave: float = sin(t * TAU * 3.0) * 0.08
		var x: float = lerpf(-180.0, map_width + 180.0, fmod(t + wave + 1.0, 1.0))
		var y: float = top_y + fmod(float(index * 97), maxf(height, 1.0))
		var line := Line2D.new()
		line.name = "Streak%d" % index
		line.points = PackedVector2Array([Vector2(x, y), Vector2(x, y) + slant])
		line.width = 1.2 + float(index % 3) * 0.45
		line.default_color = color
		line.z_index = z_index
		line.begin_cap_mode = Line2D.LINE_CAP_ROUND
		line.end_cap_mode = Line2D.LINE_CAP_ROUND
		layer.add_child(line)

static func add_route_arch(parent: Node, arch_name: String, position: Vector2, width: float, height: float, color: Color, z_index: int = -2) -> void:
	if parent == null or parent.has_node(arch_name):
		return
	var arch := Node2D.new()
	arch.name = arch_name
	arch.position = position
	arch.z_index = z_index
	parent.add_child(arch)

	var left := Polygon2D.new()
	left.name = "LeftPillar"
	left.polygon = PackedVector2Array([
		Vector2(-width * 0.48, 0.0),
		Vector2(-width * 0.34, 0.0),
		Vector2(-width * 0.30, -height * 0.82),
		Vector2(-width * 0.44, -height * 0.76),
	])
	left.color = color
	arch.add_child(left)

	var right := Polygon2D.new()
	right.name = "RightPillar"
	right.polygon = PackedVector2Array([
		Vector2(width * 0.34, 0.0),
		Vector2(width * 0.48, 0.0),
		Vector2(width * 0.44, -height * 0.76),
		Vector2(width * 0.30, -height * 0.82),
	])
	right.color = color
	arch.add_child(right)

	var ridge := Line2D.new()
	ridge.name = "BrokenArch"
	ridge.width = 4.0
	ridge.default_color = Color(color.r + 0.18, color.g + 0.18, color.b + 0.18, min(color.a + 0.1, 1.0))
	ridge.points = PackedVector2Array([
		Vector2(-width * 0.42, -height * 0.76),
		Vector2(-width * 0.16, -height * 0.94),
		Vector2(width * 0.10, -height * 0.90),
		Vector2(width * 0.38, -height * 0.72),
	])
	ridge.joint_mode = Line2D.LINE_JOINT_ROUND
	arch.add_child(ridge)

static func add_small_cairn(parent: Node, cairn_name: String, position: Vector2, color: Color = Color(0.55, 0.65, 0.76, 0.92), z_index: int = 1) -> void:
	if parent == null or parent.has_node(cairn_name):
		return
	var cairn := Node2D.new()
	cairn.name = cairn_name
	cairn.position = position
	cairn.z_index = z_index
	parent.add_child(cairn)
	for index in range(4):
		var rock := Polygon2D.new()
		rock.name = "Rock%d" % index
		var half_w := 18.0 - float(index) * 3.0
		var h := 10.0 + float(index) * 2.0
		rock.position = Vector2(float(index % 2) * 4.0 - 2.0, -float(index) * 10.0)
		rock.polygon = PackedVector2Array([
			Vector2(-half_w, 0.0),
			Vector2(-half_w * 0.7, -h),
			Vector2(half_w * 0.6, -h * 0.85),
			Vector2(half_w, 0.0),
		])
		rock.color = color.darkened(float(index) * 0.05)
		cairn.add_child(rock)

static func _shape_to_polygon(shape: Shape2D) -> PackedVector2Array:
	if shape is RectangleShape2D:
		var half_size: Vector2 = (shape as RectangleShape2D).size * 0.5
		return PackedVector2Array([
			Vector2(-half_size.x, -half_size.y),
			Vector2(half_size.x, -half_size.y),
			Vector2(half_size.x, half_size.y),
			Vector2(-half_size.x, half_size.y),
		])
	if shape is ConvexPolygonShape2D:
		return (shape as ConvexPolygonShape2D).points
	return PackedVector2Array()

static func _has_polygon_visual(body: StaticBody2D) -> bool:
	for child in body.get_children():
		if child is Polygon2D and (child as Polygon2D).visible:
			return true
	return false

static func _is_collision_terrain_polygon(polygon: Polygon2D) -> bool:
	if polygon == null:
		return false
	var polygon_name := String(polygon.name)
	if polygon_name.ends_with(_HIGHLIGHT_SUFFIX) or polygon_name.contains("Route") or polygon_name.contains("Marker"):
		return false
	var parent := polygon.get_parent()
	if parent is StaticBody2D:
		return true
	return false

static func _should_add_surface_snow(parent_name: String) -> bool:
	var name := String(parent_name)
	for blocked in ["Wall", "Gate", "Trigger", "Ceiling", "Trap"]:
		if name.contains(blocked):
			return false
	return true

static func _find_surface_edges(points: PackedVector2Array) -> Array:
	var edges: Array = []
	if points.size() < 3:
		return edges
	var signed_area := _polygon_signed_area(points)
	if is_zero_approx(signed_area):
		return edges
	var min_y := points[0].y
	var max_y := points[0].y
	for point in points:
		min_y = minf(min_y, point.y)
		max_y = maxf(max_y, point.y)
	for index in range(points.size()):
		var p1 := points[index]
		var p2 := points[(index + 1) % points.size()]
		var edge_vector := p2 - p1
		var edge_length := edge_vector.length()
		if absf(edge_vector.x) < 18.0 or edge_length < 20.0:
			continue
		var outward_y := -edge_vector.x if signed_area > 0.0 else edge_vector.x
		var upward_ratio := -outward_y / edge_length
		if upward_ratio < 0.48:
			continue
		var avg_y := (p1.y + p2.y) * 0.5
		var vertical_span := maxf(max_y - min_y, 1.0)
		if avg_y <= min_y + vertical_span * 0.78:
			edges.append([p1, p2])
	return edges

static func _polygon_signed_area(points: PackedVector2Array) -> float:
	var twice_area := 0.0
	for index in range(points.size()):
		var current := points[index]
		var next := points[(index + 1) % points.size()]
		twice_area += current.x * next.y - next.x * current.y
	return twice_area * 0.5

static func _make_surface_snow_polygon(p1: Vector2, p2: Vector2, thickness: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	var direction := (p2 - p1).normalized()
	var start := p1 - direction
	var end := p2 + direction
	var segments := 6
	for index in range(segments + 1):
		var t := float(index) / float(segments)
		var base := start.lerp(end, t)
		var ripple := -4.0 + sin(t * TAU * 1.5) * 1.8
		points.append(base + Vector2(0.0, ripple))
	for index in range(segments, -1, -1):
		var t := float(index) / float(segments)
		var base := start.lerp(end, t)
		var sag := thickness * (0.19 + 0.52 * sin(t * PI)) + sin(t * TAU * 1.5) * 1.7
		points.append(base + Vector2(0.0, sag))
	return points

static func _make_surface_lip_points(p1: Vector2, p2: Vector2) -> PackedVector2Array:
	var points := PackedVector2Array()
	var direction := (p2 - p1).normalized()
	var start := p1 - direction * 6.0
	var end := p2 + direction * 6.0
	var segments := 7
	for index in range(segments + 1):
		var t := float(index) / float(segments)
		var base := start.lerp(end, t)
		points.append(base + Vector2(0.0, -4.0 + sin(t * TAU * 1.5) * 1.2))
	return points

static func _add_surface_snow_marks(snow_layer: Node, polygon: Polygon2D, p1: Vector2, p2: Vector2, edge_index: int, profile: Dictionary) -> void:
	var edge_length := p1.distance_to(p2)
	if edge_length < 42.0:
		return
	var direction := (p2 - p1).normalized()
	if direction.length_squared() <= 0.0:
		return
	var terrain_type := String(profile["terrain_type"])
	var detail_color: Color = profile["detail_color"]
	var count := clampi(int(edge_length / 180.0), 1, 4)
	if terrain_type == "wind":
		count = clampi(count + 1, 2, 5)
	elif terrain_type == "ice" or terrain_type == "cave":
		count = clampi(count + 1, 2, 4)

	for detail_index in range(count):
		var t := (float(detail_index) + 0.56) / (float(count) + 0.38)
		var jitter := sin((float(edge_index) * 9.7 + float(detail_index) * 5.3) * 0.73)
		var mark_length := clampf(edge_length * (0.085 + absf(jitter) * 0.035), 24.0, 92.0)
		if terrain_type == "wind":
			mark_length *= 1.45
		elif terrain_type == "cave":
			mark_length *= 0.72
		var center := p1.lerp(p2, t) + Vector2(0.0, -8.0 + jitter * 2.8)
		var line := Line2D.new()
		line.name = "SnowMark%d_%d" % [edge_index, detail_index]
		line.position = polygon.position
		line.rotation = polygon.rotation
		line.scale = polygon.scale
		line.points = PackedVector2Array([
			center - direction * mark_length * 0.5,
			center + direction * mark_length * 0.5 + Vector2(0.0, sin(t * TAU) * 2.2),
		])
		line.width = 1.0 + float((edge_index + detail_index) % 3) * 0.35
		line.default_color = detail_color
		line.z_index = polygon.z_index + 4
		line.begin_cap_mode = Line2D.LINE_CAP_ROUND
		line.end_cap_mode = Line2D.LINE_CAP_ROUND
		snow_layer.add_child(line)

	if terrain_type == "ice" or terrain_type == "cave":
		_add_ice_crack_marks(snow_layer, polygon, p1, p2, edge_index, profile)
	elif terrain_type == "packed" or terrain_type == "powder":
		_add_powder_mound_mark(snow_layer, polygon, p1, p2, edge_index, profile)

static func _add_ice_crack_marks(snow_layer: Node, polygon: Polygon2D, p1: Vector2, p2: Vector2, edge_index: int, profile: Dictionary) -> void:
	var edge_length := p1.distance_to(p2)
	var direction := (p2 - p1).normalized()
	var crack_color: Color = profile["crack_color"]
	var crack_count := clampi(int(edge_length / 260.0), 1, 3)
	for crack_index in range(crack_count):
		var t := (float(crack_index) + 0.42) / (float(crack_count) + 0.22)
		var flip := -1.0 if (edge_index + crack_index) % 2 == 0 else 1.0
		var base := p1.lerp(p2, t) + Vector2(0.0, 4.0)
		var depth := 9.0 + float((edge_index * 13 + crack_index * 7) % 12)
		var crack := Line2D.new()
		crack.name = "IceCrack%d_%d" % [edge_index, crack_index]
		crack.position = polygon.position
		crack.rotation = polygon.rotation
		crack.scale = polygon.scale
		crack.points = PackedVector2Array([
			base,
			base + direction * 16.0 + Vector2(flip * 7.0, depth),
			base + direction * 34.0 + Vector2(flip * -5.0, depth * 0.55),
		])
		crack.width = 1.15
		crack.default_color = crack_color
		crack.z_index = polygon.z_index + 4
		crack.joint_mode = Line2D.LINE_JOINT_ROUND
		crack.begin_cap_mode = Line2D.LINE_CAP_ROUND
		crack.end_cap_mode = Line2D.LINE_CAP_ROUND
		snow_layer.add_child(crack)

static func _add_powder_mound_mark(snow_layer: Node, polygon: Polygon2D, p1: Vector2, p2: Vector2, edge_index: int, profile: Dictionary) -> void:
	var edge_length := p1.distance_to(p2)
	if edge_length < 110.0:
		return
	var direction := (p2 - p1).normalized()
	var center_t := 0.32 + float(edge_index % 3) * 0.18
	var center := p1.lerp(p2, clampf(center_t, 0.25, 0.72)) + Vector2(0.0, 3.0)
	var mound_width := clampf(edge_length * 0.18, 38.0, 94.0)
	var mound_height := 8.0 + float(edge_index % 4) * 2.0
	var cap_color: Color = profile["cap_color"]
	var mound := Polygon2D.new()
	mound.name = "PowderMound%d" % edge_index
	mound.position = polygon.position
	mound.rotation = polygon.rotation
	mound.scale = polygon.scale
	mound.polygon = PackedVector2Array([
		center - direction * mound_width * 0.50 + Vector2(0.0, mound_height),
		center - direction * mound_width * 0.24 + Vector2(0.0, -mound_height * 0.24),
		center + direction * mound_width * 0.18 + Vector2(0.0, -mound_height * 0.42),
		center + direction * mound_width * 0.50 + Vector2(0.0, mound_height),
	])
	mound.color = Color(cap_color.r, cap_color.g, cap_color.b, minf(cap_color.a * 0.56, 0.48))
	mound.z_index = polygon.z_index + 3
	snow_layer.add_child(mound)

static func _get_terrain_snow_profile(body_name: String, polygon_name: String, target_color: Color, amount: float, thickness: float) -> Dictionary:
	var key := "%s/%s" % [body_name, polygon_name]
	var lower_name := key.to_lower()
	var terrain_type := "packed"
	if _contains_any(lower_name, ["wall", "ceiling", "gate"]):
		terrain_type = "rock"
	elif _contains_any(lower_name, ["cave", "deep", "trench", "secret"]):
		terrain_type = "cave"
	elif _contains_any(lower_name, ["ice", "glacier", "pillar", "storm"]):
		terrain_type = "ice"
	elif _contains_any(lower_name, ["slope", "ridge", "high", "summit", "peak", "mountain", "descent"]):
		terrain_type = "wind"
	elif _contains_any(lower_name, ["ground", "floor", "base", "plat", "step", "ledge", "shelf", "valley", "corridor", "bridge", "landing"]):
		terrain_type = "packed"

	var variation := _stable_variation(key)
	var cool_shift := (variation - 0.5) * 0.10
	var base_tint := target_color.lerp(Color(0.90, 0.985, 1.0, target_color.a), 0.22)
	var base_amount := clampf(amount * 0.90, 0.16, 0.58)
	var max_alpha := 0.98
	var cap_color := Color(0.94, 0.995, 1.0, 0.86)
	var lip_color := Color(0.64, 0.84, 1.0, 0.54)
	var detail_color := Color(0.56, 0.76, 0.94, 0.34)
	var crack_color := Color(0.24, 0.56, 0.86, 0.34)
	var cap_thickness := thickness
	var lip_width := 2.0
	var texture_scale_mult := 1.0
	var texture_offset_strength := 0.16
	var light_mult := 1.0

	if terrain_type == "rock":
		base_tint = Color(0.24 + cool_shift, 0.34 + cool_shift, 0.50, 0.96)
		base_amount = clampf(amount * 0.22, 0.06, 0.18)
		max_alpha = 0.96
		cap_color = Color(0.70, 0.86, 1.0, 0.28)
		lip_color = Color(0.35, 0.58, 0.82, 0.34)
		detail_color = Color(0.34, 0.56, 0.78, 0.26)
		crack_color = Color(0.16, 0.34, 0.56, 0.36)
		cap_thickness = thickness * 0.34
		lip_width = 1.4
		texture_scale_mult = 0.82
		light_mult = 0.30
	elif terrain_type == "cave":
		base_tint = Color(0.22 + cool_shift, 0.48 + cool_shift, 0.72, 0.96)
		base_amount = clampf(amount * 0.42, 0.10, 0.28)
		max_alpha = 0.96
		cap_color = Color(0.56, 0.80, 1.0, 0.36)
		lip_color = Color(0.22, 0.52, 0.82, 0.42)
		detail_color = Color(0.30, 0.66, 0.98, 0.34)
		crack_color = Color(0.10, 0.38, 0.68, 0.42)
		cap_thickness = thickness * 0.46
		lip_width = 1.5
		texture_scale_mult = 0.74
		texture_offset_strength = 0.11
		light_mult = 0.44
	elif terrain_type == "ice":
		base_tint = Color(0.45 + cool_shift, 0.78, 1.0, 0.94)
		base_amount = clampf(amount * 0.58, 0.12, 0.36)
		max_alpha = 0.95
		cap_color = Color(0.72, 0.94, 1.0, 0.50)
		lip_color = Color(0.34, 0.72, 1.0, 0.54)
		detail_color = Color(0.42, 0.84, 1.0, 0.38)
		crack_color = Color(0.16, 0.48, 0.86, 0.42)
		cap_thickness = thickness * 0.55
		lip_width = 1.7
		texture_scale_mult = 0.66
		texture_offset_strength = 0.13
		light_mult = 0.62
	elif terrain_type == "wind":
		base_tint = Color(0.68 + cool_shift, 0.82 + cool_shift, 0.97, 0.96).lerp(target_color, 0.24)
		base_amount = clampf(amount * 0.70, 0.18, 0.44)
		cap_color = Color(0.84, 0.94, 1.0, 0.68)
		lip_color = Color(0.48, 0.70, 0.92, 0.50)
		detail_color = Color(0.46, 0.64, 0.84, 0.38)
		crack_color = Color(0.20, 0.44, 0.72, 0.28)
		cap_thickness = thickness * 0.72
		lip_width = 1.8
		texture_scale_mult = 0.80
		texture_offset_strength = 0.18
		light_mult = 0.78

	cap_color = _shift_snow_color(cap_color, variation)
	lip_color = _shift_snow_color(lip_color, variation * 0.7)
	detail_color = _shift_snow_color(detail_color, variation * 0.5)
	return {
		"terrain_type": terrain_type,
		"base_tint": base_tint,
		"base_amount": base_amount,
		"max_alpha": max_alpha,
		"cap_color": cap_color,
		"lip_color": lip_color,
		"detail_color": detail_color,
		"crack_color": crack_color,
		"cap_thickness": maxf(cap_thickness, 6.0),
		"lip_width": lip_width,
		"texture_scale_mult": texture_scale_mult,
		"texture_offset_strength": texture_offset_strength,
		"texture_offset_x": (variation - 0.5) * 34.0,
		"texture_offset_y": (0.5 - variation) * 26.0,
		"light_mult": light_mult,
	}

static func _contains_any(text: String, tokens: Array[String]) -> bool:
	for token in tokens:
		if text.contains(token):
			return true
	return false

static func _stable_variation(text: String) -> float:
	var hash_value := 17
	for index in range(text.length()):
		hash_value = int((hash_value * 31 + text.unicode_at(index)) % 1009)
	return float(hash_value) / 1008.0

static func _shift_snow_color(color: Color, amount: float) -> Color:
	var blue_push := (amount - 0.5) * 0.07
	return Color(
		clampf(color.r + blue_push * 0.35, 0.0, 1.0),
		clampf(color.g + blue_push * 0.55, 0.0, 1.0),
		clampf(color.b + blue_push, 0.0, 1.0),
		color.a
	)

static func _add_polygon_highlight(parent: Node, polygon: Polygon2D) -> void:
	if parent == null or polygon == null or polygon.polygon.size() < 2 or not _is_collision_terrain_polygon(polygon):
		return
	var highlight_name := "%s%s" % [polygon.name, _HIGHLIGHT_SUFFIX]
	if parent.has_node(highlight_name):
		return
	var surface_edges := _find_surface_edges(polygon.polygon)
	if surface_edges.is_empty():
		return
	var highlight_root := Node2D.new()
	highlight_root.name = highlight_name
	parent.add_child(highlight_root)
	for index in range(surface_edges.size()):
		var edge: Array = surface_edges[index]
		var line := Line2D.new()
		line.name = "Surface%d" % index
		line.position = polygon.position
		line.rotation = polygon.rotation
		line.scale = polygon.scale
		line.points = PackedVector2Array([edge[0], edge[1]])
		line.width = 1.35
		line.default_color = Color(0.88, 0.97, 1.0, 0.42)
		line.z_index = polygon.z_index + 1
		line.begin_cap_mode = Line2D.LINE_CAP_ROUND
		line.end_cap_mode = Line2D.LINE_CAP_ROUND
		highlight_root.add_child(line)

static func _load_png_texture(path: String) -> Texture2D:
	return load(path) as Texture2D

static func _pick_terrain_color(body_name: String, palette: Dictionary) -> Color:
	for key in palette.keys():
		if body_name.contains(String(key)):
			return palette[key]
	if body_name.contains("Ice") or body_name.contains("Storm"):
		return Color(0.62, 0.86, 1.0, 0.92)
	if body_name.contains("Slope"):
		return Color(0.48, 0.64, 0.84, 1.0)
	if body_name.contains("High") or body_name.contains("Mid") or body_name.contains("Plat"):
		return Color(0.54, 0.70, 0.92, 1.0)
	if body_name.contains("Wall"):
		return Color(0.24, 0.32, 0.46, 0.95)
	return Color(0.43, 0.58, 0.80, 1.0)
