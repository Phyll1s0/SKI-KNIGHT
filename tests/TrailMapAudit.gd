extends "res://tests/RidgeRide.gd"

# Feed the viewport, including mouse capture on the map. No test click
# invokes the handlers, sets the zoom or selects a landmark directly.
const Route := preload("res://scripts/systems/MountainRoute.gd")
const Page := preload("res://scripts/ui/TrailPage.gd")
var _full
var _page: Page
var _doors := 0


func _ready() -> void:
	_start(_visit)


func _tap_key(code: Key) -> void:
	for down in [true, false]:
		var press := InputEventKey.new()
		press.keycode = code
		press.physical_keycode = code
		press.pressed = down
		Input.parse_input_event(press)
		await _frames(3)


func _pad(button: JoyButton) -> void:
	for down in [true, false]:
		var press := InputEventJoypadButton.new()
		press.button_index = button
		press.pressed = down
		Input.parse_input_event(press)
		await _frames(3)


func _pointer(at: Vector2, down: bool, button := MOUSE_BUTTON_LEFT) -> void:
	var click := InputEventMouseButton.new()
	click.button_index = button
	click.pressed = down
	click.position = at
	get_viewport().push_input(click, true)
	await _frames(2)


func _move(at: Vector2, held := false) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = at
	if held: motion.button_mask = MOUSE_BUTTON_MASK_LEFT
	get_viewport().push_input(motion, true)
	await _frames(2)


func _click(at: Vector2) -> void:
	await _pointer(at, true)
	await _pointer(at, false)


func _set_page() -> void:
	_full = _map.get_node("HUD/Minimap").full_map
	_page = _full._nearby


func _open() -> bool:
	return _full.is_open() and _page.is_visible_in_tree() and _page.plot.visible and get_tree().paused


func _cabin() -> void:
	await _load_hill("IntroCabin")
	_set_page()
	await _tap_key(KEY_M)
	_expect(_open() and _page.step.get("key") == "DoorPortal" and not _page.has_records, "free first map")
	if _open():
		await _move(Vector2(196, 230))
		await _move(Vector2(932, 335))
		_expect(not _page._moved(), "hover cannot drag")
		var plot := _page.plot
		_expect(not _page._reading() and plot._links.all(func(m): return not m.caption.has_area()),
				"open directly on the snow without a paragraph or a wall of names")
		var step := _page.step.duplicate(true)
		await _tap_key(KEY_H)
		_expect(_page._reading() and plot.selected == -1 and _page.step == step, "show only the current advice")
		await _click(Page.ADVICE.get_center())
		_expect(not _page._reading(), "fold advice by mouse")
		var post := plot._project(plot.goal.at) + plot.position + Vector2.UP * 29
		await _click(post)
		_expect(plot.reading().get("title") == "村口" and _page._bearing() == "进门后", "read cabin door")
		await _click(post)
		_expect(plot.selected < 0 and not _page._moved(), "toggle a door without panning")
		await _click(Page.TRIP.get_center())
		_expect(_page.chart.visible and _page.chart.where == 0 and not _page._reading(), "compact chapter tab")
		await _click(_page.chart.position + _page.chart.anchors[2])
		_expect(_page.chart.chosen == 2 and _page.chart.stage == 0 and _page._reading(), "preview, not progress")
		await _click(_page.chart.position + _page.chart.anchors[2])
		_expect(not _page._reading() and _page.chart.chosen == 2, "close the selected chapter note in place")
		await _click(Page.SLOPE.get_center())
		_expect(_open(), "back to nearby")
		await _click(Page.CLOSE.get_center())
		_expect(not get_tree().paused and not _full.is_open(), "close by mouse")
	var mini = _map.get_node("HUD/Minimap")
	var tab := InputEventKey.new()
	tab.keycode = KEY_TAB
	tab.physical_keycode = KEY_TAB
	tab.pressed = true
	Input.parse_input_event(tab)
	await _frames(4)
	await _click(mini.draw_area.get_global_rect().get_center())
	_expect(_open(), "cabin mini map also opens by click")
	tab.pressed = false
	Input.parse_input_event(tab)
	await _frames(3)
	if _full.is_open(): await _tap_key(KEY_ESCAPE)
	_expect(not _full.is_open() and not get_tree().paused and not mini.panel.visible, "released mini map")
	_full.close_map()
	await _leave_hill()


