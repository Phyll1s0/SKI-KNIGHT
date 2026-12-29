extends Node2D

# Paint the snow that is really there. Only the bridge's own Visual can
# carry a strand across open air, so losing half a pane also loses its ink.
const Land := preload("res://scripts/patrol/Relief.gd")
const Glass := preload("res://scripts/patrol/ThinIceSkin.gd")
const Ferry := preload("res://scripts/patrol/FrozenFerryArt.gd")
var banks: Array[PackedVector2Array] = []
var catchment := PackedVector2Array()
var glazed := false


static func dress(hill: Node2D) -> void:
	if hill.route.id not in ["flood_lamp", "spill_ice"] or hill.has_node("GlacialShores"):
		return
	var turn: Dictionary = hill.route.switchback
	var shore := new()
	shore.name = "GlacialShores"
	shore.z_index = -2
	shore.glazed = turn.glaze
	shore.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	shore.catchment = turn.recovery
	# Store the western cliff first on both hairpins, regardless of travel.
	shore.banks.assign([turn.far, turn.near] if turn.side > 0 else [turn.near, turn.far])
	hill.add_child(shore)
	if not turn.glaze:
		return
	var left: Vector2 = shore.banks[0][-1]
	var right: Vector2 = shore.banks[1][0]
	for sheet in hill.get_children():
		if not sheet.is_in_group("fracture_ice") or not sheet.has_node("Visual"):
			continue
		var center: Vector2 = sheet.position - Vector2.DOWN.rotated(sheet.rotation) * 11.0
		if Geometry2D.get_closest_point_to_segment(center, left, right).distance_to(center) > 0.5:
			continue
		var rime := Veil.new()
		rime.name = "TrappedAir"
		rime.width = sheet.span
		rime.position = sheet.visual.polygon[0]
		rime.east = center.x > (right.x + left.x) * 0.5
		sheet.visual.add_child(rime)


func _draw() -> void:
	for i in 2:
		var bed := banks[i]
		var lip := bed[-1 if i == 0 else 0]
		var inward := -1.0 if i == 0 else 1.0
		# Truncated bedding at the dry step. The glazed bank is a rounded,
		# water-worn shoulder instead. No stroke crosses the cut itself.
		_band(bed, lip.x, inward, 214, 1.6, 7.2, Color("#4f90b999"))
		_band(bed, lip.x, inward, 154, 0.1, 3.1, Color("#f2ffffea"))
		if glazed:
			_band(bed, lip.x + inward * 36, inward, 160, 8, 13, Color("#95e1ef9b"))
		else:
			_serac(bed, lip.x, inward, 4, 32, 40 if i == 0 else 31)
			_serac(bed, lip.x, inward, 29, 54, 53 if i == 0 else 64)
			_serac(bed, lip.x, inward, 70, 31, 34)
			Ferry.tracks(self, bed, lip.x + inward * 146, -inward * 137)
	# The same unbroken band of dense ice continues below both crossings.
	# A skier falling from either side can see where the next footing is.
	var run := catchment[-1].x - catchment[0].x
	_band(catchment, catchment[0].x, 1, run, 3, 14, Color("#39688ea6"))
	_band(catchment, catchment[0].x, 1, run, 0.5, 4, Color("#e8ffffdd"))


func _band(bed: PackedVector2Array, start: float, side: float, width: float,
		top: float, depth: float, tint: Color) -> void:
	var rim := PackedVector2Array()
	var base := PackedVector2Array()
	var steps := ceili(width / 9.0)
	for i in steps + 1:
		var t := float(i) / steps
		var at := Land.foot(bed, start + side * t * width)
		var weight := minf(smoothstep(-0.06, 0.23, t), 1.0 - smoothstep(0.64, 1.10, t))
		var crest := at + Vector2.DOWN * (top * weight + 0.15)
		rim.append(crest)
		base.append(crest + Vector2.DOWN * ((depth - top) * (0.86 + 0.14 * cos(at.x * 0.08)) * weight))
	base.reverse()
	draw_colored_polygon(rim + base, tint)


func _serac(bed: PackedVector2Array, lip: float, side: float, inset: float,
		width: float, length: float) -> void:
	# The vertical, fluted termination is visible against both dark ice
	# and sky. Its broad end starts below the snow, inside the real lip.
	var facets := PackedVector2Array()
	var uv := PackedVector2Array()
	for point: Vector2 in [Vector2(0, 0), Vector2(0.38, 0.03), Vector2(1, 0),
			Vector2(0.78, 0.42), Vector2(0.41, 0.83), Vector2(0.24, 1),
			Vector2(0.19, 0.63), Vector2(0.04, 0.41)]:
		var foot := Land.foot(bed, lip + side * (inset + point.x * width))
		facets.append(foot + Vector2.DOWN * (3.5 + length * point.y))
		uv.append(Vector2(0.15 + inset * 0.004 + point.x * 0.18, 0.32 + point.y * 0.41))
	var pale := Color("#addef1")
	var blue := Color("#5793b9")
	draw_polygon(facets, PackedColorArray([pale, pale, blue, blue, blue, pale, pale, blue]), uv, Glass.GLASS)
	draw_colored_polygon(PackedVector2Array([facets[0], facets[1], facets[5], facets[6]]), Color("#b4edff69"))
	draw_polyline_colors(PackedVector2Array([facets[0], facets[7], facets[6], facets[5]]),
			PackedColorArray([Color("#ecffff26"), Color("#eaffffad"), Color("#bdf4ffb5"), Color("#edffff68")]), 1.3, true)


class Veil extends Node2D:
	var width: float
	var east: bool

	func _draw() -> void:
		# Air trapped just under the surface. Preserve the block's own
		# dark, growing impact cracks and the space at a broken joint.
		var wash := PackedVector2Array([Vector2(0, 0), Vector2(width, 0),
				Vector2(width, 7), Vector2(width * 0.7, 10), Vector2(width * 0.32, 6), Vector2(0, 9)])
		draw_colored_polygon(wash, Color("#70dfd88e"))
		draw_line(Vector2(0, 0.8), Vector2(width, 0.8), Color("#dbfff5e8"), 1.4, true)
		# Long, shallow fissures from opposite edges make the fracture
		# legible even in silhouette. Keep them inside this one slab.
		if east:
			_thread([0.16,0, 0.32,7, 0.30,12, 0.48,18])
			_thread([0.32,7, 0.43,4, 0.56,5], true)
			_thread([0.87,1, 0.73,7, 0.71,11, 0.59,16], true)
		else:
			_thread([0.08,15, 0.21,11, 0.23,6, 0.31,1], true)
			_thread([0.84,0, 0.63,6, 0.68,11, 0.51,19])
			_thread([0.63,6, 0.52,7, 0.41,3], true)
		for i in 5:
			var x := (0.55 + 0.37 * sin(i * 1.92)) if east else (0.38 + 0.28 * cos(i * 2.53))
			var at := Vector2(width * x, 8 + 6 * absf(cos(i * 1.34 + x)))
			draw_circle(at, 0.65 + 0.18 * i, Color("#b1f0e9cf"), true, -1.0, true)

	func _thread(coords: Array, faint := false) -> void:
		var line := PackedVector2Array()
		for i in range(0, coords.size(), 2):
			line.append(Vector2(coords[i] * width, coords[i + 1]))
		var colors := PackedColorArray()
		for i in line.size():
			var t := float(i) / (line.size() - 1)
			colors.append(Color("#e2fff6", 0.27 + 0.66 * sin(PI * t)))
		draw_polyline_colors(line, colors, 0.93 if faint else 1.4, true)
