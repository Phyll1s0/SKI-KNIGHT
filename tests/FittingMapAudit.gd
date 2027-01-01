extends "res://tests/PrintSlopeAudit.gd"

# Physical receiver positions and the inventory are checked independently.
# These placements are fixtures, not traversal or progression grants in-game.
const Pack := preload("res://scripts/systems/TrailPack.gd")
var visited := {}


func _run() -> void:
	if not _print_isolated():
		get_tree().quit(2)
		return
	TrailOptions.values.titles = false
	var clean := SaveSystem.capture_progress().duplicate(true)
	get_tree().current_scene = null
	for area in Journey.BOOKS:
		var book: Book = load("res://scripts/patrol/%sBook.gd" % Journey.BOOKS[area]).new()
		for room in book.routes.values():
			for stop in room.stops:
				var tool := Pack.Relics.gauge_for(stop.flag)
				if tool.is_empty() and stop.flag not in Pack.INSTALLED.values():
					continue
				_hold([])
				SaveSystem.apply_progress(clean.duplicate(true))
				label = stop.flag
				if not await _camp(area, room, stop.place.x):
					return
				await _frames(5)
				var map = get_tree().current_scene
				var bench = map.active.get_node(stop.flag)
				var foot: Vector2 = bench.global_position
				if absf(foot.y - rider.global_position.y) > 100:
					GameManager.chart_ground(map.scene_file_path, room.id, foot)
					_expect(not map.get_node("HUD/Minimap")._prints.encounter(map, room.id), room.id + " lower road")
				# A stamp can survive even when the skier has slid off the
				# step. Check both approaches after releasing the brake.
				for side in [-1, 1]:
					var sole := foot + Vector2(72 * side, 0)
					sole.y = map.get_node("HUD/Minimap")._survey.nearest_floor(sole + Vector2.DOWN * 12, 115.0)
					_hold([KEY_S])
					rider.travel_rescue_passage(sole + Vector2.UP * 29)
					await _frames(16)
					_expect(bench.can_focus(), "%s approach %d" % [stop.flag, side])
					_hold([])
					await _frames(60)
					_expect(bench.can_focus(), "%s slid out of reach %d" % [stop.flag, side])
				_hold([KEY_S])
				rider.travel_rescue_passage(foot + Vector2.UP * 29)
				await _frames(12)
				GameManager.chart_ground(map.scene_file_path, room.id, rider.global_position)
				await _check_receiver(map, room.id, stop.needs if tool.is_empty() else tool, foot)

	_hold([])
	for area in ["TestMap", "GlacierMaze"]:
		SaveSystem.apply_progress(clean.duplicate(true))
		var path := "res://scenes/maps/%s.tscn" % area
		SceneManager.redirect_to(path, "")
		if get_tree().change_scene_to_file(path) != OK:
			_fail("cannot enter " + area)
			return
		await get_tree().scene_changed
		var map = get_tree().current_scene
		rider = map.get_node("Player")
		await _frames(25)
		var mini = map.get_node("HUD/Minimap")
		for id in mini._prints._sites:
			for mark in mini._prints._sites[id]:
				if not mark.has("part"):
					continue
				if mark.has("via"):
					_expect(mark.node == "SledHatch" and mark.part == "cirque_haul_pin"
						and mark.flag == "haul_brake_released", "the hatch is a waypoint to the brake")
					continue
				GameManager.set_story_flag(mark.flag, false)
				GameManager.set_story_flag(mark.part, false)
				_hold([KEY_S])
				var sole: Vector2 = mark.pos
				sole.y = mini._survey.nearest_floor(sole + Vector2.DOWN * 12, 115.0)
				rider.travel_rescue_passage(sole + Vector2.UP * 26)
				await _frames(15)
				await _check_receiver(map, id, mark.part, mark.pos)
		_hold([])
	_expect(visited.size() == Pack.INSTALLED.size() + 2 * Pack.Relics.GAUGES.size(), "missing pack destinations")
	for failure in failures:
		push_error(failure)
	if failures.is_empty():
		print("FITTING_MAP_AUDIT_OK ", visited.size())
	get_tree().quit(0 if failures.is_empty() else 1)


