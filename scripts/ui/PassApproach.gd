extends RefCounted
## The village door and first hearth are in sight from the same snowbank.
## Show the approach in pencil until the rider earns permanent survey ink.

const INK := preload("res://scripts/ui/TrailChartInk.gd")
const PATH := "res://scenes/maps/TestMap.tscn"
const YARD := "training_yard"


static func at(map: Node, player: Node2D, survey) -> Dictionary:
	if not is_instance_valid(map) or not is_instance_valid(player) or map.scene_file_path != GameManager.current_room_scene:
		return {}
	var here := player.global_position
	if map.scene_file_path != PATH or GameManager.current_room_id != YARD:
		var id := GameManager.current_room_id
		if not player is CharacterBody2D or not player.is_on_floor() or id.is_empty() \
				or not GameManager.charted_tracks.get(map.scene_file_path, {}).is_empty():
			return {}
		var boot := here + Vector2.DOWN * 24.0
		var camera := player.get_canvas_transform().affine_inverse() * player.get_viewport_rect()
		var window := camera.intersection(Rect2(boot - Vector2(600, 182), Vector2(1200, 364)))
		var snow := INK.PROFILE.footprint(survey, id, boot, window)
		if snow.size() < 2 or snow[-1].x - snow[0].x < 16.0:
			return {}
		return {"edge": snow, "here": here, "landing": GameManager.current_room_name}
	var recorded: Dictionary = GameManager.charted_tracks.get(PATH, {})
	if recorded.size() > 1 or (not recorded.is_empty() and not recorded.has(YARD)) or recorded.get(YARD, {}).has("*"):
		return {}
	var ground := map.get_node("GroundLeft/Shape") as CollisionPolygon2D
	var gate := map.get_node("VillageRoad/VillageGate") as Sprite2D
	var camp := map.get_node("SavePoint1") as Node2D
	var post := map.get_node("PracticePost") as Polygon2D
	var edge := ground.global_transform * ground.polygon
	# The last two corners close the mass below the slope.
	edge.resize(edge.size() - 2)
	if here.x < edge[0].x or here.x > edge[-1].x:
		return {}
	var lit := GameManager.respawn_scene == PATH and is_equal_approx(GameManager.respawn_position.x, camp.global_position.x)
	return {"edge": edge, "gate": gate, "village": gate.global_position.x,
		"post": post, "camp": camp.global_position.x, "here": here, "lit": lit}


static func surface(edge: PackedVector2Array, x: float) -> Vector2:
	for i in range(1, edge.size()):
		if edge[i].x >= x:
			var a := edge[i-1]
			var b := edge[i]
			return Vector2(x, remap(x, a.x, b.x, a.y, b.y))
	return edge[-1]


static func _end(view: Dictionary) -> float:
	if view.has("landing"):
		return view.edge[-1].x
	# Keep the approach and its first rise together. Never follow the surface
	# into the next room or show any of the hidden platforms above it.
	return minf(view.edge[-1].x, maxf(view.camp, view.here.x) + 390.0)


static func _span(view: Dictionary) -> float:
	var length: float = _end(view) - view.edge[0].x
	# Don't magnify a short platform to the width of a whole valley.
	return maxf(length, 1320.0) if view.has("landing") else length


static func limit_pan(view: Dictionary, width: float, zoom: float, pan: Vector2) -> Vector2:
	# At normal scale the gate and the first fire already fit together.
	# At higher magnification slide only through the cropped part of the run.
	var start: float = view.edge[0].x
	var end := _end(view)
	var extra := (width - 176.0) / _span(view) * maxf(0.0, zoom - 1.0)
	return Vector2(clampf(pan.x, (view.here.x - end) * extra, (view.here.x - start) * extra), 0.0)


