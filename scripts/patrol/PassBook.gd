extends RefCounted

const Land := preload("res://scripts/patrol/Relief.gd")
const District := preload("res://scripts/patrol/SnowDistricts.gd")
const Spans := preload("res://scripts/systems/TrailUnderpass.gd")
const Parts := preload("res://scripts/systems/TrailRelics.gd")

# A bend is a combination of topography and an activity, not a tile.
enum {
	CARVE,
	FLOAT,
	SPUR,
	POSTS,
	SWITCHBACK,
	FIR,
	OVERLOOK,
	BRIDGE,
	RUSH,
	SHEPHERD,
	DIVE,
	GUST,
	STAMP,
	DRUM,
	TRAVERSE,
	FLUE,
	TRESTLE,
	TORCH,
	HEADWIND,
	WINCH,
	GLIDE,
	HANDOFF,
	CREST,
	COVE,
	FORK,
	DROP,
	TUNING,
	FIELD_HOLLOW,
	FIELD_CLIMB,
	FIELD_BENCH,
	COAST,
	CORNICE_DRIFT
}

const STOP_SHIFT := 53.0
const LEFT := -1
const RIGHT := -2
const MAIN := 0
const SIDE := 1
const HIDDEN := 2
const DESCENT := 3

var routes := {}
var chapter: int
var parent_map: String
var first: String
var interchange: String
var last: String
var title: String
var summit_flag: String
var home_link: String
var completed: String
var artwork: Array[String] = []
var tile := 0
var collectables := {}
var crossings: Array[Dictionary] = []
var former_widths := {}


# These rooms were shortened before their first bend was regraded. A skier
# or dropped kit resting on that intermediate snow already uses today's x.
const PREVIOUS_APPROACH := {
	"tube_neck": Land.KNEE, "press_gate": Land.FAN, "stop_box": Land.BELL,
	"last_cart": Land.KNEE, "pale_scale": Land.KNEE, "copper_arc": Land.WEIR,
}


func _on_previous_grade(room: Dictionary, at: Vector2) -> bool:
	for sill in room.get("old_sills", []):
		if absf(at.x - sill.x) > sill.width:
			continue
		var gap := Land.foot(sill.surface, at.x).y - at.y
		if gap >= 20 and gap < 80:
			return true
	for section: Dictionary in room.sections:
		if at.x < section.start or at.x > section.start + section.length:
			continue
		var old: int = Land.PRIOR_GRADE.get(section.shape, -1)
		if section.start == Land.PAD and PREVIOUS_APPROACH.has(room.id):
			old = PREVIOUS_APPROACH[room.id]
		if old < 0:
			return false
		var previous := PackedVector2Array([Vector2(section.start, Land.LINE)])
		Land.grade(previous, old, section.west)
		# In saves from the wet districts, the natural grade had already
		# been cut into a shallow pool. Measure from its old floor, not
		# from either the new strip or the uncut rock.
		if section.act in [FIELD_CLIMB, FIELD_BENCH, FIELD_HOLLOW]:
			var former := section.duplicate()
			former.shape = old
			former.strip = _surface_center(previous, former)
			previous = District.sculpt(previous, former, District.terrain(room.id))
		var above := Land.foot(previous, at.x).y - at.y
		return above >= 20 and above < 80
	return false


