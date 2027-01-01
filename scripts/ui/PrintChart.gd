extends RefCounted

# A print has two independent impressions. The plate may have been found
# in a different room, so it is never evidence of a visit to either end.
const Span := preload("res://scripts/systems/TrailUnderpass.gd")
const Print := preload("res://scripts/patrol/Afterlight.gd")
const Art := Print.Art
const Goods := Print.Goods
const Timber := preload("res://scripts/patrol/Timber.gd")
const Parcel := preload("res://scripts/ui/ParcelInk.gd")
const Fitting := preload("res://scripts/ui/FittingInk.gd")
const Survey := preload("res://scripts/ui/TerrainSurvey.gd")
const Profile := preload("res://scripts/ui/ProfileInk.gd")
const Yard := preload("res://scripts/patrol/SpurLandmark.gd")
const Gold := Color("#ffc672")
const Water := Color("#86dfde")
const Paper := Color("#102331")

var _scene := ""
var _book_id := 0
var _beds: Array = []
var _sites: Dictionary = {}
var _layers: Dictionary = {}
var _yards: Dictionary = {}


func collect(map: Node) -> void:
	# A door swaps the active hill but keeps the same immutable print runs.
	# Only the geometry is cached. Visibility and ticks always use the live slot.
	var book_id: int = map.book.get_instance_id() if map.has_method("survey_routes") else 0
	if _book_id == book_id and _scene == map.scene_file_path:
		return
	# Snow patches enter and leave this same array at every door.
	_beds = map.get_node("Player").snow_patches if book_id else []
	_book_id = book_id
	_scene = map.scene_file_path
	_sites.clear()
	_layers.clear()
	_yards.clear()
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
	for room in map.book.routes.values():
		if room.has("parcel"):
			var slip := Parcel.site(room, map.book)
			_register(slip)
			if slip.has("cart"):
				_register(slip.cart)
		elif room.has("fold"):
			var bed := Yard.footing(room.fold)
			if not bed.is_empty():
				var toe: Vector2 = room.origin + Yard.Land.foot(bed, room.fold.bearing)
				_yards[room.id] = {"tile":room.fold.tile, "toe":toe, "bed":bed,
					"stamp":"yard/%s:%d:%d" % [room.id, floori(toe.x), floori(toe.y)]}
		var tiers := Yard.Land.tiers(room)
		if not tiers.is_empty():
			_trace_runs(room, tiers)
		Fitting.route_stops(room, _sites)


func landmark(id: String) -> Dictionary:
	if not _yards.has(id) or not GameManager.chart_has_room(_scene, id):
		return {}
	var yard: Dictionary = _yards[id]
	if not GameManager.sighted_places.get(_scene, {}).has(yard.stamp):
		return {}
	return yard if GameManager.chart_shows(_scene, id, yard.toe) else {}


# At the clock, a single survey cell can cover both the valley and the
# ice shelf. Only a grounded pass along the shelf discovers the landmark.
func _passed_yard(hill: Node2D, id: String, seen: Dictionary) -> bool:
	var yard: Dictionary = _yards[id]
	var rider: CharacterBody2D = hill.rider
	if seen.has(yard.stamp) or not is_instance_valid(rider) or not rider.is_on_floor() \
			or rider.aboard_balloon or rider.is_traversing_depth() or rider._is_dead:
		return false
	if absf(rider.global_position.x - yard.toe.x) > 160.0 or not GameManager.chart_shows(_scene, id, yard.toe):
		return false
	var boot: Vector2 = hill.to_local(rider.global_position + Vector2.DOWN * 24)
	var bed: PackedVector2Array = yard.bed
	return boot.x >= bed[0].x and boot.x <= bed[-1].x and absf(boot.y - Yard.Land.foot(bed, boot.x).y) < 9.0


