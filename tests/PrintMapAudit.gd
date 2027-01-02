extends "res://tests/PrintSlopeAudit.gd"

# Reuse the stock-board course. PrintSlopeAudit covers the fast board,
# AfterlightAudit both action orders. Here the second site is only seen.
const Chart := preload("res://scripts/ui/PrintChart.gd")
const Pad := preload("res://tests/HomecomingAudit.gd")
const EXTRA := {KEY_TAB:JOY_BUTTON_RIGHT_STICK, KEY_EQUAL:JOY_BUTTON_LEFT_SHOULDER,
		KEY_MINUS:JOY_BUTTON_RIGHT_SHOULDER}
var cases := 0
var tiers := 0
var spur_tiers := 0
var below := 0
var returns := 0


func _key(key: Key, down: bool) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = EXTRA.get(key, Pad.BUTTONS.get(key, -1))
	if event.button_index < 0:
		_fail("no controller binding for " + str(key))
		return
	event.pressed = down
	Input.parse_input_event(event)


func _press(key: Key, pocket := false) -> void:
	var brakes := [KEY_S, KEY_TAB] if pocket else [KEY_S]
	_hold(brakes + [key])
	await _frames(2)
	_hold(brakes)
	await _frames(8)


func _run() -> void:
	if not _print_isolated():
		get_tree().quit(2)
		return
	TrailOptions.values.titles = false
	var blank := SaveSystem.capture_progress().duplicate(true)
	get_tree().current_scene = null
	for id in PRINT_COURSES:
		label = id
		var course: Array = PRINT_COURSES[id]
		var area: String = course[0]
		var book: Book = load("res://scripts/patrol/%sBook.gd" % Journey.BOOKS[area]).new()
		var room: Dictionary = book.routes[id]
		_hold([])
		SaveSystem.apply_progress(blank.duplicate(true))
		var ride: Array = course[1].duplicate(true)
		if id == "hammer_crypt":
			# Resume from the new takeoff marks after closing the map.
			ride[2][0] = room.exposure.turns[0].x
			ride[3][0] = room.exposure.turns[1].x
		if not await _ride_print(area, room, ride, 580):
			break
		if id == "pine_cellar":
			await _guided_return(area, room)
		for point in ["anchor", "seat"]:
			_hold([])
			SaveSystem.apply_progress(blank.duplicate(true))
			if not await _camp(area, room, room.exposure[point].x):
				break
			await _frames(15)
			var map := rider.get_parent()
			var chart: Chart = map.get_node("HUD/Minimap")._prints
			var site: Vector2 = room.origin + room.exposure[point]
			GameManager.chart_ground(map.scene_file_path, id, site)
			_expect(absf(rider.global_position.x - site.x) < 4 and rider.global_position.y + 24 > site.y + 40,
					id + " aligned under " + point)
			_expect(not chart.encounter(map, id) and chart.known(id).is_empty(), id + " seen through floor")
			below += 1
			if point == "seat":
				_history(map.scene_file_path, room, chart)
				_side_roads(map.scene_file_path, book, chart)
				_fixed_layers(map.scene_file_path, book, chart)
	_hold([])
	_expect(print_contacts == 21 and print_stops == 10 and below == 10 and cases == 160
			and tiers == 19 and spur_tiers == 34 and returns == 1, "incomplete map coverage")
	for problem in failures:
		print("PRINT_MAP_FAIL ", problem)
	if failures.is_empty():
		print("PRINT_MAP_AUDIT_OK landings=", print_contacts, " visits=", print_stops,
				" below=", below, " states=", cases, " tiers=", tiers, " spurs=", spur_tiers, " returns=", returns)
	get_tree().quit(int(not failures.is_empty()))


