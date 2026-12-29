extends RefCounted
## Trace the visible starting bank in pencil. Actual tracks go on top in ink.
## The drawing has no effect on discoveries, visited sites or save points.

const INK := preload("res://scripts/ui/TrailChartInk.gd")
const PATH := "res://scenes/maps/TestMap.tscn"
const YARD := "training_yard"
const KIT_WIDTH := 52.0
const POCKET_KIT_WIDTH := 25.0


static func at(map: Node, player: Node2D, survey, sites: Array[Dictionary]) -> Dictionary:
	if not is_instance_valid(map) or not is_instance_valid(player) or map.scene_file_path != GameManager.current_room_scene:
		return {}
	var scene := map.scene_file_path
	var id := GameManager.current_room_id
	var recorded: Dictionary = GameManager.charted_tracks.get(scene, {})
	if recorded.size() > 1 or (not recorded.is_empty() and not recorded.has(id)) or recorded.get(id, {}).has("*"):
		return {}
	var here := player.global_position
	if scene != PATH or id != YARD:
		if not player is CharacterBody2D or not player.is_on_floor() or id.is_empty():
			return {}
		var snow := _bank(player, survey, id)
		if snow.size() < 2 or snow[-1].x - snow[0].x < 16.0:
			return {}
		var fixtures := _in_sight(sites, id, snow)
		_fences(map, snow, fixtures)
		if not recorded.is_empty() and not _first_bank(scene, id, here, sites, fixtures, survey):
			return {}
		return {"edge": snow, "here": here, "landing": GameManager.current_room_name,
				"fixtures": fixtures, "scene": scene, "id": id}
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


static func _bank(player: Node2D, survey, id: String) -> PackedVector2Array:
	var boot := player.global_position + Vector2.DOWN * 24.0
	var camera := player.get_canvas_transform().affine_inverse() * player.get_viewport_rect()
	var window := camera.intersection(Rect2(boot - Vector2(600, 182), Vector2(1200, 364)))
	return INK.PROFILE.footprint(survey, id, boot, window)


# A medicine lamp is a live hint, never a stamp. Do not send an injured
# rider to a box on a shelf above, across a gap, or behind a closed gate.
static func aid(map: Node, player: Node2D, survey, view: Dictionary) -> Dictionary:
	if not is_instance_valid(map) or not is_instance_valid(player) or not player is CharacterBody2D \
			or GameManager.player_hp <= 0 or GameManager.player_hp >= GameManager.player_max_hp \
			or not player.is_on_floor() or map.scene_file_path != GameManager.current_room_scene:
		return {}
	var id := GameManager.current_room_id
	var snow := PackedVector2Array()
	var nearest := INF
	var kit := {}
	for box in map.get_tree().get_nodes_in_group(&"supply_point"):
		if not map.is_ancestor_of(box) or not box.is_visible_in_tree() or not box.signals_to(player):
			continue
		var prop: Sprite2D = box.prop
		var at := prop.global_position
		var gap := player.global_position.distance_squared_to(at)
		if gap >= nearest or not prop.is_visible_in_tree() or not prop.texture:
			continue
		if snow.is_empty():
			snow = view.edge if view.has("landing") else _bank(player, survey, id)
		if snow.size() < 2 or at.x < snow[0].x or at.x > snow[-1].x:
			continue
		var toe := surface(snow, at.x)
		if absf(toe.y - box.global_position.y) > 48.0:
			continue
		var barriers: Array[Dictionary] = []
		_fences(map, snow, barriers)
		if barriers.any(func(gate): return (gate.toe.x - at.x) * (gate.toe.x - player.global_position.x) < 0):
			continue
		kit = {"toe":toe, "sheet":prop.texture, "crop":_crop(prop), "edge":snow,
				"rider":player.global_position.x, "fixtures":view.get("fixtures", [])}
		nearest = gap
	return kit


# If the rider is on top of the chest, set it beside the skis on the
# same ledge. Avoid shifting it into a gate, a bench or an empty drop.
static func _aid_spot(kit: Dictionary, offset: Vector2, scale: float, small: bool) -> Vector2:
	var width := POCKET_KIT_WIDTH if small else KIT_WIDTH
	var lift := Vector2.UP * width * 0.41
	var home: Vector2 = offset + kit.toe * scale + lift
	var gap := (width + 1.0) / scale
	var margin := width * 0.5 / scale
	var dx: float = kit.toe.x - kit.rider
	if absf(dx) >= gap:
		return home
	var first := -gap if dx < 0.0 else gap
	for side: float in [first, -first]:
		var x: float = kit.rider + side
		if x - margin < kit.edge[0].x or x + margin > kit.edge[-1].x:
			continue
		if kit.fixtures.any(func(f): return absf(f.toe.x - x) < gap):
			continue
		return offset + surface(kit.edge, x) * scale + lift
	return home


