extends RefCounted

# The same surveyed runs are used by the live map and the paused atlas.
const Cable := preload("res://scripts/systems/CableCar.gd")
var runs: Dictionary = {}
var cabins: Array[Node2D] = []
var shutters: Array[StaticBody2D] = []
var drafts: Array[PackedVector2Array] = []
var rooms: Array[Dictionary] = []
var measure_relief := false
var _ink: Dictionary = {}
var _draft_gates: Dictionary = {}
var _ice: Dictionary = {}
var _winches: Dictionary = {}

func collect(map: Node, definitions: Array[Dictionary]) -> void:
	runs.clear()
	_ink.clear()
	cabins.clear()
	shutters.clear()
	drafts.clear()
	_draft_gates.clear()
	_ice.clear()
	_winches.clear()
	rooms = definitions.duplicate()
	rooms.sort_custom(func(a: Dictionary, b: Dictionary): return a.rect.get_area() < b.rect.get_area())
	if map.has_method("survey_routes"):
		map.survey_routes(self)
		return
	if map.is_inside_tree():
		for wind in map.get_tree().get_nodes_in_group("wind_column"):
			if map.is_ancestor_of(wind) and wind.is_physics_processing():
				add_draft(wind.survey_draft())
	# Ramps can end in a short slab on top of another floor. Where solid
	# faces touch, only the exposed top belongs on the survey.
	var bases := {}
	var levels: Array[Array] = []
	for body: StaticBody2D in map.find_children("*", "StaticBody2D", true, false):
		if body.name in [&"WallLeft",&"WallRight",&"LakeBoundaryWall",&"WallLeftExt",&"WallRightExt"]: continue
		if not rooms.is_empty() and body.name == &"LockShutter":
			shutters.append(body)
			continue
		if not rooms.is_empty() and body.name == &"Blocker" and body.get_parent().is_in_group("ability_gate"):
			continue
		if not body.is_visible_in_tree() or not (body.collision_layer & 1):
			continue
		if body.has_method("survey_track"):
			var track: PackedVector2Array = body.survey_track()
			if body is Cable and track[0].distance_to(track[1]) >= GameManager.CHART_CELL.y:
				# Chart the deck's top edge. Short oscillating flag-run
				# platforms never carry a rider between two stations.
				var col := body.get_node("Col") as CollisionShape2D
				var deck := col.to_global(Vector2(0, col.shape.get_rect().position.y)) - body.global_position
				var origin := track[0] + deck
				var destination := track[1] + deck
				var crossed := _record(origin, destination, true)
				if not crossed.is_empty():
					_register_car(crossed, origin, destination, body.activation_flag, body)
			else:
				for leg in range(1, track.size()):
					_record(track[leg - 1], track[leg], true)
			cabins.append(body)
			continue
		var changing_ice := body.is_in_group("fracture_ice") or body.is_in_group("growing_ice")
		for col in body.get_children():
			var vertices := PackedVector2Array()
			if col is CollisionPolygon2D and not col.disabled:
				vertices = col.polygon
			elif col is CollisionShape2D and (not col.disabled or changing_ice):
				# A one-way stop acts sideways. Its upper edge cannot carry skis,
				# even before the timber drops out of the way.
				if not rooms.is_empty() and col.one_way_collision and is_zero_approx(col.global_transform.y.y):
					continue
				if col.shape is RectangleShape2D:
					var r: Rect2 = col.shape.get_rect()
					vertices = PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])
				elif col.shape is ConvexPolygonShape2D:
					vertices = Geometry2D.convex_hull(col.shape.points)
			if vertices.size() < 3:
				continue
			vertices = col.global_transform * vertices
			var solid: bool = not rooms.is_empty() and not col.one_way_collision and not changing_ice \
					and (col is CollisionShape2D or col.build_mode == CollisionPolygon2D.BUILD_SOLIDS)
			var area := 0.0
			for i in vertices.size():
				area += vertices[i - 1].cross(vertices[i])
			for i in vertices.size():
				var a := vertices[i - 1]
				var b := vertices[i]
				var d := b - a
				if solid and d.x * signf(area) < -4.0 and is_zero_approx(d.y):
					if not bases.has(a.y):
						bases[a.y] = []
					bases[a.y].append(Vector2(minf(a.x, b.x), maxf(a.x, b.x)))
				if d.x * signf(area) > 4.0 and absf(d.y) <= absf(d.x) * 1.6:
					var depths := Vector2.ZERO
					if measure_relief:
						depths = Vector2(_depth_at(vertices, i, 0.01), _depth_at(vertices, i, 0.99))
					if not rooms.is_empty() and is_zero_approx(d.y) and not changing_ice:
						levels.append([a, b, depths])
					else:
						_record(a, b, false, depths, col if changing_ice else null)
	for spans in bases.values():
		spans.sort_custom(func(a, b): return a.x < b.x)
	for level in levels:
		_record_level(level[0], level[1], level[2], bases.get(level[0].y, []))


