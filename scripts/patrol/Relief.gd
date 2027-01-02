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
	LEE_BANK,
	SPILLWAY,
	SIPHON,
	SADDLE,
	CROWN,
	RISER,
	SLUICE,
	CUTTING,
	COMBE,
	POST_BANK,
	SAW_TOOTH,
	BELL_MOUTH,
	RELAY_DROP,
	RESIN_DITCH,
	KETTLE,
	HEADCUT,
	ICE_RAFTS,
	TIDE_LEDGE,
	TIDE_RACE,
	BELL_GAP,
	LOOM_COL,
	WIND_NOTCH,
	WIND_PIPE,
	LEE_TERRACE,
	COAL_CHUTE,
	PIPE_ORGAN,
	MOON_INLET,
	DARK_LIMB,
	FORKED_SPUR,
	LOTUS_CUP,
	HAMMER_FALL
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
	# Read westward at the flood lamps. The posts sit on separate ice
	# shelves with a short flat where a skier can brake before climbing.
	[0, 0, 3, 0, 6, -0.76, 10, -0.76, 13, -0.04, 16, -0.04, 20, 0.64, 24, 0.64, 29, 0, 32, 0],
	# Dip into the pipe, then let the steam catch the rider on a level lip.
	[0, 0, 3, 0, 7, 0.56, 9, 0.56, 13, 1.29, 18, 1.29, 22, 0.61, 25, 0.61, 29, 0, 31, 0],
	# Two shallow scoops of ice flank a level platform for the sentry and box.
	[0, 0, 2, 0, 5, 0.4, 8, 0.4, 13, -0.92, 19, -0.92, 24, 0.42, 27, 0.42, 32, 0, 34, 0],
	# Follow the brass arc up to the exposed watch, then ski out between lamps.
	[0, 0, 3, 0, 8, -0.88, 11, -0.88, 17, -1.96, 22, -1.96, 28, -0.89, 31, -0.89, 35, 0, 38, 0],
	# Bring the rising pipe back to its old flag runout. A longer flat would
	# pull the patrol away from the gauge and onto the approach to the vent.
	[0, 0, 2, 0, 5, -0.82, 14, -0.82, 19, -0.21, 24, 0.46, 27, 0.9, 31, 0, 34, 0],
	# Keep the side door in the bottom of the pressure sluice.
	[0, 0, 2, 0, 7, 0.72, 10, 0.72, 16, 1.9, 20.5, 1.9, 24, 1.44, 29, 0.8, 31, 0.8, 35, 0, 36, 0],
	# The final car and the silver dial each need a flat watch at 21 m.
	# A rail cutting climbs in two pitches. The dial sits beyond a hollow.
	[0, 0, 2, 0, 6, -1.12, 9, -1.12, 14, -0.47, 18, -1.32, 24, -1.32, 28, 0, 31, 0],
	[0, 0, 3, 0, 7, 0.58, 11, 0.58, 18.5, -0.78, 24, -0.78, 28, 0, 31, 0],
	# A flat apron for the parcel, then two descending steps into the wind shaft.
	[0, 0, 3, 0, 8, -1.39, 12, -1.39, 16, -0.18, 18, -0.18, 23, 1.79, 26, 1.79, 29, 0.86, 32, 0, 34, 0],
	# Two opposite kicks lead out of the saw cut. The opening is mirrored.
	[0, 0, 2, 0, 6, 1.4, 10, 1.4, 15, -0.64, 18, -0.64, 21, 0.48, 24, 0.48, 30, -0.52, 32, 0, 34, 0],
	# A hanging valley between flags. The middle light floats above its bed.
	[0, 0, 3, 0, 7, -1.24, 9, -1.24, 14, 0.84, 17, 0.84, 23, -1.35, 27, -1.35, 32, 0, 34, 0],
	# The lee drift softens the reverse jump from the third light without
	# changing the run-up to the mail platform.
	[0, 0, 3, 0, 8, -1.18, 10, -1.18, 15, 0.54, 18, 0.54, 22, 1.48, 26, 1.48, 30, 0.37, 33, -0.46, 36, 0, 38, 0],
	# Climb the step beyond the outlet. The fallen log rests on the upper lip.
	[0, 0, 2, 0, 5, 1.1, 7, 1.1, 12, -0.65, 14, -0.65, 19, 1.4, 21, 1.4, 25, 0, 27, 0],
	# A glacial kettle with an island of ice between the two runouts.
	[0, 0, 2, 0, 8, 2.36, 11, 2.36, 15, 1, 18, 1, 22, 2.6, 26, 2.6, 32, 0.41, 35, 0, 37, 0],
	# The dam spills in ledges into a run-up to the last flag.
	[0, 0, 2, 0, 6, -1.07, 10, -1.07, 14, 0.21, 17, 0.21, 21, 1.83, 25, 1.83, 29, 0.17, 33, -0.58, 36, 0, 38, 0],
	# Cross two tilted floes. Each ring hangs just past a different seam.
	[0, 0, 3, 0, 7, 1.12, 9, 1.12, 13, -0.48, 16, -0.48, 21, 1, 23, 1, 27, -0.63, 30, -0.63, 34, 0.68, 36, 0.68, 38, 0, 40, 0],
	# Ice ground flat by the tide, with a sharp shoulder just before the spring.
	[0, 0, 3, 0, 8, 1.56, 12, 1.56, 18, -0.85, 21, -0.85, 25, -1.49, 28, -1.49, 32, 0, 34, 0],
	# A rising tide at the first gate, two sloping tide marks on the way out.
	[0, 0, 2, 0, 6, -1.26, 9, -1.26, 14, 0.71, 17, 0.71, 20, -0.41, 22, -0.41, 27, 1.24, 29, 1.24, 34, 0, 36, 0],
	# Cross a slot in the rock between the two bronze bells.
	[0, 0, 3, 0, 7, -0.96, 10.5, -0.96, 15, 0.88, 16, 0.88, 21, -1.12, 24, -1.12, 29, 0, 31, 0],
	# Two windward ribs seat the bells. Leave the new silk landing untouched.
	[0, 0, 3, 0, 7, -1.55, 10, -1.55, 14, 0.19, 15.5, 0.19, 19, -1.22, 21, -1.22, 25, -0.32, 27, 0, 29, 0],
	# The loose vane stands above a saddle with a lower lip on the east.
	[0, 0, 2, 0, 7, 1.64, 9, 1.64, 15, -0.97, 17, -0.97, 21, 0.49, 23, 0.49, 27, -0.83, 30, 0, 32, 0],
	# The wind rises from a deep throat, between two ribs of pale shale.
	[0, 0, 3, 0, 7, -0.9, 9, -0.9, 15, 1.58, 18, 1.58, 25, -1.27, 27, -1.27, 32, 0, 34, 0],
	# Leave the last gate on a long sheltered slope, clear of the return arch.
	[0, 0, 3, 0, 7, 1.32, 11, 1.32, 14, 0.28, 17, 0.28, 22, -1.71, 25, -1.71, 31, -0.51, 36, 0, 38, 0],
	# A chain of ore hoppers. Each warm light sits at a lower rim.
	[0, 0, 2, 0, 6, 1.34, 9, 1.34, 13, 0.02, 16, 0.02, 21, 1.94, 24.5, 1.94, 30, 0, 32, 0],
	# The low flue gives way to the original shelf beneath the music box.
	[0, 0, 3, 0, 8, 1.77, 11, 1.77, 15, 0.54, 18, 0.54, 23, -0.92, 26, -0.92, 29, 0, 31, 0],
	# A low crescent bay. Keep a ski jump between each of the last two rings.
	[0, 0, 3, 0, 8, 0.69, 12, 0.95, 16, 1.9, 20, 2.12, 24, 1.36, 29, 0.21, 33, -0.7, 36, -0.7, 38, 0, 40, 0],
	# The shadow lies between a close, bright horn and the lower eastern flag.
	[0, 0, 2, 0, 7, -1.7, 10, -1.7, 16, 0.61, 20, 0.61, 24, -0.7, 27, -0.7, 31, 0.66, 34, 0, 36, 0],
	# Catch the star from the cut between the two broken spars.
	[0, 0, 2, 0, 5, -0.79, 7, -0.79, 10, 0.38, 12, 0.38, 15, -0.65, 18, 0, 20, 0],
	# A flat seat for the lily and a raised shoulder to catch a long leap.
	[0, 0, 3, 0, 5, 0.52, 9, 1.84, 16, 1.84, 20, 0.69, 25, -1.09, 27, -1.09, 31, 0, 33, 0],
	# The striker's side descends in two steps. One last little crest
	# faces the return run from the workshop.
	[0, 0, 2, 0, 6, -1.32, 8, -1.32, 12, 0.26, 15, 0.26, 19, 1.67, 21, 1.67, 26, -0.46, 28, -0.46, 31, 0, 33, 0]
]