# The vertical strata are save-stable. Only move an old berth if the snow
# or shelf that supported it is gone; a valid return ledge must stay high.
func settle_position(at: Vector2) -> Vector2:
	if at == Vector2.ZERO or not at.is_finite():
		return at
	for key in routes:
		var room: Dictionary = routes[key]
		var local: Vector2 = at - room.origin
		if local.y < 0 or local.y > Land.HEIGHT:
			continue
		# Even when the width stayed fixed, a raised valley floor can bury
		# a saved rider inside solid bedrock. Keep the same x on that slope.
		var resized := former_widths.has(key)
		if local.x >= 40 and local.x < room.width - 40:
			var gap := Land.foot(room.ground, local.x).y - local.y
			if gap >= 20:
				for cloth in room.get("ribbons", []):
					if not preload("res://scripts/patrol/SilkFloor.gd").taut(cloth):
						continue
					var rail: PackedVector2Array = cloth.surface
					var space := Land.foot(rail, local.x).y - local.y
					if local.x >= rail[0].x and local.x <= rail[1].x and space >= 20 and space < 80:
						return at
				for deck in room.decks:
					var edge: PackedVector2Array = deck.surface
					if local.x < edge[0].x or local.x > edge[-1].x:
						continue
					var height := Land.foot(edge, local.x).y - local.y
					if height >= 20 and height < 80:
						return at
				# A low shelf and the valley floor can both be within 80
				# pixels. Check the old tread first if the new one would
				# bury the skis. Only a receding bank can change x.
				for deck in room.decks:
					if not deck.has("former_surface"):
						continue
					var old: PackedVector2Array = deck.former_surface
					if local.x < old[0].x or local.x > old[-1].x:
						continue
					var clearance := Land.foot(old, local.x).y - local.y
					if clearance >= 20 and clearance < 80:
						var bank: PackedVector2Array = deck.surface
						var seat := local.x
						if gap < 80 and (seat < bank[0].x or seat > bank[-1].x or Land.foot(bank, seat).y - local.y >= 20):
							continue
						if bank[0].x != old[0].x or bank[-1].x != old[-1].x:
							seat = clampf(local.x, bank[0].x + 16, bank[-1].x - 16)
						return room.origin + Land.foot(bank, seat) + Vector2.UP * 30
				if gap < 80 or (not resized and not _on_previous_grade(room, local)):
					return at
		var x := local.x
		if resized and not _on_previous_grade(room, local):
			x *= room.width / float(former_widths[key])
		if resized or x < 40 or x >= room.width - 40:
			x = clampf(x, 265.0, right(room))
		return room.origin + Land.foot(room.ground, x) + Vector2.UP * 30
	return at


# The coach only stops on surveyed stretches of the main road. A completed
# flag alone must not unlock an undiscovered room in an older save.
func coach_stops(scene: String) -> Array[Dictionary]:
	var stops: Array[Dictionary] = []
	if not GameManager.has_story_flag(completed) or not GameManager.has_story_flag(summit_flag):
		return stops
	for id: String in [first, interchange, last]:
		var lane: Dictionary = routes[id]
		# Skating forward from the 428px spawn never touches the 265px exit behind it.
		var x := 428.0
		var spawn := "DefaultSpawn"
		if id == interchange:
			x = 548.0
			spawn = "SurveyLinkMiddle"
		elif id == last:
			x = right(lane)
			spawn = "SurveyLinkSummit"
		var point := Land.foot(lane.ground, x)
		if not GameManager.chart_has_room(scene, id) or not GameManager.chart_shows(scene, id, lane.origin + point):
			if id == first:
				# An incomplete legacy survey must still lead to the regular start.
				return stops
			continue
		stops.append({"id": id, "name": lane.name, "spawn": spawn, "foot": point})
	return stops


func bend(shape: int, act: int, west := false) -> Vector3i:
	return Vector3i(shape, act, int(west))


func trail(id: String, label: String, station: Vector2, paint: int, bends: Array, category := MAIN) -> Dictionary:
	assert(not routes.has(id) and not bends.is_empty())
	var path := PackedVector2Array([Vector2(0, Land.LINE), Vector2(Land.PAD, Land.LINE)])
	var sections: Array[Dictionary] = []
	for mark: Vector3i in bends:
		var start := path[-1].x
		var length := Land.grade(path, mark.x, mark.z != 0)
		sections.append(
			{
				"shape": mark.x,
				"act": mark.y,
				"west": mark.z != 0,
				"start": start,
				"length": length,
				"mid": start + length * 0.5
			}
		)
	path.append(path[-1] + Vector2.RIGHT * Land.PAD)
	if category == DESCENT:
		# Both landings stay flat. The drop is part of the snow, collision and chart.
		for j in path.size():
			var point := path[j]
			point.y += lerpf(-300, 290, smoothstep(Land.PAD, path[-1].x - Land.PAD, point.x))
			path[j] = point
	for segment in sections:
		if segment.act == WINCH:
			path = _station_sill(path, segment.start + segment.length*(0.63 if segment.west else 0.37))
		elif Land.WATER_SILLS.has(segment.shape):
			segment.strip = segment.start + Land.WATER_SILLS[segment.shape]
		elif segment.act in [FIELD_CLIMB, FIELD_BENCH, FIELD_HOLLOW, CORNICE_DRIFT]:
			segment.strip = _surface_center(path, segment)
			# The catch below a breakable shelf must stay below both lips.
			if segment.act != CORNICE_DRIFT:
				path = District.sculpt(path, segment, District.terrain(id))
	var origin := Vector2(0, -routes.size() * Land.STRATA)
	var rect := Rect2(origin, Vector2(path[-1].x, Land.HEIGHT))
	var route := {
		"id": id,
		"name": label,
		# Shaft stations count down from the mine entrance. Do not
		# invert the physical strata: they are persisted in older saves.
		"station": Vector2(station.x, 4.0 - station.y if chapter == 4 else station.y) * Vector2(178, 117),
		"rect": rect,
		"camera": rect,
		"hidden": category in [HIDDEN, DESCENT],
		"category": category,
		"side_trail": category in [SIDE, HIDDEN],
		"chapter": chapter,
		"show_title": true,
		"origin": origin,
		"ground": path,
		"width": path[-1].x,
		"sky": artwork[paint],
		"sections": sections,
		"ports": [],
		"exits": [],
		"stops": [],
		"decks": [],
		"drafts": [],
		"lifts": []
	}
	routes[id] = route
	for i in sections.size():
		_shape(route, i)
	return route