static func offer_aid(markers: Array[Dictionary], kit: Dictionary, offset: Vector2,
		scale: float, clip: Rect2, small := false) -> void:
	if kit.is_empty() or not GameManager.chart_shows(GameManager.current_room_scene, GameManager.current_room_id, kit.toe):
		return
	var at: Vector2 = offset + kit.toe * scale
	if clip.has_point(at):
		markers.append({"kind":"aid", "aid":kit, "priority":50, "toe":at,
				"anchor":_aid_spot(kit, offset, scale, small)})


static func paint_aid(canvas: Control, kit: Dictionary, center: Vector2, small: bool) -> void:
	var size: Vector2 = kit.crop.size * ((POCKET_KIT_WIDTH if small else KIT_WIDTH) / kit.crop.size.x)
	canvas.draw_texture_rect_region(kit.sheet, Rect2(center - size * 0.5, size), kit.crop)


# Once a second feature is known, give the ordinary chart its controls back.
# A piece of cable through a fog cell is not yet a working lift.
static func _first_bank(scene: String, id: String, here: Vector2, sites: Array[Dictionary],
		fixtures: Array[Dictionary], survey) -> bool:
	if fixtures.is_empty() or not sites.any(func(site):
		return site.room == id and is_instance_valid(site.node) and site.node.name in [&"Door_west", &"PortalBack"]):
		return false
	for key in GameManager.sighted_places.get(scene, {}):
		if not fixtures.any(func(f): return f.key == key):
			return false
	if not survey.known_winches(scene, id).is_empty():
		return false
	for launch in survey.drafts:
		if survey.known_launch(scene, launch).is_finite():
			return false
	for run in survey.inked_runs(scene, id):
		if run[2]:
			continue
		if maxf(absf(run[0].x - here.x), absf(run[1].x - here.x)) > 680.0:
			return false
	return true


# A locked chapter gate may be closer than the first hearth. It is a
# visible obstruction, not a new point of interest on the survey.
static func _fences(map: Node, snow: PackedVector2Array, marks: Array[Dictionary]) -> void:
	for gate in map.get_tree().get_nodes_in_group(&"ability_gate"):
		if not map.is_ancestor_of(gate) or gate.is_gate_open():
			continue
		var at: Vector2 = gate.global_position
		if at.x < snow[0].x or at.x > snow[-1].x:
			continue
		var foot := surface(snow, at.x)
		if absf(foot.y - at.y) > gate.gate_height * 0.5 + 8.0:
			continue
		var fence := gate.get_node_or_null("TimberSeal") as Sprite2D
		if is_instance_valid(fence) and fence.is_visible_in_tree() and fence.texture:
			marks.append({"toe":foot, "kind":"fence", "key":"", "title":"", "sheet":fence.texture,
					"crop":_crop(fence), "flip":false, "lit":false})


static func _crop(prop: Sprite2D) -> Rect2:
	if prop.region_enabled:
		return prop.region_rect
	var frame := prop.texture.get_size() / Vector2(prop.hframes, prop.vframes)
	return Rect2(Vector2(prop.frame_coords) * frame, frame)


