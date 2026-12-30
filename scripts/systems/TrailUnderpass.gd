extends RefCounted

const Section := preload("res://scripts/systems/RidgeContour.gd")
const PLATE := preload("res://assets/generated/foregrounds/alpine_underpasses.webp")
const VAULTS := preload("res://assets/generated/foregrounds/winter_vaults.webp")
const CROSSINGS := preload("res://assets/generated/foregrounds/alpine_crossings.webp")
const WORKS := preload("res://assets/generated/foregrounds/compass_works.webp")
const RIME := preload("res://assets/generated/foregrounds/glacier_fringe.webp")
const PIERS := preload("res://assets/generated/foregrounds/valley_piers.webp")
const WORKSHOP := preload("res://assets/generated/foregrounds/wayworks.webp")
enum { GRANITE, TIMBER, ICE, MASONRY, MOON, PRISM, POST, TRESTLE, COMPASS, FOUNDRY, FRINGE,
	LATTICE, ICEBOW }
const BAY_WIDTH := 750.0
const SAMPLE := 16.0
const COLUMNS := {
	ICE: Rect2(4, 44, 360, 950),
	MASONRY: Rect2(373, 31, 379, 963),
	POST: Rect2(373, 31, 379, 963),
	FOUNDRY: Rect2(765, 31, 379, 963),
	MOON: Rect2(1154, 31, 375, 963),
}
const SOURCES := [PLATE, PLATE, PLATE, PLATE, VAULTS, VAULTS, CROSSINGS, CROSSINGS, WORKS, WORKS, RIME,
	WORKSHOP, WORKSHOP]
const TILES := [Rect2(7, 65, 752, 399), Rect2(781, 73, 751, 390),
	Rect2(7, 573, 750, 401), Rect2(777, 568, 753, 407),
	Rect2(8, 67, 1516, 394), Rect2(3, 559, 1529, 410),
	Rect2(3, 96, 881, 686), Rect2(893, 108, 874, 674),
	Rect2(7, 98, 876, 673), Rect2(894, 112, 878, 659), Rect2(0, 295, 2172, 176),
	Rect2(21, 438, 730, 193), Rect2(11, 785, 735, 156)]
# Insets to the opaque masonry; keep the painted outside edge only on
# a free end. Adjacent arches share one continuous pier under the snow.
const MORTAR := [0.082,0.087,0.093,0.038,0.048,0.046,0.066,0.069,0.065,0.052,0.0,0.089,0.083]
const SHADE := [Color("#849ab3"), Color("#91a3bd"), Color("#4b8dbb"), Color("#8399bb"),
	Color("#b8c0df"), Color("#5eaad4"), Color("#97abc6"), Color("#a6b8c8"),
	Color("#b0c6e8"), Color("#96b9cb"), Color("#a4ddf2"), Color("#c0b5c9"), Color("#adbde7")]

# A bay can start above the valley and finish over a shorter intermediate
# shelf. Keep each foot on its own bank and blend only inside the opening.
static func first_bank(roof: PackedVector2Array, valley: PackedVector2Array, shelf: PackedVector2Array) -> PackedVector2Array:
	var left := roof[0].x
	var right := roof[-1].x
	if left > shelf[-1].x or right < shelf[0].x: return valley
	if left >= shelf[0].x and right <= shelf[-1].x: return shelf
	var bank := PackedVector2Array()
	for t in [0.0,0.18,0.82,1.0]:
		var side := left if t<0.5 else right
		var terrain := shelf if side>=shelf[0].x and side<=shelf[-1].x else valley
		var x := lerpf(left,right,t)
		bank.append(Vector2(x,Section.height_at(terrain,x)))
	return bank

# Both banks are in the parent's coordinates. The span is scenery: it never
# changes the ski line, raycasts, or the outline revealed on the map.
static func span(parent: Node2D, tile: int, roof: PackedVector2Array, bed: PackedVector2Array,
		layer := -5, flip := false, joined_left := false, joined_right := false) -> void:
	var bridge := MeshInstance2D.new()
	bridge.name = "RecessedArch"
	var vault := tile in [MOON, PRISM]
	bridge.texture = SOURCES[tile]
	bridge.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	bridge.z_index = layer
	var relief := ShaderMaterial.new()
	relief.shader = preload("res://scripts/effects/Underpass.gdshader")
	bridge.material = relief
	var region: Rect2 = TILES[tile]
	var margin: float = region.size.x * MORTAR[tile]
	var crop_left := joined_right if flip else joined_left
	if crop_left:
		region.position.x += margin
	region.size.x -= margin * (int(joined_left) + int(joined_right))
	var start := roof[0].x
	var width := roof[-1].x - start
	# A lookout can overhang a narrower landing. Keep the lintel full width
	# but bring the feet back onto the surveyed rock, clear of the shaft.
	var landing_left := maxf(start, bed[0].x)
	var landing_right := minf(roof[-1].x, bed[-1].x)
	var count := ceili(width / SAMPLE)
	var vertices := PackedVector2Array()
	var colors := PackedColorArray()
	var coords := PackedVector2Array()
	var faces := PackedInt32Array()
	for i in range(count + 1):
		var t := float(i) / count
		var x := start + width * t
		var top := Section.height_at(roof, x) + (1.0 if vault else 6.0)
		var anchor := lerpf(landing_left, landing_right, t)
		var foot := maxf(top + 8, Section.height_at(bed, anchor) + 10)
		for v: float in [0.0, 0.28, 0.84, 1.0]:
			vertices.append(Vector2(x, top).lerp(Vector2(anchor, foot), v))
			coords.append((region.position + region.size * Vector2(1.0 - t if flip else t, v)) / bridge.texture.get_size())
			var tint: Color = SHADE[tile]
			if tile == FRINGE and v == 0.0: tint.a = 0.0
			colors.append(tint.darkened(0.25 * (1.0 - v)))
		if i > 0:
			for row in 3:
				for corner: int in [0, 4, 1, 1, 4, 5]:
					faces.append((i - 1) * 4 + row + corner)
	var buffers := []
	buffers.resize(Mesh.ARRAY_MAX)
	buffers[Mesh.ARRAY_VERTEX] = vertices
	buffers[Mesh.ARRAY_COLOR] = colors
	buffers[Mesh.ARRAY_TEX_UV] = coords
	buffers[Mesh.ARRAY_INDEX] = faces
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, buffers)
	bridge.mesh = mesh
	parent.add_child(bridge)