func _read_mark(kind: String, words: String) -> void:
	var plot := _page.plot
	for mark in plot._links:
		if plot._stops[mark.index].kind != kind: continue
		var at: Vector2 = plot.position + mark.icon.get_center()
		await _click(at)
		_expect(plot.selected == mark.index and words in plot.reading().get("tip", ""), kind + " advice")
		await _click(at)
		_expect(plot.selected == -1 and not _page._moved(), kind + " collapse")
		return
	_expect(false, "unreachable on map " + kind)


func _village() -> void:
	await _load_hill("EndingVillage")
	_set_page()
	Input.action_press("brake")
	_rider.travel_rescue_passage(Vector2(-879, 463))
	await _frames(23)
	_release()
	await _tap_key(KEY_M)
	var start := _rider.global_position
	_expect(_open() and _page.step.get("key") == "ReturnToPass", "first view of the village")
	if _open():
		await _read_mark("village_toy", "滑木")
		await _read_mark("village_easel", "不买画")
		await _read_mark("village_smith", "改良")
		_expect(_rider.global_position == start and _page.step.get("key") == "ReturnToPass",
				"reading about the child or smith cannot move the rider or replace the pass")
		await _tap_key(KEY_M)
	_full.close_map()
	await _leave_hill()


func _foothills() -> void:
	var start := SaveSystem.capture_progress().duplicate(true)
	EquipmentManager.ensure_departure_goggles()
	await _load_hill("TestMap")
	_set_page()
	for station in [
			[962, 704, "SavePointBellShelter", "blue_paw", "石碑"],
			[1457, 700, "SavePointBellShelter", "course_flag", "回锋纹"],
			[2462, 725, "SavePointBellShelter", "practice_bell", "雪球"],
			[4150, 640, "PostHouseRest", "gorge_ice", "松开方向"],
			[4525, 346, "LookoutWalk", "", ""],
			[5890, 575, "ViaductBrace", "", ""],
			[5690, 789, "PostHouseRest", "lift", "升高"],
			[6332, 906, "PortalToGlacier", "red_bag", "升降台"],
			[6796, 344, "PortalToGlacier", "red_bag", "吊台"],
			[6332, 906, "PortalToGlacier", "savepoint", "交出邮袋"],
			[962, 704, "SavePointBellShelter", "", ""]]:
		if station[4] == "交出邮袋":
			GameManager.set_story_flag("viaduct_last_mailbag")
		if station[2] == "SavePointBellShelter" and station[3] == "":
			EquipmentManager.unequip(EquipmentManager.Slot.GOGGLES)
		Input.action_press("brake")
		_rider.travel_rescue_passage(Vector2(station[0], station[1] - 34))
		await _frames(32)
		_release()
		await _tap_key(KEY_M)
		_expect(_open() and _page.step.get("key") == station[2], "next camp from " + str(station[0]))
		if not _open(): continue
		if station[2] in ["LookoutWalk", "ViaductBrace"]:
			var line: PackedVector2Array = _page.plot._trace
			var lamp := 5440.0 if station[2] == "LookoutWalk" else 6140.0
			_expect(line.size() >= 4 and line[0].x <= station[0] + 32 and is_equal_approx(line[-1].x, lamp),
					"continuous track to the lamp from " + str(station[0]) + " " + str(line))
		elif station[3] != "":
			await _read_mark(station[3], station[4])
		else:
			_expect(_page.plot._stops.all(func(s): return s.kind != "blue_paw"),
					"take off the goggles to hide the track on both snow and paper")
		await _tap_key(KEY_ESCAPE)
	await _leave_hill()
	SaveSystem.apply_progress(start, true)


func _saddles() -> void:
	var winter := SaveSystem.capture_progress().duplicate(true)
	GameManager.set_story_flag("traverse_open_test_map")
	for west in [true, false]:
		if not west:
			GameManager.set_story_flag("boss2_defeated")
		await _load_hill("PackTraverse" if west else "NorthTraverse")
		_set_page()
		var post := _map.get_node("TraverseGlacierMaze" if west else "TraverseIceCave") as Node2D
		Input.action_press("brake")
		_rider.travel_rescue_passage(post.position + Vector2.UP * 32)
		await _frames(28)
		_release()
		await _tap_key(KEY_M)
		_expect(_open() and _page.step.get("key") == ("TraverseTestMap" if west else "TraverseCol"),
				"show a way out through a sign that can be used")
		if _open():
			await _read_mark("latched", "门闩")
			var chart := _page.chart
			var flags := GameManager.story_flags.duplicate()
			var signs := Page.Traverse.signs(_map)
			await _click(_page.TRIP.get_center())
			_expect(chart.visible and chart.where == -1 and chart.places.size() == signs.size(),
					"the two slopes share signs, not a chapter sequence")
			for i in signs.size():
				await _click(chart.position + chart.anchors[i])
				_expect(chart.chosen == i and (chart.section == "通行") == signs[i].is_open(),
						"open status at " + signs[i].destination_name)
			await _click(_page.SLOPE.get_center())
			_expect(_open() and GameManager.story_flags == flags, "no latch is changed by browsing")
			await _tap_key(KEY_M)
		_full.close_map()
		await _leave_hill()
	SaveSystem.apply_progress(winter, true)