func _at_print(room: Dictionary, point: String) -> bool:
	await _frames(12)
	var map := rider.get_parent()
	var pocket = map.get_node("HUD/Minimap")
	var chart: Chart = pocket._prints
	var full: FullMap = pocket.full_map
	var marks := chart.known(room.id)
	var tool := point == "anchor"
	var where := label + "/" + point
	if marks.size() != (1 if tool else 2) or marks.back().done or marks.back().pos != room.origin + room.exposure[point]:
		return _miss("wrong stamps before " + point)
	var disk := SaveSystem.read_slot(SaveSystem.active_slot)
	_expect(disk.sighted_places.get(map.scene_file_path, {}).has(marks.back().stamp)
			and not chart.encounter(map, room.id), where + " save once on sight")
	GameManager.restore_chart({})
	_expect(chart.known(room.id).is_empty(), where + " old marks leaked")
	GameManager.restore_chart(disk.charted_tracks, disk.sighted_places)
	_expect(chart.known(room.id) == marks, where + " chart-only reload")

	var zoom: float = pocket._minimap_scale
	_hold([KEY_S, KEY_TAB])
	await _frames(12)
	await _press(KEY_EQUAL, true)
	_expect(pocket.panel.visible and pocket._minimap_scale > zoom, where + " R3/LB")
	await _press(KEY_MINUS, true)
	_expect(is_equal_approx(pocket._minimap_scale, zoom), where + " RB")
	var t: Dictionary = pocket._get_room_map_transform()
	var foot := rider.global_position + BOOTS
	var strokes := chart.layers(room.id, foot, t.offset, t.scale, pocket.PLOT)
	_expect(strokes.any(func(s): return s.active), where + " no active layer")
	_check_boot_position(pocket, foot, where)
	_hold([KEY_S])
	_expect(not pocket.panel.visible, where + " R3 release")

	var flags := GameManager.story_flags.duplicate()
	await _press(KEY_M)
	if not full.is_open():
		return _miss("Back did not open the atlas")
	_expect(full._nearby.visible, where + " always starts on the live slope")
	await _press(KEY_J)
	_expect(full._screen.visible and not full._nearby.visible, where + " X opens exploration records")
	await _press(KEY_EQUAL)
	_expect(full._zoom > full.SURVEY_ZOOM and full._prints.known(room.id) == marks, where + " zoom on snow")
	await _press(KEY_MINUS)
	_expect(is_equal_approx(full._zoom, full.SURVEY_ZOOM), where + " restore snow zoom")
	await _press(KEY_F)
	_expect(not full.is_open() and not get_tree().paused and KeybindManager.input_device() == "gamepad"
			and flags == GameManager.story_flags, where + " B closes without using prop")
	if tool:
		await _press(KEY_F)
		var seen: Dictionary = GameManager.sighted_places[map.scene_file_path]
		seen.erase(marks[0].stamp) # Legacy save has the action but no chart stamp.
		_expect(chart.known(room.id).front().done and not chart.encounter(map, room.id)
				and not seen.has(marks[0].stamp), where + " recovered tick without a second write")
	return true


