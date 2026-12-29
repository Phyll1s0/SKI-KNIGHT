extends "res://scripts/ui/InputFolio.gd"

var _listening_action := ""
var _listening_armed := false
var _ignored_mouse_buttons: Dictionary = {}
var _cancel_hint: Label
var _restore_hint: Label

func _ready() -> void:
	_build("恢复默认", _on_reset_pressed, close_panel)
	_cancel_hint = Book.label(leaf, "", Rect2(111,553,448,60), 28, Book.TEAL, HORIZONTAL_ALIGNMENT_CENTER)
	_restore_hint = Book.label(leaf, "Backspace   恢复此项", Rect2(710,553,468,60), 28, Book.TEAL, HORIZONTAL_ALIGNMENT_CENTER)
	binding.mouse_filter = MOUSE_FILTER_STOP
	binding.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	binding.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
			_begin_listening(selected)
	)

func open_panel() -> void:
	_open()
	_cancel_listening()

func close_panel() -> void:
	hide()
	_cancel_listening()

func _activate(action: String) -> void:
	_begin_listening(action)

func _begin_listening(action: String) -> void:
	_buttons[action].grab_focus()
	_select(action)
	_listening_action = action
	_listening_armed = false
	_ignored_mouse_buttons.clear()
	for button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]:
		if Input.is_mouse_button_pressed(button_index):
			_ignored_mouse_buttons[button_index] = true
	# While capturing, even the paging arrows and footer are binding targets.
	leaf.mouse_behavior_recursive = MOUSE_BEHAVIOR_DISABLED
	leaf.focus_behavior_recursive = FOCUS_BEHAVIOR_DISABLED
	_refresh()
	_arm_listening.call_deferred()

func _arm_listening() -> void:
	if not _listening_action.is_empty():
		_listening_armed = true

func _cancel_listening() -> void:
	_listening_action = ""
	_listening_armed = false
	_ignored_mouse_buttons.clear()
	leaf.mouse_behavior_recursive = MOUSE_BEHAVIOR_INHERITED
	leaf.focus_behavior_recursive = FOCUS_BEHAVIOR_INHERITED
	if visible and not selected.is_empty():
		_buttons[selected].grab_focus()
	_refresh()

func _refresh() -> void:
	super()
	var editing := not _listening_action.is_empty()
	for control in [reset, back, page_number, _arrows[0], _arrows[1]]:
		control.visible = not editing
	_cancel_hint.visible = editing
	_restore_hint.visible = editing
	if editing:
		device.text = "键盘、鼠标或手柄"
		_value("按下新键")
		hint_label.text = "手柄按键会互换"
		_cancel_hint.text = "按 B 取消" if selected == "ui_cancel" else "Esc 或 B   取消"
	else:
		hint_label.text = "按 A 改键" if _using_pad else "点选动作或按回车改键"

func _input(event: InputEvent) -> void:
	if not visible:
		return
	if _listening_action.is_empty():
		_navigation(event, close_panel)
		return
	if not _listening_armed:
		return
	if (event is InputEventKey and event.is_action_pressed("ui_cancel") and _listening_action != "ui_cancel") \
			or (event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_B):
		get_viewport().set_input_as_handled()
		_cancel_listening()
		return
	var captured_event := _capture_binding_event(event)
	if captured_event == null:
		return
	get_viewport().set_input_as_handled()
	var taken := KeybindManager.conflict(_listening_action, captured_event)
	if not taken.is_empty():
		hint_label.text = "已用于「%s」" % taken
		return
	_using_pad = event is InputEventJoypadButton or event is InputEventJoypadMotion
	KeybindManager.set_primary_event(_listening_action, captured_event)
	_cancel_listening()

func _capture_binding_event(event: InputEvent) -> InputEvent:
	if event is InputEventKey:
		var key_event := event as InputEventKey
		if not key_event.pressed or key_event.echo:
			return null
		if key_event.keycode == KEY_ESCAPE and _listening_action != "ui_cancel":
			_cancel_listening()
			return null
		if key_event.keycode == KEY_BACKSPACE:
			get_viewport().set_input_as_handled()
			var taken := KeybindManager.conflict(_listening_action)
			if not taken.is_empty():
				hint_label.text = "已用于「%s」" % taken
				return null
			KeybindManager.restore_action(_listening_action)
			_cancel_listening()
			return null
		var rebound_key := InputEventKey.new()
		rebound_key.physical_keycode = int(key_event.physical_keycode if key_event.physical_keycode != KEY_NONE else key_event.keycode)
		return rebound_key
	if event is InputEventMouseButton:
		var mouse_event := event as InputEventMouseButton
		if _ignored_mouse_buttons.has(mouse_event.button_index):
			if not mouse_event.pressed:
				_ignored_mouse_buttons.erase(mouse_event.button_index)
			return null
		if not mouse_event.pressed:
			return null
		if _listening_action == "ui_cancel" and mouse_event.button_index == MOUSE_BUTTON_LEFT:
			get_viewport().set_input_as_handled()
			hint_label.text = "左键保留用于菜单点选"
			return null
		var rebound_mouse := InputEventMouseButton.new()
		rebound_mouse.button_index = mouse_event.button_index
		rebound_mouse.pressed = true
		return rebound_mouse
	if event is InputEventJoypadMotion and event.axis in [JOY_AXIS_TRIGGER_LEFT, JOY_AXIS_TRIGGER_RIGHT]:
		return event if KeybindManager.fresh_press(event) else null
	if event is InputEventJoypadButton:
		var joypad_event := event as InputEventJoypadButton
		if not joypad_event.pressed:
			return null
		var rebound_joypad := InputEventJoypadButton.new()
		rebound_joypad.device = -1
		rebound_joypad.button_index = joypad_event.button_index
		rebound_joypad.pressed = true
		return rebound_joypad
	return null

func _on_reset_pressed() -> void:
	KeybindManager.reset_to_default()
	_cancel_listening()