func _side_doors() -> void:
	var notes := {"TestMap":["回执", "木屋"], "GlacierMaze":["升斗", "冰门"],
			"BlizzardHighlands":["借针条", "帆布棚"]}
	for zone: String in notes:
		await _load_hill(zone)
		_set_page()
		var path := _map.get_node("RescuePassage")
		for latch: bool in [false, true]:
			var gate := path.get_node("Shutter" if latch else "TrailMouth") as Node2D
			Input.action_press("brake")
			_rider.travel_rescue_passage(gate.global_position + Vector2(-20, -32))
			await _frames(21)
			_release()
			await _tap_key(KEY_M)
			_expect(_open() and not _page.step.is_empty(), zone + " see the route near a side trail")
			if _open():
				var goal := _page.step.duplicate()
				await _read_mark("side_latch" if latch else "side_entry", notes[zone][int(latch)])
				_expect(_page.step == goal and path.get_node("Shutter").locked(),
						zone + " reading about a side trail cannot open it or change the main task")
				if zone == "TestMap" and not latch:
					var plot := _page.plot
					_expect(plot._links.any(func(pin): return plot._stops[pin.index].kind == "savepoint"),
							"the mail hut cannot hide the next camp")
				await _tap_key(KEY_ESCAPE)
			_full.close_map()
		await _leave_hill()


func _valve() -> void:
	var start := SaveSystem.capture_progress().duplicate(true)
	GameManager.set_story_flag("rime_gauge")
	GameManager.set_story_flag("rime_inlet")
	await _load_hill("RimeWorks")
	_set_page()
	await _arrive("rime_tail", 1580)
	await _tap_key(KEY_M)
	_expect(_open() and _page.step.get("target") == "horsehead", "main door stays on the map below the spring")
	if _open():
		await _read_mark("char", "浮圈")
		await _tap_key(KEY_ESCAPE)
	await _on_snow(_room.trout[0], 2180)
	await _tap_key(KEY_M)
	if _open():
		await _read_mark("buoy", "水桥")
		await _tap_key(KEY_ESCAPE)
	_expect(not GameManager.has_story_flag("trout_released"), "reading the tether leaves it tied")
	await _arrive("horsehead", 7760)
	await _tap_key(KEY_M)
	_expect(_open() and _page.step.get("key") == "rime_raised", "show the actual gate from below")
	if _open():
		await _read_mark("gate_rope", "向左滑")
		await _tap_key(KEY_ESCAPE)
	await _on_snow(_room.run.banks[0], 7476)
	await _tap_key(KEY_M)
	_expect(_open() and _page.plot._stops.all(func(s): return s.kind != "gate_rope"),
			"keep the cord off the upper lane")
	if _open(): await _tap_key(KEY_ESCAPE)
	await _leave_hill()
	SaveSystem.apply_progress(start, true)


func _tower_rim() -> void:
	var before := SaveSystem.capture_progress().duplicate(true)
	GameManager.set_story_flag("abbey_vane")
	GameManager.set_story_flag("wind_pivot_free")
	await _load_hill("WindAbbey")
	_set_page()
	for x in [17920, 18070, 18210]:
		await _arrive("weather_tower", x)
		await _tap_key(KEY_M)
		_expect(_open() and _page.step.get("key") == "abbey_veered", "keep the tower as the destination")
		if not _open(): break
		var plot := _page.plot
		var found := false
		for mark in plot._links:
			var site := plot._stops[mark.index]
			if site.kind != "wind_reel": continue
			found = true
			var gap: Vector2 = site.pos - plot.boot
			var icon: Vector2 = mark.icon.get_center()
			var shown := icon - plot._project(plot.boot)
			_expect(shown.x * gap.x >= 0 and shown.y < -30, "the red reel stays on its side above the rider")
			await _click(plot.position + icon)
			_expect(plot.selected == mark.index and _page._bearing() == "这里起跳"
					and "向左跳" in plot.reading().tip, "jump from here even when the reel lies behind")
			break
		_expect(found, "reel visible near the entrance " + str(x))
		await _tap_key(KEY_ESCAPE)
	await _leave_hill()
	SaveSystem.apply_progress(before, true)


