extends RefCounted

# Profiles are skiable spines. Their first/last tangents agree, so adjoining
# crests share the same collision, powder lip and map without tile seams.
enum {
	MEADOW,
	MORAINE,
	SWITCH,
	FAN,
	SPRING,
	BOWL,
	ICEFALL,
	BELL,
	KNEE,
	HUMP,
	STEEP,
	TWIN,
	SHELF,
	BEND,
	SERRATE,
	WEIR,
	NARROW,
	TROUGH,
	BANK,
	SLIP,
	HEADWALL,
	TUNNEL,
	NEEDLE,
	RUNOUT,
	CREVASSE,
	DELTA,
	DRUMLIN,
	WAVE,
	QUARRY,
	LEE_BANK
}

# Coordinates are metres on the survey sheet (1 unit = 100 world pixels).
const RELIEF := [
	[0, 0, 3, 0, 7, 0.44, 10, 1.16, 16, 1.6, 21, 1.24, 28, 0, 32, 0],
	[0, 0, 3, 0, 7, -1.3, 10, -1.6, 13, -1.55, 17, -0.45, 21, -0.68, 26, 0, 29, 0],
	[0, 0, 2, 0, 7, 1.2, 13, 1.38, 21, -1.4, 25, -1.5, 30, 0, 33, 0],
	[0, 0, 2, 0, 6, 0.4, 11, 1.75, 14, 1.9, 21, 1.9, 24, 1.75, 32, 0, 36, 0],
	[0, 0, 4, 0, 9, -0.9, 12, -0.94, 15, -0.6, 18, 0.12, 24, 1.1, 27, 1.2, 31, 0, 34, 0],
	[0, 0, 2, 0, 6, 1.6, 10, 2.5, 15, 2.9, 21, 2.9, 25, 2.46, 29, 1.41, 33, 0, 37, 0],
	[0, 0, 3, 0, 6, -1, 10, -1.18, 13, -1.74, 18, -1.74, 24, 0.87, 27, 1.14, 31, 1.14, 37, 0, 40, 0],
	[0, 0, 3, 0, 9, -1.88, 13, -2.53, 19, -2.53, 23, -1.95, 25, -1.31, 30, 0, 34, 0],
	[0, 0, 2, 0, 6, 0.3, 9, 0.84, 13, 0.84, 19, -1.48, 24, -1.48, 28, 0, 31, 0],
	[0, 0, 4, 0, 8, -0.9, 11, -0.96, 15, -0.22, 17, 0, 20, -0.4, 27, 0, 30, 0],
	[0, 0, 2, 0, 6, 0.38, 14, 3, 18, 3, 23, 2.1, 30, 0, 33, 0],
	[0, 0, 3, 0, 6, -0.9, 10, -0.9, 14, 0.42, 17, 0.42, 21, -1.14, 25, -1.14, 31, 0, 33, 0],
	[0, 0, 3, 0, 8, -0.62, 12, -0.62, 18, 0.63, 23, 0.63, 29, 0, 32, 0],
	[0, 0, 4, 0, 8, 1.48, 11, 1.74, 14, 1.4, 17, 0.44, 20, 0.44, 24, 0, 27, 0],
	[0, 0, 2, 0, 6, -1.2, 8, -1.2, 12, 0.17, 16, -0.71, 19, -0.71, 23, 0.4, 26, 0, 29, 0],
	[0, 0, 3, 0, 7, -0.44, 10, -0.44, 15, 0.86, 22, 0.86, 25, -0.34, 29, -0.34, 34, 0, 38, 0],
	[0, 0, 2, 0, 7, 1.04, 12, 1.04, 15, 0.3, 17, 0, 20, 0],
	[0, 0, 4, 0, 10, 1.83, 14, 2.46, 20, 2.46, 24, 2.25, 31, 2.25, 37, 0.45, 41, 0, 44, 0],
	[0, 0, 5, 0, 9, -1.31, 13, -1.31, 19, 0.65, 22, 0.65, 24, 0, 27, 0],
	[0, 0, 2, 0, 5, -0.6, 9, -0.6, 18, 1.55, 24, 1.55, 29, 0.57, 33, 0, 36, 0],
	[0, 0, 2, 0, 6, -1.4, 11, -2.94, 16, -2.94, 19, -2.25, 23, -1.1, 26, 0, 28, 0],
	[0, 0, 4, 0, 10, 0.93, 22, 0.93, 25, 0.4, 29, 0, 32, 0],
	[0, 0, 3, 0, 7, 1.18, 11, 1.18, 17, -1.33, 20, -1.33, 25, 0, 29, 0],
	[0, 0, 4, 0, 7, -0.66, 11, -0.66, 16, -0.92, 19, -0.92, 26, 0, 31, 0],
	[0, 0, 3, 0, 7, -0.62, 9, -0.62, 15, 1.64, 18, 1.94, 21, 1.94, 26, 0, 30, 0],
	[0, 0, 3, 0, 8, 1.09, 14, 1.23, 18, 0.23, 23, 0.23, 28, 1.55, 32, 1.55, 38, 0, 41, 0],
	[0, 0, 4, 0, 12, -1.64, 16, -1.64, 23, -1.22, 27, -0.59, 32, 0, 36, 0],
	[0, 0, 4, 0, 10, -1.24, 14, -1.24, 22, 1.55, 27, 1.55, 31, 0, 34, 0],
	# Below the rig the shallow cut between the two scree fans is a
	# level jump shelf. Both ends meet the original 34 metre approach.
	[0, 0, 4, 0, 9, -0.9, 12, -0.94, 15, -0.6, 19, 0.7, 22.5, 0.7, 25, 1.2, 27, 1.2, 31, 0, 34, 0],
	# A shallow, sheltered continuation below the two halves of the wind
	# bridge. A normal jump from the west apron can clear the hollow.
	[0, 0, 4, 0, 9, -0.78, 13, -0.78, 18, 0.17, 21, 0.28, 22, 0.28, 25, 0, 27, 0],
]

