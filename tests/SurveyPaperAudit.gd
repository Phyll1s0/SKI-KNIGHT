extends "res://tests/SurveyRollsAudit.gd"

const Paper := preload("res://scripts/ui/SurveyPaper.gd")
const MapInk := preload("res://scripts/ui/MountainChart.gd")


func _run() -> void:
	if not OS.get_user_data_dir().get_file().begins_with("Skiknight-Campaign-QA-"):
		get_tree().quit(2)
		return
	_one_way()
	TrailOptions.values.titles = false
	var state := {"current_scene": VILLAGE, "gold": 105, "story_flags": {"village_departure": true}}
	SaveSystem.apply_progress(state, true)
	var village = await _arrive_at(VILLAGE)
	var atlas: FullMap = village.get_node("HUD/Minimap/FullMap")
	await _press(KEY_M)
	_expect(atlas.visible and atlas._nearby.visible and not atlas._paper.visible and get_tree().paused,
			"free village route before any purchase")
	_expect(not atlas._nearby.has_records and atlas._nearby.step.key == "ReturnToPass"
			and GameManager.gold == 105 and not Rolls.owned(1), "a free route never buys a sheet")
	await _press(KEY_M)
	_expect(Rolls.buy(1) and not Rolls.buy(5), "first outline, not the peak")
	await _press(KEY_M)
	_expect(atlas._nearby.visible and atlas._nearby.has_records, "map still opens the nearby route")
	await _press(KEY_PAGEDOWN)
	_expect(atlas._nearby.chart.visible, "chapter landmarks before the collection")
	await _press(KEY_PAGEDOWN)
	_expect(atlas.visible and atlas._paper.visible and atlas._paper.acts == [1], "village opens purchased paper")
	await _press(JOY_BUTTON_DPAD_RIGHT, true)
	_expect(atlas._paper.act == 1, "no future tab")
	await _press(JOY_BUTTON_B, true)
	_expect(not atlas.visible and not get_tree().paused, "one step back to the village")
	_depart(village)

	for i in Rolls.Journey.SPINE.size():
		var zone: String = Rolls.Journey.SPINE[i]
		var path := "res://scenes/maps/%s.tscn" % zone
		var world := await _arrive_at(path)
		atlas = world.get_node("HUD/Minimap/FullMap")
		var first: String = Paper.APPROACH[zone][0]
		GameManager.discover_room(path, first)
		if i > 0:
			_expect(Paper.outline(zone, []).is_empty() and Rolls.buy(i + 1), "sell after arrival: " + zone)
		# A scene with no ink can still show the purchased ridge, not a pin.
		GameManager.charted_tracks.erase(path)
		atlas.open_map()
		var rooms := atlas._rooms
		_expect(atlas._underlay.size() == Paper.APPROACH[zone].size() and atlas.get_discovered_room_count() == 0,
			"early outline with no survey " + zone)
		_check_span(rooms, atlas._underlay, zone)
		if i == 0:
			await _check_first_roll(atlas)
		else:
			_check_arrival(world, atlas, zone, false)
		atlas.close_map()
		GameManager.chart_ground(path, first, world.get_node("Player").global_position)
		atlas.open_map()
		_expect(atlas.get_discovered_room_count() == 1 and atlas._zoom == 1.0, "one real room " + zone)
		if zone == "GlacierMaze":
			_check_first_tracks(world, atlas, path, first)
		for point in atlas._underlay:
			if point.id != first:
				_expect(not atlas.select_room(point.id) and not GameManager.can_mark(zone, point.id),
					"paper became a selectable destination: " + point.id)
		_expect(atlas._atlas.chart.network.size() <= i + 1, "discovered areas only " + zone)
		var old := GameManager.charted_tracks.duplicate(true)
		var ink := GameManager.discovered_rooms.duplicate(true)
		atlas._toggle_paper()
		_expect(atlas._paper.visible and atlas._paper.act == i + 1, "book opens to this chapter")
		await _press(JOY_BUTTON_DPAD_RIGHT, true)
		_expect(atlas._paper.act == 1, "turn over to the first sheet")
		await _press(KEY_LEFT)
		_expect(atlas._paper.act == i + 1, "turn back on keyboard")
		await _press(KEY_ESCAPE)
		_expect(atlas.visible and not atlas._paper.visible and get_tree().paused, "back to trail map")
		if i == 1:
			await _check_zoom_stack(atlas)
		_expect(old == GameManager.charted_tracks and ink == GameManager.discovered_rooms and GameManager.atlas_goal == "",
			"paper never writes a travelled road")
		atlas.close_map()
		_depart(world)

	# Only visit upper side roads after the paper-only journey: their
	# surveyed rooms must (correctly) register another region on the atlas.
	for zone in Rolls.Journey.SPINE:
		var post: String = Paper.Patrol.STOPS[zone].scene
		var world := await _arrive_at("res://scenes/maps/%s.tscn" % post)
		atlas = world.get_node("HUD/Minimap/FullMap")
		atlas.open_map()
		_check_arrival(world, atlas, post, true)
		var height: Array[Dictionary] = atlas._underlay
		_check_span(atlas._rooms, height, post)
		for lane in world.book.routes.values():
			var included := height.any(func(item): return item.id == lane.id)
			_expect(included == (lane.category == world.book.MAIN), "revealed a valley or missed public snow " + lane.id)
		_check_folds(atlas._rooms, height)
		_check_flags(world.book, atlas._rooms, height)
		_check_retired_mouths(world, atlas)
		_side_sheet(atlas, height, post)
		atlas.close_map()
		_depart(world)

	await _saddles()
	village = await _arrive_at(VILLAGE)
	atlas = village.get_node("HUD/Minimap/FullMap")
	await _press(JOY_BUTTON_BACK, true)
	_expect(atlas._nearby.visible, "Back opens the route on the way home")
	await _press(JOY_BUTTON_X, true)
	_expect(atlas._paper.act == 5 and atlas._paper.acts.size() == 5, "five paper maps from the village")
	await _press(KEY_ESCAPE)
	_expect(not get_tree().paused and GameManager.gold == 0, "no rebooking or accidental pause")
	_depart(village)
	await _frames(3)
	for problem in failures:
		push_error("PAPER: " + problem)
	if failures.is_empty():
		print("SURVEY_PAPER_AUDIT_OK")
	get_tree().quit(int(not failures.is_empty()))