# Each new cut keeps the width of its predecessor. Read the old face
# when recovering boots or equipment from a pre-cut checkpoint.
const PRIOR_GRADE := {
	POST_BANK: SPRING, SAW_TOOTH: SPRING, BELL_MOUTH: BELL,
	RELAY_DROP: WEIR, RESIN_DITCH: BEND, KETTLE: BOWL,
	HEADCUT: WEIR, ICE_RAFTS: ICEFALL, TIDE_LEDGE: WAVE,
	TIDE_RACE: SLIP, BELL_GAP: RUNOUT, LOOM_COL: MORAINE,
	WIND_NOTCH: SHELF, WIND_PIPE: BELL, LEE_TERRACE: WEIR,
	COAL_CHUTE: TUNNEL, PIPE_ORGAN: RUNOUT, MOON_INLET: ICEFALL,
	DARK_LIMB: DRUMLIN, FORKED_SPUR: NARROW, LOTUS_CUP: TWIN, HAMMER_FALL: TWIN,
}

# Meltwater already has a flat sill in these profiles. Its centre is
# measured from the left edge of the section, in pixels.
const WATER_SILLS := {LOTUS_CUP: 1300.0, HAMMER_FALL: 2000.0}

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


# Ski contact and the atlas must agree on the ends of every fixed
# tier. Dynamic ice, cables and the ground are tracked separately.
static func tiers(room: Dictionary) -> Array:
	# The same room can have a switchback, a return spur and a new
	# waterside landing. Use the fixed decks instead of picking one route.
	var runs: Array[PackedVector2Array] = []
	for deck: Dictionary in room.decks:
		if not deck.get("fold", false) or deck.has("ferry") or deck.has("fracture") or deck.has("balance"):
			continue
		runs.append(deck.surface)
	return runs