# Pick the part of this bend to sculpt. Its footing comes from the district.
func _surface_center(path: PackedVector2Array, segment: Dictionary) -> float:
	var best := -INF
	var center: float = segment.mid
	for step in range(-6, 7):
		var x: float = segment.mid + step * segment.length * 0.05
		var west := Land.foot(path, x - 230).y
		var east := Land.foot(path, x + 230).y
		var height := Land.foot(path, x).y
		var merit := 0.0
		match segment.act:
			FIELD_CLIMB:
				merit = (east - west) * (1 if segment.west else -1)
			FIELD_HOLLOW, CORNICE_DRIFT:
				merit = height - absf(east - west) * 0.3
			FIELD_BENCH:
				merit = -absf(east - west)
		merit -= absf(step) * 1.5
		if merit > best:
			best = merit
			center = x
	return center


# Give a waiting carriage its own flat sill. On an incline a rider can be
# close enough to trigger the winch yet below the one-way deck at departure.
func _station_sill(path: PackedVector2Array, at: float) -> PackedVector2Array:
	var bed:=PackedVector2Array()
	var y:=Land.foot(path,at).y
	for p in path:
		if p.x < at-350.0: bed.append(p)
	for dx: float in [-350,-280,-210,-145,-118,118,145,210,280,350]:
		var sample:=Land.foot(path,at+dx)
		sample.y=lerpf(y,sample.y,smoothstep(118.0,350.0,absf(dx)))
		bed.append(sample)
	for p in path:
		if p.x > at+350.0: bed.append(p)
	return bed


func right(edge: Dictionary) -> float:
	return edge.width - 265.0


func base(edge: Dictionary, i: int, along := 0.5) -> Vector2:
	if i == LEFT:
		return Land.foot(edge.ground, 265)
	if i == RIGHT:
		return Land.foot(edge.ground, right(edge))
	var section: Dictionary = edge.sections[i]
	return Land.foot(edge.ground, section.start + section.length * along)


func position(edge: Dictionary, i: int, along := 0.5) -> Vector2:
	if i < 0 or not is_equal_approx(along, 0.5):
		return base(edge, i, along)
	return edge.sections[i].get("landing", base(edge, i))


# The live slope and a map of an unloaded hill need the same post positions.
func flag_positions(route: Dictionary, section: int) -> PackedVector2Array:
	var posts := PackedVector2Array()
	var count := 3 if route.sections[section].act == POSTS else 2
	for j in count:
		posts.append(course_mark(route, section, 0.24 + (0.52 * j) / (count - 1)))
	return posts


# Flags and their timing checks share a real foot. Keep a racing gate out
# of a doorway, but don't move a marker on a separate road below a bridge.
func course_mark(route: Dictionary, i: int, along: float) -> Vector2:
	var at := base(route, i, along)
	for features in [route.ports, route.stops]:
		for item in features:
			var delta: Vector2 = at - item.place
			if absf(delta.y) > 130 or absf(delta.x) > 192:
				continue
			var side := -1.0 if delta.x < 0 else 1.0
			at = Land.foot(route.ground, item.place.x + side * 238.0)
	# A climb bell has an upright left of the hook. Move the lamp or wind
	# streamer, never the takeoff or a timed pair of racing gates.
	var section: Dictionary = route.sections[i]
	if section.has("rise") and section.act in [TORCH, HEADWIND]:
		var hook: float = section.start + section.rise.x
		if absf(at.x - hook) < 218.0:
			at = Land.foot(route.ground, hook + (-290.0 if at.x < hook else 242.0))
	return at