func _check_arrival(world: Node, atlas: FullMap, zone: String, patrol: bool) -> void:
	var view := atlas._approach
	if view.is_empty() or not view.has("fixtures"):
		_expect(false, zone + " empty approach")
		return
	var fixtures: Array = view.fixtures
	_expect(fixtures.filter(func(f): return f.kind == "cave").size() == 1, zone + " return door")
	var fences := world.get_tree().get_nodes_in_group("ability_gate").filter(func(gate):
		return world.is_ancestor_of(gate) and not gate.is_gate_open() and gate.global_position.x < 700.0)
	_expect(fixtures.filter(func(f): return f.kind == "fence").size() == fences.size(), zone + " timber gate")
	var stops := 1 if patrol else 2
	if zone == "GlacierMaze":
		stops += 1
	_expect(fixtures.size() == stops + fences.size(), zone + " unexpected landmarks")
	for item in fixtures:
		_expect(item.crop.has_area() and Rect2(Vector2.ZERO, item.sheet.get_size()).encloses(item.crop),
				zone + " invalid landmark crop")
	if patrol: return
	var skier = world.get_node("Player")
	var back = world.get_node("PortalBack")
	_expect(fixtures.any(func(f): return f.kind == "savepoint"), zone + " missing camp")
	_expect(not GameManager.chart_has_room(world.scene_file_path, GameManager.current_room_id)
			and not GameManager.sighted_places.has(world.scene_file_path), zone + " preview counted as a visit")
	skier.face_passage_exit(false)
	_expect(InteractionFocus._passage_hint(skier).is_empty(), zone + " announced the previous area on arrival")
	skier.face_passage_exit(true)
	_expect(InteractionFocus._passage_hint(skier) == back.destination_hint(), zone + " lost return hint")
	skier.face_passage_exit(false)


