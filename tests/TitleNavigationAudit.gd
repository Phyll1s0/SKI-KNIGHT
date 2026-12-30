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
	var link: Button = cover.repository
	_expect(link.icon != null and link.text.is_empty() and "GitHub" in link.accessibility_name
		and link.pressed.is_connected(menu._open_repository), "the named icon opens the project page")
	_expect(link.size == cover.options.size and link.position.y == cover.options.position.y
		and link.get_global_rect().end.x < cover.options.get_global_rect().position.x,
		"the two corner controls have separate, matching hit areas")
	_check_lettering(cover.get_node("Subtitle").get_theme_font("font"), "SKI KNIGHT")
	_check_lettering(cover.start.get_theme_font("font"), "开始游戏")
	_check_lettering(SceneManager.get_ui_font(), "左扳机 LT 0 / 23")
	_check_lettering(preload("res://scripts/ui/SummitUI.gd").title_face("山路 05"), "山路 05")
	await _tap(KEY_RIGHT)
	_expect(cover.options.has_focus(), "right reaches the gear")
	await _tap(KEY_LEFT)
	_expect(cover.repository.has_focus() and menu.REPOSITORY_URL == "https://github.com/Phyll1s0/SKI-KNIGHT",
		"the public project is reachable without a pointer")
	_expect(cover.get_node("Hint").text == "打开项目主页", "explain the external action on focus")
	await _tap(KEY_DOWN)
	_expect(cover.start.has_focus() and cover.get_node("Hint").text.is_empty(), "down returns from the corner")
	var hover := InputEventMouseMotion.new()
	hover.position = link.get_global_rect().get_center()
	hover.relative = Vector2(-9, 4)
	get_viewport().push_input(hover, true)
	await _redraw()
	_expect(link.has_focus() and cover.get_node("Hint").text == "打开项目主页",
		"mouse movement explains the icon without opening a browser")
	await _tap(KEY_DOWN)
	await _tap(KEY_DOWN)
	_expect(cover.medals.has_focus(), "down from Start reaches the medals")
	await _tap(KEY_UP)
	_expect(cover.start.has_focus(), "up returns to Start")
	await _tap(KEY_ENTER, 42)
	_expect(book.slots.get_child(1).has_focus() and not SceneManager.is_transitioning(),
		"holding Enter opens the last saved slot without selecting it")
	# On desktop the new page can enter an idle pointer without a mouse move.
	var other := book.slots.get_child(2) as Button
	other.mouse_entered.emit()
	_expect(book.slots.get_child(1).has_focus(), "laying a page under the pointer keeps the default")
	_check_lettering(book.slots.get_child(1).get_theme_font("font"), book.slots.get_child(1).text)
	_check_lettering(book._place.get_theme_font("font"), book._place.text)
	await _check_pages(book)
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
	var edge: Vector2 = cover.start.get_global_rect().end - Vector2(22, 32)
	await _click(edge)
	_expect(book.slots.get_child(1).has_focus(), "a still pointer does not select a different slot after the turn")
	_expect(other.get_global_rect().has_point(edge), "second click would land on a visible empty journey")
	await _click(edge, true)
	_expect(book.slots.get_child(1).has_focus() and not SceneManager.is_transitioning() and SaveSystem.active_slot == 2,
		"a double-click on Start must not begin another journey")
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


# Inspect the shaped glyphs. Checking the base font alone misses the digits
# and key names inside a Chinese label, especially in a FontVariation.
func _check_lettering(face: Font, words: String) -> void:
	const Ink := preload("res://scripts/ui/SummitUI.gd")
	var server := TextServerManager.get_primary_interface()
	var line := server.create_shaped_text()
	server.shaped_text_add_string(line, words, face.get_rids(), 28)
	server.shaped_text_shape(line)
	var glyphs := server.shaped_text_get_glyphs(line)
	_expect(glyphs.size() == words.length(), "complete text " + words)
	for glyph in glyphs:
		var code := words.unicode_at(glyph.start)
		var font := Ink.BRUSH_FACE if code >= 0x4e00 and code <= 0x9fff else Ink.ROMAN_FACE
		var expected := server.font_get_name(font.get_rids()[0])
		_expect(glyph.index > 0 and glyph.font_rid.is_valid() and server.font_get_name(glyph.font_rid) == expected,
			"lettering for " + words[glyph.start] + " in " + words)
	server.free_rid(line)


func _check_pages(book) -> void:
	var rows: Array = book.slots.get_children()
	_expect(rows.size() == 5 and rows[0].visible and rows[1].visible and rows[2].visible
		and not rows[3].visible and not rows[4].visible, "show only three slots on the first page")
	await _pad(JOY_BUTTON_DPAD_DOWN)
	await _pad(JOY_BUTTON_DPAD_DOWN)
	_expect(book.turn.has_focus() and book.turn.text == "下一页", "D-pad reaches the second page")
	await _pad(JOY_BUTTON_A)
	_expect(rows[3].has_focus() and not rows[0].visible and not rows[1].visible and not rows[2].visible
		and rows[4].visible and book.turn.text == "上一页", "the second page keeps slots four and five")
	await _tap(KEY_DOWN)
	_expect(rows[4].has_focus() and book._number.text.begins_with("05"), "preview the fifth slot")
	await _click(book.turn.get_global_rect().get_center())
	_expect(rows[2].has_focus(), "return to the last preview on the first page")
	await _click(book.turn.get_global_rect().get_center())
	_expect(rows[4].has_focus() and not FileAccess.file_exists(SaveSystem.slot_path(5)),
		"return to the last preview on page two without starting a journey")
	await _tap(KEY_DOWN)
	await _tap(KEY_RIGHT)
	_expect(book.back_button.has_focus() and SaveSystem.active_slot == 2, "paging never commits a selection")
	await _tap(KEY_LEFT)
	await _tap(KEY_ENTER)
	await _tap(KEY_UP)
	_expect(rows[1].has_focus(), "restore the saved row using the keyboard")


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