func _moraine() -> void:
	var before := SaveSystem.capture_progress().duplicate(true)
	await _load_hill("GlacierMaze")
	_set_page()
	for stop in [
			[Vector2(819, 804), "beacon", "融掉", "冰刺"],
			[Vector2(1578, 770), "gorge_ice", "左边", "跳过冰刺"],
			[Vector2(818, 804), "char", "秤盘", "金鳟"],
			[Vector2(1456, 676), "pan_lever", "松闸", "手闸"],
			[Vector2(2038, 525), "gorge_ice", "烽火", "送橇道"],
	]:
		if stop[1] == "char": GameManager.set_story_flag("glacier_melt_beacon_lit")
		Input.action_press("brake")
		_rider.travel_rescue_passage(stop[0])
		await _frames(22)
		_release()
		await _tap_key(KEY_M)
		var step := _page.step
		_expect(_open() and step.get("key") == "EastCirque/PatrolChest" and stop[3] in step.tip,
				"keep the red tent and read the current level " + str(stop))
		if _open():
			if stop[1] == "char":
				_expect(_page._action() == KeybindManager.get_prompt_text("jump"), "show the leap before the distant chest")
			await _read_mark(stop[1], stop[2])
			_expect(not GameManager.has_story_flag("glacier_weighbridge_lowered"),
					"reading the pan cannot release the lever")
			await _tap_key(KEY_ESCAPE)
		_full.close_map()
	await _leave_hill()
	SaveSystem.apply_progress(before, true)


func _well() -> void:
	await _load_hill("GlacierMaze")
	_set_page()
	for up: bool in [false, true]:
		GameManager.set_story_flag("cirque_matches", up)
		Input.action_press("brake")
		_rider.travel_rescue_passage(Vector2(6415, 928) if up else Vector2(6283, 346))
		await _frames(26)
		_release()
		await _tap_key(KEY_M)
		var plot := _page.plot
		var step := _page.step
		_expect(_open() and plot.selected == -1 and step.has("landing") and step.has("beyond"),
				"see both tiers at the well " + str(up))
		if _open() and step.has("landing") and step.has("beyond"):
			var line := plot._onward
			var dir := 1 if up else -1
			_expect((step.at.y - step.landing.y) * dir > 400 and line.size() > 1 and
					line[0].distance_to(step.landing) < 5 and (line[-1].x - line[0].x) * dir > 180,
					"trace from the real landing towards the " + ("balloon" if up else "tent"))
			await _read_mark("balloon" if up else "EastCirque/PatrolChest", "灯芯" if up else "火柴")
			_expect(GameManager.has_story_flag("cirque_matches") == up and
					not GameManager.has_story_flag("cirque_burner_lit"), "preview cannot act for the rider")
		if _full.is_open(): await _tap_key(KEY_ESCAPE)
		_full.close_map()
	GameManager.set_story_flag("cirque_matches", false)
	await _leave_hill()


func _airway() -> void:
	GameManager.set_story_flag("cirque_matches")
	GameManager.set_story_flag("cirque_burner_lit")
	await _load_hill("GlacierMaze")
	_set_page()
	const Basket := preload("res://scripts/systems/SurveyBalloon.gd")
	var balloon: Basket = _map.get_node("EastCirque/SoundingBalloon")
	_rider.travel_rescue_passage(balloon.docks[0] + Vector2.UP * 30)
	await _frames(21)
	await _tap_key(KEY_M)
	_expect(_open() and _page.plot.arrival >= 0 and
			_page.plot._stops[_page.plot.arrival].title == "绞盘销", "see the red cord before leaving")
	if _full.is_open(): await _tap_key(KEY_ESCAPE)
	for end: int in [1, 0]:
		_press_interact()
		await _frames(175)
		await _tap_key(KEY_M)
		var plot := _page.plot
		var next := _page.step
		var pause_at := _rider.global_position
		_expect(_open() and _rider.aboard_balloon and next.has("flight"), "consult the map in flight")
		if _open() and next.has("flight"):
			var trail: PackedVector2Array = next.flight
			_expect(_page._bearing() == "飞往" and plot._trace.is_empty() and
					trail[0].distance_to(balloon.global_position) < 1 and
					trail[-1].is_equal_approx(balloon.docks[end]), "trace the remaining flight to the correct dock")
			var stop := plot._project(plot.goal.at) + plot.position + Vector2.UP * 29
			await _click(stop)
			_expect(plot.selected >= 0 and _page._bearing() == "落地后" and
					plot.reading().title == ("绞盘销" if end else "测风气球"), "return trip without the pin")
			_expect(not GameManager.has_story_flag("cirque_haul_pin") and pause_at == _rider.global_position,
					"reading the dock freezes flight, without granting a part")
		if _full.is_open(): await _tap_key(KEY_ESCAPE)
		await _frames(301)
		_expect(balloon.dock == end and not _rider.aboard_balloon, "resume to the same dock")
	await _leave_hill()
	GameManager.set_story_flag("cirque_matches", false)
	GameManager.set_story_flag("cirque_burner_lit", false)