func _history(scene: String, room: Dictionary, chart: Chart) -> void:
	var id: String = room.id
	var plan: Dictionary = room.exposure
	var key: String = plan.plate.replace("plate_", "afterlight_")
	GameManager.set_story_flag(StoryLogManager.get_read_flag(plan.plate))
	GameManager.set_story_flag("survey_roll_%d" % room.chapter)
	for flags in 8:
		GameManager.set_story_flag(key + "_set", bool(flags & 1))
		GameManager.set_story_flag(key + "_found", bool(flags & 2))
		GameManager.set_story_flag(key, bool(flags & 4))
		for seen in 4:
			var stamps := {}
			if seen & 1: stamps["print/" + key + "_set"] = true
			if seen & 2: stamps["print/" + key + "_found"] = true
			GameManager.restore_chart(null, {scene:stamps})
			var done := 3 if flags & 4 else flags
			var marks := chart.known(id)
			var leads := chart.directions(id)
			var pins: Array[Dictionary] = []
			chart.add_markers(pins, id, -room.origin, 1.0, Rect2(Vector2.ZERO, room.rect.size), true)
			var expected := marks if marks.size() < 2 else marks.filter(func(m): return not m.done)
			_expect(leads == expected and pins.map(func(m): return m.impression) == leads,
					id + " stale or hidden stop on the map")
			if marks.size() == 2 and done in [1, 2]:
				var next: Vector2 = room.origin + (plan.seat if done == 1 else plan.anchor)
				_expect(chart.center(id).is_equal_approx(next), id + " review the unfinished impression")
			for side in [1, 2]:
				var hits := marks.filter(func(m): return m.tool == (side == 1))
				_expect(hits.size() == int(bool((done | seen) & side))
						and (hits.is_empty() or hits[0].done == bool(done & side)), id + " independent flags")
			cases += 1
	var plot := Rect2(Vector2.ZERO, room.rect.size)
	for i in plan.runs.size():
		var rail: PackedVector2Array = plan.runs[i]
		var boot: Vector2 = room.origin + rail[rail.size() / 2]
		var active := chart.layers(id, boot, -room.origin, 1.0, plot).filter(func(s): return s.active)
		_expect(active.size() == 1 and active[0].stroke[0].distance_to(rail[0]) < 2.0
				and active[0].stroke[-1].distance_to(rail[-1]) < 2.0, id + " wrong active tier")
		_check_bays(room, rail, active)
		tiers += 1
	var step := Vector2(100, 200)
	var high: Vector2 = plan.seat
	var lower := [[high - Vector2(160, 0), high + Vector2(160, 0), false],
			[high - Vector2(0, 120), high + Vector2(20, 220), true]]
	var page := Vector2(1200, 600)
	_expect(is_equal_approx(chart.elevation(id, lower, high, page), high.y), id + " cable pulled the map")
	lower.append([high + step, high + step * 2, false])
	_expect(is_equal_approx(chart.elevation(id, lower, high, page), high.y + 90.0), id + " lost high bank")
	GameManager.restore_chart({})
	_expect(chart.known(id).is_empty() and not chart.center(id).is_finite(), id + " flag leaked into fog")
	# Two patches of one shelf separated by fog must not share a highlight.
	var left: Vector2 = room.origin + plan.runs[0][1]
	GameManager.chart_ground(scene, id, left)
	GameManager.chart_ground(scene, id, room.origin + plan.runs[0][-2])
	var parts := chart.layers(id, left, -room.origin, 1.0, plot)
	_expect(parts.size() >= 2 and parts.filter(func(s): return s.active).size() == 1, id + " ink across a gap")


# At the sluice, for example, a raceway shares the room with a separate
# side road. Check the same survey on the old and the new decks together.
func _fixed_layers(scene: String, book: Book, chart: Chart) -> void:
	GameManager.restore_chart({})
	for room: Dictionary in book.routes.values():
		var plot := Rect2(Vector2.ZERO, room.rect.size)
		GameManager.discover_room(scene, room.id)
		var rails := Book.Land.tiers(room)
		_expect(chart.layers(room.id, Vector2.INF, -room.origin, 1.0, plot).is_empty(), room.id + " ink before survey")
		for deck: Dictionary in room.decks:
			var rail: PackedVector2Array = deck.surface
			if deck.has("ferry") or deck.has("balance") or deck.has("fracture"):
				_expect(rail not in rails, room.id + " moving or broken span treated as permanent")
				continue
			if not deck.has("fold"):
				continue
			for t in [0.2, 0.51, 0.8]:
				var x := lerpf(rail[0].x, rail[-1].x, t)
				var foot: Vector2 = room.origin + Book.Land.foot(rail, x)
				GameManager.chart_ground(scene, room.id, foot)
				var layers := chart.layers(room.id, foot, -room.origin, 1.0, plot)
				_check_bays(room, rail, layers.filter(func(s): return s.active))


func _side_roads(scene: String, book: Book, chart: Chart) -> void:
	for room: Dictionary in book.routes.values():
		if not room.has("fold"):
			continue
		var plot := Rect2(Vector2.ZERO, room.rect.size)
		GameManager.discover_room(scene, room.id)
		_expect(chart.layers(room.id, Vector2.INF, -room.origin, 1.0, plot).is_empty(), room.id + " unseen shelf")
		for rail: PackedVector2Array in room.fold.runs:
			var x := lerpf(rail[0].x, rail[-1].x, 0.5)
			var foot: Vector2 = room.origin + Book.Land.foot(rail, x)
			GameManager.chart_ground(scene, room.id, foot)
			var layers := chart.layers(room.id, foot, -room.origin, 1.0, plot)
			var lit := layers.filter(func(s): return s.active)
			_expect(lit.size() == 1 and lit[0].stroke[0].x >= rail[0].x - 0.1
					and lit[0].stroke[-1].x <= rail[-1].x + 0.1, room.id + " lit across a gap")
			_check_bays(room, rail, lit)
			spur_tiers += 1