func _check_first_tracks(world: Node, atlas: FullMap, path: String, id: String) -> void:
	atlas._toggle_survey()
	_expect(atlas._on_approach(), "close view after buying a sheet keeps the first bank")
	atlas._toggle_survey()
	_expect(not atlas._on_approach(), "one step back still shows the purchased region")
	var tracks := GameManager.charted_tracks.duplicate(true)
	var stamps := GameManager.sighted_places.duplicate(true)
	var skier := world.get_node("Player") as CharacterBody2D
	var start := skier.global_position
	skier.global_position.x = 328.0
	GameManager.chart_ground(path, id, skier.global_position)
	atlas.PLACES.encounter(path, skier.global_position, atlas._sites)
	var approach := atlas.APPROACH.at(world, skier, atlas._survey, atlas._sites)
	_expect(approach.get("fixtures", []).size() == 3, "a sliver of cable must not erase the door, camp and sled")
	var stamps_here: Dictionary = GameManager.sighted_places.get(path, {})
	_expect(stamps_here.keys() == ["savepoint:250:860"], "the sled is in sight but not stamped yet")
	# A visit beyond the bank or a legacy full sheet takes precedence.
	atlas.PLACES.encounter(path, Vector2(680, 844), atlas._sites)
	_expect(atlas.APPROACH.at(world, skier, atlas._survey, atlas._sites).is_empty(), "never hide a known mouth")
	GameManager.sighted_places = stamps
	GameManager.charted_tracks[path][id] = {"*": true}
	_expect(atlas.APPROACH.at(world, skier, atlas._survey, atlas._sites).is_empty(), "never crop an older full survey")
	GameManager.charted_tracks = tracks
	skier.global_position = start


func _check_first_roll(atlas: FullMap) -> void:
	var tracks := GameManager.charted_tracks.duplicate(true)
	_expect(not atlas._approach.is_empty() and not atlas._on_approach(), "village paper opens on the ridge")
	await _press(KEY_EQUAL)
	_expect(atlas._on_approach(), "zoom from uninked paper to the village slope")
	await _press(JOY_BUTTON_RIGHT_SHOULDER, true)
	_expect(not atlas._on_approach() and is_equal_approx(atlas._zoom, 1.0) and not atlas._paper.visible,
			"return to the uninked ridge before turning the page")
	atlas._step_zoom(true, Vector2(100, 120))
	_expect(atlas._on_approach(), "one wheel notch reaches a real slope")
	atlas._step_zoom(false, Vector2(100, 120))
	_expect(not atlas._on_approach() and is_equal_approx(atlas._zoom, 1.0), "wheel returns to the ridge")
	_expect(tracks == GameManager.charted_tracks and atlas.get_discovered_room_count() == 0,
			"zooming a purchased sheet never records a trail")


func _check_zoom_stack(atlas: FullMap) -> void:
	await _press(KEY_MINUS)
	_expect(atlas._atlas.visible, "zoom out to the mountain")
	atlas._atlas.selected = "TestMap"
	await _press(JOY_BUTTON_RIGHT_SHOULDER, true)
	_expect(atlas._paper.visible and not atlas._atlas.visible, "zoom out to purchased paper")
	await _press(JOY_BUTTON_B, true)
	_expect(atlas._atlas.visible and not atlas._paper.visible and atlas._atlas.selected == "TestMap",
			"back from paper remembers the mountain and highlighted area")
	if not atlas._atlas.visible:
		atlas._toggle_atlas()
	var wheel := InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
	wheel.position = atlas._atlas.get_global_rect().get_center()
	wheel.pressed = true
	get_viewport().push_input(wheel, true)
	await _frames(2)
	_expect(atlas._paper.visible and not atlas._atlas.visible, "the wheel can also reach the paper")
	await _press(KEY_EQUAL)
	_expect(atlas._atlas.visible and not atlas._paper.visible, "zoom in one sheet at a time")
	await _press(KEY_ESCAPE)
	_expect(atlas.is_open() and not atlas._atlas.visible and get_tree().paused, "the next back returns to the region")