# Paint scenery below the snowline, without a task ring or a hit target.
func draw_landmark(canvas: Control, id: String, offset: Vector2, scale: float, plot: Rect2, skier: Vector2) -> void:
	var yard := landmark(id)
	if yard.is_empty():
		return
	var tile: int = yard.tile
	var toe: Vector2 = offset + yard.toe * scale
	var crop := Yard.region(tile)
	var height := clampf(Yard.HEIGHTS[tile] * scale, 58.0, 100.0)
	var size := crop.size * (height / crop.size.y)
	var frame := Rect2(toe - size * Vector2(0.5, 0.96), size)
	if frame.position.y < 60.0 or not plot.grow(-2).encloses(frame):
		return
	var tint := Color(0.95, 1.0, 1.0, 0.92)
	if skier.is_finite():
		tint.a = lerpf(0.17, tint.a, smoothstep(0.37, 1.1, frame.get_center().distance_to(skier) / height))
	canvas.draw_texture_rect_region(Yard.YARDS[floori(tile / 6.0)], frame, crop, tint)


func _register(site: Dictionary) -> void:
	if not _sites.has(site.room):
		var sites: Array[Dictionary] = []
		_sites[site.room] = sites
	_sites[site.room].append(site)


func _trace_runs(room: Dictionary, runs: Array) -> void:
	# Survey each individual rail through the same cell clipping as the
	# white snowline. A notch or a blank patch must break both strokes.
	var rails: Array[Dictionary] = []
	for run: PackedVector2Array in runs:
		var line := Transform2D(0, room.origin) * run
		var survey := Survey.new()
		var rows := []
		for k in range(1, line.size()):
			rows.append([line[k - 1], line[k], false])
		survey.runs[room.id] = rows
		var tile := -1
		for deck: Dictionary in room.decks:
			if deck.surface == run:
				tile = deck.tile
				break
		var width := line[-1].x - line[0].x
		var span := width / maxi(1, ceili(width / Span.BAY_WIDTH))
		rails.append({"survey":survey, "left":line[0].x, "right":line[-1].x, "tile":tile, "span":span})
	_layers[room.id] = rails


static func _done(site: Dictionary) -> bool:
	return GameManager.has_story_flag(site.flag) or (site.has("pair") and GameManager.has_story_flag(site.pair))


# Reuse the real item's reach check. A jump overhead, skiing directly
# below, an old whole-room map or a glimpse through the lens cannot stamp it.
func encounter(map: Node, id: String) -> bool:
	if (not _sites.has(id) and not _yards.has(id)) or GameManager.current_room_scene != _scene \
			or GameManager.current_room_id != id or map.scene_file_path != _scene \
			or not GameManager.chart_has_room(_scene, id):
		return false
	var host: Node = map.active if _book_id else map
	if not is_instance_valid(host) or (_book_id and host.route.id != id):
		return false
	var seen: Dictionary = GameManager.sighted_places.get(_scene, {})
	if _yards.has(id) and _passed_yard(host, id, seen):
		seen[_yards[id].stamp] = true
		GameManager.sighted_places[_scene] = seen
		return true
	if not _sites.has(id):
		return false
	for site in _sites[id]:
		if site.stamp.begins_with("savepoint:") or site.has("via"):
			continue # ChartPlaces owns the camp and passage stamps.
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
		if site.has("transfer"):
			var trip := Parcel.transfer(_scene, site, seen)
			if not trip.is_empty() and GameManager.chart_shows(_scene, id, site.pos):
				result.append(trip)
			continue
		# A visited hatch is useful on the way in. After crossing it the
		# winch is the only place left to fit the pin.
		if site.has("via") and GameManager.is_room_discovered(_scene, site.via):
			continue
		var done := _done(site)
		# A carried piece marks its known destination until fitted. Keep
		# the visit in the slot, never a second copy of the inventory.
		if site.has("supplies"):
			if not done and seen.has(site.stamp) and GameManager.chart_shows(_scene, id, site.pos):
				var tool := Fitting.carried(site)
				if not tool.is_empty():
					result.append(tool)
			continue
		if site.has("part"):
			if done or not GameManager.has_story_flag(site.part) or GameManager.has_story_flag(Fitting.Pack.INSTALLED[site.part]):
				continue
			if site.has("requires") and not GameManager.has_story_flag(site.requires):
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
		# A cross-room caption points at another station. Keep only one
		# stamp on the overview, over the actual hitch or scale.
		sites = sites.filter(func(s): return not s.has("destination"))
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
	# An empty receipt has no known working point yet. In particular the
	# rack that issued it is no longer the place to go.
	if sites[0].has("targets"):
		return Vector2.INF if sites[0].targets.is_empty() else sites[0].targets[0]
	if sites.size() == 2 and sites[0].done != sites[1].done:
		return sites[1].pos if sites[0].done else sites[0].pos
	return (sites.front().pos + sites.back().pos) * 0.5