# A solid ramp can cover the middle of a slab. Keep the exposed ends,
# including their original relief, before dividing them between rooms.
func _record_level(a: Vector2, b: Vector2, depths: Vector2, spans: Array) -> void:
	if spans.is_empty():
		_record(a, b, false, depths)
		return
	if a.x > b.x:
		_record_level(b, a, Vector2(depths.y, depths.x), spans)
		return
	var start := 0.0
	for span: Vector2 in spans:
		if span.y <= a.x:
			continue
		if span.x >= b.x:
			break
		var cut := inverse_lerp(a.x, b.x, span.x)
		if cut > start:
			var rise := Vector2(lerpf(depths.x, depths.y, start), lerpf(depths.x, depths.y, cut))
			_record(a.lerp(b, start), a.lerp(b, cut), false, rise)
		start = maxf(start, inverse_lerp(a.x, b.x, span.y))
	if start < 1.0:
		_record(a.lerp(b, start), b, false, Vector2(lerpf(depths.x, depths.y, start), depths.y))

# On the occupied slope the actual bearing surfaces replace the bridge
# outline. A tilted breakable span can lose one pane while its neighbour holds.
func add_ice(id: String, shape: CollisionShape2D) -> void:
	var face := shape.shape.get_rect()
	add_ice_span(id, shape, shape.to_global(face.position),
			shape.to_global(face.position + Vector2.RIGHT * face.size.x))


func add_ice_span(id: String, shape: CollisionShape2D, a: Vector2, b: Vector2) -> void:
	var line := [a, b, false]
	runs[id].append(line)
	_track_ice(id, line, shape)


# Keep a single segment for a rocking span. Its ends turn about the
# axle in the field, including when the rider is standing still.
func add_rocker(id: String, shape: CollisionShape2D, half: float) -> void:
	var pivot := shape.get_parent() as Node2D
	add_ice_span(id, shape, pivot.to_global(Vector2.LEFT * half), pivot.to_global(Vector2.RIGHT * half))
	_ice[id][-1].half = half


func _track_ice(id: String, line: Array, shape: CollisionShape2D) -> void:
	if not _ice.has(id):
		_ice[id] = []
	_ice[id].append({"shape":shape, "line":line, "open":false})


# Check only this room's moving seams. Changing a contact invalidates
# its clipped ink even when the rider stayed in one chart cell.
func floor_runs(id: String) -> Array:
	if not runs.has(id):
		return []
	var rows: Array = runs[id]
	if not _ice.has(id):
		return rows
	for pane in _ice[id]:
		# The ferry replaces its west pane with a solid plank on the same line.
		var open: bool = is_instance_valid(pane.shape) and pane.shape.disabled
		if pane.has("half"):
			open = not is_instance_valid(pane.shape) or open
			if not open:
				var pivot := pane.shape.get_parent() as Node2D
				var start := pivot.to_global(Vector2.LEFT * pane.half)
				if start != pane.line[0]:
					pane.line[0] = start
					pane.line[1] = pivot.to_global(Vector2.RIGHT * pane.half)
					_ink.erase(id)
		if open == pane.open:
			continue
		pane.open = open
		_ink.erase(id)
		if open:
			rows.erase(pane.line)
		else:
			rows.append(pane.line)
	return rows