static func shelf(room: Dictionary, tile: int, knots: PackedVector2Array) -> PackedVector2Array:
	var rail := PackedVector2Array([knots[0]])
	append_grade(rail, knots)
	# On a rounded crest the next face can be almost flat. The leading
	# ski may already be 3 px inside it when the previous face ends.
	# Keep the one-way join continuous without extending either lip.
	var margin := 4.0 if rail.size() > 2 else 1.0
	room.decks.append({"surface": rail, "tile": tile, "fold": true, "min_margin": margin})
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


# Only the rock inside the existing snow mesh is exposed. Two indexed meshes
# per turn keep the entire cut in room space, including the reverse approach.
const _SOIL := preload("res://assets/generated/terrain/district_strata.webp")
const _LUNAR := preload("res://assets/generated/terrain/keeper_beds.webp")

class StonePrint extends RefCounted:
	var plate: Texture2D
	var points := PackedVector2Array()
	var uv := PackedVector2Array()
	var shades := PackedColorArray()
	var faces := PackedInt32Array()

	func _init(art: Texture2D) -> void:
		plate = art

	func hang(hill: Node2D, label: String) -> void:
		if faces.is_empty():
			return
		var buffers := []
		buffers.resize(Mesh.ARRAY_MAX)
		buffers[Mesh.ARRAY_VERTEX] = points
		buffers[Mesh.ARRAY_TEX_UV] = uv
		buffers[Mesh.ARRAY_COLOR] = shades
		buffers[Mesh.ARRAY_INDEX] = faces
		var surface := ArrayMesh.new()
		surface.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, buffers)
		var ink := MeshInstance2D.new()
		ink.name = label
		ink.mesh = surface
		ink.texture = plate
		ink.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		ink.z_index = -3
		hill.add_child(ink)