func _check_receiver(map, room: String, part: String, foot: Vector2) -> void:
	var mini = map.get_node("HUD/Minimap")
	var sheet = mini._prints
	var scene: String = map.scene_file_path
	var matches: Array = sheet._sites.get(room, []).filter(func(row): return row.get("part", "") == part)
	_expect(matches.size() == 1, part + " one receiving point per slope")
	if matches.size() != 1:
		return
	var mark: Dictionary = matches[0]
	_expect(not visited.has(mark.stamp), part + " separate visit " + room)
	visited[mark.stamp] = true
	_expect(room == GameManager.current_room_id and foot.distance_to(mark.pos) < 0.1, room + " location")
	_expect(sheet.known(room).is_empty(), part + " no cargo")
	GameManager.sighted_places[scene] = {}
	GameManager.set_story_flag(part)
	_expect(sheet.known(room).is_empty(), part + " no discovery from inventory")
	GameManager.set_story_flag(part, false)
	if part == "viaduct_last_mailbag":
		mini.PLACES.encounter(scene, rider.global_position, mini._points)
	else:
		sheet.encounter(map, room)
	_expect(GameManager.sighted_places[scene].has(mark.stamp), room + " actual visit")
	GameManager.set_story_flag(part)
	if mark.has("requires"):
		_expect(sheet.known(room).is_empty(), room + " not measured yet")
		GameManager.set_story_flag(mark.requires)
	if part in Pack.Relics.GAUGES:
		_expect(map.book.routes[room].name in Pack.contents()[part].text, room + " address after discovery")
	_expect(sheet.known(room).size() == 1 and sheet.center(room).is_equal_approx(foot), room + " in reach")
	_expect(part in Pack.contents(), part + " still packed")
	var full: FullMap = mini.full_map
	full.open_map()
	await _frames(4)
	_expect(full._prints.known(room).size() == 1 and full._site_links.size() == 1, room + " on both maps")
	if not full._site_links.is_empty():
		var box: Rect2 = full._site_links[0].rect
		for down in [true, false]:
			var event := InputEventMouseButton.new()
			event.button_index = MOUSE_BUTTON_LEFT
			event.pressed = down
			event.position = box.get_center()
			full._on_map_canvas_input(event)
		_expect(full._arrival.is_equal_approx(foot) and full.is_open() and part in Pack.contents()
				and not GameManager.has_story_flag(mark.flag), room + " preview the real bench without installing the item")
		full._locate_rider()
		_expect(not full._arrival.is_finite() and full._site_links.is_empty(), room + " no stale hit region")
	full.close_map()
	var saved := SaveSystem.capture_progress().duplicate(true)
	var bench = map.active.get_node(mark.node) if map.has_method("survey_routes") else null
	var test_only: bool = mark.flag != Pack.INSTALLED[part]
	if part in Pack.Relics.GAUGES:
		await _measure(bench, part, test_only)
	elif bench and bench.fitting and bench.data.kind != "sled":
		await _install(bench, part)
	else:
		GameManager.set_story_flag(mark.flag)
	_expect(sheet.known(room).is_empty() and (part in Pack.contents()) == test_only, part + " trip stage")
	SaveSystem.apply_progress(saved)
	_expect(sheet.known(room).size() == 1, room + " stamp restored")
	GameManager.set_story_flag(mark.flag)
	await _frames(3)


func _measure(bench, part: String, testing: bool) -> void:
	var piece: Sprite2D = bench.fitting if testing else bench.main.socket
	_expect(not piece.visible, part + " in pack before use")
	await _tap(KEY_F)
	var saved: Dictionary = SaveSystem.read_slot(1).story_flags
	_expect(saved.get(bench.data.flag, false), part + " committed on press")
	_expect((part in Pack.contents()) == testing, part + " remains until final installation")
	var held := false
	var reached := false
	for tick in 56:
		var grip: Vector2 = rider.work_grip("fit")
		if piece.visible and grip.is_finite() and piece.global_position.distance_to(grip) < 7.0:
			held = true
		var at: Vector2 = bench.socket if testing else bench.main._seat()
		if piece.visible and piece.position.distance_to(at) < 7.0:
			reached = true
		await _frames(1)
	_expect(held and reached, part + " transfer by hand at " + bench.data.flag)
	_expect(piece.visible != testing, part + " only the drive keeps it")


func _install(bench, part: String) -> void:
	var piece: Sprite2D = bench.fitting
	var socket := piece.position
	_expect(not piece.visible, part + " still in pack")
	await _tap(KEY_F)
	_expect(SaveSystem.read_slot(1).story_flags.get(bench.data.flag, false), part + " saved before contact")
	var held := false
	for tick in 26:
		var grip: Vector2 = rider.work_grip("fit")
		if piece.visible and grip.is_finite() and piece.global_position.distance_to(grip) < 6.0:
			held = held or (piece.position.distance_to(socket) > 2.0 and bench.main.material != null)
		await _frames(1)
	_expect(held, part + " leaves the glove before lighting the fixture")
	_expect(piece.visible and piece.position.is_equal_approx(socket) and bench.main.material == null,
			part + " seated and lit")
