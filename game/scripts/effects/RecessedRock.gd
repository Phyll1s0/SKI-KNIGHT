extends Polygon2D

# Keep the dark opening on its threshold; only the moraine on either side follows the piste.
func fit(mouth: Sprite2D) -> void:
	texture = mouth.texture
	var cell := texture.get_size() / Vector2(mouth.hframes, mouth.vframes)
	var origin := mouth.offset
	var tile := Vector2(mouth.frame_coords) * cell
	var points := PackedVector2Array()
	var texels := PackedVector2Array()
	var colors := PackedColorArray()
	var faces: Array[PackedInt32Array] = []
	var space := get_world_2d().direct_space_state
	var albedo := Color("#cfebf3") if mouth.frame == 0 else Color("#f1e9e3")
	if mouth.vframes > 1: albedo = Color.WHITE
	for i in 25:
		var t := i / 24.0
		var x := origin.x + cell.x * t
		var at := mouth.to_global(Vector2(x, 0.0))
		var ray := PhysicsRayQueryParameters2D.create(at + Vector2.UP * 64, at + Vector2.DOWN * 108, 1)
		var hit := space.intersect_ray(ray)
		var bend := 0.0
		if not hit.is_empty() and hit.normal.y < -0.45:
			bend = clampf(mouth.to_local(hit.position).y, -98.0, 135.0)
		bend *= smoothstep(0.22, 0.78, absf(t * 2.0 - 1.0))
		var fade := smoothstep(0.026, 0.17, minf(t, 1.0 - t))
		for v in [0.0, 1.0]:
			points.append(Vector2(x, origin.y + cell.y * v + bend))
			texels.append(tile + Vector2(t, v) * cell)
			colors.append(Color(albedo, fade))
		if i > 0:
			var n := 2 * i
			faces.append(PackedInt32Array([n - 2, n, n + 1, n - 1]))
	polygon = points
	uv = texels
	vertex_colors = colors
	polygons = faces
