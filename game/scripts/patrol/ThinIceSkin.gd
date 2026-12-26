extends Node2D

const Art := preload("res://scripts/patrol/FrozenFerryArt.gd")
const GLASS := preload("res://assets/generated/terrain/glacier_cracked_surface.png")
const SURFACE := Color("#a1dbce")
const DEPTH := Color("#527974cc")

var span: float
var origin := 0.0
var glint := 0.0
var _frost := 0.0
var _rift := 0.0
var _freeze := -1.0
var _eye := Vector2.INF
@onready var _pockets := pockets(global_position, span)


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
	var reach := EquipmentManager.reading_range()
	if foot.y < 12 and distance < reach and not rider.is_traversing_depth() and (
			get_viewport_rect().has_point(get_global_transform_with_canvas() * aim)):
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
		edge.append(Vector2(t * span, underside(t, span)))
		uv.append(Vector2(t, 0.53))
		tint.append(_tone(t, 1.0))
	draw_polygon(edge, tint, uv, GLASS)
	draw_pockets(self, Vector2.ZERO, _pockets)
	_ruts()
	if _frost > 0.0:
		_cracks()


func _tone(t: float, depth: float) -> Color:
	var d := absf(t * span - origin) / span
	var strength := _frost * (1.0 - smoothstep(0.02, 0.14 + 0.76 * _frost, d))
	var clear := SURFACE if depth == 0.0 else DEPTH
	return clear.lerp(Color(1.72, 1.87, 1.68, 1.0), strength * (1.0 - depth * 0.55))


static func underside(t: float, width: float) -> float:
	# Vary the scallops with the whole span, never the individual joints.
	var i := t * 24.0 + width * 0.08
	return maxf(22, 22 + 9 * sin(t * PI) + 3 * sin(i * 2.8) + 4 * cos(i * 0.93))


static func pockets(anchor: Vector2, width: float) -> Array[Dictionary]:
	# Anchor each cluster to the pane, so a crack redraw never scatters it.
	var result: Array[Dictionary] = []
	var seed := posmod(roundi(anchor.x + anchor.y * 0.47), 83)
	var count := maxi(1, roundi(width / 68.0))
	var slot := width / count
	for group in count:
		var phase := seed * 0.1 + group * 2.32
		var x := slot * (group + 0.5 + 0.15 * sin(phase))
		var center := Vector2(x, 13.0 + 2.4 * cos(phase * 1.61))
		var rx := minf(slot * 0.31, 14.0 + 5.4 * cos(phase))
		var ry := 3.6 + 1.15 * sin(phase * 1.24)
		var bubbles := PackedVector3Array()
		var beads := 1 + (seed + group * 3) % 4
		for i in beads:
			var angle := phase + i * 3.87
			var u := (i + 0.5 + 0.16 * sin(angle)) / beads
			bubbles.append(Vector3((u - 0.5) * rx * 1.82, ry * sin(angle) * 0.83, 1.6 + 0.82 * cos(angle)))
		result.append({"center": center, "radii": Vector2(rx, ry), "tilt": 0.09 * sin(phase),
			"arc": 2.6 + 0.45 * cos(phase), "bubbles": bubbles})
	return result


static func draw_pockets(canvas: Node2D, start: Vector2, layout: Array[Dictionary]) -> void:
	for pocket in layout:
		var at: Vector2 = start + pocket.center
		canvas.draw_set_transform(at, pocket.tilt, pocket.radii * 0.1)
		canvas.draw_circle(Vector2.ZERO, 10, Color("#173a4278"), true, -1, true)
		canvas.draw_arc(Vector2.ZERO, 10, 0.3, pocket.arc, 14, Color("#b0e7dbbd"), 1.7, true)
		canvas.draw_set_transform(at)
		for p: Vector3 in pocket.bubbles:
			canvas.draw_arc(Vector2(p.x, p.y), p.z, -2.9, 1.7, 11, Color("#e2ffefbd"), 1, true)
	canvas.draw_set_transform(Vector2.ZERO)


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
		var crack := fracture(span, origin, branch, 0.06 + 0.3 * _frost + 0.64 * _rift)
		if _rift > 0:
			draw_polyline(crack, Color("#123337", 0.92 * _rift), 1.2 + _rift * 2.3, true)
		var seam := Transform2D(0, Vector2.UP * _rift * 1.7) * crack
		draw_polyline(seam, Color("#f0fff7", _frost), 1.5, true)


static func fracture(width: float, x: float, branch: int, spread: float) -> PackedVector2Array:
	var sign_x := 1.0 if branch % 2 else -1.0
	var distance := width - x if sign_x > 0 else x
	var radius := minf(distance, width * spread)
	var end := Vector2(radius * sign_x * (1.0 - 0.27 * floorf(branch * 0.5)), 3 + branch * 2.3)
	var crack := PackedVector2Array()
	for j in 8:
		var t := j / 7.0
		var stray := sin(t * PI) * sin(36.0 * j + branch * 27.2)
		var p := Vector2(x, 2) + end * t + Vector2(4.0, 3.6) * stray
		p.x = clampf(p.x, 0, width)
		crack.append(p)
	return crack