func _touch() -> void:
	await _load_hill("ForestPost")
	await _arrive("timber_cut", 401)
	_set_page()
	var spot := _rider.global_position
	await _tap_key(KEY_M)
	var map = _page.plot
	_expect(_open() and _page.step.get("target") == "sled_shop", "landmark at warm door")
	var fox := -1
	var link := {}
	for mark in map._links:
		if map._stops[mark.index].kind == "fox":
			fox = mark.index
			link = mark
	_expect(fox >= 0, "fox is visible")
	if _open() and fox >= 0:
		var at: Vector2 = map.position + link.icon.get_center()
		var pins: Array = map._links.map(func(m): return m.icon)
		_expect(map._links.all(func(m): return not m.caption.has_area()), "no floating names on open")
		await _move(at)
		_expect(map.hover == fox and map._links.map(func(m): return m.icon) == pins, "names cannot move the markers")
		for m in map._links:
			if m.index == fox: link = m
		_expect(link.caption.has_area(), "the fox is named on hover")
		await _pointer(at, true)
		await _move(at + Vector2(86, -17), true)
		await _pointer(at + Vector2(86, -17), false)
		_expect(map.shift.distance_to(Vector2(86, -17)) < 1.0 and map.selected < 0, "drag over a landmark")
		await _click(Page.RESET.get_center())
		_expect(not _page._moved(), "recenter after dragging")
		await _pointer(at, true, MOUSE_BUTTON_WHEEL_UP)
		_expect(map.zoom > 1, "zoom with wheel over fox")
		await _click(Page.RESET.get_center())
		await _click(at)
		_expect(map.selected == fox and map.reading().get("action") == "interact", "inspect the fox")
		_expect(_page.step.get("target") == "sled_shop" and not _page._moved(), "no new quest on click")
		await _click(Page.ADVICE.get_center())
		_expect(map.selected == -1 and not _page._reading(), "return to route")
		var doors: Array = map._links.filter(func(e): return e.index == map.arrival)
		_expect(doors.size() == 1, "one preview at the actual door, no extra marker")
		if doors.size() == 1:
			var hit: Rect2 = doors[0].caption if doors[0].caption.has_area() else doors[0].icon
			var center: Vector2 = map.position + hit.get_center()
			var before := GameManager.story_flags.duplicate(true)
			await _click(center)
			_expect(map.reading().get("title") == "松木滑木" and map.reading().get("tip", "").begins_with("向左"),
					"the carpenter waits to the left of the actual far landing")
			_expect(_page._bearing() == "进门后" and not _page._moved() and before == GameManager.story_flags,
					"a preview cannot advance a quest or move the map")
			await _pointer(center, true)
			await _move(center + Vector2(-116, 6), true)
			await _pointer(center + Vector2(-116, 6), false)
			_expect(map.shift.distance_to(Vector2(-116, 6)) < 1 and map.selected == map.arrival,
					"dragging a preview is not a click")
			await _click(Page.RESET.get_center())
		if link.caption.has_area():
			var name_at: Vector2 = map.position + link.caption.get_center()
			await _move(at)
			for t in range(1, 8): await _move(at.lerp(name_at, t / 7.0))
			_expect(map.hover == fox, "hover survives the small gap before the name")
			await _click(name_at)
			_expect(map.selected == fox, "caption also responds")
		await _click(Vector2(606, 477))
		_expect(map.selected < 0 and not _page._moved(), "clear preview on snow")
		_expect(_rider.global_position.is_equal_approx(spot), "world stayed paused")
	if _full.is_open(): await _tap_key(KEY_M)
	_expect(not _full.is_open() and not get_tree().paused, "M returns to riding")
	_full.close_map()
	await _leave_hill()