func add_winch(id: String, low: Vector2, high: Vector2, flag: String, car: Cable = null) -> void:
	_register_car([id], low, high, flag, car)


func _register_car(rooms_on_line: Array[String], a: Vector2, b: Vector2, flag: String, car: Cable) -> void:
	var line := {"a":a, "b":b, "first":rooms_on_line[0], "last":rooms_on_line[-1],
			"flag":flag, "car":car, "crosses":rooms_on_line.size() > 1}
	for id in rooms_on_line:
		if not _winches.has(id):
			_winches[id] = []
		if not _winches[id].has(line):
			_winches[id].append(line)


# A known cable can be recalled on another hillside. A moving platform
# is drawn only when the actual car is mounted and its position is known.
func known_winches(scene: String, id: String) -> Array[PackedVector2Array]:
	var lines: Array[PackedVector2Array] = []
	if not _winches.has(id) or not GameManager.chart_has_room(scene, id):
		return lines
	for winch: Dictionary in _winches[id]:
		if not winch.flag.is_empty() and not GameManager.has_story_flag(winch.flag):
			continue
		if not GameManager.chart_has_room(scene, winch.first) or not GameManager.chart_shows(scene, winch.first, winch.a) \
				or not GameManager.chart_has_room(scene, winch.last) or not GameManager.chart_shows(scene, winch.last, winch.b):
			continue
		var line := PackedVector2Array([winch.a, winch.b])
		# Some homeward lifts start upstairs. Keep the drum at the
		# high end and the moving deck relative to its actual start.
		if line[0].y < line[1].y:
			line.reverse()
		if is_instance_valid(winch.car):
			var car: Cable = winch.car
			if not car.is_active():
				continue
			var deck: Vector2 = winch.a + (car.global_position - car.survey_track()[0])
			var here := room_at(deck + Vector2.UP * 24) if winch.crosses else id
			if GameManager.chart_has_room(scene, here) and GameManager.chart_shows(scene, here, deck):
				line.append(deck)
		lines.append(line)
	return lines


# The local sketch receives only working machinery on the current slope.
# Looking at it cannot add a line to the permanent exploration record.
func operating_cables(room: String) -> Array[PackedVector2Array]:
	var paths: Array[PackedVector2Array] = []
	for id: String in _winches:
		if not room.is_empty() and room != id:
			continue
		for winch: Dictionary in _winches[id]:
			var car: Cable = winch.car
			if id != winch.first or not is_instance_valid(car) or not car.is_active():
				continue
			var path := PackedVector2Array([winch.a, winch.b])
			if path[0].y < path[1].y: path.reverse()
			path.append(winch.a + (car.global_position - car.survey_track()[0]))
			paths.append(path)
	return paths


func operating_columns() -> Array[PackedVector2Array]:
	var paths: Array[PackedVector2Array] = []
	for wind in drafts:
		if not _draft_gates.has(wind[0]) or GameManager.has_story_flag(_draft_gates[wind[0]]):
			paths.append(wind)
	return paths


func add_draft(column: PackedVector2Array, required := "") -> void:
	drafts.append(column)
	if not required.is_empty():
		_draft_gates[column[0]] = required


# Ink just the launch in the snow. A discovered ledge above it or a
# neighbouring room at the same height does not reveal the way back.
func known_launch(scene: String, column: PackedVector2Array) -> Vector2:
	var low := column[0]
	if _draft_gates.has(low) and not GameManager.has_story_flag(_draft_gates[low]):
		return Vector2.INF
	var foot := Vector2(low.x, nearest_floor(low, 112.0))
	var id := room_at(foot + Vector2.UP * 24)
	if id.is_empty() or not GameManager.chart_has_room(scene, id):
		return Vector2.INF
	if not GameManager.chart_shows(scene, id, foot) or not GameManager.chart_shows(scene, id, low):
		return Vector2.INF
	return foot


