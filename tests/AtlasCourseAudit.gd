extends Node

const Rows := preload("res://scripts/systems/SurveyRows.gd")
const Passes := preload("res://scripts/systems/KnownPasses.gd")
const Chart := preload("res://scripts/ui/MountainChart.gd")
const Atlas := preload("res://scripts/ui/MountainAtlas.gd")
const Guide := preload("res://scripts/systems/MountainJourney.gd")
const Saddle := preload("res://scripts/systems/TraverseLinks.gd")
var failed := false
var checked := 0
var trails := 0


func _check(ok: bool, why: String) -> void:
	if not ok:
		print("ATLAS_FAIL ", why)
		failed = true


func _ready() -> void:
	if not OS.get_user_data_dir().get_file().begins_with("Skiknight-Campaign-QA-"):
		get_tree().quit(2)
		return
	process_mode = PROCESS_MODE_ALWAYS
	_run.call_deferred()


func _rows() -> void:
	var old := {"jumps": [1, 5]}
	for x in [7, -5, -3, 8, 9, 10, -4, 0, 2, 1, 5, 3]:
		old["%d:-711" % x] = true
	var spans := Rows.from_save(old)
	_check(spans == {"-711": [-5, -3, 0, 3, 5, 5, 7, 10]}, "signed row migration")
	Rows.add(spans, -711, 4, 6)
	_check(spans["-711"] == [-5, -3, 0, 10], "bridge a genuine new stretch")
	_check(Rows.from_save(JSON.parse_string(JSON.stringify(spans))) == spans, "row round trip")
	var written := {}
	var evidence := {}
	var rng := RandomNumberGenerator.new()
	rng.seed = 419
	for i in 280:
		var x := rng.randi_range(-85, 85)
		var y := rng.randi_range(-8, 3)
		var r := rng.randi_range(0, 3)
		Rows.add(written, y, x - r, x + r)
		for u in range(x - r, x + r + 1):
			evidence[Vector2i(u, y)] = true
	for y in range(-10, 6):
		for x in range(-90, 91):
			var cell := Vector2i(x, y)
			_check(Rows.has(written, cell) == evidence.has(cell), "preserve exact footprint")
	_check(
		Rows.from_save({"-71": [1, 2, 3], "bad:key": true, "*": [], "2": ["a", 7]}).is_empty(),
		"invalid data cannot reveal terrain"
	)
	var mixed := Rows.from_save({"4": [-20, -12, -4.5, 1, 2, 3.8, 5.0, 7.0, 8, 1e24],
			"2147483648": [1, 2], "-2147483649:0": true})
	_check(mixed == {"4": [-20, -12, 5, 7]}, "invalid coordinates do not fill the gap between two valid shelves")
	var padded := Rows.from_save({"-000000000000007": [-4, -1], "+00000000000002:-7": true,
			"999999999999999999999999999": [0, 1], "-18446744073709551616:-7": true,
			"3:18446744073709551616": true})
	_check(padded == {"-7": [-4, -1, 2, 2]}, "padded cells survive oversized keys in either format")


func _mark(zone: String, room: String, point := Vector2.ZERO) -> void:
	var path := Saddle.scene_file(zone)
	GameManager.discover_room(path, room)
	GameManager.chart_ground(path, room, point)