func _controller() -> void:
	await _load_hill("GlacierMaze")
	# Only real travel leaves prints for the optional records tab.
	Input.action_press("move_right")
	await _frames(32)
	_release()
	Input.action_press("brake")
	await _frames(24)
	_release()
	_set_page()
	await _pad(JOY_BUTTON_BACK)
	var map = _page.plot
	_expect(_open() and _page.has_records and _page.step.get("key") == "EastCirque/PatrolChest", "free pad map")
	if _open():
		var line: PackedVector2Array = map._trace
		_expect(line.size() > 12 and is_equal_approx(line[-1].x, map.goal.at.x) and line[-1].y > 975
				and Array(line).all(func(p): return p.y > 700), "glacier bed connects to the red tent, below the tower")
		await _pad(JOY_BUTTON_LEFT_STICK)
		_expect(_page._reading() and map.selected < 0, "read the main route without cycling through services")
		await _pad(JOY_BUTTON_LEFT_STICK)
		_expect(not _page._reading() and map.selected < 0, "close the main route by pad")
		await _pad(JOY_BUTTON_A)
		_expect(map.selected >= 0 and _page._reading(), "browse services")
		await _pad(JOY_BUTTON_LEFT_SHOULDER)
		_expect(map.zoom > 1, "pad zoom in")
		await _pad(JOY_BUTTON_RIGHT_SHOULDER)
		_expect(is_equal_approx(map.zoom, 1), "pad zoom out")
		await _pad(JOY_BUTTON_DPAD_LEFT)
		_expect(map.shift.x > 0, "move by pad")
		await _pad(JOY_BUTTON_A)
		_expect(not _page._moved() and map.selected == -1, "recenter by pad")
		await _pad(JOY_BUTTON_Y)
		await _pad(JOY_BUTTON_DPAD_RIGHT)
		_expect(_page.chart.visible and _page.chart.chosen == 1, "chapter by pad")
		await _pad(JOY_BUTTON_X)
		_expect(not _page.visible and _full._screen.visible, "records by pad")
		await _tap_key(KEY_PAGEUP)
		_expect(_open(), "nearby from records")
		await _tap_key(KEY_PAGEDOWN)
		_expect(_page.chart.visible, "keyboard chapter")
		await _tap_key(KEY_PAGEDOWN)
		_expect(not _page.visible and _full._screen.visible, "keyboard records")
		await _click(_full._back_to_slope.get_global_rect().get_center())
		_expect(_open(), "click nearby from records")
		await _pad(JOY_BUTTON_B)
		_expect(not _full.is_open() and not get_tree().paused, "pad exit")
		KeybindManager.set_primary_key("open_map", KEY_H)
		await _tap_key(KEY_H)
		await _tap_key(KEY_F1)
		_expect(_open() and _page._reading(), "help remains available when H opens the map")
		await _tap_key(KEY_H)
		_expect(not _full.is_open(), "rebound map key still closes the map")
		var stick := InputEventJoypadButton.new()
		stick.button_index = JOY_BUTTON_LEFT_STICK
		KeybindManager.set_primary_event("open_map", stick)
		await _pad(JOY_BUTTON_LEFT_STICK)
		await _pad(JOY_BUTTON_BACK)
		_expect(_open() and _page._reading(), "help follows the free pad shortcut after a swap")
		await _pad(JOY_BUTTON_LEFT_STICK)
		_expect(not _full.is_open(), "rebound stick closes the map")
		KeybindManager.restore_action("open_map")
		var direction := InputEventJoypadButton.new()
		direction.button_index = JOY_BUTTON_DPAD_RIGHT
		KeybindManager.set_primary_event("open_map", direction)
		await _pad(JOY_BUTTON_DPAD_RIGHT)
		await _pad(JOY_BUTTON_DPAD_RIGHT)
		_expect(_open() and map.shift.x < 0, "a rebound direction opens the map, then pans it")
		await _pad(JOY_BUTTON_Y)
		await _pad(JOY_BUTTON_DPAD_RIGHT)
		_expect(_full.is_open() and _page.chart.visible and _page.chart.chosen == 1, "a rebound direction browses the chapter")
		await _pad(JOY_BUTTON_B)
		_expect(not _full.is_open() and not get_tree().paused, "B still returns to the slope after a swap")
		KeybindManager.restore_action("open_map")
		for shortcut in ["toggle_minimap", "minimap_zoom_in", "minimap_zoom_out", "ui_cancel"]:
			KeybindManager.set_primary_event(shortcut, direction)
			await _pad(JOY_BUTTON_BACK)
			await _pad(JOY_BUTTON_DPAD_RIGHT)
			_expect(_open() and map.shift.x < 0 and is_equal_approx(map.zoom, 1), "pan after rebinding " + shortcut)
			await _pad(JOY_BUTTON_B)
			KeybindManager.restore_action(shortcut)
	_full.close_map()
	await _leave_hill()