class CutFace extends RefCounted:
	const DEPTHS := [0.0, 0.135, 0.36, 0.80, 1.0]
	const TINT := [0.95, 1.12, 1.0, 0.82, 0.67]
	const WEIGHT := [0.0, 0.78, 1.0, 0.90, 0.0]
	var snow: PackedVector2Array
	var toe: PackedVector2Array
	var start: float
	var run: float
	var valley: bool
	var knots := PackedFloat32Array()

	func _init(rail: PackedVector2Array, underside: PackedVector2Array, a: float, b: float) -> void:
		snow = rail
		toe = underside
		start = a
		run = b - a
		valley = toe.is_empty()
		for edge: PackedVector2Array in [snow, toe]:
			for point in edge:
				if point.x > minf(a,b) and point.x < maxf(a,b):
					knots.append(point.x)

	func along(x: float) -> float:
		return clampf((x - start) / run, 0.0, 1.0)

	# Each triple is distance along this particular exposure, upper edge,
	# lower edge. Split again at every real bend on both sides of the shell.
	# A straight chord across even a shallow valley can cover a ski tip.
	func lay(sheet: StonePrint, cut: Rect2, a: float, b: float, profile: Array, stain: Color) -> void:
		a = clampf(a, 0.0, 1.0)
		b = clampf(b, 0.0, 1.0)
		var origin := start + a * run
		var width := (b - a) * run
		if absf(width) < 5.0:
			return
		var slices := PackedFloat32Array()
		for i in range(0, profile.size(), 3):
			slices.append(profile[i])
		for x in knots:
			var t := (x - origin) / width
			if t > 0.0 and t < 1.0:
				slices.append(t)
		var steps := ceili(absf(width) / 27.0)
		for i in range(1, steps):
			slices.append(float(i) / steps)
		slices.sort()
		var previous := -1
		var last_x := -INF
		var scale := Vector2.ONE / sheet.plate.get_size()
		var segment := 0
		for t in slices:
			var x := clampf(origin + width * t, snow[0].x, snow[-1].x)
			if absf(x - last_x) < 0.015:
				continue
			last_x = x
			while segment + 6 < profile.size() and t > profile[segment + 3]:
				segment += 3
			var f := inverse_lerp(profile[segment], profile[segment + 3], t)
			var upper := lerpf(profile[segment + 1], profile[segment + 4], f)
			var lower := lerpf(profile[segment + 2], profile[segment + 5], f)
			var y := Contour.height_at(snow, x)
			var depth := minf(340.0, HEIGHT + 144.0 - y) if valley else Contour.height_at(toe,x) - y
			var cap := 27.0 if valley else minf(15.0, depth * 0.38)
			var room := maxf(0.0, depth - cap - 2.0)
			var grain := (sin(x * 0.046 + upper) + 0.34 * sin(x * 0.127)) * minf(0.018, 3.7 / maxf(room, 1.0))
			var top := y + cap + room * clampf(upper + grain, 0.0, 1.0)
			var base := y + cap + room * clampf(lower + grain, 0.0, 1.0)
			var weight := smoothstep(3.0, 22.0, room) * smoothstep(0.0, 0.08, minf(t, 1.0 - t))
			var index := sheet.points.size()
			# Leave a narrow reflected rim, then sink the bottom into the
			# existing cliff painting. Keep the grain broad on thin ledges.
			for j in DEPTHS.size():
				var v: float = DEPTHS[j]
				var sample_y := lerpf(upper, lower, v)
				var texel := cut.position + cut.size * Vector2(t, sample_y)
				sheet.points.append(Vector2(x, lerpf(top, base, v)))
				sheet.uv.append(texel * scale)
				var tone: Color = stain * TINT[j]
				tone.a = stain.a * WEIGHT[j] * weight
				sheet.shades.append(tone)
				if previous >= 0 and j > 0:
					var p := previous + j
					var q := index + j
					sheet.faces.append(p - 1)
					sheet.faces.append(q - 1)
					sheet.faces.append(q)
					sheet.faces.append(p - 1)
					sheet.faces.append(q)
					sheet.faces.append(p)
			previous = index