static func _points(site: Dictionary) -> PackedVector2Array:
	return site.targets if site.has("targets") else PackedVector2Array([site.pos])


func is_target(id: String, point: Vector2) -> bool:
	for site in known(id):
		if not site.done and point in _points(site):
			return true
	return false


# Keep a lone stamp as a landmark on the way back from a gate.
# Once both ends are known, leave finished impressions to the album
# and the overview. Never point to the location of an unseen partner.
func directions(id: String) -> Array[Dictionary]:
	var sites := known(id)
	if sites.size() < 2:
		return sites
	return sites.filter(func(site): return not site.has("pair") or not site.done)


func add_markers(markers: Array[Dictionary], id: String, offset: Vector2, scale: float,
		plot: Rect2, small: bool, focus := Vector2.INF) -> void:
	for site in directions(id):
		for point in _points(site):
			var toe := offset + point * scale
			if not plot.has_point(toe):
				continue
			if site.has("via"):
				# Use the opening itself, never a second marker beside it.
				for mark in markers:
					if mark.has("front") and mark.point.key == site.stamp:
						mark.socket = site.icon
						mark.selected = point == focus
						break
				continue
			var anchor := toe + Vector2.UP * (13 if small else 24)
			anchor.y = maxf(anchor.y, plot.position.y)
			markers.append({"toe":toe, "anchor":anchor, "address":point, "selected":point == focus,
				"kind":site.flag, "impression":site, "priority":95 if point == focus else 73})


func layers(id: String, boot: Vector2, offset: Vector2, scale: float, clip: Rect2) -> Array[Dictionary]:
	var lines: Array[Dictionary] = []
	if not _layers.has(id) or not GameManager.chart_has_room(_scene, id):
		return lines
	var foot := offset + boot * scale
	var strokes: Array[PackedVector2Array] = []
	for rail in _layers[id]:
		if offset.x + rail.left * scale > clip.end.x or offset.x + rail.right * scale < clip.position.x:
			continue
		for line in Profile.collect(rail.survey, offset, scale, clip, _scene, id):
			strokes.append(line)
			lines.append({"stroke":line, "tile":rail.tile,
					"left":offset.x + rail.left * scale, "span":rail.span * scale})
	var active := Profile.supporting_run(strokes, foot, scale)
	for tier in lines:
		tier.active = tier.stroke == active
	return lines


# Balance the visible climb around the rider, including a valley floor
# below the shelves. Keep this shift in world units across zoom steps.
func elevation(id: String, runs: Array, center: Vector2, extent: Vector2) -> float:
	if not _layers.has(id):
		return center.y
	var reach := Rect2(center - extent * 0.5, extent)
	var top := center.y
	var low := center.y
	for run in runs:
		if run[2]:
			continue
		var span := Survey.clip_interval(run[0], run[1], reach)
		if span.x >= span.y:
			continue
		var a := lerpf(run[0].y, run[1].y, span.x)
		var b := lerpf(run[0].y, run[1].y, span.y)
		top = minf(top, minf(a, b))
		low = maxf(low, maxf(a, b))
	return move_toward(center.y, (top + low) * 0.5, extent.y * 0.15)


