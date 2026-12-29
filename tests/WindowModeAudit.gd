extends Node

const DISPLAY := preload("res://autoload/TrailOptions.gd")

# No real window is created or resized. Replay the order of callbacks
# from an asynchronous compositor, including coalesced and refused changes.
class Desktop extends "res://autoload/TrailOptions.gd":
	var observed := DisplayServer.WINDOW_MODE_WINDOWED
	var requests: Array[bool] = []
	var saves := 0

	func _ready() -> void:
		add_child(_write_delay)

	func _has_window() -> bool:
		return true

	func _window_mode() -> int:
		return observed

	func _send_window_mode(active: bool) -> void:
		requests.append(active)

	func _write() -> void:
		saves += 1

var failures: Array[String] = []


func _ready() -> void:
	if DisplayServer.get_name() != "headless" or not OS.get_user_data_dir().get_file().begins_with("Skiknight-Campaign-QA-"):
		get_tree().quit(2)
		return
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run.call_deferred()


func _expect(ok: bool, message: String) -> void:
	if not ok:
		failures.append(message)


func _desktop() -> void:
	var desktop := Desktop.new()
	add_child(desktop)
	var shown: Array[bool] = []
	desktop.fullscreen_changed.connect(func(active): shown.append(active))
	desktop.change("fullscreen", true)
	desktop.refresh_window()
	_expect(shown == [true] and desktop.values.fullscreen, "ignore stale windowed report")
	desktop.change("fullscreen", false)
	_expect(desktop.requests == [true] and not shown.back(), "wait for the original transition")
	desktop.observed = DisplayServer.WINDOW_MODE_FULLSCREEN
	desktop.refresh_window()
	_expect(desktop.requests == [true, false] and shown == [true, false], "finish the second click")
	desktop.observed = DisplayServer.WINDOW_MODE_MAXIMIZED
	desktop.refresh_window()
	var writes := desktop.saves
	desktop.observed = DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN
	desktop.refresh_window()
	desktop.refresh_window()
	desktop.observed = DisplayServer.WINDOW_MODE_MINIMIZED
	desktop.refresh_window()
	_expect(desktop.values.fullscreen and shown.back() and desktop.saves == writes + 1, "save OS fullscreen only once")
	desktop.observed = DisplayServer.WINDOW_MODE_WINDOWED
	desktop.refresh_window()
	_expect(not desktop.values.fullscreen and not shown.back(), "OS returned to desktop")
	_expect(desktop.requests == [true, false], "do not echo OS mode changes back to the desktop")
	desktop.change("fullscreen", true)
	desktop._wait_until = 0
	desktop.refresh_window()
	_expect(not desktop.values.fullscreen and not shown.back(), "restore state if the transition failed")
	desktop.free()


func _press(button: Button, mouse: bool) -> void:
	for down in [true, false]:
		if mouse:
			var click := InputEventMouseButton.new()
			click.button_index = MOUSE_BUTTON_LEFT
			click.position = button.get_global_rect().get_center()
			click.pressed = down
			get_viewport().push_input(click, true)
		else:
			var press := InputEventJoypadButton.new()
			press.button_index = JOY_BUTTON_A
			press.pressed = down
			get_viewport().push_input(press, true)
	await get_tree().process_frame


func _run() -> void:
	_desktop()
	var menu := preload("res://scenes/ui/PauseMenu.tscn").instantiate()
	add_child(menu)
	menu.open_menu()
	menu._show_controls(true)
	await get_tree().process_frame
	await get_tree().process_frame
	var toggle: Button = menu.get_node("Controls").page.get_node("fullscreen")
	_expect(toggle.has_focus() and not toggle.button_pressed, "fullscreen is first")
	await _press(toggle, true)
	_expect(toggle.button_pressed and TrailOptions.values.fullscreen, "click sets preference")
	var prefs := ConfigFile.new()
	_expect(prefs.load(DISPLAY.FILE) == OK and TrailOptions._preferences(prefs).fullscreen, "keep setting across relaunch")
	menu._show_controls(false)
	TrailOptions.change("fullscreen", false)
	menu._show_controls(true)
	await get_tree().process_frame
	_expect(toggle.has_focus() and not toggle.button_pressed, "refresh a hidden panel")
	await _press(toggle, false)
	_expect(toggle.button_pressed and TrailOptions.values.fullscreen, "confirm by controller")
	menu.close_menu()
	menu.free()
	var restored := Desktop.new()
	add_child(restored)
	restored.values = restored._preferences(prefs)
	restored._apply("fullscreen")
	_expect(restored.requests == [true], "launch into the saved mode")
	restored.free()
	var title := preload("res://scenes/ui/MainMenu.tscn").instantiate()
	add_child(title)
	await get_tree().create_timer(0.45).timeout
	title._on_settings_pressed()
	await get_tree().process_frame
	var first: Button = title.settings_menu.page.get_node("fullscreen")
	_expect(first.has_focus() and first.button_pressed, "title and pause settings match")
	await _press(first, false)
	_expect(not TrailOptions.values.fullscreen, "leave fullscreen from the title")
	title.free()
	await get_tree().process_frame
	for problem in failures:
		push_error(problem)
	if failures.is_empty():
		print("WINDOW_MODE_AUDIT_OK")
	get_tree().quit(0 if failures.is_empty() else 1)