func _passes() -> void:
	var course := Passes.new()
	var file := Saddle.scene_file("GlacierMaze")
	var at := Vector2(1397, 160)
	var left := {"id": "melt_camp", "exits": [{"target_room": "cirque_pass"}]}
	var door := {
		"target_room": "blizzard_highlands", "position": at, "kind": "portal", "unlock_flag": "boss1_defeated"
	}
	var right := {"id": "cirque_pass", "exits": [door]}
	var rooms: Array[Dictionary] = [left, right]
	_mark("GlacierMaze", "melt_camp")
	course.build(file, "melt_camp", rooms)
	_check(course.zones.size() == 1 and course.paths.is_empty(), "starts with one local region")
	_mark("GlacierMaze", "cirque_pass")
	_mark("BlizzardHighlands", "buried_watchtower")
	course.build(file, "melt_camp", rooms)
	_check(course.paths.is_empty(), "keeper seals remote route")
	GameManager.set_story_flag("boss1_defeated")
	course.build(file, "melt_camp", rooms)
	_check(course.paths.is_empty(), "known room does not imply a seen doorway")
	_mark("GlacierMaze", "cirque_pass", at)
	course.build(file, "melt_camp", rooms)
	_check(course.exits.get("BlizzardHighlands", {}).get("at") == at, "the real doorway is selected")
	var chalk := GameManager.charted_tracks.duplicate(true)
	GameManager.restore_chart(chalk, {}, "SnowyPeak")
	_check(GameManager.atlas_goal == "", "a bookmark cannot reveal an unknown mountain")
	GameManager.restore_chart(chalk, {}, "BlizzardHighlands")
	_check(GameManager.atlas_goal == "BlizzardHighlands", "remember a visited destination")
	GameManager.enter_room(Saddle.scene_file("BlizzardHighlands"), "buried_watchtower", "哨塔")
	_check(GameManager.atlas_goal == "", "release the thread on arrival")
	left.exits[0].unlock_flag = "latch"
	course.build(file, "melt_camp", rooms)
	_check(course.paths.is_empty(), "no guidance through an unreachable local door")
	GameManager.set_story_flag("boss2_defeated")
	_mark(Saddle.WEST, "pack_crown")
	_mark(Saddle.EAST, "north_rail")
	course.build(file, "melt_camp", rooms)
	_check(not course.connected(Saddle.WEST, Saddle.EAST), "high traverse needs both glasses")
	for flag in Saddle.DIAL.FLAGS:
		GameManager.set_story_flag(flag)
	course.build(file, "melt_camp", rooms)
	_check(course.connected(Saddle.WEST, Saddle.EAST), "paired pass connects the two saddles")
	GameManager.clear_room_progress()
	GameManager.story_flags.clear()


func _on_snow(lane: Dictionary, where: Vector2) -> bool:
	if not where.is_finite():
		return false
	var local: Vector2 = where - lane.origin
	var snow := [lane.ground]
	for deck in lane.decks:
		snow.append(deck.surface)
	for profile in snow:
		for i in range(1, profile.size()):
			var at := Geometry2D.get_closest_point_to_segment(local, profile[i-1], profile[i])
			if at.distance_to(local) < 1.0:
				return true
	return false


func _relay_edge(scene: String, book, lane: Dictionary, edge: Dictionary) -> void:
	var other: Dictionary = book.routes[edge.target_room]
	var pair: Array[Dictionary] = [lane, other]
	_check(_on_snow(book.routes[lane.id], edge.position), "supported gate in " + lane.id)
	_check(Chart.unseen_secret(scene, edge), "unpowered passage hidden in " + lane.id)
	_check(Chart.route(pair, lane.id, other.id).is_empty(), "no unpowered crossing")
	GameManager.set_story_flag(edge.unlock_flag)
	_check(not Chart.unseen_secret(scene, edge), "unlatched door in " + lane.id)
	_check(Chart.route(pair, lane.id, other.id).size() == 2, "relay opens to " + other.id)
	if lane.hidden:
		_check(Chart.route(pair, other.id, lane.id).is_empty(), "concealed cage must be ridden first")
		var port: Dictionary = lane.ports.filter(func(g): return g.target == other.id).front()
		GameManager.set_story_flag(port.unlatch)
		_check(Chart.route(pair, other.id, lane.id).size() == 2, "cage opens the return")
		GameManager.set_story_flag(port.unlatch, false)
	else:
		_check(Chart.route(pair, other.id, lane.id).size() == 2, "same mechanism powers the return")
	GameManager.set_story_flag(edge.unlock_flag, false)


func _forks(scene: String, book, rooms: Array[Dictionary]) -> void:
	var count := 0
	for lane in rooms:
		for edge in lane.exits:
			if edge.get("concealed_valve", false) and edge.unlock_flag in ["woven_shelter", "ore_shift"]:
				_relay_edge(scene, book, book.routes[lane.id], edge)
			if not edge.get("earned_descent", false):
				continue
			count += 1
			var pair: Array[Dictionary] = [lane, book.routes[edge.target_room]]
			_check(_on_snow(book.routes[lane.id], edge.position), "launch shelf in " + lane.id)
			_check(_on_snow(pair[1], edge.passage_peer), "reachable downhill landing from " + lane.id)
			_check(Chart.unseen_secret(scene, edge), "no unearned ink")
			_check(Chart.route(pair, lane.id, edge.target_room).is_empty(), "no early descent")
			GameManager.set_story_flag(edge.unlock_flag)
			_check(not Chart.unseen_secret(scene, edge), "the new opening can now be drawn")
			_check(Chart.route(pair, lane.id, edge.target_room).size()==2, "return straight to fork")
			_check(Chart.route(pair, edge.target_room, lane.id).is_empty(), "no reverse ascent")
			GameManager.set_story_flag(edge.unlock_flag, false)
	_check(count == (2 if book.chapter in [3, 5] else 1), "earned paths in " + scene)


