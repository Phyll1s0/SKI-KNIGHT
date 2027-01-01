extends RefCounted

const SHEET := preload("res://assets/generated/foregrounds/root_arch.png")
const TRUNK := [Vector2(1,1), Vector2(748,1), Vector2(748,234), Vector2(800,314), Vector2(800,574),
		Vector2(758,630), Vector2(758,1022), Vector2(1,1022)]
const Land := preload("res://scripts/patrol/Relief.gd")
const EDGE := [Vector2(755,132), Vector2(813,125), Vector2(855,108), Vector2(913,99),
		Vector2(958,110), Vector2(989,119), Vector2(1037,114), Vector2(1089,132),
		Vector2(1142,129), Vector2(1192,129), Vector2(1236,142), Vector2(1298,140),
		Vector2(1356,146), Vector2(1395,144), Vector2(1440,150), Vector2(1473,143), Vector2(1529,96)]
const FRUIT := Rect2(923,274,420,326)
const DEN := Rect2(762,603,771,388)


# A veil of cold air behind the warm bark separates the three skiable
# limbs from the firs. It follows the grove, not the camera.
static func shade(host: Node2D, center: Vector2, den: Vector2) -> void:
	var veil := Node2D.new()
	veil.z_index = -8
	veil.draw.connect(_woods.bind(veil, center, den))
	host.add_child(veil)


static func _woods(canvas: Node2D, center: Vector2, den: Vector2) -> void:
	const Wash := preload("res://scripts/effects/ReflectedLight.gd")
	Wash.glow(canvas, center + Vector2.UP * 235, Vector2(1280, 841), Color("#2238588f"))
	Wash.glow(canvas, den + Vector2.UP * 68, Vector2(408, 247), Color("#1c365f79"))


static func stem(canvas: Node2D, crown: Vector2, berries: Sprite2D, side: int) -> void:
	# Stay attached to the painted stalk as the fruit swings. The two
	# high groves have a shorter drop. Keep the joint under their snow.
	var tip := berries.transform * Vector2(88, -277)
	var heel := crown + Vector2(side * 28, 16)
	var bow := minf(1.0, maxf(0.18, (tip.y - heel.y) / 63))
	var a := heel + Vector2(side * 19 * bow, 38 * bow)
	var b := tip + Vector2(28, -16 * bow)
	var branch := PackedVector2Array()
	for j in 13:
		branch.append(heel.bezier_interpolate(a, b, tip, j / 12.0))
	var fork := branch[6]
	var split := fork + Vector2(14, 4 + 5 * bow)
	var twig := PackedVector2Array([fork, split, split + Vector2(16, -2), split + Vector2(24, -7)])
	canvas.draw_polyline(twig, Color("#3e2531"), 2.7, true)
	canvas.draw_polyline(twig, Color("#c1753b"), 1.2, true)
	canvas.draw_line(split, split + Vector2(8, 9), Color("#723429"), 1.8, true)
	canvas.draw_circle(twig[-1], 2.4, Color("#f0ac50"), true, -1, true)
	canvas.draw_polyline(branch, Color("#311e27"), 5.1, true)
	for j in range(12):
		var lip := Vector2(-0.6, -0.7)
		var width := lerpf(3.7, 1.6, j / 11.0)
		canvas.draw_line(branch[j] + lip, branch[j+1] + lip, Color("#a45730"), width, true)
	canvas.draw_polyline(branch.slice(1, 5), Color("#e1ad6d"), 1.2, true)


static func tree(host: Node2D, at: Vector2, height: float, way: int) -> Polygon2D:
	var trunk := Polygon2D.new()
	trunk.texture = SHEET
	trunk.uv = PackedVector2Array(TRUNK)
	trunk.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	trunk.polygon = Transform2D(0, -Vector2(383, 953)) * trunk.uv
	trunk.position = at
	trunk.scale = Vector2(way, 1) * height / 953.0
	trunk.z_index = -5
	host.add_child(trunk)
	return trunk


static func piece(host: Node2D, src: Rect2, at: Vector2, width: float, layer: int) -> Sprite2D:
	var art := Sprite2D.new()
	art.texture = SHEET
	art.region_enabled = true
	art.region_rect = src
	art.region_filter_clip_enabled = true
	art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	art.offset.y = -src.size.y * 0.39
	art.position = at
	art.scale = Vector2.ONE * width / src.size.x
	art.z_index = layer
	host.add_child(art)
	return art



# Run the painted snow crest through the physical profile. Only the two
# thin twigs overhang the skiable part. Leave the icicles hanging plumb.
static func limb(host: Node2D, bed: PackedVector2Array, side: int) -> void:
	var branch := Polygon2D.new()
	var vertices := PackedVector2Array()
	var uv := PackedVector2Array()
	var faces := []
	var height := clampf((bed[-1].x - bed[0].x) / 875.0, 0.42, 0.69)
	for mark: Vector2 in EDGE:
		var t := (mark.x - 812.0) / 640
		var x := lerpf(bed[0].x, bed[-1].x, t if side > 0 else 1 - t)
		var crest := Land.foot(bed, x)
		for y in [72, 278]:
			vertices.append(crest + Vector2.DOWN * ((y - mark.y) * height - 1))
			uv.append(Vector2(mark.x, y))
		var n := vertices.size()
		if n > 2:
			faces.append(PackedInt32Array([n-4, n-2, n-1, n-3]))
	branch.polygon = vertices
	branch.polygons = faces
	branch.uv = uv
	branch.texture = SHEET
	branch.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	branch.z_index = -2
	host.add_child(branch)