const Contour := preload("res://scripts/systems/RidgeContour.gd")
const LINE := 920.0
const STRATA := 3100.0
const HEIGHT := 1660.0
const PAD := 675.0
const SINK := 7.0


# Make soft grade transitions without moving the designed landing flats.
static func append_grade(out: PackedVector2Array, points: PackedVector2Array) -> void:
	for i in range(1, points.size() - 1):
		var at := points[i]
		var left := points[i - 1]
		var right := points[i + 1]
		var radius := minf(112, minf((at.x - left.x) * 0.37, (right.x - at.x) * 0.37))
		var a := at.lerp(left, radius / (at.x - left.x))
		var b := at.lerp(right, radius / (right.x - at.x))
		for j in 4:
			var t := j / 3.0
			out.append(a.lerp(at, t).lerp(at.lerp(b, t), t))
	out.append(points[-1])


static func shelf(room: Dictionary, tile: int, knots: PackedVector2Array) -> PackedVector2Array:
	var rail := PackedVector2Array([knots[0]])
	append_grade(rail, knots)
	room.decks.append({"surface": rail, "tile": tile, "fold": true})
	return rail

static func shelf_at(room: Dictionary, tile: int, coords: Array) -> PackedVector2Array:
	var knots := PackedVector2Array()
	for i in range(0, coords.size(), 2):
		knots.append(Vector2(coords[i], coords[i + 1]))
	return shelf(room, tile, knots)


static func grade(out: PackedVector2Array, kind: int, mirror: bool) -> float:
	var shape: Array = RELIEF[kind]
	var width: float = shape[-2] * 100
	var start := out[-1]
	var points := PackedVector2Array()
	for i in range(0, shape.size(), 2):
		var k: int = shape.size() - i - 2 if mirror else i
		var x: float = shape[k] * 100
		points.append(start + Vector2(width - x if mirror else x, shape[k + 1] * 100))
	append_grade(out, points)
	return width


static func foot(bed: PackedVector2Array, x: float) -> Vector2:
	return Vector2(x, Contour.height_at(bed, x))


# Fit the base to the occupied snow surface. A ray can find a lower road
# through a one-way bridge. Keep the lintel and the machinery level.
static func fit_stonework(
	stone: Polygon2D, sill: Vector2, deck: PackedVector2Array, cut: Rect2, height: float, axis := 0.5
) -> void:
	var width := height * cut.size.x / cut.size.y
	var points := PackedVector2Array()
	var texels := PackedVector2Array()
	var faces: Array[PackedInt32Array] = []
	for i in 17:
		var t := i / 16.0
		var x := (t - axis) * width
		var rise := foot(deck, sill.x + x).y - sill.y
		# On a steep shoulder, lift the upper stones with the base rather
		# than compressing the entire grade into the bottom third.
		var lift := rise - clampf(rise, -height * 0.20, height * 0.25)
		for v: float in [0.0, 0.63, 1.0]:
			var y := (v - 1.0) * height + SINK
			points.append(Vector2(x, y + lerpf(lift, rise, smoothstep(0.56, 1.0, v))))
			texels.append(cut.position + cut.size * Vector2(t, v))
		if i > 0:
			for j in 2:
				var k := i * 3 + j
				faces.append(PackedInt32Array([k - 3, k, k + 1, k - 2]))
	stone.polygon = points
	stone.uv = texels
	stone.polygons = faces


static func bedrock(ground: PackedVector2Array) -> PackedVector2Array:
	var result := ground.duplicate()
	result.append_array(PackedVector2Array([Vector2(ground[-1].x, HEIGHT + 144), Vector2(0, HEIGHT + 144)]))
	return result


static func span(a: Vector2, b: Vector2) -> PackedVector2Array:
	return PackedVector2Array([a, a.lerp(b, 0.25) + Vector2.UP * 6, a.lerp(b, 0.75) + Vector2.UP * 7, b])


# Deck edges are specified in the same local survey as the ground. A sequence
# of returns can be ridden in either direction; there is no cliff under a miss.
static func loft(anchor: Vector2, grade_id: int, side: int) -> Array[PackedVector2Array]:
	var steps: Array[PackedVector2Array] = []
	var width := 193 if grade_id >= 4 else 267
	var step := Vector2(310 * side, -98 if grade_id >= 4 else -88)
	for i in grade_id:
		var c := anchor + step * i
		var delta := Vector2(width * 0.5, 3 if i % 2 == 0 else -3)
		steps.append(span(c - delta, c + delta))
	return steps