# Sample the same bays as the bridge in the world. Only paint a thin
# strip below each surveyed segment. Holes and unseen banks stay open.
static func _illustrate(canvas: Control, tier: Dictionary, clip: Rect2, scale: float) -> void:
	var tile: int = tier.tile
	if tile < 0 or tier.span <= 0.0 or scale <= 0.2:
		return
	var line: PackedVector2Array = tier.stroke
	var origin: float = tier.left
	var span: float = tier.span
	var depth := minf(54.0 * scale, 39.0)
	var texture: Texture2D = Span.SOURCES[tile]
	var cut: Rect2 = Span.TILES[tile]
	var margin: float = Span.MORTAR[tile] * cut.size.x
	cut.position.x += margin
	cut.size.x -= margin * 2.0
	cut.position.y += cut.size.y * 0.05
	cut.size.y *= 0.34
	var tint := Color(0.77, 0.86, 0.98, 0.94 * smoothstep(0.2, 0.28, scale))
	var fade := Color(0.45, 0.59, 0.76, 0.0)
	var colors := PackedColorArray([tint, tint, fade, fade])
	var size := texture.get_size()
	var top := Vector2.DOWN * 5.0
	var foot := Vector2.DOWN * depth
	var down := Vector2.DOWN * cut.size.y
	for i in range(1, line.size()):
		var a := line[i - 1]
		var b := line[i]
		if b.x <= a.x or minf(a.y, b.y) > clip.end.y - top.y:
			continue
		var left := (a.x - origin) / span
		var right := (b.x - origin) / span
		for bay in range(floori(left), ceili(right)):
			var u := maxf(left, bay)
			var v := minf(right, bay + 1)
			if (v - u) * span < 0.02:
				continue
			var p := a.lerp(b, inverse_lerp(left, right, u))
			var q := a.lerp(b, inverse_lerp(left, right, v))
			var shape := PackedVector2Array([p + top, q + top, q + foot, p + foot])
			u -= bay
			v -= bay
			if bay % 2 == 1 and not Span.COLUMNS.has(tile):
				u = 1.0 - u
				v = 1.0 - v
			var start := cut.position + Vector2.RIGHT * u * cut.size.x
			var end := cut.position + Vector2.RIGHT * v * cut.size.x
			var uv := PackedVector2Array([start / size, end / size, (end + down) / size, (start + down) / size])
			canvas.draw_polygon(shape, colors, uv, texture)


func trace(canvas: Control, id: String, boot: Vector2, offset: Vector2, scale: float,
		clip: Rect2, trails: Array) -> void:
	var small := clip.size.x < 500 or scale < Profile.FINE_SCALE
	var lit := false
	var shelves := layers(id, boot, offset, scale, clip)
	if not small:
		for tier in shelves:
			if tier.stroke[-1].x - tier.stroke[0].x >= 9:
				_illustrate(canvas, tier, clip, scale)
		if id == GameManager.current_room_id and _scene == GameManager.current_room_scene:
			Profile.snow_beds(canvas, _beds, trails, offset, scale)
	for tier in shelves:
		var line: PackedVector2Array = tier.stroke
		var length := line[-1].x - line[0].x
		if length < (3 if small else 9):
			continue
		var color := Gold if tier.active else Water
		var width := (2.8 if tier.active else 1.6) if small else (4.2 if tier.active else 2.6)
		canvas.draw_polyline(Profile.curved(line, 5 if small else 15), color, width, true)
		lit = lit or tier.active
	if lit or not boot.is_finite():
		return
	# After a fall the lower snow is often a continuous valley floor.
	# Light only the local contact, not an entire kilometre of road.
	var foot := offset + boot * scale
	var line := landing(trails, foot, scale, small)
	if line.is_empty():
		return
	var colors := PackedColorArray()
	var radius := 62.0 if small else 185.0
	for point in line:
		var opacity := 1.0 - smoothstep(0.54, 1.0, absf(point.x - foot.x) / radius)
		colors.append(Color(Gold, opacity))
	canvas.draw_polyline_colors(line, colors, 2.8 if small else 4.2, true)


