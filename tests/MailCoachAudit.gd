extends "res://tests/HomecomingAudit.gd"

# Isolated return visits. Survey only the three actual platforms, not the
# rest of the district, then board and disembark with normal player input.
const Links := preload("res://scripts/patrol/PatrolLinks.gd")
const Guide := preload("res://scripts/systems/MountainJourney.gd")
const Book := preload("res://scripts/patrol/PassBook.gd")
const Coach := preload("res://scripts/patrol/ReturnPost.gd")


func _survey(book: Book, scene: String, id: String, x: float) -> void:
	var lane: Dictionary = book.routes[id]
	GameManager.discover_room(scene, id)
	GameManager.chart_ground(scene, id, lane.origin + Book.Land.foot(lane.ground, x) + Vector2.UP * 24)


func _open_route(book: Book, scene: String) -> void:
	var zone := scene.get_file().get_basename()
	_expect(not Links.needs_pass(zone), "legacy saves keep their entrance")
	GameManager.set_story_flag(Links.FRESH)
	_expect(Links.needs_pass(zone), "the first journey still has to cross the pass")
	GameManager.set_story_flag(book.summit_flag)
	_survey(book, scene, book.last, book.right(book.routes[book.last]))
	_expect(book.coach_stops(scene).is_empty(), "the last latch is not a completed crossing")
	GameManager.set_story_flag(book.completed)
	_expect(not Links.needs_pass(zone), "a completed crossing is never locked again")
	_expect(book.coach_stops(scene).is_empty(), "a partial old chart still offers the normal entrance")
	_survey(book, scene, book.first, 428)
	_survey(book, scene, book.interchange, 3240)
	var partial := book.coach_stops(scene)
	_expect(
		partial.size() == 2 and partial[0].id == book.first and partial[1].id == book.last,
		"visiting another end of the same room must not reveal the stop"
	)
	var panel := Coach.Ledger.new()
	add_child(panel)
	panel.open(book, scene, partial)
	_expect(panel._pins.size() == 2 and not panel._names[2].visible and panel._names[1].text == partial[1].name,
			"only the two surveyed platforms have captions")
	var at := panel._names[1].get_rect().get_center()
	var select := InputEventMouseButton.new()
	select.position = at
	select.button_index = MOUSE_BUTTON_LEFT
	select.pressed = true
	panel._on_chart(select)
	_expect(panel.visible and panel._destination.text == partial[1].name, "the name selects without embarking")
	panel._close()
	panel.free()
	_survey(book, scene, book.interchange, 548)
	_expect(book.coach_stops(scene).size() == 3, "all three landings have been charted")
	GameManager.set_story_flag(Links.FRESH, false)


