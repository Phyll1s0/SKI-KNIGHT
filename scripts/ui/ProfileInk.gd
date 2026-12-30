extends RefCounted

const Surface := preload("res://scripts/patrol/SnowPatch.gd")
const SHADE := Color("#091721")
const EDGE := Color("#678695")
const ROCK := Color("#334d5b")
const SNOW := Color("#d8ebe8")
const FINE_SCALE := 0.15


# Join matching endpoints before stroking. Boundaries between rooms never
# change the nib, and a second nearby floor stays a separate stroke.
static func collect(
	survey, offset: Vector2, scale: float, clip: Rect2, scene: String, only := ""
) -> Array[PackedVector2Array]:
	var segments: Array[PackedVector2Array] = []
	var margins := clip.grow(-1.7)
	for id: String in survey.runs:
		if not only.is_empty() and only != id:
			continue
		if not id.is_empty() and not GameManager.chart_has_room(scene, id):
			continue
		for run: Array in survey.inked_runs(scene, id):
			# Rigging, wind and the skier's trajectory are not terrain.
			if run[2]:
				continue
			var a: Vector2 = offset + run[0] * scale
			var b: Vector2 = offset + run[1] * scale
			if a.x > b.x:
				var swap := a
				a = b
				b = swap
			if a.x > clip.end.x or b.x < clip.position.x:
				continue
			var span: Vector2 = survey.clip_interval(a, b, margins)
			if span.x >= span.y:
				continue
			var start := a.lerp(b, span.x)
			var end := a.lerp(b, span.y)
			if end.x - start.x > 0.04:
				segments.append(PackedVector2Array([start, end]))
	return _join(segments, minf(scale * 2.4, 1.25))


# Contact uses the same half-width as the rider's 28 px collision box.
# A ski can rest on a lip, or on the uphill corner of the box. Keep
# the drawn snow clipped to the real ends even when the rider overhangs.
static func _support_gap_squared(line: PackedVector2Array, foot: Vector2, scale: float) -> float:
	if line.size() < 2 or not foot.is_finite() or scale <= 0.0:
		return INF
	var reach := 14.0 * scale
	if foot.x < line[0].x - reach or foot.x > line[-1].x + reach:
		return INF
	var gap := INF
	for i in range(1, line.size()):
		if line[i].x < foot.x - reach:
			continue
		if line[i - 1].x > foot.x + reach:
			break
		var point := Geometry2D.get_closest_point_to_segment(foot, line[i - 1], line[i])
		var delta := (point - foot).abs()
		if delta.x <= reach and delta.y < 8.0 * scale:
			gap = minf(gap, delta.length_squared())
	return gap


static func underfoot(line: PackedVector2Array, foot: Vector2, scale: float) -> bool:
	return is_finite(_support_gap_squared(line, foot, scale))


# At rest on a new slope, trace only the connected floor under the boots
# inside the current camera. No upper terraces, tracks or rooms beyond it.
static func footprint(survey, id: String, boot: Vector2, visible: Rect2) -> PackedVector2Array:
	var segments: Array[PackedVector2Array] = []
	for run in survey.floor_runs(id):
		if run[2]:
			continue
		var a: Vector2 = run[0]
		var b: Vector2 = run[1]
		var span: Vector2 = survey.clip_interval(a, b, visible)
		if span.x >= span.y or is_equal_approx(a.x, b.x):
			continue
		var pair := PackedVector2Array([a.lerp(b, span.x), a.lerp(b, span.y)])
		if a.x > b.x:
			pair.reverse()
		segments.append(pair)
	return supporting_run(_join(segments, 0.5), boot, 1.0)


# At a fork both branches may touch the edge of a board. Prefer the one
# beneath its centre, independent of the order they are drawn.
static func supporting_run(trails: Array, foot: Vector2, scale: float) -> PackedVector2Array:
	var best := PackedVector2Array()
	if not foot.is_finite():
		return best
	var gap := INF
	for stroke: PackedVector2Array in trails:
		var distance := _support_gap_squared(stroke, foot, scale)
		if distance < gap:
			gap = distance
			best = stroke
	return best


static func _join(segments: Array[PackedVector2Array], cut: float) -> Array[PackedVector2Array]:
	segments.sort_custom(func(a, b): return a[0].x < b[0].x)
	var trails: Array[PackedVector2Array] = []
	for seg in segments:
		var best := -1
		var score := INF
		for j in trails.size():
			var stroke := trails[j]
			var tail := stroke[-1]
			if tail.distance_squared_to(seg[0]) > cut * cut:
				continue
			var alignment := (tail - stroke[-2]).angle_to(seg[1] - seg[0])
			var gap := absf(alignment) + tail.distance_to(seg[0])
			if gap < score:
				score = gap
				best = j
		if best < 0:
			trails.append(seg)
		else:
			trails[best].append(seg[-1])
	return trails