func _parallel_mouths(zone: String, m: FullMap) -> void:
	var outside := "broken_bridge_well" if zone == "IceCave" else "crown_steps"
	var inside := "rescue_echo_hall" if zone == "IceCave" else "rescue_crown_hall"
	var pair := m._rooms.filter(func(room): return room.id in [inside, outside])
	var mouths := {}
	var start := {}
	for room in pair:
		if room.id == outside:
			start = room
			for edge in room.exits:
				if edge.target_room == inside:
					mouths[edge.kind] = edge
	var flag: String = mouths.shortcut.unlock_flag
	var saved := GameManager.has_story_flag(flag)
	for open in [false, true]:
		GameManager.set_story_flag(flag, open)
		var links := Chart.paths(pair)
		var road := Chart.route(pair, outside, inside)
		for side in ["branch", "shortcut"]:
			var chosen := Chart.paths(pair, road, mouths[side].position).filter(func(link): return link.on_route)
			var door := "shortcut" if open and side == "shortcut" else "branch"
			_check(chosen.size() == 1 and chosen[0].kind == door, "one usable entrance at " + outside)
			var peer: Vector2 = Chart.departure(start, inside, mouths[side].position).passage_peer
			_check(peer == mouths[door].passage_peer, "cursor and ink use the same door at " + outside)
		var at: Vector2 = mouths.shortcut.passage_peer
		var back := Chart.paths(pair, Chart.route(pair, inside, outside), at).filter(func(link): return link.on_route)
		_check(back.size() == 1 and back[0].kind == "shortcut", "open from inside " + inside)
		var spur := FullMap.Paper.rejoin(pair, inside, [start], at)
		_check(spur.size() == 2 and spur[0].exits[0].kind == "shortcut", "paper uses the same return from " + inside)
		for link in links:
			var line: PackedVector2Array = link.line
			var east := line[1].x > line[0].lerp(line[-1], 0.31).x
			_check(east == (link.kind == "shortcut"), "shutter on east side of " + inside)
	GameManager.set_story_flag(flag, saved)


func _geometry(rooms: Array[Dictionary]) -> void:
	var links := Chart.paths(rooms)
	for size in [Vector2(228, 122), Vector2(900, 455), Vector2(1190, 610)]:
		_junctions(rooms, links, size)
	var unique := {}
	for link in links:
		var stroke: PackedVector2Array = link.line
		# Even the first two surveyed stations may be joined by a wide detour.
		var ends: Array[Dictionary] = rooms.filter(func(r): return r.id in [link.a, link.b])
		var single: Array[Dictionary] = [link]
		for size: Vector2 in [Vector2(228, 122), Vector2(1032, 514)]:
			var view := Chart.frame(ends, size, 1, "", size.x < 300, single)
			for corner in stroke:
				_check(Rect2(Vector2.ZERO, size).has_point(view * corner), "detour clipped " + link.a + " / " + link.b)
		var key := str(stroke)
		_check(not unique.has(key), "duplicate ink " + link.a + " / " + link.b)
		unique[key] = true
		for room in rooms:
			if room.id == link.a or room.id == link.b:
				continue
			var p := Chart.station(room)
			for i in range(1, stroke.size()):
				var distance := Geometry2D.get_closest_point_to_segment(p, stroke[i - 1], stroke[i]).distance_to(
					p
				)
				_check(distance > 36, "false intersection " + room.id + " between " + link.a + " / " + link.b)
	checked += rooms.size()
	trails += links.size()


# Measure the rendered curves, not just control points. A small paper radius can
# otherwise hide two exits behind one stroke or make a pair of false forks.
func _junctions(rooms: Array[Dictionary], links: Array[Dictionary], size: Vector2) -> void:
	var compact := size.x < 300
	var view := Chart.frame(rooms, size, 1, "", compact, links)
	var crossings: Array[Vector2] = []
	var drawn: Array[PackedVector2Array] = []
	var branches := {}
	for link in links:
		var line := Chart.curve(link, view, compact)
		for point in [0, -1]:
			var room: String = link.a if point == 0 else link.b
			var bearing := line[point].direction_to(line[1 if point == 0 else -2])
			if not branches.has(room):
				branches[room] = []
			for other: Vector2 in branches[room]:
				_check(absf(bearing.angle_to(other)) >= deg_to_rad(24), "merged exits at " + room)
			branches[room].append(bearing)
		for other in drawn:
			_check(_clear_crossing(line, other, crossings), "tangled crossing near " + link.a + " / " + link.b)
		drawn.append(line)
	_check_crossing_targets(rooms, view, crossings, compact)