# Recall a visited, now inactive slope. The old foot of the bend no
# longer goes anywhere; visiting it isn't a visit to the new high sill.
func _check_retired_mouths(world, atlas: FullMap) -> void:
	const LEGACY := {
		"ForestPost": ["cave:23485:-8380", "cave:10975:-8473"],
		"RimeWorks": ["cave:24785:-8380", "cave:15825:-8567"],
		"WindAbbey": ["cave:20685:-11480", "cave:14221:-11479"],
		"ChimeFault": ["cave:21085:-14580", "cave:9825:-14691"],
		"MoonTraverse": ["cave:265:-26980", "cave:16475:-26825"],
	}
	var path: String = world.scene_file_path
	var seen: Array = LEGACY[path.get_file().get_basename()]
	var original = GameManager.sighted_places.get(path)
	GameManager.sighted_places[path] = {seen[0]: true, seen[1]: true}
	var retained := []
	for place in atlas.PLACES.collect(world, atlas._survey):
		if place.node == null:
			retained.append(place.key)
	_expect(retained == [seen[1]], "only the surviving entrance in " + path + ": " + str(retained))
	if original == null:
		GameManager.sighted_places.erase(path)
	else:
		GameManager.sighted_places[path] = original


# Exercise both saddles without gifting their other mouths or a chapter.
func _saddles() -> void:
	for area in Paper.Saddles.SADDLES:
		var path := Paper.Saddles.scene_file(area)
		var world := await _arrive_at(path)
		var atlas: FullMap = world.get_node("HUD/Minimap/FullMap")
		for zone in Rolls.Journey.SPINE:
			var stop: Array = Paper.Saddles.STOPS[zone]
			if stop[3] != area: continue
			var act := Rolls.chapter(zone)
			var scene := Paper.Saddles.scene_file(zone)
			var key := "traverse_open_" + String(zone).to_snake_case()
			GameManager.discover_room(path, stop[4])
			GameManager.chart_ground(path, stop[4], stop[5])
			GameManager.enter_room(path, stop[4], "")
			GameManager.discover_room(scene, stop[1])
			GameManager.chart_ground(scene, stop[1], stop[2])
			for visited in [false, true]:
				GameManager.set_story_flag(key, visited)
				var before := GameManager.charted_tracks.duplicate(true)
				atlas.open_map()
				atlas._toggle_paper()
				var sheet := atlas._paper
				_expect(not sheet._col.is_empty() and sheet._home == stop[4], "missing saddle position " + zone)
				_expect((sheet._ports.get(act, "") == stop[4]) == visited, "saddle latch " + zone)
				if visited:
					_expect(sheet.act == act, "nearest valid return " + zone)
					var far := 5 if area == Paper.Saddles.WEST else 1
					sheet._turn(far)
					_expect(not sheet._ports.has(far), "an indirect pass is not a direct stop")
					sheet._turn(act)
				_expect(GameManager.charted_tracks == before, "saddle sketch cannot draw new terrain")
				atlas.close_map()
		_depart(world)


