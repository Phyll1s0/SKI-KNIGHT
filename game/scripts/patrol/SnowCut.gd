extends RefCounted

# A painting follows the *same* contact profile as both skis. Each cross-section
# has a crisp edge, an opaque face and a translucent foot in the parent snow.
const Land := preload("res://scripts/patrol/Relief.gd")
const BEDS := preload("res://assets/generated/terrain/snow_beds.webp")
const LIPS := preload("res://assets/generated/terrain/snow_lips.webp")
const BANDS := [Vector2(4,201), Vector2(209,405), Vector2(414,610), Vector2(619,813), Vector2(821,1019)]
const EDGES := [
	Rect2(30,77,706,160), Rect2(802,81,704,155),
	Rect2(22,333,710,153), Rect2(794,332,720,154),
	Rect2(24,567,676,158), Rect2(795,578,717,146),
]
const DEPTH := [110.0, 141.0, 58.0, 119.0, 107.0]
const TINT := [Color("#f5faff"), Color("#c4edff"), Color("#fff1dc"), Color("#deddee"), Color("#c7e5ed")]
const EDGE := [Color("#fcfcffff"), Color("#deffffed"), Color("#fff9ecce"),
		Color("#f4f4fa8c"), Color("#cbf7f5c4")]
static var _glaze: ShaderMaterial


static func glaze() -> ShaderMaterial:
	if not _glaze:
		_glaze = ShaderMaterial.new()
		_glaze.shader = preload("res://scripts/effects/SnowBed.gdshader")
	return _glaze


static func paint(patch: Node2D) -> void:
	var kind: int = patch.kind
	var half: float = patch.half_width
	var band: Vector2 = BANDS[kind]
	var samples := maxi(16, ceili(half * 0.20))
	var depth := minf(DEPTH[kind], minf(32.0 if patch.runout else 150.0, half * 0.56))
	var points := PackedVector2Array()
	var coords := PackedVector2Array()
	var tint := PackedColorArray()
	var indices := PackedInt32Array()
	var rim := PackedVector2Array()
	var glint := PackedColorArray()
	var grain := fposmod(patch.position.x * 0.00173, 1.0)
	var repeats := half * 2.0 / (795.0 if kind != patch.TRACK else 605.0)
	var width := minf(half * 0.32, 113.0)
	for i in samples + 1:
		var t := float(i) / samples
		var x := lerpf(-half, half, t)
		var at := Land.foot(patch.bed, patch.position.x + x) - patch.position
		var weight := smoothstep(0.0, width, half - absf(x))
		var wave := sin(x * 0.055 + grain * 9) + 0.52 * cos(x * 0.111)
		var top := 2.0
		match kind:
			patch.POWDER:
				top = 11.5 + wave * 3.9
			patch.SCREE:
				top = 3.6 + wave * 1.9
			patch.SLUSH:
				top = 1.4 + wave * 0.68
		at.y -= weight * top
		rim.append(at)
		glint.append(Color(EDGE[kind], weight * EDGE[kind].a))
		var u := 2.0 + grain + t * repeats
		var height := depth * (0.95 + wave * 0.023) * lerpf(0.55, 1.0, weight)
		for row in 3:
			var v := 0.0 if row == 0 else (0.61 if row == 1 else 1.0)
			points.append(at + Vector2.DOWN * height * v)
			coords.append(Vector2(u, lerpf(band.x, band.y, v) / 1024.0))
			tint.append(Color(TINT[kind], weight * (0.0 if row == 2 else 1.0)))
			if i > 0 and row > 0:
				var j := i * 3 + row
				indices.append_array(PackedInt32Array([j-4, j-1, j, j, j-3, j-4]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_TEX_UV] = coords
	arrays[Mesh.ARRAY_COLOR] = tint
	arrays[Mesh.ARRAY_INDEX] = indices
	# Canvas draw commands retain the RID, not its owner.
	patch.relief = ArrayMesh.new()
	patch.relief.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	patch.draw_mesh(patch.relief, BEDS)
	if kind != patch.POWDER:
		patch.draw_polyline_colors(rim, glint, 2.4 if kind == patch.ICE else 1.6, true)
	if kind == patch.SCREE or (kind == patch.POWDER and not patch.runout):
		var count := maxi(1, floori(half / 159.0))
		for i in count:
			var center := lerpf(-half, half, (i + 0.5) / count)
			var scale := 0.86 + sin(patch.position.x + i * 2.5) * 0.14
			var span := minf(half * 1.65 / count, 235.0) * scale
			var art := (int(patch.position.x) + i) & 1
			if kind == patch.POWDER:
				art += 2
				span *= 0.91
			crest(patch, patch.bed, center, art, span, 1.0)


# Plant the back lip at both ends. Small projecting stones or tussocks
# sit behind the skis and never suggest a second collision surface.
static func crest(node: Node2D, bed: PackedVector2Array, x: float, index: int, width: float, way: float) -> void:
	var src: Rect2 = EDGES[index]
	var pos := node.position.x + x
	var left := Land.foot(bed, pos - width * 0.4)
	var right := Land.foot(bed, pos + width * 0.4)
	var rise := width * src.size.y / src.size.x
	var at := Land.foot(bed, pos) - node.position
	node.draw_set_transform(at, left.angle_to_point(right), Vector2(way, 1.0))
	node.draw_texture_rect_region(LIPS, Rect2(-width * 0.5, 2.0 - rise, width, rise), src, Color("#e5eef9"))
	node.draw_set_transform(Vector2.ZERO)