# Only draw the furniture on this continuous, camera-clipped span.
static func _in_sight(sites: Array[Dictionary], id: String, snow: PackedVector2Array) -> Array[Dictionary]:
	var marks: Array[Dictionary] = []
	for site in sites:
		if site.room != id or not is_instance_valid(site.node) or not site.node.is_visible_in_tree():
			continue
		var point: Vector2 = site.pos
		if point.x < snow[0].x or point.x > snow[-1].x:
			continue
		var foot := surface(snow, point.x)
		if absf(foot.y - point.y) > 8.0:
			continue
		var door: Node2D = site.node
		var title := ""
		var sheet: Texture2D
		var crop: Rect2
		var flip := false
		var lit := false
		if door.name == &"Door_west":
			var arch := door.get_node_or_null("RecessedMouth/Lintel") as Polygon2D
			if not is_instance_valid(arch) or not arch.is_visible_in_tree() or arch.uv.is_empty():
				continue
			title = door.connection.name
			sheet = arch.texture
			crop = Rect2(arch.uv[0], arch.uv[-1] - arch.uv[0])
		else:
			if door.name == &"PortalBack":
				title = door.destination_hint()
				if title.is_empty(): continue
			elif site.kind == "savepoint":
				title = "营地"
				lit = GameManager.respawn_scene == GameManager.current_room_scene \
						and is_equal_approx(GameManager.respawn_position.x, point.x)
			elif site.kind != "shop":
				continue
			var prop := door.get_node_or_null("TrailProp") as Sprite2D
			if not is_instance_valid(prop) or not prop.is_visible_in_tree() or not prop.texture:
				continue
			sheet = prop.texture
			flip = prop.flip_h != (prop.global_transform.x.x < 0.0)
			crop = _crop(prop)
		if sheet and crop.has_area():
			marks.append({"toe":foot, "kind":site.kind, "title":title, "sheet":sheet,
					"crop":crop, "key":site.key, "flip":flip, "lit":lit})
	return marks


static func _landmarks(canvas: Control, marks: Array[Dictionary], origin: Vector2, scale: float,
		box: Rect2, boot: Vector2, small: bool) -> void:
	for mark in marks:
		var foot: Vector2 = origin + mark.toe * scale
		var width := 28.0 if small else 104.0
		if mark.kind == "fence":
			width = 14.0 if small else 56.0
		var crop: Rect2 = mark.crop
		var size := crop.size * (width / maxf(crop.size.x, crop.size.y))
		if mark.kind == "fence":
			size.y *= 1.65
		var frame := Rect2(foot - size * Vector2(0.50, 0.96), size)
		if not box.encloses(frame):
			continue
		if mark.flip:
			frame.size.x *= -1
		var fade := smoothstep(width * 0.30, width * 0.68, absf(boot.x - foot.x))
		var opacity := 1.0 if mark.kind == "fence" else lerpf(0.32, 1.0, fade)
		canvas.draw_texture_rect_region(mark.sheet, frame, crop, Color(1.0, 1.0, 1.0, opacity))
		if mark.lit:
			var badge: Rect2 = INK.EMBLEMS.savepoint
			var flame := badge.size * ((14.0 if small else 37.0) / badge.size.y)
			var lamp := foot - Vector2(flame.x * 0.5, size.y + flame.y)
			canvas.draw_texture_rect_region(INK.SITES, Rect2(lamp, flame), badge)
		if not small and not mark.title.is_empty():
			_caption(canvas, foot, mark.title, INK.CABLE if mark.lit else INK.FADED)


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
	if not view.has("landing"):
		return length
	return maxf(length, 990.0 if not view.fixtures.is_empty() else 1320.0)


static func limit_pan(view: Dictionary, width: float, zoom: float, pan: Vector2) -> Vector2:
	# At normal scale the gate and the first fire already fit together.
	# At higher magnification slide only through the cropped part of the run.
	var start: float = view.edge[0].x
	var end := _end(view)
	var extra := (width - 176.0) / _span(view) * maxf(0.0, zoom - 1.0)
	return Vector2(clampf(pan.x, (view.here.x - end) * extra, (view.here.x - start) * extra), 0.0)


static func paint(canvas: Control, view: Dictionary, survey, box: Rect2, facing: float,
		small: bool, pan := Vector2.ZERO, zoom := 1.0, kit := {}) -> void:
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
	if not kit.is_empty():
		var at := _aid_spot(kit, origin, scale, small)
		if box.grow(-13 if small else -26).has_point(at):
			paint_aid(canvas, kit, at, small)
	if view.has("landing"):
		if GameManager.chart_has_room(view.scene, view.id):
			# Cells can graze the next shelf before the rider has even left
			# camp. Only darken the run this approach actually stands on.
			var ink := INK.PROFILE.collect(survey, origin, scale, box, view.scene, view.id)
			INK.PROFILE.snowline(canvas, ink.filter(func(line):
				return INK.PROFILE.underfoot(line, boot, scale)), small)
		_landmarks(canvas, view.fixtures, origin, scale, box, boot, small)
		INK.rider(canvas, boot - Vector2.DOWN * (11 if small else 26), facing, 0.78 if small else 1.6)
		return

	INK.PROFILE.snowline(canvas, INK.PROFILE.collect(survey, origin, scale, box, PATH, YARD), small)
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