# The open end of the valley leads to the heel. The high route reads in
# the other direction. In the mine both directions reverse together.
static func outcrop(hill) -> void:
	var room: Dictionary = hill.route
	if not room.has("switchback"):
		return
	var trace: Dictionary = room.switchback
	var act: int = hill.book.chapter
	var floor_line: PackedVector2Array = hill.ground
	var beds := StonePrint.new(_SOIL)
	var seams := StonePrint.new(_LUNAR if act == 5 else Contour.PLATES)
	var lanes: Array[PackedVector2Array] = []
	var west: float = trace.heel.x
	var east := west
	for deck: Dictionary in room.decks:
		if not deck.get("switchback", false):
			continue
		var edge: PackedVector2Array = deck.surface
		if edge.size() < 2 or edge[-1].x <= edge[0].x:
			continue
		lanes.append(edge)
		west = minf(west, edge[0].x)
		east = maxf(east, edge[-1].x)
	if lanes.is_empty():
		return
	west = maxf(floor_line[0].x, west - 428.0)
	east = minf(floor_line[-1].x, east + 428.0)
	var towards_right: bool = (trace.side > 0) == trace.down
	var valley := CutFace.new(floor_line, PackedVector2Array(),
			east if towards_right else west, west if towards_right else east)
	var junction := valley.along(trace.low.x)
	var heel := valley.along(trace.heel.x)
	_quarry(valley, beds, seams, act, junction, heel, trace)
	for edge in lanes:
		# Use the post-trim return from Snow.cornice, including the low
		# recovery stage. A fracture or a dynamic deck has no such shell.
		for shell: PackedVector2Array in hill.shelves:
			if shell.size() <= edge.size() or shell[0] != edge[0]:
				continue
			if shell.slice(0, edge.size()) != edge:
				continue
			var return_edge := shell.slice(edge.size())
			return_edge.reverse()
			var ridge := CutFace.new(edge, return_edge,
					edge[0 if towards_right else -1].x, edge[-1 if towards_right else 0].x)
			var recovery: bool = edge != trace.near and edge != trace.far and edge != trace.middle
			_ledge(ridge, beds, seams, act, recovery, edge == trace.middle, trace.glaze)
			break
	beds.hang(hill, "SwitchbackBeds")
	seams.hang(hill, "SwitchbackVeins")


# Small areas of the existing paintings, keeping the wheel, ropes and
# timber props out of the stone. The moonward cut has its own quartz plate.
const _ROOTS := Rect2(9, 348, 742, 324)
const _BOULDERS := Rect2(12, 692, 742, 317)
const _BLUE := Rect2(781, 9, 743, 318)
const _RUST := Rect2(779, 352, 742, 319)
const _LEE := Rect2(779, 694, 740, 317)
const _OCHRE := Rect2(274, 109, 375, 269)
const _CORE := Rect2(121, 417, 835, 378)
const _SLATE := Rect2(1158, 417, 704, 380)
const _GREEN := Rect2(1324, 123, 514, 271)
const _QUARTZ := Rect2(897, 707, 624, 305)