# Exercise a real surveyed side mouth in every act, with a different
# station selected. The portrait belongs to the skier, not the cursor.
func _side_sheet(atlas: FullMap, ridge: Array[Dictionary], zone: String) -> void:
	var scene := "res://scenes/maps/%s.tscn" % zone
	var ids := ridge.map(func(r): return r.id)
	for room in atlas._rooms:
		if room.id in ids or room.get("hidden", false): continue
		for edge in room.exits:
			if edge.target_room not in ids or edge.has("destination_scene") or MapInk.locked(edge): continue
			GameManager.discover_room(scene, room.id)
			GameManager.chart_ground(scene, room.id, edge.position)
			GameManager.discover_room(scene, edge.target_room)
			GameManager.chart_ground(scene, edge.target_room, edge.passage_peer)
			GameManager.enter_room(scene, room.id, room.name)
			_expect(atlas.select_room(edge.target_room), "select the trunk from " + room.id)
			var ink := GameManager.charted_tracks.duplicate(true)
			atlas._toggle_paper()
			var spur := atlas._paper._spur
			_expect(spur.size() == 2 and spur[0].id == room.id and spur[1].id in ids,
					"trace the known exit from " + room.id + " on " + zone)
			_expect(spur.size() == 2 and MapInk.paths(spur).size() == 1 and
					spur[0].station == MapInk.station(room), "station follows ink on " + zone)
			var page: int = atlas._paper.act
			atlas._paper.flip(1)
			_expect(atlas._paper.act != page and not atlas._paper._spread.any(func(plate): return plate.zone == zone),
					"no borrowed rider on another page " + room.id)
			atlas._paper.flip(-1)
			_expect(atlas._paper.act == page and atlas._paper._spur == spur and atlas._paper._home == room.id,
					"keep the real fork on return " + room.id)
			_expect(GameManager.charted_tracks == ink and GameManager.atlas_goal.is_empty(), "no new survey or goal")
			atlas._toggle_paper()
			return
	_expect(false, "missing open side fork on " + zone)


# A return line should never manufacture a junction on a bought sheet.
func _check_folds(rooms: Array[Dictionary], ridge: Array[Dictionary]) -> void:
	var spine := MapInk.paths(ridge)
	for room in rooms:
		var chain := Paper.rejoin(rooms, room.id, ridge)
		if chain.is_empty(): continue
		var drawn := spine.duplicate()
		for branch in MapInk.paths(chain):
			for link in drawn:
				if link.a in [branch.a, branch.b] or link.b in [branch.a, branch.b]:
					continue
				_expect(not _crosses(branch.line, link.line),
						"false branch at " + room.id + " between " + link.a + " and " + link.b)
			drawn.append(branch)


# A rider may first arrive by a blind drop, or know the whole way back.
# Both change the frame. Test the rounded route actually sent to the canvas.
func _check_thread(rooms: Array[Dictionary], ridge: Array[Dictionary], zone: String) -> void:
	var sheet := Paper.new()
	sheet._zone = zone
	sheet.acts = Rolls.library()
	sheet._turn(Rolls.chapter(zone))
	var half := 0 if zone in Paper.APPROACH else 1
	for room in rooms:
		var alone: Array[Dictionary] = [room]
		for ink in [alone, rooms]:
			sheet._spur = Paper.rejoin(ink, room.id, ridge)
			var views := sheet._spread_views()
			var seam := sheet._thread(views)
			var rise := (seam[-1].y - seam[0].y) * (1 if sheet.act == 4 else -1)
			_expect(rise > 60, "wrong direction at " + room.id)
			for p in seam:
				_expect(p.y >= 36 and p.y <= 528, "thread outside page: " + room.id)
			for junction in ridge + sheet._spur:
				var at := views[half] * MapInk.station(junction)
				if at.is_equal_approx(seam[0]) or at.is_equal_approx(seam[-1]): continue
				for i in range(1, seam.size()):
					var near := Geometry2D.get_closest_point_to_segment(at, seam[i-1], seam[i])
					_expect(near.distance_to(at) >= 24, "thread beside a false landing: " + room.id)
			for link in MapInk.paths(ridge) + MapInk.paths(sheet._spur):
				var line := Paper.Ink.PROFILE.curved(views[half] * link.line, 26.0)
				_expect(not _crosses(seam, line, true), "thread crosses ink at " + room.id)
	sheet.free()


func _crosses(a: PackedVector2Array, b: PackedVector2Array, allow_ends := false) -> bool:
	for i in range(1, a.size()):
		for j in range(1, b.size()):
			var hit = Geometry2D.segment_intersects_segment(a[i - 1], a[i], b[j - 1], b[j])
			if hit != null and not (allow_ends and minf(a[0].distance_to(hit), a[-1].distance_to(hit)) < 1):
				return true
	return false