# Stop at this body's underside. A catwalk must not look like a solid mountain.
# A collision edge can cross most of a room. Split it at grid boundaries,
# retaining the original slope and thickness through every surveyed interval.
func inked_runs(scene: String, id: String) -> Array:
	var floors := floor_runs(id)
	if id.is_empty(): return floors
	var cells: Dictionary = GameManager.charted_tracks.get(scene,{}).get(id,{})
	if cells.is_empty(): return []
	if cells.has("*"): return floors
	var revision := cells.hash()
	if _ink.has(id) and _ink[id].revision == revision: return _ink[id].edges
	var edges := []
	for run: Array in floors:
		var a: Vector2 = run[0]
		var b: Vector2 = run[1]
		var cuts: Array[float] = [0.0,1.0]
		for axis in 2:
			var step := GameManager.CHART_CELL[axis]
			var first := floori(minf(a[axis],b[axis])/step)+1
			var last := ceili(maxf(a[axis],b[axis])/step)
			for k in range(first,last):
				cuts.append(inverse_lerp(a[axis],b[axis],step*k))
		cuts.sort()
		var start := -1.0
		for i in range(1,cuts.size()):
			var mid := a.lerp(b,(cuts[i-1]+cuts[i])*0.5)
			var seen := GameManager.chart_shows(scene,id,mid)
			if seen and start<0: start = cuts[i-1]
			if start>=0 and (not seen or i==cuts.size()-1):
				var stop := cuts[i] if seen else cuts[i-1]
				var d: Vector2 = run[3] if run.size()>3 else Vector2.ZERO
				edges.append([a.lerp(b,start),a.lerp(b,stop),run[2],
					Vector2(lerpf(d.x,d.y,start),lerpf(d.x,d.y,stop))])
				start = -1
	_ink[id] = {"revision":revision,"edges":edges}
	return edges

func _depth_at(poly: PackedVector2Array, edge: int, t: float) -> float:
	var at := poly[edge-1].lerp(poly[edge],t)
	var nearest := INF
	for i in poly.size():
		if i == edge:
			continue
		var a := poly[i-1]
		var b := poly[i]
		if is_equal_approx(a.x,b.x) or at.x < minf(a.x,b.x) or at.x > maxf(a.x,b.x):
			continue
		var distance := remap(at.x,a.x,b.x,a.y,b.y) - at.y
		if distance > 0.0:
			nearest = minf(nearest,distance)
	return 0.0 if is_inf(nearest) else nearest

func nearest_floor(hint: Vector2, max_distance := INF) -> float:
	var height := hint.y
	for run: Array in floor_runs(room_at(hint)):
		var a: Vector2 = run[0]
		var b: Vector2 = run[1]
		if run[2] or hint.x < minf(a.x,b.x) or hint.x > maxf(a.x,b.x):
			continue
		var y := remap(hint.x,a.x,b.x,a.y,b.y)
		if absf(y-hint.y) < max_distance:
			max_distance = absf(y-hint.y)
			height = y
	return height

func threshold(at: Vector2, half_width: float) -> Vector2:
	# A nearby overhang or the floor below a ledge must not pull a door off its shelf.
	var reach := half_width*0.5
	return Vector2(nearest_floor(at-Vector2.RIGHT*half_width,reach)-at.y,
		nearest_floor(at+Vector2.RIGHT*half_width,reach)-at.y)

func room_at(at: Vector2) -> String:
	for room in rooms:
		if MapRoom.encloses(room.rect, room.get("outline", PackedVector2Array()), at):
			return room.id
	return ""

func landing_below(id: String, at: Vector2) -> Vector2:
	var distance := 218.0
	var landing := at
	for run: Array in floor_runs(id):
		var a: Vector2 = run[0]
		var b: Vector2 = run[1]
		if run[2] or at.x < minf(a.x,b.x) or at.x > maxf(a.x,b.x):
			continue
		var y := remap(at.x,a.x,b.x,a.y,b.y)
		if y >= at.y and y - at.y < distance:
			distance = y - at.y
			landing.y = y
	return landing