static func _quarry(face: CutFace, beds: StonePrint, seams: StonePrint, act: int,
		joint: float, heel: float, trace: Dictionary) -> void:
	var takeoff := face.along(trace.near[0 if trace.side > 0 else -1].x)
	match act:
		1:
			# A knot of compacted roots below the return hoist. Follow its
			# warm upper fork to the long, unbroken postal shelf overhead.
			face.lay(beds, _ROOTS, 0.0, joint + 0.13, [
				0,0.44,0.48, 0.18,0.22,0.84, 0.36,0.19,0.94, 0.61,0.04,0.87, 0.84,0.12,0.69, 1,0.31,0.33
			], Color("#ffe1cae8"))
			face.lay(beds, _BOULDERS, joint - 0.04, 1.0, [
				0,0.28,0.30, 0.12,0.20,0.70, 0.34,0.39,0.92, 0.64,0.23,0.96, 0.87,0.05,0.78, 1,0.27,0.30
			], Color("#dfbfabca"))
			face.lay(beds, _ROOTS, joint - 0.15, heel + 0.11, [
				0,0.27,0.29, 0.15,0.06,0.33, 0.27,0.26,0.55, 0.49,0.13,0.38, 0.68,0.08,0.47, 0.84,0.02,0.26, 1,0.19,0.21
			], Color("#ffe4caf0"))
			face.lay(seams, _OCHRE, joint + 0.09, joint - 0.14, [
				0,0.02,0.05, 0.21,0.19,0.32, 0.38,0.25,0.53, 0.73,0.60,0.76, 1,0.92,0.94
			], Color("#ffcf93a8"))
			face.lay(seams, _OCHRE, joint + 0.01, joint + 0.21, [
				0,0.25,0.26, 0.24,0.35,0.45, 0.58,0.42,0.48, 0.82,0.60,0.66, 1,0.68,0.69
			], Color("#ffcd93ad"))
		2:
			# Angular glacial ice cuts right through a bed of rounded till.
			# The slender splinters are below the actual jump, never across it.
			face.lay(beds, _BOULDERS, 0.01, joint + 0.20, [
				0,0.54,0.57, 0.26,0.22,0.90, 0.44,0.18,0.83, 0.72,0.30,0.98, 0.89,0.04,0.68, 1,0.16,0.18
			], Color("#a2bfdaf0"))
			face.lay(beds, _BLUE, joint - 0.06, 1.0, [
				0,0.66,0.68, 0.19,0.16,0.90, 0.29,0.24,0.83, 0.42,0.02,0.94, 0.65,0.16,0.91, 0.89,0.03,0.58, 1,0.14,0.15
			], Color("#c7edffda"))
			face.lay(seams, _CORE, joint - 0.12, takeoff + 0.024, [
				0,0.93,0.95, 0.26,0.39,0.82, 0.41,0.41,0.68, 0.76,0.04,0.44, 0.91,0.10,0.24, 1,0.01,0.03
			], Color("#a4edffe8"))
			var count := 5 if trace.glaze else 3
			for i in count:
				var tip := takeoff + 0.071 * i
				var depth := 0.87 - 0.08 * (i % 3)
				face.lay(seams, Rect2(286 + 59 * i, 432, 308, 338), tip - 0.16, tip + 0.038, [
					0,depth,depth, 0.29,0.46,depth, 0.52,0.43,0.60, 0.77,0.12,0.43, 1,0.035,0.045
				], Color("#bce7fab7"))
		3:
			# Lenses with a short windward wall and a long, thinning tail.
			# The sheltered eddy sits below the missed-jump recovery bank.
			face.lay(beds, _LEE, 0.0, joint + 0.23, [
				0,0.20,0.23, 0.17,0.33,0.82, 0.34,0.26,0.88, 0.54,0.05,0.76, 0.82,0.16,0.42, 1,0.03,0.04
			], Color("#ccd2f9cc"))
			face.lay(beds, _LEE, joint, 1.0, [
				0,0.63,0.67, 0.18,0.14,0.75, 0.39,0.22,0.93, 0.58,0.10,0.58, 0.77,0.26,0.43, 1,0.11,0.13
			], Color("#d2e6ffcf"))
			_flute(face, seams, 0.055, joint + 0.15, 0.13, 0.39)
			_flute(face, seams, joint - 0.11, heel + 0.06, 0.03, 0.49)
			_flute(face, seams, takeoff + 0.14, joint - 0.20, 0.49, 0.31)
			_flute(face, seams, takeoff, 1.0, 0.28, 0.21)
		4:
			# Each lip of the descending staircase displaces the lode below.
			# The copper face ends on the high side of the break. A dark
			# green hanging wall picks it up further down on the other side.
			face.lay(beds, _BOULDERS, joint - 0.26, joint + 0.42, [
				0,0.66,0.69, 0.16,0.06,0.81, 0.42,0.13,0.96, 0.56,0.07,0.93, 0.81,0.27,0.81, 1,0.25,0.29
			], Color("#cdddfce1"))
			face.lay(seams, _GREEN, heel - 0.12, joint + 0.18, [
				0,0.10,0.14, 0.15,0.09,0.63, 0.37,0.15,0.78, 0.56,0.27,0.96, 0.79,0.43,0.86, 1,0.78,0.81
			], Color("#acc6d6bb"))
			for rail: PackedVector2Array in [trace.far, trace.middle, trace.near]:
				if rail.is_empty():
					continue
				var drop := face.along(rail[-1 if trace.side > 0 else 0].x)
				_fault(face, beds, seams, drop, 0.18, 0.08 + 0.24 * drop)
		5:
			# A basin of violet glass between two outward-facing horns.
			# Two independent lunate ridges sit below the two launch noses.
			face.lay(beds, _BLUE, 0.0, joint + 0.31, [
				0,0.33,0.36, 0.18,0.08,0.80, 0.34,0.22,0.99, 0.63,0.05,0.93, 0.83,0.10,0.63, 1,0.38,0.40
			], Color("#c1aaefe1"))
			face.lay(beds, _BLUE, 1.0, joint + 0.09, [
				0,0.12,0.14, 0.21,0.04,0.80, 0.48,0.22,0.97, 0.68,0.06,0.72, 0.89,0.24,0.67, 1,0.31,0.33
			], Color("#dfc6f2cf"))
			face.lay(seams, _QUARTZ, joint - 0.37, joint + 0.09, [
				0,0.83,0.86, 0.22,0.26,0.96, 0.37,0.51,0.86, 0.60,0.06,0.94, 0.72,0.24,0.74, 0.92,0.02,0.49, 1,0.03,0.06
			], Color("#e2d7ffed"))
			var cusp := joint
			if not trace.middle.is_empty():
				cusp = face.along(trace.middle[0 if trace.side > 0 else -1].x)
			_crescent(face, seams, cusp - 0.21, cusp + 0.13, 0.09)
			_crescent(face, seams, takeoff - 0.19, heel + 0.08, 0.20)


