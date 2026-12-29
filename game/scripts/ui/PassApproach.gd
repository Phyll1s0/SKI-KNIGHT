extends RefCounted
## The village door and first hearth are in sight from the same snowbank.
## Show the approach in pencil until the rider earns permanent survey ink.

const INK := preload("res://scripts/ui/TrailChartInk.gd")
const PATH := "res://scenes/maps/TestMap.tscn"
const YARD := "training_yard"


static func at(map: Node, here: Vector2) -> Dictionary:
	if not is_instance_valid(map) or map.scene_file_path != PATH:
		return {}
	var recorded: Dictionary = GameManager.charted_tracks.get(PATH, {})
	if recorded.size() > 1 or (not recorded.is_empty() and not recorded.has(YARD)) or recorded.get(YARD, {}).has("*"):
		return {}
	if GameManager.current_room_scene != PATH or GameManager.current_room_id != YARD:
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


static func paint(canvas: Control, view: Dictionary, survey, box: Rect2, facing: float,
		small: bool, pan := Vector2.ZERO, zoom := 1.0) -> void:
	var ground: PackedVector2Array = view.edge
	var rider: Vector2 = view.here
	# Keep the approach and its first rise together. Never follow the surface
	# into the next room or show any of the hidden platforms above it.
	var limit := minf(ground[-1].x, maxf(view.camp + 390.0, rider.x + 390.0))
	var end := 1
	while end < ground.size() and ground[end].x < limit:
		end += 1
	var edge := ground.slice(0, end)
	edge.append(surface(ground, limit))
	var scale := (box.size.x - (34.0 if small else 176.0)) / (limit - edge[0].x) * zoom
	var middle := Vector2(lerpf(edge[0].x, limit, 0.5), edge[0].y)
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
	var ink := INK.PROFILE.collect(survey, origin, scale, box, PATH, YARD)
	INK.PROFILE.snowline(canvas, ink, small)

	var boot := origin + (rider + Vector2.DOWN * 24.0) * scale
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

	var goal: float = limit if (view.lit and rider.x > view.camp - 95.0) or rider.x >= view.camp else view.camp
	if (goal - rider.x) * scale > (44.0 if small else 117.0):
		var cue := surface(edge, lerpf(rider.x, goal, 0.55))
		var tip := origin + cue * scale - Vector2.DOWN * (10 if small else 26)
		var r := 4.0 if small else 8.0
		for step in 2:
			var head := tip + Vector2.RIGHT * r * (1.5 * step - 0.75)
			canvas.draw_polyline(PackedVector2Array([head + Vector2(-r, -r), head, head + Vector2(-r, r)]),
				INK.CABLE, 2.0 if small else 3.5, true)
	INK.rider(canvas, boot - Vector2.DOWN * (11 if small else 26), facing, 0.78 if small else 1.6)


static func _caption(canvas: Control, foot: Vector2, words: String, color: Color) -> void:
	var face := SceneManager.get_ui_font()
	var base := foot + Vector2(-86, 62)
	canvas.draw_string_outline(face, base, words, HORIZONTAL_ALIGNMENT_CENTER, 172, 26, 7, INK.PROFILE.SHADE)
	canvas.draw_string(face, base, words, HORIZONTAL_ALIGNMENT_CENTER, 172, 26, color)