# A bridge is not a transfer. Exercise each possible rider or print location
# separately, using the same hit boxes as the map's mouse handler.
func _check_crossing_targets(rooms: Array[Dictionary], view: Transform2D,
		crossings: Array[Vector2], compact: bool) -> void:
	const Prints := preload("res://scripts/patrol/AfterlightArt.gd")
	const Post := preload("res://scripts/patrol/SideContours.gd")
	var chart := FullMap.new()
	chart._view = view
	chart._has_player = true
	for room in rooms:
		var center := view * Chart.station(room)
		if compact:
			for at in crossings:
				_check(center.distance_to(at) > 4.7, "crossing under pocket map station " + room.id)
			continue
		chart._centers = {room.id: center}
		chart._home = room.id
		chart._station_bounds({})
		for at in crossings:
			_check(chart._at(at).is_empty(), "crossing selects the rider at " + room.id)
		if room.id in Prints.KEYS or room.id in Post.PARCELS:
			chart._home = ""
			chart._station_bounds({room.id: [{"done":true}]})
			var size := clampf(Chart.node_radius(room) * Chart.symbol_scale(view) * 0.9, 22, 31)
			var tick := center + Vector2(1.15, 0.62) * size * 0.47
			_check(chart._at(tick) == room.id, "cannot select completed tick at " + room.id)
			var pins := ["parcel", "bookmark"] if room.id in Post.PARCELS else ["tool", "find", "bookmark"]
			chart._station_bounds({room.id: pins})
			for at in crossings:
				_check(chart._at(at).is_empty(), "crossing selects a marked stop at " + room.id)
	chart.free()


func _clear_crossing(a: PackedVector2Array, b: PackedVector2Array, crossings: Array[Vector2]) -> bool:
	var shared := a[0] == b[0] or a[0] == b[-1] or a[-1] == b[0] or a[-1] == b[-1]
	for i in range(1, a.size()):
		var bounds := Rect2(a[i-1], a[i] - a[i-1]).abs()
		for j in range(1, b.size()):
			if not bounds.intersects(Rect2(b[j-1], b[j] - b[j-1]).abs(), true):
				continue
			if shared and (i == 1 or i == a.size()-1) and (j == 1 or j == b.size()-1):
				continue
			var at: Variant = Geometry2D.segment_intersects_segment(a[i-1], a[i], b[j-1], b[j])
			if at != null:
				if shared or absf(a[i-1].direction_to(a[i]).cross(b[j-1].direction_to(b[j]))) < 0.5:
					return false
				crossings.append(at)
	return true


func _check_cursor(steps: Dictionary, zone: String) -> void:
	# A pathfinder can see a room that a player with four buttons can't select.
	for start in steps:
		var seen := {start: true}
		var queue := [start]
		while not queue.is_empty():
			for dest in steps[queue.pop_back()]:
				if not seen.has(dest):
					seen[dest] = true
					queue.append(dest)
		if seen.size() < steps.size():
			var missed := steps.keys().filter(func(id): return not seen.has(id))
			_check(false, "%s from %s skips %s" % [zone, start, missed])
			return


func _check_stations(m: FullMap, zone: String) -> void:
	var steps := {}
	for room in m._get_discovered_rooms():
		steps[room.id] = []
		for direction in FullMap.EXIT_DIRECTION.values():
			_check(m.select_room(room.id), "select " + room.id)
			m.navigate_rooms(direction)
			steps[room.id].append(m.get_selected_room_id())
	_check_cursor(steps, zone)