func _branches() -> void:
	for zone in ["TestMap", "GlacierMaze", "BlizzardHighlands"]:
		await _load_hill(zone)
		if zone == "BlizzardHighlands":
			GameManager.set_story_flag("boss2_defeated")
		var exits := {}
		for room in _map._rooms:
			if not room.side_trail: continue
			for door in room.exits:
				if door.has("passage_peer"): exits[door.id] = door
		for room in _map._rooms:
			if not room.side_trail or room.room_id.begins_with("rescue_haul_"): continue
			var here: Vector2 = room.room_rect.get_center()
			var sign := Route.current(_map, here, room.room_id)
			var door: Dictionary = exits.get(sign.get("key", ""), {})
			if door.is_empty():
				_expect(false, "missing door " + room.room_id)
				continue
			var lock: String = door.get("unlock_flag", "")
			_expect(sign.at == door.position and sign.target == door.target_room and (
					lock.is_empty() or GameManager.has_story_flag(lock)), room.room_id + " usable passage")
			_doors += 1
		await _leave_hill()
	_expect(_doors >= 28, "all three valleys")


func _late_stop(room: String, path: String, title: String) -> void:
	var mark := _map.get_node(path) as Node2D
	var flags := GameManager.story_flags.duplicate()
	var step := Route.current(_map, mark.global_position, room)
	_expect(step.get("key") == path and step.get("title") == title and step.get("at") == mark.global_position,
			room + " leads to " + title)
	var act := Route.chapter(_map.scene_file_path.get_file().get_basename())
	_expect(Route.arrival(step, act).is_empty(), "no wind chapel preview for " + title)
	_expect(flags == GameManager.story_flags, "reading the route cannot advance " + room)


func _camp_map(at: Vector2, gate: String) -> void:
	_rider.travel_rescue_passage(at)
	await _frames(25)
	await _tap_key(KEY_M)
	_expect(_open() and _page.step.get("key") == gate and not _page._reading(), "one quiet stop at " + gate)
	if _open():
		await _tap_key(KEY_H)
		_expect(_page._reading() and _page.plot.selected == -1, "read the next stop from camp")
		await _tap_key(KEY_M)
		_expect(not get_tree().paused, "return to the slope")


func _late_circuit(zone: String, stops: Array) -> void:
	await _load_hill(zone)
	for stop in stops:
		if stop.size() == 4:
			await _arrive(stop[3], 316)
			var other := Route.current(_map, _rider.global_position, stop[3])
			_expect(other.get("key") == stop[1], "show the other end of the drive in " + stop[3])
		await _arrive(stop[0], 316)
		var here: Vector2 = _rider.global_position
		var step := Route.current(_map, here, stop[0])
		_expect(step.get("key") == stop[1] and not GameManager.has_story_flag(stop[1]), "find " + stop[1])
		GameManager.set_story_flag(stop[1])
		await _frames(5)
		step = Route.current(_map, here, stop[0])
		_expect(step.get("target", step.get("key")) == stop[2], "leave " + stop[0] + " for " + stop[2])
	await _leave_hill()