func local_floor_span(at: Vector2, reach: float, scene_path: String) -> Vector2:
	var low := at.y
	var high := at.y
	for id: String in runs:
		if not GameManager.chart_has_room(scene_path, id):
			continue
		for run: Array in inked_runs(scene_path,id):
			var a: Vector2 = run[0]
			var b: Vector2 = run[1]
			if run[2] or at.x < minf(a.x,b.x) or at.x > maxf(a.x,b.x):
				continue
			var floor_y := lerpf(a.y,b.y,inverse_lerp(a.x,b.x,at.x))
			if absf(floor_y-at.y) < reach:
				low = minf(low,floor_y)
				high = maxf(high,floor_y)
	return Vector2(low,high)

func _record(a: Vector2, b: Vector2, track: bool, depths := Vector2.ZERO, ice: CollisionShape2D = null) -> Array[String]:
	# Rooms follow the rider's centre. Cut snow at that height, then ink
	# the unshifted surface so the last step into a gallery stays underfoot.
	var crossings: Array[String] = []
	var offset := Vector2.UP * 24.0
	var start := a + offset
	var end := b + offset
	var cuts: Array[float] = [0.0, 1.0]
	for room in rooms:
		var span := clip_interval(start, end, room.rect)
		if span.x < span.y:
			cuts.append(span.x)
			cuts.append(span.y)
			var edge: PackedVector2Array = room.get("outline", PackedVector2Array())
			for j in edge.size():
				var hit = Geometry2D.segment_intersects_segment(start, end, edge[j - 1], edge[j])
				if hit != null:
					cuts.append(clampf((hit - start).dot(b - a) / (b - a).length_squared(), 0.0, 1.0))
	cuts.sort()
	for i in range(1, cuts.size()):
		if cuts[i] - cuts[i - 1] < 0.0001:
			continue
		var id := room_at(start.lerp(end, (cuts[i - 1] + cuts[i]) * 0.5))
		if id.is_empty() and not rooms.is_empty():
			continue
		if track and (crossings.is_empty() or crossings[-1] != id):
			crossings.append(id)
		if not runs.has(id):
			runs[id] = []
		var run := [a.lerp(b, cuts[i - 1]), a.lerp(b, cuts[i]), track]
		if measure_relief:
			run.append(Vector2(lerpf(depths.x,depths.y,cuts[i-1]),lerpf(depths.x,depths.y,cuts[i])))
		runs[id].append(run)
		if ice:
			_track_ice(id, run, ice)
	return crossings

static func clip_interval(a: Vector2, b: Vector2, rect: Rect2) -> Vector2:
	var interval := Vector2(0, 1)
	for axis in 2:
		var step := b[axis] - a[axis]
		if absf(step) < 0.0001:
			if a[axis] < rect.position[axis] or a[axis] > rect.end[axis]:
				return Vector2.ONE
			continue
		var lo := (rect.position[axis] - a[axis]) / step
		var hi := (rect.end[axis] - a[axis]) / step
		interval.x = maxf(interval.x, minf(lo, hi))
		interval.y = minf(interval.y, maxf(lo, hi))
	return interval

func draw_on(canvas: Control, offset: Vector2, scale: float, clip: Rect2, scene_path: String) -> void:
	for id: String in runs:
		if not id.is_empty() and not GameManager.is_room_discovered(scene_path, id):
			continue
		for run: Array in floor_runs(id):
			var a: Vector2 = offset + run[0] * scale
			var b: Vector2 = offset + run[1] * scale
			var span := clip_interval(a, b, clip)
			if span.x >= span.y:
				continue
			var left := a.lerp(b, span.x)
			var right := a.lerp(b, span.y)
			if run[2]:
				canvas.draw_dashed_line(left, right, Color("#edb76f"), 1.8, 4.0)
			else:
				canvas.draw_line(left + Vector2.DOWN * 2, right + Vector2.DOWN * 2, Color("#3e7383"), 3, true)
				canvas.draw_line(left, right, Color("#d6f5ed"), 2.4, true)
	for cabin in cabins:
		var pos := offset + cabin.global_position * scale
		if clip.has_point(pos) and (rooms.is_empty() or GameManager.is_room_discovered(scene_path, room_at(cabin.global_position))):
			canvas.draw_rect(Rect2(pos - Vector2(4, 2), Vector2(8, 4)), Color("#ffd295"))
