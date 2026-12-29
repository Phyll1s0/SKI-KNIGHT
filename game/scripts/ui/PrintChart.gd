extends RefCounted

# A print has two independent impressions. The plate may have been found
# in a different room, so it is never evidence of a visit to either end.
const Print := preload("res://scripts/patrol/Afterlight.gd")
const Art := Print.Art
const Goods := Print.Goods
const Parcel := preload("res://scripts/ui/ParcelInk.gd")
const Fitting := preload("res://scripts/ui/FittingInk.gd")
const Survey := preload("res://scripts/ui/TerrainSurvey.gd")
const Profile := preload("res://scripts/ui/ProfileInk.gd")
const Gold := Color("#ffc672")
const Water := Color("#86dfde")
const Paper := Color("#102331")

var _scene := ""
var _book_id := 0
var _sites: Dictionary = {}
var _layers: Dictionary = {}


func collect(map: Node) -> void:
	# A door swaps the active hill but keeps the same immutable print runs.
	# Only the geometry is cached. Visibility and ticks always use the live slot.
	var book_id: int = map.book.get_instance_id() if map.has_method("survey_routes") else 0
	if _book_id == book_id and _scene == map.scene_file_path:
		return
	_book_id = book_id
	_scene = map.scene_file_path
	_sites.clear()
	_layers.clear()
	if not _book_id:
		Fitting.fixed_stops(map, _sites)
		return
	for index in Art.KEYS.size():
		var room: Dictionary = map.book.routes.get(Art.KEYS[index], {})
		if not room.has("exposure"):
			continue
		var plan: Dictionary = room.exposure
		var key: String = Art.FLAGS[index]
		var sites: Array[Dictionary] = []
		for tool: bool in [true, false]:
			var flag := key + ("_set" if tool else "_found")
			sites.append({"room":room.id, "index":index, "tool":tool,
				"pos":room.origin + (plan.anchor if tool else plan.seat),
				"node":"PrintTool" if tool else "PrintFind", "pair":key,
				"flag":flag, "stamp":"print/" + flag})
		_sites[room.id] = sites
		_trace_runs(room, plan.runs, plan.ways)
	for room in map.book.routes.values():
		if room.has("parcel"):
			var stamp: Array[Dictionary] = [Parcel.site(room)]
			_sites[room.id] = stamp
			_trace_runs(room, room.parcel.runs, room.parcel.ways)
		elif room.has("switchback"):
			var turn: Dictionary = room.switchback
			# Descend the mine in the opposite direction. A recovery
			# bank points back to the wind, never across the broken span.
			# The first hoist shares one rail for near and far.
			var way: int = turn.side if turn.down else -turn.side
			var runs := []
			var ways := []
			for edge: PackedVector2Array in [turn.near, turn.middle, turn.far, turn.recovery]:
				if edge.is_empty() or edge in runs:
					continue
				runs.append(edge)
				ways.append(turn.side if edge == turn.recovery else way)
			_trace_runs(room, runs, ways)
		Fitting.route_stops(room, _sites)


func _trace_runs(room: Dictionary, runs: Array, ways: Array) -> void:
	# Survey each individual rail through the same cell clipping as the
	# white snowline. A notch or a blank patch must break both strokes.
	var rails: Array[Dictionary] = []
	for i in runs.size():
		var line: PackedVector2Array = Transform2D(0, room.origin) * runs[i]
		var survey := Survey.new()
		var rows := []
		for k in range(1, line.size()):
			rows.append([line[k - 1], line[k], false])
		survey.runs[room.id] = rows
		var reach := Vector2(line[0].x, line[-1].x)
		if room.has("parcel"):
			# Keep the runout, but never put a forward arrow past a
			# reversal or beyond the waiting parcel.
			var leg: Array = room.parcel.post.legs[i]
			reach = Vector2(mini(leg[0], leg[1]), maxi(leg[0], leg[1])) + Vector2.ONE * room.origin.x
		rails.append({"survey":survey, "way":ways[i], "left":line[0].x, "right":line[-1].x, "reach":reach})
	_layers[room.id] = rails


static func _done(site: Dictionary) -> bool:
	return GameManager.has_story_flag(site.flag) or (site.has("pair") and GameManager.has_story_flag(site.pair))