static func _flute(face: CutFace, seams: StonePrint, a: float, b: float, top: float, height: float) -> void:
	face.lay(seams, _SLATE, a, b, [
		0,top,top, 0.09,top+0.03,top+height*0.66, 0.17,top+0.08,top+height,
		0.35,top+0.06,top+height*0.9, 0.51,top+0.08,top+height*0.64,
		0.76,top+0.06,top+height*0.37, 1,top-0.01,top
	], Color("#cfdefadd"))


static func _fault(face: CutFace, beds: StonePrint, seams: StonePrint, split: float,
		reach: float, y: float) -> void:
	face.lay(beds, _RUST, split - reach, split + reach * 0.24, [
		0,y+0.05,y+0.08, 0.23,y+0.02,y+0.22, 0.62,y+0.12,y+0.37, 0.74,y+0.06,y+0.35, 1,y+0.18,y+0.20
	], Color("#ffd4b6fa"))
	face.lay(seams, _OCHRE, split + reach * 0.21, split - reach * 0.90, [
		0,y+0.14,y+0.15, 0.25,y+0.17,y+0.22, 0.56,y+0.21,y+0.29, 0.68,y+0.13,y+0.18, 1,y+0.09,y+0.11
	], Color("#ffca79e6"))
	face.lay(beds, _RUST, split + reach * 0.66, split - reach * 0.31, [
		0,y+0.46,y+0.47, 0.30,y+0.33,y+0.66, 0.64,y+0.37,y+0.68, 1,y+0.56,y+0.57
	], Color("#d7a18ec5"))