# Trim the live surface to the same surveyed ink that carries the skis.
# A pane over the same x in another storey cannot lend its ice to the snow.
static func exposed(strip: Surface, trails: Array, offset: Vector2, scale: float) -> Array[PackedVector2Array]:
	var pieces: Array[PackedVector2Array] = []
	if not strip.engaged:
		return pieces
	var center := offset.x + strip.global_position.x * scale
	var west := center - strip.half_width * scale
	var east := center + strip.half_width * scale
	for path: PackedVector2Array in trails:
		if path.size() < 2 or path[0].x >= east or path[-1].x <= west:
			continue
		for i in range(1, path.size()):
			var a := path[i - 1]
			var b := path[i]
			var left := maxf(west, a.x)
			var right := minf(east, b.x)
			if right - left < 0.01:
				continue
			var p := a.lerp(b, inverse_lerp(a.x, b.x, left))
			var q := a.lerp(b, inverse_lerp(a.x, b.x, right))
			if strip.touches(((p + q) * 0.5 - offset) / scale, 0.5):
				pieces.append(PackedVector2Array([p, q]))
	return _join(pieces, 0.04)


static func snow_beds(canvas: Control, strips: Array, trails: Array, offset: Vector2, scale: float) -> void:
	if scale <= 0.18:
		return
	var texture := Surface.Cut.BEDS
	var tint := Color(0.91, 0.95, 1.0, 0.87 * smoothstep(0.18, 0.26, scale))
	var foot := Color(0.5, 0.63, 0.8, 0.0)
	var top := Vector2.DOWN * 2.4
	var base := Vector2.DOWN * minf(28.0, 68.0 * scale)
	for strip: Surface in strips:
		var lines := exposed(strip, trails, offset, scale)
		if lines.is_empty():
			continue
		var band: Vector2 = Surface.Cut.BANDS[strip.kind] / float(texture.get_height())
		var start := offset.x + (strip.global_position.x - strip.half_width) * scale
		var width := strip.half_width * 2.0 * scale
		var reach := maxf(width, scale * 740.0)
		var fade := minf(width * 0.28, 18.0)
		for line in lines:
			if line[-1].x - line[0].x < 8.5:
				continue
			# Only the ends of the bed fade. Panning never moves the grain.
			_split(line, start + fade)
			_split(line, start + width - fade)
			for i in range(1, line.size()):
				var a := line[i - 1]
				var b := line[i]
				var left := a.x - start
				var right := b.x - start
				var c := Color(tint, tint.a * smoothstep(0.0, fade, minf(left, width - left)))
				var d := Color(tint, tint.a * smoothstep(0.0, fade, minf(right, width - right)))
				var colors := PackedColorArray([c, d, foot, foot])
				var shape := PackedVector2Array([a + top, b + top, b + base, a + base])
				var u := left / reach
				var v := right / reach
				var uv := PackedVector2Array([Vector2(u, band.x), Vector2(v, band.x),
						Vector2(v, band.y), Vector2(u, band.y)])
				canvas.draw_primitive(shape, colors, uv, texture)


static func _split(line: PackedVector2Array, x: float) -> void:
	for i in range(1, line.size()):
		if line[i - 1].x < x and x < line[i].x:
			var t := inverse_lerp(line[i - 1].x, line[i].x, x)
			line.insert(i, line[i - 1].lerp(line[i], t))
			return


static func curved(points: PackedVector2Array, radius: float) -> PackedVector2Array:
	if points.size() < 3:
		return points
	var road := PackedVector2Array([points[0]])
	for i in range(1, points.size() - 1):
		var p := points[i]
		var d := minf(radius, minf(p.distance_to(points[i - 1]), p.distance_to(points[i + 1])) * 0.44)
		var a := p.move_toward(points[i - 1], d)
		var b := p.move_toward(points[i + 1], d)
		if d < 1.5 or absf((p - a).angle_to(b - p)) < 0.045:
			road.append(p)
			continue
		for j in 5:
			var t := j / 4.0
			road.append(a.lerp(p, t).lerp(p.lerp(b, t), t))
	road.append(points[-1])
	return road


# Every line is ruled at a fixed screen thickness, even at a different zoom.
# Work one layer at a time so branching paths meet without a dark gutter.
static func snowline(canvas: Control, trails: Array, small: bool) -> void:
	var nib := 4.1 if small else 8.6
	var lines: Array[PackedVector2Array] = []
	for path in trails:
		if path.size() < 2 or path[0].distance_to(path[-1]) < (2.1 if small else 8.5):
			continue
		lines.append(curved(path, 5 if small else 15))
	for line in lines:
		stroke(canvas, line, SHADE, nib + 3.0, nib * 0.34)
	for line in lines:
		stroke(canvas, line, EDGE, nib, nib * 0.36)
	for line in lines:
		stroke(canvas, line, ROCK, nib - 1.65, nib * 0.31)
	for line in lines:
		stroke(canvas, line, SNOW, 1.58 if small else 2.6, 0.0)


static func stroke(canvas: Control, points: PackedVector2Array, color: Color, width: float, dy := 0.0) -> void:
	var stroke_line := points
	if dy != 0:
		stroke_line = Transform2D(0, Vector2.DOWN * dy) * points
	canvas.draw_polyline(stroke_line, color, width, true)
	for edge in [0, -1]:
		canvas.draw_circle(stroke_line[edge], width * 0.5, color, true, -1, true)