# Use only clipped, surveyed snow. An open seam, a second patch in fog
# or the skier passing overhead must never acquire a new stroke.
static func landing(trails: Array, foot: Vector2, scale: float, small: bool) -> PackedVector2Array:
	if trails.size() < 2 or not foot.is_finite():
		return PackedVector2Array()
	var floor_line := Profile.supporting_run(trails, foot, scale)
	if floor_line.is_empty():
		return floor_line
	var radius := 62.0 if small else 185.0
	# Test the whole visible fork. Its closest point can be the joint
	# itself even when the two paths separate within a ski length.
	var extent := Vector2(1.0, 1.2) * radius
	var nearby := Rect2(foot - extent, extent * 2.0)
	var other := false
	for line: PackedVector2Array in trails:
		if line == floor_line or line[0].x > nearby.end.x or line[-1].x < nearby.position.x:
			continue
		for i in range(1, line.size()):
			var a := line[i - 1]
			var b := line[i]
			var span := Survey.clip_interval(a, b, nearby)
			if span.x >= span.y:
				continue
			var start := absf(lerpf(a.y, b.y, span.x) - foot.y)
			var end := absf(lerpf(a.y, b.y, span.y) - foot.y)
			if maxf(start, end) > 28.0 * scale:
				other = true
				break
		if other:
			break
	var light := PackedVector2Array()
	if not other:
		return light
	var stroke := Profile.curved(floor_line, 5 if small else 15)
	for i in range(1, stroke.size()):
		var a := stroke[i - 1]
		var b := stroke[i]
		if b.x < foot.x - radius or a.x > foot.x + radius:
			continue
		if light.is_empty():
			light.append(a)
		# Long straight spans need interior samples for the two soft ends.
		for f in [-1.0, -0.54, 0.54, 1.0]:
			var x: float = foot.x + f * radius
			if x > a.x and x < b.x:
				light.append(Vector2(x, remap(x, a.x, b.x, a.y, b.y)))
		light.append(b)
	return light


static func symbol(canvas: Control, site: Dictionary, p: Vector2, diameter: float) -> void:
	var ink := Water if site.tool else Gold
	var radius := diameter * 0.47
	canvas.draw_circle(p, radius, Paper, true, -1, true)
	canvas.draw_circle(p, radius, ink, false, 1.35, true)
	var crop: Rect2
	var sheet: Texture2D = Art.SHEET
	if site.has("show_brake"):
		crop = Timber.CUTS[Timber.BRAKE]
		sheet = Timber.SHEET
	elif site.has("icon"):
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
	var fill := 0.83 if site.has("icon") else 0.73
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


func caption(canvas: Control, font: Font, id: String, start: Vector2) -> Array[Dictionary]:
	const SIZE := 22
	var links: Array[Dictionary] = []
	for site in directions(id):
		if site.has("pair") and site.done:
			continue
		var title: String
		if site.has("part") or site.has("transfer"):
			title = site.label
		elif site.has("parcel"):
			title = Parcel.caption(site)
		else:
			title = Print.JOBS[site.index].work if site.tool else Print.JOBS[site.index].find
		symbol(canvas, site, start + Vector2(16, -8), 32.0)
		var at := start + Vector2(40, 0)
		canvas.draw_string_outline(font, at, title, HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE, 5, Paper)
		canvas.draw_string(font, at, title, HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE, Profile.SNOW)
		var width := font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE).x
		# The caption and the stamp use identical coordinates. In particular
		# a receipt with no visited work site must have no clickable address.
		var points := _points(site)
		if not site.done and (not points.is_empty() or site.has("destination")):
			var rect := Rect2(start - Vector2(6, 32), Vector2(54 + width, 47))
			links.append({"room":id, "rect":rect, "points":points, "destination":site.get("destination", {})})
			var tint := Water if site.tool else Gold
			var base := at + Vector2(0, 8)
			canvas.draw_line(base, base + Vector2(width, 0), Color(tint, 0.7), 1.4, true)
		start.x += 62.0 + width
	return links
