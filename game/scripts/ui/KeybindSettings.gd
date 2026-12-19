extends Control

const Book := preload("res://scripts/ui/RidgeLedger.gd")

@onready var action_list: VBoxContainer = $Overlay/Panel/VBox/Scroll/ActionList
@onready var hint_label: Label = $Overlay/Panel/VBox/Hint
@onready var overlay: ColorRect = $Overlay
@onready var panel: Panel = $Overlay/Panel

var _buttons: Dictionary = {}
var _listening_action: String = ""
var _listening_armed: bool = false
var _ignored_mouse_buttons: Dictionary = {}

func _ready() -> void:
	visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP
	Book.style_input_panel(panel)
	_center_panel()
	if not resized.is_connected(_center_panel):
		resized.connect(_center_panel)
	_rebuild_rows()
	KeybindManager.bindings_changed.connect(_refresh_button_texts)

func open_panel() -> void:
	_center_panel()
	visible = true
	move_to_front()
	_cancel_listening()
	_refresh_button_texts()
	_buttons.move_left.grab_focus()

func close_panel() -> void:
	visible = false
	_cancel_listening()

func _rebuild_rows() -> void:
	_buttons.clear()
	for child in action_list.get_children():
		child.queue_free()
	for entry in KeybindManager.get_actions():
		var action_name: String = String(entry.get("action", ""))
		var label_text: String = String(entry.get("label", action_name))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		var name_label := Label.new()
		name_label.text = label_text
		name_label.custom_minimum_size = Vector2(180, 39)
		name_label.add_theme_font_size_override("font_size", 19)
		name_label.add_theme_color_override("font_color", Book.TEAL)
		name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		var key_button := Button.new()
		key_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		key_button.add_theme_font_size_override("font_size", 19)
		Book.INK.style_button(key_button)
		key_button.focus_mode = Control.FOCUS_ALL
		key_button.focus_entered.connect(func(): $Overlay/Panel/VBox/Scroll.ensure_control_visible(key_button))
		key_button.pressed.connect(_begin_listening.bind(action_name))
		row.add_child(name_label)
		row.add_child(key_button)
		action_list.add_child(row)
		_buttons[action_name] = key_button
	_refresh_button_texts()

func _begin_listening(action_name: String) -> void:
	_listening_action = action_name
	_listening_armed = false
	_ignored_mouse_buttons.clear()
	for button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]:
		if Input.is_mouse_button_pressed(button_index):
			_ignored_mouse_buttons[button_index] = true
	_refresh_button_texts()
	hint_label.text = "手柄按键互换    Esc 取消    Backspace 恢复键鼠"
	call_deferred("_arm_listening")

func _arm_listening() -> void:
	if not _listening_action.is_empty():
		_listening_armed = true

func _cancel_listening() -> void:
	_listening_action = ""
	_listening_armed = false
	_ignored_mouse_buttons.clear()
	hint_label.text = "键盘  ·  鼠标  ·  手柄"
	_refresh_button_texts()

func _refresh_button_texts() -> void:
	for action_name in _buttons.keys():
		var button: Button = _buttons[action_name]
		if button == null:
			continue
		button.text = "按下任意键..." if action_name == _listening_action else "%s    ·    %s" % [
			KeybindManager.get_display_text(action_name), KeybindManager.get_gamepad_text(action_name)]

func _input(event: InputEvent) -> void:
	if not visible:
		return
	if _listening_action.is_empty():
		if KeybindManager.panel_back(event):
			get_viewport().set_input_as_handled()
			close_panel()
		return
	if not _listening_armed:
		return
	if (event is InputEventKey and event.is_action_pressed("ui_cancel") and _listening_action != "ui_cancel") \
			or (event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_B):
		get_viewport().set_input_as_handled()
		_cancel_listening()
		return
	var captured_event: InputEvent = _capture_binding_event(event)
	if captured_event == null:
		return
	get_viewport().set_input_as_handled()
	var taken := KeybindManager.conflict(_listening_action,captured_event)
	if not taken.is_empty():
		hint_label.text = "已用于「%s」" % taken
		return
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

func _on_close_pressed() -> void:
	close_panel()

func _center_panel() -> void:
	_fit_full_rect(self)
	_fit_full_rect(overlay)
	var viewport_size := get_viewport_rect().size
	var available_width: float = maxf(viewport_size.x - 48.0, 280.0)
	var available_height: float = maxf(viewport_size.y - 48.0, 320.0)
	var panel_size := Vector2(minf(680.0, available_width), minf(560.0, available_height))
	panel.anchor_left = 0.5
	panel.anchor_top = 0.5
	panel.anchor_right = 0.5
	panel.anchor_bottom = 0.5
	panel.offset_left = -panel_size.x * 0.5
	panel.offset_top = -panel_size.y * 0.5
	panel.offset_right = panel_size.x * 0.5
	panel.offset_bottom = panel_size.y * 0.5
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH

func _fit_full_rect(control: Control) -> void:
	if control == null:
		return
	control.anchor_left = 0.0
	control.anchor_top = 0.0
	control.anchor_right = 1.0
	control.anchor_bottom = 1.0
	control.offset_left = 0.0
	control.offset_top = 0.0
	control.offset_right = 0.0
	control.offset_bottom = 0.0