static func support(route: Dictionary, at: Vector2) -> PackedVector2Array:
	for shelf in route.decks:
		var rim: PackedVector2Array = shelf.surface
		if at.x >= rim[0].x and at.x <= rim[-1].x and absf(Land.foot(rim, at.x).y - at.y) < 22:
			return rim
	return route.ground


# The workbench and its return mark share one seat, including on shelves.
static func stop_seat(route: Dictionary, item: Dictionary) -> Transform2D:
	var foot: Vector2 = item.place
	var tilt := 0.0
	if item.kind not in ["guard", "patrol", "scale"]:
		# Put the piece next to the natural braking point. The prop and its
		# trigger share a foot even on one-way shelves with no solid ray hit.
		var contour := support(route, foot)
		var offset := -STOP_SHIFT if item.get("approach_from_right", false) else STOP_SHIFT
		var seat_x := clampf(foot.x + offset, contour[0].x + 36, contour[-1].x - 36)
		foot = Land.foot(contour, seat_x)
		if item.kind in ["relay", "sled"]:
			var chord := Land.foot(contour, seat_x + 34) - Land.foot(contour, seat_x - 34)
			tilt = clampf(chord.angle(),-0.14,0.14)
			foot.y += maxf(0.0,absf(chord.y)*0.5-4.8)
	return Transform2D(tilt, foot)


func stop(edge: Dictionary, i: int, kind: String, flag: String, label := "", options := {}) -> Dictionary:
	var at := position(edge, i, options.get("at", 0.5))
	var item := {"place": at, "kind": kind, "flag": flag, "label": label, "section": i}
	item.merge(options, true)
	if i >= 0 and item.has("part") and item.has("needs") and edge.sections[i].has("landing_deck"):
		# The socket is offset from the middle of the last step. Level
		# the whole tread at its real height, keeping both horizontal
		# limits so the jump in and the lower return stay unchanged.
		var deck: Dictionary = edge.sections[i].landing_deck
		var y := stop_seat(edge, item).origin.y
		for j in deck.surface.size():
			deck.surface[j].y = y
	edge.stops.append(item)
	if kind in ["relic", "record", "portrait", "plate", "cache"]:
		assert(not collectables.has(flag))
		collectables[flag] = edge.id
	return item


func connect_route(
	a: Dictionary, pa: int, b: Dictionary, pb: int, lock := "", back_lock := "", opts := {}
) -> void:
	connect_landings(a, position(a, pa), b, position(b, pb), lock, back_lock, opts)

func marked_pass(a: Dictionary, b: Dictionary, landmark: int) -> void:
	connect_route(a, RIGHT, b, LEFT, "", "", {"landmark": landmark})


func connect_landings(
	a: Dictionary, from: Vector2, b: Dictionary, to: Vector2, lock := "", back_lock := "", opts := {}
) -> void:
	assert(not a.ports.any(func(gate): return gate.target == b.id), "duplicate path %s / %s" % [a.id, b.id])
	var a_side := _connection(a, from, b, to, lock)
	# Return silk belongs to the reverse of the authored crossing, not the
	# room's position in the save-stable list of ski runs.
	var reverse := _connection(b, to, a, from, back_lock)
	reverse.returning = true
	# Share only the landmark. Locks, sockets and one-way clues belong
	# to the side that owns them.
	if opts.has("landmark"):
		reverse.landmark = opts.landmark
	a_side.merge(opts, true)
	if not back_lock.is_empty() and not a_side.has("unlatch"):
		a_side.unlatch = back_lock
	crossings.append({"a": a.id, "b": b.id, "source": from, "target": to})


func _connection(a: Dictionary, here: Vector2, b: Dictionary, there: Vector2, flag: String) -> Dictionary:
	var direction: Vector2 = b.station - a.station
	var heading := (
		("up" if direction.y < 0 else "down")
		if absf(direction.y) > absf(direction.x) * 0.55
		else ("left" if direction.x < 0 else "right")
	)
	var link := {
		"id": a.id + "_to_" + b.id,
		"target_room": b.id,
		"position": a.origin + here,
		"passage_peer": b.origin + there,
		"direction": heading,
		"kind": "branch" if b.category != MAIN else "main",
		"requirement": "",
		"unlock_flag": flag,
		"hidden": b.hidden
	}
	a.exits.append(link)
	var gate := {
		"target": b.id,
		"place": here,
		"peer": b.origin + there,
		"lock": flag,
		"name": b.name,
		"deep": b.hidden,
		"returning": false
	}
	a.ports.append(gate)
	return gate


