extends Node2D

const Art := preload("res://scripts/patrol/FrozenFerryArt.gd")
const GLASS := preload("res://assets/generated/terrain/glacier_cracked_surface.png")
const GOGGLES := EquipmentManager.Slot.GOGGLES

var span: float
var origin := 0.0
var glint := 0.0
var _frost := 0.0
var _rift := 0.0
var _freeze := -1.0
var _eye := Vector2.INF


func stress(white: float, split: float) -> void:
	_freeze = -1.0
	var frost := 0.32 + 0.68 * smoothstep(0.0, 1.0, white) if white >= 0 else 0.0
	var rift := 0.48 + 0.52 * smoothstep(0.0, 1.0, split) if split >= 0 else 0.0
	if not is_equal_approx(frost, _frost) or not is_equal_approx(rift, _rift):
		_frost = frost
		_rift = rift
		queue_redraw()


func shatter(x: float) -> void:
	freeze(0)
	Art.splinters(get_parent(), Vector2(x, 3), span * 0.54)


func freeze(progress: float) -> void:
	if not is_equal_approx(_freeze, progress):
		_freeze = progress
		queue_redraw()


# Glasses lift only the contrast on the sled grooves, never the warning.
func read_tracks(rider: CharacterBody2D, foot: Vector2) -> void:
	var range_px := 0.0
	var aim := Vector2(clampf(foot.x, 0, span), -6)
	var distance := aim.distance_to(foot)
	if foot.y < 12 and distance <= 360 and not rider.is_traversing_depth() and (
			EquipmentManager.has_equipment(GOGGLES) and
			get_viewport_rect().has_point(get_global_transform_with_canvas() * aim)):
		var reach := 160.0 + 100.0 * EquipmentManager.refit_rank(GOGGLES)
		if distance < reach:
			var view := PhysicsRayQueryParameters2D.create(rider.global_position, to_global(aim), 1,
					[rider.get_rid()])
			if get_world_2d().direct_space_state.intersect_ray(view).is_empty():
				range_px = reach
	if glint != range_px or (glint > 0 and foot.distance_squared_to(_eye) > 36):
		glint = range_px
		_eye = foot
		queue_redraw()


func _draw() -> void:
	if _freeze >= 0.0:
		# Submerged, detached shards leave a visible hole until solid.
		if _freeze == 0.0:
			return
		var width := span * 0.23 * _freeze
		for i in 2:
			var x := 0.0 if i == 0 else span - width
			var size := Vector2(width, width * 0.36)
			var at := Vector2(x, 17.0 - 14.0 * _freeze)
			draw_texture_rect_region(Art.SHEET, Rect2(at, size), Art.FLOE, Color("#9bbebcc9"))
		return
	var edge := PackedVector2Array()
	var uv := PackedVector2Array()
	var tint := PackedColorArray()
	for i in 25:
		var t := i / 24.0
		edge.append(Vector2(t * span, -1.0 - sin(i * 1.48) * 0.65))
		uv.append(Vector2(t, 0.37))
		tint.append(_tone(t, 0.0))
	for i in range(24, -1, -1):
		var t := i / 24.0
		var depth := 22 + 9 * sin(t * PI) + 3 * sin(i * 2.8) + 4 * cos(i * 0.93)
		edge.append(Vector2(t * span, depth))
		uv.append(Vector2(t, 0.53))
		tint.append(_tone(t, 1.0))
	draw_polygon(edge, tint, uv, GLASS)
	_air_pockets()
	_ruts()
	if _frost > 0.0:
		_cracks()


func _tone(t: float, depth: float) -> Color:
	var d := absf(t * span - origin) / span
	var strength := _frost * (1.0 - smoothstep(0.02, 0.14 + 0.76 * _frost, d))
	var clear := Color("#a1dbce") if depth == 0.0 else Color("#527974cc")
	return clear.lerp(Color(1.72, 1.87, 1.68, 1.0), strength * (1.0 - depth * 0.55))


func _air_pockets() -> void:
	for t: float in [0.16, 0.52, 0.81]:
		var at := Vector2(t * span, 14 + sin(t * span) * 3)
		draw_set_transform(at, 0.04, Vector2(1.7, 0.46))
		draw_circle(Vector2.ZERO, 10, Color("#173a426d"), true, -1, true)
		draw_arc(Vector2.ZERO, 10, 0.2, 2.9, 14, Color("#b0e7dbcc"), 1.7, true)
		draw_set_transform(at)
		for i in 4:
			var p := Vector2(11 - 6 * i, 4 * sin(t + i * 4.6))
			draw_arc(p, 1 + i * 0.56, -3.0, 1.4, 11, Color("#e2ffefc8"), 1, true)
		draw_set_transform(Vector2.ZERO)


func _ruts() -> void:
	for offset: float in [2.5, 8]:
		var groove := PackedVector2Array()
		var light := PackedColorArray()
		var shade := PackedColorArray()
		for i in 25:
			var t := i / 24.0
			var point := Vector2(span * t, offset + 1.3 * sin(t * TAU))
			var weight := 0.15 + 0.20 * sin(t * TAU * 1.25 + 1)
			if glint > 0:
				weight += 0.58 * (1.0 - smoothstep(0.6 * glint, glint, _eye.distance_to(point)))
			groove.append(point)
			light.append(Color("#faf0ce", maxf(0, weight)))
			shade.append(Color("#21474d", maxf(0, weight)))
		draw_polyline_colors(groove, shade, 1.6, true)
		draw_polyline_colors(Transform2D(0, Vector2.DOWN * 1.2) * groove, light, 1.2, true)


# Branches start at the pressure point and spread towards the nearest
# free edges. Keeping them in the skin means they work without particles.
func _cracks() -> void:
	for branch in 8:
		var sign_x := 1.0 if branch % 2 else -1.0
		var distance := span - origin if sign_x > 0 else origin
		var radius := minf(distance, span * (0.06 + 0.3 * _frost + 0.64 * _rift))
		var end := Vector2(radius * sign_x * (1.0 - 0.27 * floorf(branch * 0.5)), 3 + branch * 2.3)
		var crack := PackedVector2Array()
		for j in 8:
			var t := j / 7.0
			var stray := sin(t * PI) * sin(36.0 * j + branch * 27.2)
			var p := Vector2(origin, 2) + end * t + Vector2(4.0, 3.6) * stray
			p.x = clampf(p.x, 0, span)
			crack.append(p)
		if _rift > 0:
			draw_polyline(crack, Color("#123337", 0.92 * _rift), 1.2 + _rift * 2.3, true)
		var seam := Transform2D(0, Vector2.UP * _rift * 1.7) * crack
		draw_polyline(seam, Color("#f0fff7", _frost), 1.5, true)