func _cursor_rooms(m: FullMap, zone: String) -> void:
	# Before the rest of the mountain is inked, a long passage used to
	# claim both axes at these forks, making a nearer branch unreachable.
	var forks := {
		"IceCave": ["blue_lantern_entrance", "black_square_maze", "spillway_turn",
				"broken_bridge_well", "inspection_walk", "rescue_prism_2"],
		"BlizzardHighlands": ["rescue_flag_run", "wind_spur", "rescue_flag_roost", "east_lee",
				"gauge_station", "gauge_basin", "lake_inlet", "rescue_vane_0", "second_lock_wind_gate",
				"guard_antechamber", "rescue_sail_hall"],
		"ForestPost": ["sap_kiln", "long_wick", "spout_run", "amber_west", "pine_cellar",
				"lantern_pitch", "turn_apron", "turn_basin"],
		"RimeWorks": ["press_gate", "red_flume", "tube_neck", "head_pool", "hollow_aqueduct",
				"shingle", "rime_tail"],
	}
	if forks.has(zone):
		GameManager.clear_room_progress()
		for id in forks[zone]:
			_mark(zone, id)
		_check(m.get_discovered_room_count() == forks[zone].size(), "partial survey " + zone)
		_check_stations(m, zone + " partial")
	if zone == "IceCave":
		GameManager.clear_room_progress()
		for id in ["rescue_cast_cauldron", "rescue_cast_pour", "rescue_cast_scrap",
				"rescue_cast_stove", "rescue_prism_0", "spillway_turn"]:
			_mark(zone, id)
		_check_stations(m, "foundry")
		for leg in [[Vector2.LEFT, "rescue_cast_stove"], [Vector2.UP, "rescue_prism_0"]]:
			_check(m.select_room("rescue_cast_pour") and m.navigate_rooms(leg[0])
					and m.get_selected_room_id() == leg[1], "distinct axes at the spout " + leg[1])
	for room in m._rooms:
		_mark(zone, room.id)
	_check(m.get_discovered_room_count() == m._rooms.size(), "full survey " + zone)
	_check_stations(m, zone)
	if zone == "IceCave":
		# The short return cage and the old bucket both rise. The
		# upward key must still reach the vault, even with both inked.
		for leg in [["die_bed", Vector2.RIGHT, "bell_hollow"],
				["bell_hollow", Vector2.UP, "echo_vault"],
				["echo_vault", Vector2.LEFT, "die_bed"],
				["die_bed", Vector2.UP, "stamp_walk"],
				["stamp_walk", Vector2.DOWN, "die_bed"]]:
			_check(m.select_room(leg[0]) and m.navigate_rooms(leg[1]) and m.get_selected_room_id() == leg[2],
					"fork from " + leg[0] + " to " + leg[2] + " selected " + m.get_selected_room_id())


func _station_clicks(m: FullMap, zone: String) -> void:
	var rooms := m._get_discovered_rooms()
	m._view = Chart.frame(rooms, m._map_canvas.size, 1.0, "", false, Chart.paths(rooms))
	m._centers.clear()
	for room in rooms:
		m._centers[room.id] = m._view * Chart.station(room)
	m._home = ""
	var checked_stops := 0
	for site in m._sites:
		if site.kind not in ["savepoint", "shop"] or not m._centers.has(site.room):
			continue
		checked_stops += 1
		m._station_bounds({site.room: [site.kind, "bookmark"]})
		var p: Vector2 = m._centers[site.room]
		for offset in [-20, -12, 12, 20]:
			_check(m._at(p + Vector2.RIGHT * offset) == site.room, "paired stamps at " + site.room)
		m._station_bounds({})
		_check(m._at(p + Vector2(27, 0)) != site.room, "no stale target after removing a pin")
	if zone == "BlizzardHighlands":
		var gate := "second_lock_wind_gate"
		m._station_bounds({gate: ["shop", "savepoint", "bookmark"]})
		for offset in [-32, -24, 0, 24, 32]:
			_check(m._at(m._centers[gate] + Vector2.RIGHT * offset) == gate, "three visible stamps at the wind gate")
	if zone == "IceCave":
		_check(checked_stops >= 5, "stop checks include the foundry")
		for home in ["rescue_cast_copper", "rescue_cast_cauldron"]:
			m._home = home
			var pin := "rescue_cast_copper" if home == "rescue_cast_cauldron" else "rescue_cast_cauldron"
			m._station_bounds({pin: ["bookmark"]})
			var at: Vector2 = m._centers[home]
			var to: Vector2 = m._centers[pin]
			var step := at.direction_to(to) * 15.0
			_check(m._at(at + step) == home and m._at(to - step) == pin, "closest icon at " + home)
		_recenter_between_clicks(m, rooms)


