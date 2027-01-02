extends "res://tests/RidgeRide.gd"

const Booth := preload("res://scripts/patrol/MoonPortrait.gd")
const Loft := preload("res://scripts/systems/LoftPortrait.gd")
const Album := Booth.Album
const ROOM := "moon_eye"
var _lens: Booth


func _ready() -> void:
	_start(_run)


func _run() -> void:
	TrailOptions.values.titles = false
	EquipmentManager.ensure_departure_goggles()
	GameManager.set_story_flag("village_departure")
	var initial := SaveSystem.capture_progress().duplicate(true)
	await _visit(4628)
	_expect(SaveSystem.save(), "begin at a real checkpoint")
	await _single()
	await _leave_hill()
	_reload()
	await _visit(7050)
	await _return()
	await _leave_hill()
	_reload()
	await _pair_keepsake("MoonTraverse", ROOM, Booth.BELT)
	await _visit(Booth.SITE)
	await _double()
	await _leave_hill()
	_reload()
	await _home()
	SaveSystem.apply_progress(initial, true)
	await _load_hill("IntroCabin")
	_expect(not _map.has_node("LoftPortrait"), "an empty slot leaves the loft alone")
	await _leave_hill()
	await _visit(3850)
	await _bells_only()
	await _leave_hill()
	_corrupt_print()
	for problem in failures:
		push_error(problem)
	if failures.is_empty():
		print("MOON_PORTRAIT_AUDIT_OK")
	get_tree().quit(int(not failures.is_empty()))


func _reload() -> void:
	SaveSystem.apply_progress(SaveSystem.read_slot(SaveSystem.active_slot), true)


func _visit(x: float) -> void:
	await _load_hill("MoonTraverse")
	await _arrive(ROOM, x)
	_lens = _map.active.get_node("MoonPortrait")


func _through(x: float, way: int, held: bool) -> void:
	var hp := GameManager.player_hp
	var key := "move_right" if way > 0 else "move_left"
	await _coast(x)
	Input.action_press(key)
	Input.action_press("jump")
	await _frames(7)
	if not held:
		Input.action_release("jump")
	await _frames(5)
	Input.action_release(key)
	await _frames(78)
	_release()
	await _land()
	await _frames(8)
	_expect(GameManager.player_hp == hp and _rider.is_on_floor(), "land beyond the bells without a hit")


func _single() -> void:
	await _through(5230, 1, true)
	_expect(_lens._span._lit == [true, false] and InteractionFocus.focused == _lens,
			"holding through the western bells reaches the shutter")
	_press_interact()
	await _frames(7)
	var chart: FullMap = _map.get_node("HUD/Minimap").full_map
	var left := _lens._delay
	chart.open_map()
	await _frames(40)
	_expect(get_tree().paused and left > 0 and _lens._delay == left, "map suspends the shutter")
	chart.close_map()
	Input.action_press("jump")
	await _frames(36)
	_release()
	await _land()
	var picture := _lens._film.portrait.duplicate(true)
	_expect(picture.get("air", false) and not picture.get("friend", true)
			and _lens._film.pictures.is_empty(), "jump between the two clicks for an aerial print")
	_expect(not _lens._box._unlatched() and not StoryLogManager.is_read("plate_lune"),
			"an unfinished exposure is neither a chest nor a negative")
	await _arrive(ROOM, Booth.SITE)
	await _frames(30)
	for rescue in [true, false]:
		_press_interact()
		await _frames(5)
		_expect(_lens._delay > 0, "start another exposure")
		if rescue:
			_rider.travel_rescue_passage(_rider.global_position + Vector2.RIGHT * 13)
		else:
			_rider._hurt_control_timer = 0.25
		await _frames(46)
		_expect(_lens._film.portrait == picture and _lens._delay == 0, "an interrupted retake preserves the print")