func _check_flags(book, rooms: Array[Dictionary], height: Array[Dictionary]) -> void:
	var backward := height.duplicate()
	backward.reverse()
	for room in rooms:
		if room.trunk: continue
		var expected := [room.id]
		var here: Dictionary = book.routes[room.id]
		while here.category != book.MAIN and expected.size() <= 3:
			var signs: Array = here.ports.filter(func(p): return p.get("homeward", false))
			if signs.size() != 1: break
			here = book.routes[signs[0].target]
			expected.append(here.id)
		var route := Paper.rejoin(rooms, room.id, backward)
		_expect(route.size() >= 2 and book.routes[route[-1].id].category == book.MAIN,
			"lost the route from " + room.id)
		# A discovered shortcut may be shorter than the public trail.
		_expect(route.size() < expected.size() or route.map(func(r): return r.id) == expected,
			"paper disagrees with the flag at " + room.id)


func _one_way() -> void:
	var root := Paper._point("root", Vector2(100, 45))
	var side := Paper._point("landing", Vector2(30, 200))
	var bridge := Paper._point("shaft", Vector2(42, 65))
	var ridge: Array[Dictionary] = [root]
	var ink: Array[Dictionary] = [root, side]
	root.exits.append({"target_room": "landing"})
	side.exits.append({"target_room": "root", "unlock_flag": "audit_closed_shaft"})
	side.exits.append({"target_room": "shaft"})
	bridge.exits.append({"target_room": "root"})
	_expect(Paper.rejoin(ink, "root", ridge).is_empty(), "no spur on a ridge")
	_expect(Paper.rejoin(ink, "shaft", ridge).is_empty(), "no unknown skier")
	_expect(Paper.rejoin(ink, "landing", []).is_empty(), "no free survey")
	var stranded := Paper.rejoin(ink, "landing", ridge)
	_expect(stranded.size() == 1 and MapInk.paths(stranded).is_empty(),
			"show position but never connect through a one-way drop, closed door or missing survey")
	side.exits.append({"target_room": "root", "destination_scene": VILLAGE})
	_expect(Paper.rejoin(ink, "landing", ridge).size() == 1, "ignore a destination with the same id abroad")
	ink.append(bridge)
	var linked := Paper.rejoin(ink, "landing", ridge)
	_expect(linked.size() == 3 and MapInk.paths(linked).size() == 2 and linked[1].id == "shaft",
			"draw only the actual, usable connection")
	_expect(side.exits.size() == 3 and root.exits.size() == 1, "never rewrite ink to make an exit")
	var lamp := Paper._point("lamp", Vector2(50, 60))
	side.exits.append({"target_room": "lamp", "homeward": true})
	lamp.exits.append({"target_room": "root", "homeward": true})
	_expect(Paper.rejoin(ink, "landing", ridge)[1].id == "shaft", "unseen flag cannot reveal the lamp")
	ink.append(lamp)
	_expect(Paper.rejoin(ink, "landing", ridge)[1].id == "lamp", "follow the known flag on a tie")
	lamp.exits[0].unlock_flag = "audit_closed_shaft"
	_expect(Paper.rejoin(ink, "landing", ridge)[1].id == "shaft", "a flag cannot bypass a lock")
	lamp.exits[0].erase("unlock_flag")
	side.exits[0].erase("unlock_flag")
	_expect(Paper.rejoin(ink, "landing", ridge).size() == 2, "still prefer a shorter unlocked path")


func _check_span(all: Array[Dictionary], ridge: Array[Dictionary], zone: String) -> void:
	var real := {}
	for room in all:
		real[room.id] = room
	_expect(not ridge.is_empty(), "empty ridge " + zone)
	if ridge.is_empty():
		return
	for point in ridge:
		_expect(real.has(point.id) and point.station == MapInk.station(real[point.id]), "misplaced contour " + point.id)
		for edge in point.exits:
			_expect(edge.size() == 1 and real[point.id].exits.any(func(gate):
				return not gate.get("hidden", false) and gate.target_room == edge.target_room),
				"unverified paper crossing " + point.id + " / " + edge.target_room)
		_expect(not MapInk.route(ridge, ridge[0].id, point.id).is_empty(), "disconnected contour " + point.id)
	_check_thread(all, ridge, zone)
	print("TRACING ", zone, " ", ridge.size())