func _recenter_between_clicks(m: FullMap, rooms: Array[Dictionary]) -> void:
	m.open_map()
	m.select_room("rescue_cast_cauldron")
	m._change_zoom(1.2 - m._zoom)
	var target := "rescue_cast_copper"
	var point := Vector2.ZERO
	for twice in [false, true]:
		# A redraw after the first release places the target at the center.
		m._view = Chart.frame(rooms, m._map_canvas.size, m._zoom, m.get_selected_room_id(), false, Chart.paths(rooms))
		for room in rooms:
			m._centers[room.id] = m._view * Chart.station(room)
		m._station_bounds({})
		if not twice: point = m._centers[target]
		else: _check(m._at(point) != target, "the original position no longer names the target")
		for down in [true, false]:
			var event := InputEventMouseButton.new()
			event.position = point
			event.button_index = MOUSE_BUTTON_LEFT
			event.pressed = down
			event.double_click = twice and down
			m._on_map_canvas_input(event)
		_check(m.get_selected_room_id() == target, "both clicks address the same station")
	_check(is_equal_approx(m._zoom, m.SURVEY_ZOOM), "double click opens the recentered room")
	m.close_map()


func _crowded_junction(m: FullMap) -> void:
	var bend := PackedVector2Array([Vector2.ZERO, Vector2(20, 0), Vector2(20, 40), Vector2(120, 40)])
	var approach := Chart.to_gate(bend)
	_check(approach[-1] == Vector2(40, 40) and approach[0] == bend[0], "gate sits halfway along the drawn pass")
	bend.reverse()
	var reverse := Chart.to_gate(bend)
	_check(reverse[-1] == approach[-1] and reverse[0] == bend[0], "highlight the near side only")
	var size := m._map_canvas.size
	var room := size * 0.5
	var blocked: Array[Rect2] = [Rect2(0, 0, size.x, size.y - 44)]
	var trails: Array[PackedVector2Array] = []
	var anchors: Array[Vector2] = [room]
	var normal := m._label_center(room, 95, false, blocked, trails, anchors)
	_check(not normal.is_finite(), "don't fill the margin with passive labels")
	var active := m._label_center(room, 95, true, blocked, trails, anchors)
	_check(active.is_finite() and active.y > size.y - 44, "active room name clears the junction")
	_check(blocked.size() == 2 and not blocked[0].intersects(blocked[1]), "reserve the active caption")
	m._caption_hits = {"active": blocked[-1]}
	_check(m._at(active) == "active", "only drawn captions are clickable")
	m._caption_hits.clear()
	_check(m._at(active).is_empty(), "no invisible caption after changing sheets")
	blocked.clear()
	anchors.append(room + Vector2(48, -62))
	var caption := m._label_center(room, 95, false, blocked, trails, anchors)
	_check(caption.is_finite() and caption.y > room.y, "long caption stays away from the next room")
	trails.append(PackedVector2Array([room + Vector2(-70, 36), room + Vector2(70, 36)]))
	blocked.clear()
	caption = m._label_center(room, 95, false, blocked, trails, anchors)
	_check(caption.is_finite() and not m._crosses_corridor(blocked[0], trails),
			"caption clears the rounded ink, including a purchased ridge")


func _cursor_regions() -> void:
	var atlas := Atlas.new()
	# With both saddles and only parts of the north and south routes inked,
	# the central highlands can be skipped from all four surrounding peaks.
	var partial := ["RimeWorks", "ChimeFault", "BlizzardHighlands", "PackTraverse", "NorthTraverse"]
	for group in [partial, Atlas.PLATES.keys()]:
		atlas.marks.clear()
		var steps := {}
		for zone in group:
			atlas.marks[zone] = Atlas.PLATES[zone][1]
		for zone in group:
			steps[zone] = []
			for direction in FullMap.EXIT_DIRECTION.values():
				atlas.selected = zone
				atlas.navigate(direction)
				steps[zone].append(atlas.selected)
		_check_cursor(steps, "overview")
	atlas.free()