func _return() -> void:
	_expect(_lens._span._lit == [true, false] and _lens._film.portrait.get("air", false),
			"partial chimes and the separate picture survive a reload")
	var prior := SaveSystem.read_slot(SaveSystem.active_slot)
	GameManager.gold += 17
	GameManager.player_hp -= 3
	await _through(7730, 1, true)
	var slot := SaveSystem.read_slot(SaveSystem.active_slot)
	_expect(slot.gold == prior.gold and slot.player_hp == prior.player_hp, "the flight preserves the camp ledger")
	_expect(_lens._box._unlatched() and not _lens._box._opened and slot.story_flags.get("twin_moon_eye_tuned", false),
			"the second pair releases the latch but does not collect the chest")
	_expect(InteractionFocus.focused == _map.active.marks.plate_lune, "a long flight outward reaches the negative")
	_press_interact()
	await _frames(12)
	_expect(StoryLogManager.is_read("plate_lune"), "the original negative is readable")
	await _arrive(ROOM, 9440)
	await _through(8950, -1, false)
	_expect(_foot().x < 8120 and _foot().x > 7390, "let go for the short arc")
	await _through(6390, -1, true)
	var money := GameManager.gold
	_expect(InteractionFocus.focused == _lens._box, "the western return reaches the real chest")
	_press_interact()
	await _frames(12)
	_expect(_lens._box._opened and GameManager.gold == money + _lens._box.data.gold, "one chest pays once")


func _double() -> void:
	var money := GameManager.gold
	_expect(_lens.prompt_label.text == "拍合影" and _lens._box._opened, "the matching camera strap opens a wider frame")
	_press_interact()
	await _frames(25)
	Input.action_press("attack")
	await _frames(11)
	_release()
	await _frames(72)
	var picture := _lens._film.portrait
	_expect(picture.get("friend", false) and picture.get("cut", false), "the exposure catches a real sword cut")
	_expect(_lens._film.pictures.is_empty() and GameManager.gold == money and _lens._box._opened,
			"a retake does not count toward three other slopes or pay twice")


func _home() -> void:
	await _load_hill("IntroCabin")
	var wall := _map.get_node_or_null("LoftPortrait") as Loft
	if not wall:
		_expect(false, "a developed exposure hangs in the loft")
		await _leave_hill()
		return
	Input.action_press("brake")
	_rider.travel_rescue_passage(Vector2(647, 531))
	await _frames(33)
	_expect(InteractionFocus.focused == wall, "read the print from the loft")
	for close in ["interact", "back", "click", "remove"]:
		_press_interact()
		await _frames(6)
		_expect(get_tree().paused and wall.has_open_panel() and InteractionFocus.has_open_panel(), "open the print")
		if close == "remove":
			break
		if close == "interact":
			_press_interact()
		elif close == "back":
			var back := InputEventKey.new()
			back.keycode = KEY_ESCAPE
			back.physical_keycode = KEY_ESCAPE
			back.pressed = true
			get_viewport().push_input(back)
			back = back.duplicate()
			back.pressed = false
			get_viewport().push_input(back)
		else:
			var click := InputEventMouseButton.new()
			click.button_index = MOUSE_BUTTON_LEFT
			click.pressed = true
			get_viewport().push_input(click)
		await _frames(4)
		_expect(not get_tree().paused and not InteractionFocus.has_open_panel(), close + " closed the print")
	await _leave_hill()
	_expect(not get_tree().paused and not InteractionFocus.has_open_panel(), "leaving a print cannot strand pause")


func _bells_only() -> void:
	var box := _lens._box
	for side in [-1, -1, 1, 1, -1, -1]:
		await _on_snow(_room.ground, box.position.x + box.SPAN * side)
		box.use_focused()
		await _frames(4)
	_expect(box._unlatched() and _lens._film.portrait.is_empty(), "the original six notes still work")


func _corrupt_print() -> void:
	var album := Album.new()
	for bad in [-1, 2.5, INF, NAN, Album.CELLS, "2", null]:
		album.restore({Album.STOPS[0]:{"frame":6}}, {"frame":bad})
		_expect(album.portrait.is_empty() and album.pictures.size() == 1, "separate the damaged print")
	album.restore(null, {"frame":3, "friend":1})
	_expect(album.portrait.frame == 3 and not album.portrait.friend, "legacy pose and malformed friend flag")
	album.restore(null)
	_expect(album.portrait.is_empty(), "no portrait leaks between slots")