static func _crescent(face: CutFace, seams: StonePrint, a: float, b: float, opening: float) -> void:
	var arc := []
	for i in 21:
		var u := i / 20.0
		var bowl := sqrt(maxf(0.0, 4.0 * u * (1.0 - u)))
		var y := opening + 0.11 * u + 0.26 * bowl
		arc.append_array([u, y, y + 0.36 * bowl * (1.0 - u * 0.34)])
	face.lay(seams, Rect2(840, 700, 515, 195), a, b, arc, Color("#ffe2ffe8"))


static func _ledge(face: CutFace, beds: StonePrint, seams: StonePrint, act: int,
		recovery: bool, middle: bool, glaze: bool) -> void:
	match act:
		1:
			face.lay(beds, Rect2(9, 374, 737, 151), 0.0, 0.65, [
				0,0.28,0.30, 0.20,0.03,0.94, 0.61,0.19,0.93, 0.83,0.04,0.72, 1,0.07,0.08
			], Color("#ffe0baef"))
			face.lay(beds, Rect2(8, 521, 729, 151), 0.39, 1.0, [
				0,0.91,0.93, 0.21,0.21,0.91, 0.47,0.01,0.65, 0.68,0.19,0.89, 0.81,0.10,0.81, 1,0.59,0.62
			], Color("#efcfb3ed"))
			face.lay(seams, _OCHRE, 0.26, 0.64, [
				0,0.28,0.29, 0.33,0.41,0.59, 0.48,0.31,0.69, 0.84,0.17,0.34, 1,0.1,0.12
			], Color("#ffc574ab"))
		2:
			if recovery:
				face.lay(beds, Rect2(6, 734, 752, 158), 0.0, 1.0, [
					0,0.47,0.51, 0.19,0.16,0.82, 0.52,0.01,0.84, 0.78,0.22,0.95, 1,0.11,0.12
				], Color("#c4dfebed"))
				return
			var flake := 0.32 if glaze else 0.54
			face.lay(seams, Rect2(177, 443, 731, 207), 0.0, 1.0, [
				0,0.86,0.90, 0.21,0.13,0.89, flake,0.04,0.76, 0.73,0.21,0.92, 0.92,0.14,0.54, 1,0.04,0.1
			], Color("#d4f8ffda"))
			face.lay(beds, _BLUE, flake, 0.91, [
				0,0.83,0.86, 0.25,0.50,0.90, 0.61,0.10,0.37, 1,0.01,0.03
			], Color("#c6eaffd2"))
		3:
			if recovery:
				_flute(face, seams, 0.98, 0.01, 0.14, 0.74)
			else:
				_flute(face, seams, 0.02, 0.83, 0.06, 0.76)
				_flute(face, seams, 0.43, 0.99, 0.37, 0.6)
			face.lay(beds, Rect2(789, 730, 716, 185), 0.01, 0.94, [
				0,0.24,0.26, 0.17,0.06,0.68, 0.49,0.18,0.96, 0.83,0.16,0.61, 1,0.10,0.12
			], Color("#d9defff2"))
		4:
			face.lay(seams, Rect2(1312, 136, 530, 163), 0.0, 1.0, [
				0,0.5,0.52, 0.16,0.06,0.55, 0.43,0.11,0.64, 0.63,0.24,0.86, 0.92,0.53,0.92, 1,0.87,0.89
			], Color("#afc9dc97"))
			_fault(face, beds, seams, 0.48 if middle else 0.63, 0.53, 0.14)
		5:
			if recovery:
				face.lay(seams, _QUARTZ, 0.94, 0.01, [
					0,0.59,0.61, 0.18,0.02,0.83, 0.35,0.26,0.89, 0.51,0.08,0.71, 0.78,0.13,0.94, 1,0.21,0.22
				], Color("#dccbfff3"))
			else:
				_crescent(face, seams, 0.02, 0.98, 0.09 if middle else 0.045)
				face.lay(beds, _BLUE, 0.06, 0.92, [
					0,0.51,0.54, 0.19,0.11,0.72, 0.37,0.32,0.93, 0.69,0.09,0.79, 1,0.25,0.26
				], Color("#ceb8f7e9"))