# Face an interior joint with a single upright instead of reflecting the
# same hanging cloth, crack or pipe on both sides of the seam. On a steep
# bank only the bottom of the pier should taper; the shaft stays plumb.
static func pier(parent: Node2D, tile: int, ridge: PackedVector2Array, x: float,
		pitch: float, foot_at: Callable) -> void:
	var top := Vector2(x, Section.height_at(ridge, x))
	var low: Vector2 = foot_at.call(top)
	var height := low.y - top.y
	if height < (76.0 if tile == POST else 124.0):
		return
	var half := minf(pitch * 0.143, clampf(height * 0.205, 51.0, 108.0))
	var area: Rect2 = COLUMNS[tile]
	if tile == POST:
		# The low postal arches only expose the plinth. Crop from the foot
		# so a whole tower is never squeezed between two close ski lines.
		var visible := minf(area.size.y, area.size.x * height / (half * 2.0))
		area.position.y = area.end.y - visible
		area.size.y = visible
	var post := Polygon2D.new()
	post.name = "ValleyPier"
	post.texture = PIERS
	post.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	post.z_index = -5
	var mask := PackedVector2Array()
	var uv := PackedVector2Array()
	var cast := PackedColorArray()
	var indices: Array[PackedInt32Array] = []
	for i in 9:
		var u := float(i) / 8.0
		var px := x + half * (u * 2.0 - 1.0)
		var sill := Vector2(px, Section.height_at(ridge, px))
		var base: Vector2 = foot_at.call(sill)
		# A short shelf ending in the middle of the footprint would split it.
		if absf(base.y - low.y) > half or base.y - sill.y < 64:
			post.free()
			return
		for v: float in [0.0, 0.25, 0.72, 1.0]:
			var y := lerpf(top.y, low.y, v)
			y = clampf(y, sill.y + 19.0, base.y + 6.0)
			if v == 0.0: y = sill.y + 10.0
			if v == 1.0: y = base.y + 15.0
			mask.append(Vector2(px, y))
			uv.append(area.position + area.size * Vector2(u, v))
			cast.append(SHADE[tile].darkened(0.26 * (1.0 - v)))
		if i > 0:
			for j in 3:
				var a := 4 * (i - 1) + j
				indices.append(PackedInt32Array([a, a + 4, a + 5, a + 1]))
	post.polygon = mask
	post.polygons = indices
	post.uv = uv
	post.vertex_colors = cast
	parent.add_child(post)


# Keep the painted footing on the actual lower run, even where neither
# slope shares a vertex with the bridge above it.
static func beneath(ledge: Node2D, tile: int, left: float, right: float, floor_at: Callable,
		layer: int, flip := false) -> void:
	var roof := PackedVector2Array()
	var bed := PackedVector2Array()
	var pieces := ceili((right-left) / 20.0)
	for i in pieces + 1:
		var x := lerpf(left, right, float(i) / pieces)
		var y: float = ledge.position.y + ledge.surface_y(x - ledge.position.x)
		var foot: float = floor_at.call(x, y)
		if not is_finite(foot): return
		roof.append(Vector2(x, y))
		bed.append(Vector2(x, foot))
	span(ledge.get_parent(), tile, roof, bed, layer, flip)

static func slab_edge(parent: Node2D, name: String) -> PackedVector2Array:
	var slab := parent.get_node(name + "/Col") as CollisionShape2D
	var size: Vector2 = slab.shape.size
	var top := parent.to_local(slab.global_position) - size * 0.5
	var right := top + Vector2.RIGHT * size.x
	return PackedVector2Array([top, right])

static func below_floor(parent: Node2D, name: String, foot_y: float, flip := false) -> void:
	var roof := slab_edge(parent, name)
	span(parent, ICE, roof,
		PackedVector2Array([Vector2(roof[0].x, foot_y), Vector2(roof[1].x, foot_y)]), -6, flip)