static func paint(canvas: Control, view: Dictionary, survey, box: Rect2, facing: float,
		small: bool, pan := Vector2.ZERO, zoom := 1.0) -> void:
	var ground: PackedVector2Array = view.edge
	var rider: Vector2 = view.here
	var limit := _end(view)
	var end := 1
	while end < ground.size() and ground[end].x < limit:
		end += 1
	var edge := ground.slice(0, end)
	edge.append(surface(ground, limit))
	var scale := (box.size.x - (34.0 if small else 176.0)) / _span(view) * zoom
	var middle := Vector2(lerpf(edge[0].x, limit, 0.5), rider.y + 24 if view.has("landing") else edge[0].y)
	var centered := middle.lerp(rider + Vector2.DOWN * 24.0, 1.0 - 1.0 / maxf(1.0, zoom))
	var origin := box.get_center() + Vector2.DOWN * (10.0 if small else 32.0) - centered * scale + pan
	var path := PackedVector2Array()
	for vertex in edge:
		path.append(origin + vertex * scale)
	var ice := INK.PROFILE.curved(path, 4.0 if small else 18.0)
	if not small:
		var strata := ice.duplicate()
		for depth in [8, 5, 4]:
			for i in strata.size():
				strata[i].y += depth
			canvas.draw_polyline(strata, Color("#75bace48"), 2.4, true)
	canvas.draw_polyline(ice, INK.PROFILE.SHADE, 5.0 if small else 10.0, true)
	canvas.draw_polyline(ice, Color("#85b0c3"), 2.0 if small else 4.0, true)
	var boot := origin + (rider + Vector2.DOWN * 24.0) * scale
	if view.has("landing"):
		INK.rider(canvas, boot - Vector2.DOWN * (11 if small else 26), facing, 0.78 if small else 1.6)
		return
	var ink := INK.PROFILE.collect(survey, origin, scale, box, PATH, YARD)
	INK.PROFILE.snowline(canvas, ink, small)

	var village := origin + surface(edge, view.village) * scale
	var camp := origin + surface(edge, view.camp) * scale
	var gate: Sprite2D = view.gate
	var width := 22.0 if small else 92.0
	var size := gate.region_rect.size * (width / gate.region_rect.size.x)
	var arch := village
	if absf(boot.x - arch.x) < (22.0 if small else 72.0):
		arch.y = minf(arch.y, boot.y) - (27.0 if small else 62.0)
		canvas.draw_line(arch, village, INK.FADED, 1.4, true)
	canvas.draw_texture_rect_region(gate.texture, Rect2(arch - size * Vector2(0.5, 1), size), gate.region_rect)
	var high := absf(camp.x - boot.x) < (24.0 if small else 72.0)
	var mast := camp
	if high:
		mast.y = minf(camp.y, boot.y) - (27.0 if small else 62.0)
		canvas.draw_line(camp, mast, INK.FADED, 1.4, true)
	var post: Polygon2D = view.post
	var crop := Rect2(post.uv[0], post.uv[2] - post.uv[0])
	var pennant := crop.size * ((28.0 if small else 96.0) / crop.size.y)
	var at_post := mast - pennant * Vector2(0.46, 0.98)
	canvas.draw_texture_rect_region(post.texture, Rect2(at_post, pennant), crop)
	if view.lit:
		var sprite: Rect2 = INK.EMBLEMS.savepoint
		var spark := sprite.size * ((15.0 if small else 38.0) / sprite.size.y)
		var corner := mast + Vector2(pennant.x * 0.15, -spark.y - 1.0)
		canvas.draw_texture_rect_region(INK.SITES, Rect2(corner, spark), sprite)
	if not small:
		_caption(canvas, village, GameManager.AREA_NAMES.EndingVillage, INK.FADED)
		_caption(canvas, camp, "营地", INK.CABLE if view.lit else INK.PROFILE.SNOW)

	INK.rider(canvas, boot - Vector2.DOWN * (11 if small else 26), facing, 0.78 if small else 1.6)


static func _caption(canvas: Control, foot: Vector2, words: String, color: Color) -> void:
	var face := SceneManager.get_ui_font()
	var base := foot + Vector2(-86, 62)
	canvas.draw_string_outline(face, base, words, HORIZONTAL_ALIGNMENT_CENTER, 172, 26, 7, INK.PROFILE.SHADE)
	canvas.draw_string(face, base, words, HORIZONTAL_ALIGNMENT_CENTER, 172, 26, color)