func _board(region: String, zone: String, index: int, target: Dictionary) -> bool:
	SceneManager.go_to(Links._file(region), Links.RETURN)
	if not await _arrive(region):
		return false
	var arrival_hp := GameManager.player_hp
	var resting: Vector2 = rider.get_parent().get_node(Links.RETURN).position
	# Give the whole wind cycle time to push the skis. Fade-in and equipment
	# must not determine whether the player slides off the return platform.
	await _frames(426 if index == 1 else 54)
	_expect(rider.is_on_floor() and rider.position.distance_to(resting) < 6, "stable return shelf " + region)
	var post := rider.get_parent().get_node("PatrolPost") as Coach
	if not post or not post.has_node("MailCoach"):
		_fail("missing restored service " + region)
		return false
	await _stop_at(int(post.position.x))
	if index == 1:
		var parked := rider.position
		_hold([])
		await _frames(245)
		_expect(
			rider.position.distance_to(parked) < 3 and GameManager.player_hp == arrival_hp,
			"safe boarding " + region
		)
	if InteractionFocus.focused != post:
		_fail("coach lost to nearby interactable " + region)
		return false
	await _tap(KEY_F)
	var panel := post.waybill
	if not panel or not panel.visible or not get_tree().paused:
		_fail("missing route card " + region)
		return false
	_expect(panel._roads.size() == 3, "off-route rooms are not illustrated")
	if index == 1:
		_expect(panel._note.get_line_count() == 2, "no isolated punctuation in the letter")
		var busy: Array[Rect2] = []
		for i in panel._names.size():
			var box: Rect2 = panel._names[i].get_rect()
			_expect(Rect2(Vector2.ZERO, panel._map.size).encloses(box)
					and not busy.any(func(r): return r.intersects(box)), "room on the page for each station")
			_expect(panel._station_at(box.get_center()) == i and panel._station_at(panel._pins[i]) == i,
					"name and station agree")
			busy.append(box)
		# Direction keys still browse after an in-game binding swap.
		if pad:
			var right := InputEventJoypadButton.new()
			right.button_index = JOY_BUTTON_DPAD_RIGHT
			KeybindManager.set_primary_event("interact", right)
		else:
			KeybindManager.set_primary_key("interact", KEY_RIGHT)
		await _tap(KEY_RIGHT)
		KeybindManager.restore_action("interact")
		if not panel.visible or panel._index != 1 or not get_tree().paused:
			_fail("rebound direction should select, never depart")
			return false
		panel._step(-1)
		if not pad:
			var click := InputEventMouseButton.new()
			click.button_index = MOUSE_BUTTON_LEFT
			click.position = panel._map.get_global_rect().get_center()
			InputMap.action_add_event("interact", click)
			for down in [true, false]:
				var event := click.duplicate() as InputEventMouseButton
				event.pressed = down
				get_viewport().push_input(event, true)
			InputMap.action_erase_event("interact", click)
			_expect(panel.visible and get_tree().paused, "clicking the map must not depart")
			panel._step(-panel._index)
		await _tap(KEY_LEFT)
		_expect(panel._index == 2, "wrap to last stop")
		await _tap(KEY_F if pad else KEY_ESCAPE)
		_expect(not panel.visible and not get_tree().paused, "back closes only the waybill")
		await _tap(KEY_F)
		_expect(panel._index == 0, "reopen at the trailhead")
	for i in index:
		await _tap(KEY_RIGHT)
	_expect(panel._destination.text == target.name, "the displayed station is the landing")
	_expect(panel._destination.get_theme_font("font") == SceneManager.get_ui_font(),
			"the destination selector stays in print")
	await _tap(KEY_ENTER)
	if not await _arrive(zone):
		return false
	await _frames(30)
	_expect(GameManager.current_room_id == target.id and rider.is_on_floor(), "safe arrival in " + target.id)
	_expect(
		(
			GameManager.respawn_scene == Links._file(zone)
			and GameManager.respawn_position.distance_to(rider.position) < 3
		),
		"save on arrival"
	)
	if index == 1:
		var focus = InteractionFocus.focused
		if not focus or not focus.has_node("MailCoach"):
			_fail("no coach back to " + region)
			return false
		await _tap(KEY_F)
		if not await _arrive(region):
			return false
		await _frames(37)
		_expect(GameManager.respawn_scene == Links._file(region), "return to main ridge")
	return true


func _run() -> void:
	if not OS.get_user_data_dir().get_file().begins_with("Skiknight-Campaign-QA-") or SaveSystem.has_save():
		_fail("mail coach audit needs a blank, disposable profile")
		return
	var initial := Node.new()
	get_tree().root.add_child(initial)
	get_tree().current_scene = initial
	TrailOptions.values.titles = false
	for region in Links.STOPS:
		var zone: String = Links.STOPS[region].scene
		var scene := Links._file(zone)
		var book: Book = load("res://scripts/patrol/%sBook.gd" % Guide.BOOKS[zone]).new()
		_open_route(book, scene)
		var stops := book.coach_stops(scene)
		if stops.size() != 3:
			_fail("missing surveyed stop " + zone)
			return
		for index in [1, 2, 0]:
			if not await _board(region, zone, index, stops[index]):
				return
	_hold([])
	if not failures.is_empty():
		_fail(str(failures))
		return
	print("MAIL_COACH_AUDIT_OK")
	get_tree().quit()
