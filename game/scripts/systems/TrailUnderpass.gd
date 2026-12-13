extends RefCounted

const Section := preload("res://scripts/systems/RidgeContour.gd")
const PLATE := preload("res://assets/generated/foregrounds/alpine_underpasses.webp")
const VAULTS := preload("res://assets/generated/foregrounds/winter_vaults.webp")
enum { GRANITE, TIMBER, ICE, MASONRY, MOON, PRISM }
const TILES := [Rect2(7, 65, 752, 399), Rect2(781, 73, 751, 390),
	Rect2(7, 573, 750, 401), Rect2(777, 568, 753, 407),
	Rect2(8, 67, 1516, 394), Rect2(3, 559, 1529, 410)]
const SHADE := [Color("#849ab3"), Color("#91a3bd"), Color("#4b8dbb"), Color("#8399bb"),
	Color("#b8c0df"), Color("#5eaad4")]

# Both banks are in the parent's coordinates. The span is scenery: it never
# changes the ski line, raycasts, or the outline revealed on the map.
static func span(parent: Node2D, tile: int, roof: PackedVector2Array, bed: PackedVector2Array,
		layer := -5, flip := false) -> void:
	var bridge := MeshInstance2D.new()
	bridge.name = "RecessedArch"
	var vault := tile in [MOON, PRISM]
	bridge.texture = VAULTS if vault else PLATE
	bridge.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	bridge.z_index = layer
	var relief := ShaderMaterial.new()
	relief.shader = preload("res://scripts/effects/Underpass.gdshader")
	bridge.material = relief
	var region: Rect2 = TILES[tile]
	var start := roof[0].x
	var width := roof[-1].x - start
	# A lookout can overhang a narrower landing. Keep the lintel full width
	# but bring the feet back onto the surveyed rock, clear of the shaft.
	var landing_left := maxf(start, bed[0].x)
	var landing_right := minf(roof[-1].x, bed[-1].x)
	var count := ceili(width / 16.0)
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

static func below_floor(parent: Node2D, name: String, foot_y: float, flip := false) -> void:
	var slab := parent.get_node(name + "/Col") as CollisionShape2D
	var size: Vector2 = slab.shape.size
	var top := parent.to_local(slab.global_position) - size * 0.5
	var right := top + Vector2.RIGHT * size.x
	span(parent, ICE, PackedVector2Array([top, right]),
		PackedVector2Array([Vector2(top.x, foot_y), Vector2(right.x, foot_y)]), -6, flip)