# Reuse the real item's reach check. A jump overhead, skiing directly
# below, an old whole-room map or a glimpse through the lens cannot stamp it.
func encounter(map: Node, id: String) -> bool:
	if not _sites.has(id) or GameManager.current_room_scene != _scene \
			or GameManager.current_room_id != id or map.scene_file_path != _scene \
			or not GameManager.chart_has_room(_scene, id):
		return false
	var host: Node = map.active if _book_id else map
	if not is_instance_valid(host) or (_book_id and host.route.id != id):
		return false
	var seen: Dictionary = GameManager.sighted_places.get(_scene, {})
	for site in _sites[id]:
		if site.stamp.begins_with("savepoint:"):
			continue # ChartPlaces owns the camp stamp.
		if site.has("parcel") and Parcel.observe(host, _scene, site, seen):
			GameManager.sighted_places[_scene] = seen
			return true
		# The action itself saves the flag. Never backfill another stamp on
		# arrival in an old slot, or save again after a same-frame interaction.
		if seen.has(site.stamp) or _done(site):
			continue
		var fixture = host.get_node_or_null(site.node)
		if is_instance_valid(fixture) and fixture.is_visible_in_tree() and fixture.can_focus() \
				and GameManager.chart_shows(_scene, id, site.pos):
			seen[site.stamp] = true
			GameManager.sighted_places[_scene] = seen
			return true
	return false