func channel(edge: Dictionary, i: int, flag: String) -> void:
	var inlet: Vector2 = edge.sections[i].lower
	for draft in edge.drafts:
		if draft[0].is_equal_approx(inlet):
			draft.append(flag)
			return
	assert(false, "fan has no airshaft")


func power(edge: Dictionary, i: int, flag: String) -> void:
	var rest: Vector2 = edge.sections[i].lower
	for travel in edge.lifts:
		if travel[0].is_equal_approx(rest):
			travel.append(flag)
			return
	assert(false, "winch has no carriage")


func _deck(edge: Dictionary, shelf: PackedVector2Array, support := -1) -> void:
	edge.decks.append({"surface": shelf, "tile": tile if support < 0 else support})


func _shape(edge: Dictionary, i: int) -> void:
	var sec: Dictionary = edge.sections[i]
	var bed: PackedVector2Array = edge.ground
	var mid := base(edge, i)
	var dir := -1 if sec.west else 1
	var width: float = sec.length
	match sec.act:
		SPUR, STAMP, SWITCHBACK, COVE, TUNING, DROP:
			var count := 2 if sec.act in [SPUR, COVE] else (4 if sec.act in [DROP, TUNING] else 3)
			var run := 256.0 if count <= 3 else 238.0
			var flats: Array[Vector2] = []
			# Advance along a contour. The final ledge sits over the hollow;
			# fall through a missed approach to the undamaged lower line.
			var step := 285.0 if count <= 3 else 259.0
			var x := mid.x - (count - 1) * step * dir
			var y := Land.foot(bed, x).y
			for j in count:
				var center := Vector2(x + j * step * dir, y - (j + 1) * (93.0 if count <= 3 else 104.0))
				flats.append(center)
				var half := Vector2((298.0 if j == count - 1 else run) * 0.5, 3 * dir)
				# Catch the ski tips a little sooner at the high workshop steps.
				# Don't move the sockets, return doors or saved landing positions.
				var lip := Vector2.ZERO
				if chapter in [3, 4] and j > 0 and sec.act in [SPUR, TUNING, DROP]:
					lip.x = 26.0 * dir
				elif j == 1 and sec.act in [STAMP, SWITCHBACK]:
					# The middle tread is shorter than the summit. Catch a
					# skier launching one boot length before the lip as well.
					lip.x = 26.0 * dir
				_deck(edge, Land.span(center - half - lip, center + half))
			sec.steps = flats
			sec.landing = flats[-1] + Vector2.UP * 6
			sec.landing_deck = edge.decks.back()
			# On a falling face the downhill side can be far below the steps.
			# Give a skier coasting off the last sill a real, reachable runout.
			var return_lip: Vector2 = flats[-1]
			for k in 3:
				var toe := return_lip+Vector2(365.0*dir,196.0)
				if Land.foot(bed,toe.x).y < return_lip.y+288:
					break
				_deck(edge,Land.span(toe-Vector2(162,18*dir),toe+Vector2(162,18*dir)))
				return_lip = toe
		OVERLOOK, BRIDGE, TRESTLE, TRAVERSE, FORK:
			var start := base(edge, i, 0.16)
			var finish := base(edge, i, 0.84)
			var top := minf(start.y, finish.y) - 78.0
			var arc := minf(top - 72.0, mid.y - 210.0)
			var shoulder := minf(485.0, width * 0.18)
			# Keep a full approach below the uphill stride threshold on
			# short wind arches. A shorter gap alone cannot build speed.
			var gap := 192.0
			var short_arch: bool = sec.act == TRAVERSE and width < 3100 and District.terrain(edge.id) == District.WIND
			if short_arch:
				gap = 156.0
				shoulder = minf(shoulder, mid.x - start.x - gap - 344)
			var long_bridge := PackedVector2Array(
				[
					start + Vector2.UP * 52,
					Vector2(start.x + shoulder, arc + 30),
					Vector2(mid.x - gap, arc),
					Vector2(mid.x + gap, arc),
					Vector2(finish.x - shoulder, arc + 30),
					finish + Vector2.UP * 52
				]
			)
			# On a sharp switch the far shoulder rises back into the rail.
			# Lift that bank alone, keeping the doorway and gap in place.
			if sec.shape in [Land.SWITCH, Land.KNEE]:
				var outer := 0 if sec.west else 5
				var inner := 1 if sec.west else 4
				long_bridge[outer].y -= 35
				long_bridge[inner].y -= 57
			elif sec.shape == Land.TWIN:
				long_bridge[1].y -= 16
				long_bridge[4].y -= 16
			if short_arch:
				long_bridge[1].y = arc + 16.0
				long_bridge[4].y = arc + 16.0
			var former := PackedVector2Array()
			if edge.id == "fold_closet" and sec.act == BRIDGE:
				former = long_bridge.duplicate()
				# The paper crane follows the lower bells under this arch.
				# The eastern bank rises sharply into the foot of the span.
				# Keep both lips low enough for a running jump from the snow.
				for j in long_bridge.size():
					long_bridge[j].y -= [67.0, 49.0, 46.0, 46.0, 78.0, 86.0][j]
				arc = long_bridge[2].y
			if sec.act == TRAVERSE:
				if edge.id == "singing_roof" and i == 4:
					# Lift the low eaves clear of the skier's head on the
					# bell road. Keep the same gap and both old berths.
					former = long_bridge.duplicate()
					for j in long_bridge.size():
						long_bridge[j].y -= [52.0, 21.0, 0.0, 0.0, 0.0, 50.0][j]
				for j in [0, 3]:
					_deck(edge, long_bridge.slice(j, j + 3))
					if not former.is_empty():
						edge.decks.back().former_surface = former.slice(j, j + 3)
			else:
				_deck(edge, long_bridge)
				if not former.is_empty():
					edge.decks.back().former_surface = former
				sec.landing = Vector2(mid.x, arc)
			sec.bridge = long_bridge
		GUST, WINCH, FLUE:
			var start := base(edge, i, 0.37 if dir > 0 else 0.63)
			var rise := 335.0 if sec.act != FLUE else 476.0
			var high := start + Vector2.UP * rise
			var end := high + Vector2.RIGHT * dir * minf(935.0, 0.34 * width)
			# A jump release at the lip cuts vertical speed; skis can reach only
			# ~73 px sideways before they descend. Let the cornice catch that turn.
			var tip := high + Vector2.RIGHT * dir * (98 if sec.act == WINCH else 52)
			var low := end + Vector2.DOWN * 56
			# A one-way lip just above a switchback catches the capsule
			# from below. Keep a full rider clear in either direction.
			low.y = minf(low.y, Land.foot(bed, low.x).y - 64.0)
			var shelf := Land.span(tip, low) if dir > 0 else Land.span(low, tip)
			_deck(edge, shelf)
			sec.landing = Land.foot(shelf, mid.x)
			sec.lower = start
			sec.upper = high
			if sec.act == WINCH:
				edge.lifts.append([start, high])
			else:
				edge.drafts.append([start, high])
			if sec.act == FLUE or Land.foot(bed, high.x - dir * 235).y > high.y + 300:
				# Reverse exits land on the opposite side of the launch column.
				# Keep the shaft clear and split a two-storey fall at the turn.
				var lip := high - Vector2.RIGHT * dir * 263 + Vector2.DOWN * rise * 0.5
				if Land.foot(bed, lip.x).y > lip.y + 70.0:
					_deck(edge, Land.span(lip - Vector2.RIGHT * 147, lip + Vector2.RIGHT * 147))
					if sec.act == FLUE:
						sec.return_step = edge.decks.back()
			_runout(edge, low, dir)


func _runout(edge: Dictionary, lip: Vector2, dir: int) -> void:
	# On a descending face a short horizontal sill can still leave a full
	# storey below it. Trace the snow under both the take-off and landing.
	var bed: PackedVector2Array = edge.ground
	for step in 3:
		var touch := lip.x + dir * 330.0
		var travel := lip.x + dir * 655.0
		var depth := maxf(Land.foot(bed, touch).y, Land.foot(bed, travel).y) - lip.y
		if depth <= 258.0:
			break
		var a := lip + Vector2(49.0 * dir, minf(depth * 0.39, 132.0))
		var b := Vector2(lip.x + 487.0 * dir, minf(lip.y + depth * 0.56, lip.y + 216.0))
		a.y = minf(a.y, Land.foot(bed, a.x).y - 35.0)
		b.y = minf(b.y, Land.foot(bed, b.x).y - 38.0)
		if b.y < a.y - 34.0: break
		_deck(edge, Land.span(a,b) if dir>0 else Land.span(b,a))
		lip = b