func _pin(m: CanvasLayer) -> void:
	# The two plates have been visited, but the skier has not banked new loot.
	_mark("ForestPost", "fir_line")
	for room in m._rooms:
		if room.id == "east_post":
			for e in room.exits:
				if e.get("target_room", "") == "fir_line":
					_mark("TestMap", room.id, e.position)
	var start := "res://scenes/maps/TestMap.tscn"
	GameManager.enter_room(start, "east_post", "冰川东邮站")
	var gold := GameManager.gold
	var hp := GameManager.player_hp
	SaveSystem.save()
	GameManager.gold += 21
	GameManager.player_hp -= 5
	m.open_map()
	m._toggle_atlas()
	m._focus_pass("ForestPost")
	_check(m._heading_for == "ForestPost" and not m._atlas.visible, "select real local doorway")
	m.close_map()
	var disk = JSON.parse_string(FileAccess.get_file_as_string(SaveSystem.SAVE_PATH))
	_check(
		disk.get("atlas_goal") == "ForestPost" and disk.gold == gold and disk.player_hp == hp, "only chart ink"
	)
	m.open_map()
	_check(m._heading_for == "ForestPost" and m._arrival.is_finite(), "restore crossing on next opening")
	m._toggle_atlas()
	m._focus_pass("TestMap")
	m.close_map()
	_check(GameManager.atlas_goal.is_empty(), "clear the bookmark from the current region")
	m.open_map()
	m._toggle_atlas()
	m._focus_pass("ForestPost")
	m.close_map()
	var known := MapRoom.new()
	known.map_path = Saddle.scene_file("ForestPost")
	known.room_id = "fir_line"
	_check(GameManager.is_room_discovered(known.map_path, known.room_id), "returning to a surveyed room")
	known.activate_for_player(self)
	known.free()
	disk = JSON.parse_string(FileAccess.get_file_as_string(SaveSystem.SAVE_PATH))
	_check(disk.atlas_goal == "" and disk.gold == gold and disk.player_hp == hp, "arrival persists only the map")
	GameManager.gold = gold
	GameManager.player_hp = hp


# Exercise the real room installer, including upper ledges and the single
# sloping floor. These are existing stops, never new pins or journal pages.
const MATCHES := {
	"ForestPost": ["pine_cellar", "ash_sleeping", "long_wick", "winter_wax"],
	"RimeWorks": ["lamp_well", "lamp_glove", "ice_pilot", "pilot_signal"],
	"WindAbbey": ["spare_bed", "spare_lining", "knot_row", "strung_warp"],
	"ChimeFault": ["hearth_bend", "handed_notes", "blue_log", "ore_tally"],
	"MoonTraverse": ["meridian", "two_poles", "evening_glass", "dusk_light"],
}


func _replies(root, zone: String) -> void:
	const Letters := preload("res://scripts/patrol/PatrolLetters.gd")
	var sites: Array = MATCHES[zone]
	var page: String = sites[1]
	var work: String = sites[3]
	var read_flag := StoryLogManager.get_read_flag(page)
	var old := GameManager.story_flags.duplicate()
	var suffix := "\n\n留在背面的签字。"
	_check(Letters.read(page, Letters.FIRST_PRINT[page] + suffix) == Letters.TEXT[page] + suffix
		and Letters.read(page, suffix) == suffix, zone + " old editions keep their signatures")
	var pins: Dictionary = root.book.collectables.duplicate(true)
	var player = root.get_node("Player")
	Input.action_press("brake")
	for key in [page, work, read_flag]:
		GameManager.set_story_flag(key, false)
	for i in [0, 2]:
		var room: Dictionary = root.book.routes[sites[i]]
		var here: String = sites[i + 1]
		var there: String = work if i == 0 else page
		var stop: Dictionary = room.stops.filter(func(s): return s.flag == here)[0]
		player.travel_rescue_passage(room.origin + stop.place + Vector2(-76, -54))
		for tick in 20:
			await get_tree().physics_frame
		var hill = root.active
		var reply = hill.get_node_or_null("TrailReply")
		_check(hill.route.id == room.id and reply != null, room.id + " matching object on arrival")
		if reply == null:
			continue
		var edge: PackedVector2Array = hill._support(stop.place)
		var x: float = reply.position.x
		_check(x > edge[0].x + 40 and x < edge[-1].x - 40 and
			hill._foot(edge, x).distance_to(reply.position) < 0.1 and
			x < hill.marks[here].position.x - 110, room.id + " supported beside the original")
		_check(reply.fixture == hill.marks[here] and not hill.marks.values().has(reply)
			and reply.collision_layer == 0 and reply.collision_mask == 0, room.id + " clear of skis and pins")
		if i == 2:
			_check(reply.found and reply.worked and not reply.detail().is_empty(), room.id + " reloaded pair")
			GameManager.set_story_flag(read_flag, false)
			GameManager.set_story_flag(work, false)
		_check(reply.detail().is_empty() and not reply.can_focus(), room.id + " no early clue")
		GameManager.set_story_flag(there)
		var hint: String = reply.detail()
		_check(hint.length() > 0 and hint.length() <= 20 and reply.can_focus()
			and InteractionFocus._nearest_target(player, true) == reply, room.id + " inspect either order")
		var flags := GameManager.story_flags.duplicate()
		var journal := StoryLogManager.serialize()
		var gold := GameManager.gold
		reply.use_focused()
		_check(InteractionFocus._inspection == reply and InteractionFocus._observation == hint and
			GameManager.story_flags == flags and GameManager.gold == gold and
			StoryLogManager.serialize() == journal, room.id + " one observation, no rewards or writes")
		player.travel_rescue_passage(hill.marks[here].global_position + Vector2.UP * 35)
		for tick in 14:
			await get_tree().physics_frame
		_check(InteractionFocus._nearest_target(player, true) == hill.marks[here], room.id + " original stop wins")
		GameManager.set_story_flag(here)
		var both: String = reply.detail()
		GameManager.set_story_flag(there, false)
		var local: String = reply.detail()
		_check(not both.is_empty() and not local.is_empty() and both != hint and local != hint and
			local != both, room.id + " three distinct readings")
		# Return with just the historical journal flag and the working fixture.
		GameManager.set_story_flag(page, false)
		GameManager.set_story_flag(read_flag)
		GameManager.set_story_flag(work)
		_check(reply.found and reply.worked and reply.detail() == both, room.id + " journal-only old sheet")
	Input.action_release("brake")
	for key in [page, work, read_flag]:
		GameManager.set_story_flag(key, old.get(key, false))
		if not old.has(key):
			GameManager.story_flags.erase(key)
	_check(root.book.collectables == pins, zone + " unchanged collection")