func known(id: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if not _sites.has(id) or not GameManager.chart_has_room(_scene, id):
		return result
	var seen: Dictionary = GameManager.sighted_places.get(_scene, {})
	for site in _sites[id]:
		var done := _done(site)
		# A carried piece marks its known destination until fitted. Keep
		# the visit in the slot, never a second copy of the inventory.
		if site.has("part") and (done or not GameManager.has_story_flag(site.part)):
			continue
		if (done or seen.has(site.stamp)) and GameManager.chart_shows(_scene, id, site.pos):
			var copy: Dictionary = site.duplicate()
			if copy.has("parcel"):
				Parcel.receipt(_scene, copy, done, seen)
			else:
				copy.done = done
			result.append(copy)
	return result


func add_stops(stops: Dictionary) -> void:
	for id: String in _sites:
		var sites := known(id)
		if sites.is_empty():
			continue
		# The station may also carry a service icon or a bookmark.
		if not stops.has(id):
			stops[id] = []
		stops[id].append_array(sites)


func center(id: String) -> Vector2:
	var sites := known(id)
	if sites.is_empty():
		return Vector2.INF
	if sites[0].has("targets") and not sites[0].targets.is_empty():
		return sites[0].targets[0]
	return (sites.front().pos + sites.back().pos) * 0.5


func add_markers(markers: Array[Dictionary], id: String, offset: Vector2, scale: float,
		plot: Rect2, small: bool) -> void:
	for site in known(id):
		var points: PackedVector2Array = site.get("targets", PackedVector2Array([site.pos]))
		for point in points:
			var toe := offset + point * scale
			if not plot.has_point(toe):
				continue
			var anchor := toe + Vector2.UP * (13 if small else 24)
			anchor.y = maxf(anchor.y, plot.position.y)
			markers.append({"toe":toe, "anchor":anchor,
				"kind":site.flag, "impression":site, "priority":73})


func layers(id: String, boot: Vector2, offset: Vector2, scale: float, clip: Rect2) -> Array[Dictionary]:
	var lines: Array[Dictionary] = []
	if not _layers.has(id) or not GameManager.chart_has_room(_scene, id):
		return lines
	var foot := offset + boot * scale
	var finished := false
	if _sites.has(id):
		var site: Dictionary = _sites[id][0]
		finished = site.has("parcel") and _done(site)
	for rail in _layers[id]:
		if offset.x + rail.left * scale > clip.end.x or offset.x + rail.right * scale < clip.position.x:
			continue
		for line in Profile.collect(rail.survey, offset, scale, clip, _scene, id):
			var reach: Vector2 = rail.reach * scale + Vector2.ONE * offset.x
			var left := maxf(reach.x, line[0].x)
			var right := minf(reach.y, line[-1].x)
			lines.append({"stroke":line, "way":0 if finished else rail.way,
				"cut":(left + right) * 0.5 if right - left >= 14 else INF, "active":_underfoot(line, foot, scale)})
	return lines


# Test the clipped stroke, so a second patch beyond an unexplored gap
# cannot identify itself as part of the skier's current shelf.
static func _underfoot(line: PackedVector2Array, foot: Vector2, scale: float) -> bool:
	if not foot.is_finite() or foot.x < line[0].x or foot.x > line[-1].x:
		return false
	for i in range(1, line.size()):
		var a := line[i - 1]
		var b := line[i]
		if b.x >= foot.x:
			return absf(foot.y - remap(foot.x, a.x, b.x, a.y, b.y)) < 9.0 * scale
	return false


func trace(canvas: Control, id: String, boot: Vector2, offset: Vector2, scale: float, clip: Rect2) -> void:
	var small := clip.size.x < 500
	for tier in layers(id, boot, offset, scale, clip):
		var line: PackedVector2Array = tier.stroke
		var length := line[-1].x - line[0].x
		if length < (3 if small else 9):
			continue
		var color := Gold if tier.active else Water
		var width := (2.8 if tier.active else 1.6) if small else (4.2 if tier.active else 2.6)
		canvas.draw_polyline(Profile.curved(line, 5 if small else 15), color, width, true)
		# Put a small directional cut in the ink, never across a gap.
		if tier.way == 0 or not is_finite(tier.cut) or length < (31 if small else 62):
			continue
		var x: float = tier.cut
		for i in range(1, line.size()):
			var a := line[i - 1]
			var b := line[i]
			if b.x < x:
				continue
			var p := Vector2(x, remap(x, a.x, b.x, a.y, b.y))
			var dir := a.direction_to(b) * float(tier.way) * (3.1 if small else 5.6)
			var side := dir.orthogonal()
			var cut := PackedVector2Array([p - dir * 0.52 + side, p + dir * 0.62, p - dir * 0.52 - side])
			canvas.draw_polyline(cut, Paper, 3.6 if small else 5.0, true)
			canvas.draw_polyline(cut, color, 1.6 if small else 2.5, true)
			break


static func symbol(canvas: Control, site: Dictionary, p: Vector2, diameter: float) -> void:
	var ink := Water if site.tool else Gold
	var radius := diameter * 0.47
	canvas.draw_circle(p, radius, Paper, true, -1, true)
	canvas.draw_circle(p, radius, ink, false, 1.35, true)
	var crop: Rect2
	var sheet: Texture2D = Art.SHEET
	if site.has("part"):
		crop = site.icon.region
		sheet = site.icon.atlas
	elif site.has("parcel") or site.tool:
		var piece: int = site.parcel.art if site.has("parcel") else Print.JOBS[site.index].tool
		if piece == Goods.SAIL:
			piece = Goods.FAN
		crop = Goods.DETAIL[piece]
		sheet = Goods.WIND if piece >= Goods.FAN else Goods.IMAGE
	else:
		crop = Art.CUTS[site.index]
	var fill := 0.83 if site.has("part") else 0.73
	var size := crop.size * (diameter * fill / maxf(crop.size.x, crop.size.y))
	canvas.draw_texture_rect_region(sheet, Rect2(p - size * 0.5, size), crop)
	if site.done:
		var foot := p + Vector2(0.72, 0.62) * radius
		var r := radius * 0.44
		canvas.draw_circle(foot, r + 1, Paper, true, -1, true)
		canvas.draw_circle(foot, r, ink, true, -1, true)
		var tick := PackedVector2Array([foot + Vector2(-0.58, 0) * r, foot + Vector2(-0.16, 0.38) * r,
			foot + Vector2(0.55, -0.42) * r])
		canvas.draw_polyline(tick, Paper, maxf(1.5, r * 0.34), true)


static func leader(canvas: Control, mark: Dictionary, small: bool) -> void:
	var color := Water if mark.impression.tool else Gold
	canvas.draw_line(mark.toe, mark.position, Paper, 3.2, true)
	canvas.draw_line(mark.toe, mark.position, color, 1.35, true)
	canvas.draw_circle(mark.toe, 2.7 if small else 4.0, Paper, true, -1, true)
	canvas.draw_circle(mark.toe, 1.5 if small else 2.6, color, true, -1, true)


func caption(canvas: Control, font: Font, id: String, start: Vector2, offset: Vector2, scale: float) -> void:
	const SIZE := 22
	for site in known(id):
		var title: String
		if site.has("part"):
			title = site.label
		elif site.has("parcel"):
			title = Parcel.caption(site)
		else:
			title = Print.JOBS[site.index].work if site.tool else Art.TITLES[site.index]
		symbol(canvas, site, start + Vector2(16, -8), 32.0)
		var at := start + Vector2(40, 0)
		canvas.draw_string_outline(font, at, title, HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE, 5, Paper)
		canvas.draw_string(font, at, title, HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE, Profile.SNOW)
		start.x += 62.0 + font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE).x
		if site.has("part"):
			Fitting.bearing(canvas, start + Vector2(0, -8), offset + site.pos * scale)
			start.x += 28.0