func _check_bays(room: Dictionary, rail: PackedVector2Array, lit: Array) -> void:
	var width := rail[-1].x - rail[0].x
	var deck := Array(room.decks).filter(func(d): return d.surface == rail)
	_expect(deck.size() == 1 and lit.size() == 1 and lit[0].tile == deck[0].tile
			and absf(lit[0].left - rail[0].x) < 0.1
			and is_equal_approx(lit[0].span, width / ceili(width / Chart.Span.BAY_WIDTH)),
			room.id + " material or bay spacing drifted from its shelf")


func _check_boot_position(pocket, foot: Vector2, where: String) -> void:
	var saved: float = pocket._minimap_scale
	for zoom: float in [0.05, 0.06, 0.07, 0.09, 0.11, 0.14]:
		pocket._minimap_scale = zoom
		var t: Dictionary = pocket._get_room_map_transform()
		var pins: Array = pocket._survey_markers(t.offset, t.scale, [])
		var hero: Dictionary = pins.filter(func(m): return m.kind == "player").front()
		var toe: Vector2 = t.offset + foot * t.scale
		_expect(hero.position == hero.anchor and (hero.position + Vector2.DOWN * 13).distance_to(toe) < 0.1
				and pocket.PLOT.encloses(Rect2(hero.position - Vector2(14, 13), Vector2(28, 26))),
				where + " skier detached from the current shelf at " + str(zoom))
	pocket._minimap_scale = saved


func _guided_return(area: String, room: Dictionary) -> void:
	# The cave clasp and stamp are both inside the pocket at one zoom step out.
	var gate: Dictionary = room.ports.filter(func(p): return p.target == "timber_cut").front()
	var at: Vector2 = room.origin + gate.place
	var key := "cave:%d:%d" % [roundi(at.x), roundi(at.y)]
	var scene := rider.get_parent().scene_file_path
	GameManager.discover_room(scene, gate.target)
	GameManager.restore_chart(null, {scene:{key:true}}, area, gate.target)
	GameManager.set_story_flag("survey_roll_%d" % room.chapter)
	if not await _camp(area, room, room.exposure.entry.x):
		return
	await _frames(25)
	var pocket = rider.get_parent().get_node("HUD/Minimap")
	_hold([KEY_S, KEY_TAB])
	await _frames(12)
	await _press(KEY_MINUS, true)
	var t: Dictionary = pocket._get_room_map_transform()
	var trails := Chart.Profile.collect(pocket._survey, t.offset, t.scale, pocket.PLOT, scene)
	var pins: Array = pocket._survey_markers(t.offset, t.scale, trails)
	_expect(pins.any(func(m): return m.get("guided", false) and m.get("point", {}).get("key") == key)
			and pins.any(func(m): return m.has("impression")), "clasp and stamp share the pocket")
	_hold([KEY_S])
	if not await _ski_to(gate.target) or not await _cross(gate.target):
		return
	await _press(KEY_M)
	var full: FullMap = pocket.full_map
	_expect(full._nearby.visible, "bought paper keeps the live slope first")
	await _press(KEY_J)
	_expect(full.is_open() and full._screen.visible and is_equal_approx(full._zoom, 1.0), "region retains the paid outline")
	await _press(KEY_LEFT)
	await _press(KEY_EQUAL)
	var center := full._survey_center(room, full._survey.inked_runs(scene, room.id))
	_expect(full.get_selected_room_id() == room.id and is_equal_approx(full._zoom, full.SURVEY_ZOOM)
			and center.distance_to(room.origin + room.exposure.anchor) < 1.0, "D-pad frame of remote tool")
	await _press(KEY_MINUS)
	_expect(is_equal_approx(full._zoom, 1.0), "RB restores the region")
	await _press(KEY_F)
	returns += 1