func _run() -> void:
	_rows()
	_passes()
	_cursor_regions()
	TrailOptions.values.titles = false
	var art := {}
	for zone in Atlas.PLATES:
		var root = load(Saddle.scene_file(zone)).instantiate()
		root.area_title = ""
		get_tree().root.add_child(root)
		get_tree().current_scene = root
		for i in 5:
			await get_tree().physics_frame
		var m = root.get_node("HUD/Minimap/FullMap")
		m._collect_map_data()
		_check(Guide.view(root) != null and not Guide.question(root).is_empty(), "folio " + zone)
		var sheet: Array[Dictionary] = m._rooms
		_geometry(sheet)
		if zone in ["IceCave", "SnowyPeak"]:
			_parallel_mouths(zone, m)
		if zone == "TestMap":
			_crowded_junction(m)
			_pin(m)
		if root.has_method("survey_routes"):
			var book = root.book
			_forks(root.scene_file_path, book, sheet)
			var found := 0
			for lane in book.routes.values():
				if lane.has("assignment"):
					art[lane.assignment] = true
				if lane.category != book.DESCENT:
					continue
				found += 1
				var cage: bool = lane.id == "hollow_rail"
				_check(lane.hidden and lane.ports.size() == (3 if cage else 2), "concealed downhill")
				if cage:
					var lift: Dictionary = lane.ports[2]
					_check(lift.target == "ladle_yard" and lift.lock == lane.assignment
						and lift.unlatch == "ore_cage_ridden", "earned ore cage")
					_check(lane.lifts[0][2] == lift.lock, "cage and door share the counterweight")
				_check(lane.ground[-1].y - lane.ground[0].y > 500, "drop across " + zone)
				var high: Dictionary = book.routes[lane.ports[0].target]
				var low: Dictionary = book.routes[lane.ports[1].target]
				_check(
					(
						high.ports.any(func(port): return port.target == lane.id and port.lock == lane.assignment)
						and low.category == book.MAIN
					),
					"earned by the correct outing"
				)
				_check(
					low.ports.any(
						func(port): return port.target == lane.id and port.lock == lane.ports[1].unlatch
					),
					"no early entry from below: " + zone
				)
			_check(found == 1, "one return in " + zone)
		_cursor_rooms(m, zone)
		_station_clicks(m, zone)
		if zone in MATCHES:
			await _replies(root, zone)
		get_tree().current_scene = null
		root.queue_free()
		for i in 4:
			await get_tree().physics_frame
		GameManager.clear_room_progress()
	_check(
		art.size() == Guide.INSCRIPTIONS.size() and art.keys().all(func(key): return Guide.INSCRIPTIONS.has(key)),
		"all excursions carry a before and after"
	)
	print("SURVEYED ", checked, " ROADS ", trails)
	if not failed:
		print("ATLAS_COURSE_AUDIT_OK")
	get_tree().quit(int(failed))