func _late_fires() -> void:
	var before := SaveSystem.capture_progress().duplicate(true)
	GameManager.set_story_flag(Route.Link.FRESH)
	GameManager.set_story_flag("boss2_defeated")
	await _late_circuit("ChimeFault", [
		["ladle_yard", "chime_tongue", "gear_fall"],
		["clockwell", "foundry_test_note", "chain_drum"],
		["chain_drum", "fault_reversed", "undertone", "empty_cage"],
	])
	await _late_circuit("MoonTraverse", [
		["last_orbit", "moon_vernier", "dawn_scope"],
		["east_eye", "focus_halo", "axle_ledge"],
		["axle_ledge", "lunar_drive", "crossbeam", "ring_seat"],
		["wane_dock", "moon_descender", "east"],
	])
	await _load_hill("IceCave")
	_set_page()
	var bridge := Route.current(_map, Vector2(2050, 1032), "black_square_maze")
	_expect(bridge.get("key") == "CourtMouth", "stay above the shaft after taking the west hoist")
	_late_stop("drumhouse", "UnderIceWorks/DrumClutch", "东井卷扬机")
	GameManager.set_story_flag("ice_cave_drum_coupled")
	var lift = _map.get_node("UnderIceWorks/EastSkip")
	var bottom: Vector2 = lift.survey_track()[0]
	var lift_step := Route.current(_map, bottom + Vector2.LEFT * 90, "drumhouse")
	_expect(lift_step.get("at") == bottom and lift_step.get("action") == "", "wait at the lower landing without jumping")
	lift_step = Route.current(_map, Vector2(bottom.x, 930), "white_night_core_antechamber")
	_expect(lift_step.get("at") == lift.survey_track()[1], "wait for the top after crossing the room boundary")
	await _camp_map(Vector2(3528, 744), "CourtMouth")
	_late_stop("white_night_core_antechamber", "CourtMouth", "井下钟班")
	GameManager.set_story_flag("chime_fault_passed")
	_late_stop("giant_lock_room", "CourtMouth", "铸锁炉心")
	_late_stop("chain_crucible", "AvalancheGiantBoss", "雪崩巨人")
	GameManager.set_story_flag("boss3_defeated")
	_late_stop("chain_crucible", "CourtReturn", "回重链锁室")
	_late_stop("giant_lock_room", "PortalToPeak", "雪冠绝顶")
	await _leave_hill()
	await _load_hill("SnowyPeak")
	_set_page()
	await _camp_map(Vector2(2570, 285), "RunMouth")
	_late_stop("throne_antechamber", "RunMouth", "弦月台")
	GameManager.set_story_flag("moon_traverse_passed")
	_late_stop("snow_king_arena", "RunMouth", "悬星旗脊")
	var run = _map.get_node("FlagRun")
	var jump := Route.current(_map, run.global_position + Vector2(140, 586), "rescue_crown_run")
	_expect(jump.get("symbol") == "flag" and jump.get("at", Vector2.ZERO).x > run.global_position.x + 470,
			"aim at the next flag instead of returning to the entry")
	GameManager.set_story_flag("rescue_crown_run_crossed")
	_late_stop("snow_king_arena", "RunBypass", "王冠近路")
	_late_stop("rescue_crown_roost", "CourtMouth", "无冠圣堂")
	_late_stop("crown_sanctum", "SnowKingBoss", "雪王")
	GameManager.set_story_flag("final_boss_defeated")
	_late_stop("crown_sanctum", "CourtReturn", "回王冠尽头")
	_late_stop("rescue_crown_roost", "RunFinish", "下山")
	_late_stop("new_snow_descent", "PortalExit", "山脚村庄")
	GameManager.set_story_flag("descent_homecoming_complete")
	_expect(Route.current(_map, _rider.global_position, "crown_steps").is_empty(), "no return order after homecoming")
	await _leave_hill()
	SaveSystem.apply_progress(before, true)


func _snowline() -> void:
	const Draw := preload("res://scripts/ui/SnowTrace.gd")
	var low := [Vector2(0, 120), Vector2(100, 130), false]
	var far := [Vector2(220, 130), Vector2(100, 130), false]
	var bridge := [Vector2(0, 31), Vector2(400, 31), false]
	var bank := [Vector2(250, 130), Vector2(400, 130), false]
	var car := [Vector2(220, 130), Vector2(251, 130), true]
	var runs := [bridge, bank, car, far, low]
	var line := Draw.follow(runs, Vector2(50, 125), Vector2(362, 130))
	_expect(line == PackedVector2Array([Vector2(50, 125), Vector2(100, 130), Vector2(220, 130)]),
			"light the bed up to the cliff, never the cable or its roof")
	line = Draw.follow(runs, Vector2(202, 130), Vector2(21, 122))
	_expect(line.size() == 3 and line[-1].is_equal_approx(Vector2(21, 122.1)), "clip the return at the correct post")
	line = Draw.follow(runs, Vector2(35, 31), Vector2(384, 31))
	_expect(line == PackedVector2Array([Vector2(35, 31), Vector2(384, 31)]), "no break over the lower gap")
	_expect(Draw.follow(runs, Vector2(35, 31), Vector2(384, 130)).is_empty(), "no false shortcut on a parallel floor")
	_expect(Draw.follow(runs, Vector2(75, 79), Vector2(30, 31)).is_empty(), "no false start in the air")


func _visit() -> void:
	_snowline()
	TrailOptions.values.titles = false
	await _cabin()
	await _village()
	await _foothills()
	await _saddles()
	await _valve()
	await _tower_rim()
	await _moraine()
	await _well()
	await _side_doors()
	await _airway()
	await _touch()
	await _controller()
	await _branches()
	await _late_fires()
	for problem in failures: print("TRAIL_MAP_FAIL ", problem)
	if failures.is_empty(): print("TRAIL_MAP_AUDIT_OK returns=", _doors)
	get_tree().quit(0 if failures.is_empty() else 1)
