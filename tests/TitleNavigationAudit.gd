extends "res://tests/SkiTraversalAudit.gd"

# The journey book is a page, not an implicit confirmation.
func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	_run.call_deferred()


func _run() -> void:
	if not OS.get_user_data_dir().get_file().begins_with("Skiknight-Campaign-QA-") or DisplayServer.get_name() != "headless":
		get_tree().quit(2)
		return
	for i in range(1, SaveSystem.SLOT_COUNT + 1):
		if FileAccess.file_exists(SaveSystem.slot_path(i)):
			get_tree().quit(2)
			return
	var menu := preload("res://scenes/ui/MainMenu.tscn").instantiate()
	var data := {"current_scene": "res://scenes/maps/IntroCabin.tscn", "gold": 64}
	SaveSystem.select_slot(2)
	_expect(SaveSystem._write_slot(data), "seed second journey")
	var before := FileAccess.get_sha256(SaveSystem.SAVE_PATH)
	get_tree().root.add_child(menu)
	get_tree().current_scene = menu
	await _frames(55)
	var cover = menu.main_buttons
	var book = menu.picker
	_expect(cover.start.has_focus(), "the title always starts at Start")
	await _tap(KEY_RIGHT)
	_expect(cover.options.has_focus(), "right reaches the gear")
	await _tap(KEY_LEFT)
	_expect(cover.repository.has_focus() and menu.REPOSITORY_URL == "https://github.com/Phyll1s0/SKI-KNIGHT",
		"the public project is reachable without a pointer")
	await _tap(KEY_DOWN)
	_expect(cover.start.has_focus(), "down returns from the corner")
	await _tap(KEY_DOWN)
	_expect(cover.medals.has_focus(), "down from Start reaches the medals")
	await _tap(KEY_UP)
	_expect(cover.start.has_focus(), "up returns to Start")
	await _tap(KEY_ENTER, 42)
	_expect(book.slots.get_child(1).has_focus() and not SceneManager.is_transitioning(),
		"holding Enter opens the last saved slot without selecting it")
	# On desktop the new page can enter an idle pointer without a mouse move.
	var other := book.slots.get_child(3) as Button
	other.mouse_entered.emit()
	_expect(book.slots.get_child(1).has_focus(), "laying a page under the pointer keeps the default")
	book.slots.get_child(1).grab_focus()
	await _pad(JOY_BUTTON_DPAD_LEFT)
	_expect(book.restart.has_focus(), "left reaches restart on the saved slot")
	await _pad(JOY_BUTTON_A)
	book.overwrite.get_node("Replace").mouse_entered.emit()
	_expect(book.overwrite.get_node("Keep").has_focus() and book._number.text == "存档 02",
		"even a pointer above Replace defaults to Keep and the preview identifies the correct slot")
	await _pad(JOY_BUTTON_B)
	_expect(book.slots.get_child(1).has_focus() and not book.overwrite.visible, "B cancels only the replacement")
	await _pad(JOY_BUTTON_DPAD_UP)
	_expect(book.slots.get_child(0).has_focus() and not book.restart.visible, "empty slots have no restart")
	await _pad(JOY_BUTTON_B)
	_expect(cover.start.has_focus() and SaveSystem.active_slot == 2, "B closes previews without switching slots")
	await _pad(JOY_BUTTON_DPAD_RIGHT)
	_expect(cover.options.has_focus(), "gamepad reaches settings")
	await _pad(JOY_BUTTON_A)
	_expect(menu.settings_menu.visible, "open options")
	await _tap(KEY_ESCAPE)
	_expect(cover.options.has_focus(), "return to the gear")
	var edge: Vector2 = cover.start.get_global_rect().end - Vector2(22, 16)
	await _click(edge)
	_expect(book.slots.get_child(1).has_focus(), "a still pointer does not select a different slot after the turn")
	await _click(edge, true)
	_expect(book.slots.get_child(1).has_focus() and not SceneManager.is_transitioning() and SaveSystem.active_slot == 2,
		"a double-click on Start must not begin a fifth journey")
	var motion := InputEventMouseMotion.new()
	motion.position = other.get_global_rect().get_center()
	motion.relative = Vector2(11, -3)
	get_viewport().push_input(motion, true)
	await _redraw()
	_expect(other.has_focus() and SaveSystem.active_slot == 2, "moving the mouse previews but does not select")
	await _tap(KEY_ESCAPE)
	cover.leave.mouse_entered.emit()
	_expect(cover.start.has_focus(), "Escape returns to Start even if the pointer rests on Quit")
	cover.start.grab_focus()
	await _click(cover.medals.get_global_rect().get_center())
	_expect(menu.get_node("AchievementsPage").visible, "click medals on title")
	await _tap(KEY_ESCAPE)
	_expect(cover.medals.has_focus(), "return to medals")
	await _tap(KEY_UP)
	await _pad(JOY_BUTTON_A)
	_expect(book.slots.get_child(1).has_focus() and FileAccess.get_sha256(SaveSystem.SAVE_PATH) == before,
		"reading, cancelling and switching pages preserve progress")
	await _click(book.slots.get_child(1).get_global_rect().get_center())
	await _frames(90)
	_expect(get_tree().current_scene.name == "IntroCabin" and GameManager.gold == 64,
		"a single click continues the chosen journey")
	for issue in failures:
		push_error(issue)
	if failures.is_empty():
		print("TITLE_NAVIGATION_AUDIT_OK")
	get_tree().quit(0 if failures.is_empty() else 1)


# GUI input is delivered on draw frames. Several physics steps can pass
# between two of them on a slow desktop.
func _redraw() -> void:
	await get_tree().process_frame
	await get_tree().process_frame


func _tap(code: Key, hold := 0) -> void:
	for down in [true, false]:
		var key := InputEventKey.new()
		key.keycode = code
		key.physical_keycode = code
		key.pressed = down
		Input.parse_input_event(key)
		await _redraw()
		if down and hold > 0:
			await _frames(hold)


func _pad(code: JoyButton) -> void:
	for down in [true, false]:
		var event := InputEventJoypadButton.new()
		event.button_index = code
		event.pressed = down
		Input.parse_input_event(event)
		await _redraw()


func _click(point: Vector2, twice := false) -> void:
	var move := InputEventMouseMotion.new()
	move.position = point
	get_viewport().push_input(move, true)
	await _redraw()
	for down in [true, false]:
		var click := InputEventMouseButton.new()
		click.position = point
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = down
		click.double_click = down and twice
		get_viewport().push_input(click, true)
		await _redraw()
