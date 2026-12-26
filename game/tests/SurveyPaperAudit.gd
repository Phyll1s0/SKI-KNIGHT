extends "res://tests/SurveyRollsAudit.gd"

const Paper := preload("res://scripts/ui/SurveyPaper.gd")
const MapInk := preload("res://scripts/ui/MountainChart.gd")


func _run() -> void:
	if not OS.get_user_data_dir().get_file().begins_with("Skiknight-Campaign-QA-"):
		get_tree().quit(2)
		return
	TrailOptions.values.titles = false
	var state := {"current_scene": VILLAGE, "gold": 105, "story_flags": {"village_departure": true}}
	SaveSystem.apply_progress(state, true)
	var village = await _arrive_at(VILLAGE)
	var atlas: FullMap = village.get_node("HUD/Minimap/FullMap")
	await _press(KEY_M)
	_expect(not atlas.visible and not get_tree().paused, "no paper at the prologue")
	_expect(Rolls.buy(1) and not Rolls.buy(5), "first outline, not the peak")
	await _press(KEY_M)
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
		atlas.close_map()
		GameManager.chart_ground(path, first, world.get_node("Player").global_position)
		atlas.open_map()
		_expect(atlas.get_discovered_room_count() == 1 and atlas._zoom == 1.0, "one real room " + zone)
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
		_expect(old == GameManager.charted_tracks and ink == GameManager.discovered_rooms and GameManager.atlas_goal == "",
			"paper never writes a travelled road")
		atlas.close_map()
		_depart(world)

		var post: String = Paper.Patrol.STOPS[zone].scene
		world = await _arrive_at("res://scenes/maps/%s.tscn" % post)
		atlas = world.get_node("HUD/Minimap/FullMap")
		atlas.open_map()
		var height: Array[Dictionary] = atlas._underlay
		_check_span(atlas._rooms, height, post)
		for lane in world.book.routes.values():
			var included := height.any(func(item): return item.id == lane.id)
			_expect(included == (lane.category == world.book.MAIN), "revealed a valley or missed public snow " + lane.id)
		atlas.close_map()
		_depart(world)

	village = await _arrive_at(VILLAGE)
	atlas = village.get_node("HUD/Minimap/FullMap")
	await _press(JOY_BUTTON_BACK, true)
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
	print("TRACING ", zone, " ", ridge.size())
