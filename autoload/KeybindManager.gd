extends Node

signal bindings_changed
signal prompt_changed

var _pad_prompts := false
var _trigger_edges := {}

const SETTINGS_PATH := "user://skiknight_keybinds.json"
const ACTIONS := [
	{
		"action": "move_left",
		"label": "向左移动",
		"default_binding": {"kind": "key", "keycode": KEY_A},
		"fallback_bindings": [
			{"kind": "key", "keycode": KEY_LEFT},
		],
		"pad_binding": {"kind": "joy_button", "button_index": JOY_BUTTON_DPAD_LEFT},
	},
	{
		"action": "move_right",
		"label": "向右移动",
		"default_binding": {"kind": "key", "keycode": KEY_D},
		"fallback_bindings": [
			{"kind": "key", "keycode": KEY_RIGHT},
		],
		"pad_binding": {"kind": "joy_button", "button_index": JOY_BUTTON_DPAD_RIGHT},
	},
	{
		"action": "jump",
		"label": "跳跃",
		"default_binding": {"kind": "key", "keycode": KEY_SPACE},
		"fallback_bindings": [
			{"kind": "key", "keycode": KEY_UP},
			{"kind": "key", "keycode": KEY_W},
		],
		"pad_binding": {"kind": "joy_button", "button_index": JOY_BUTTON_A},
	},
	{
		"action": "brake",
		"label": "刹车",
		"default_binding": {"kind": "key", "keycode": KEY_S},
		"fallback_bindings": [
			{"kind": "key", "keycode": KEY_DOWN},
		],
		"pad_binding": {"kind": "joy_button", "button_index": JOY_BUTTON_LEFT_STICK},
	},
	{
		"action": "attack",
		"label": "攻击",
		"default_binding": {"kind": "key", "keycode": KEY_J},
		"pad_binding": {"kind": "joy_button", "button_index": JOY_BUTTON_X},
	},
	{
		"action": "skill",
		"label": "招式",
		"default_binding": {"kind": "key", "keycode": KEY_K},
		"pad_binding": {"kind": "joy_button", "button_index": JOY_BUTTON_Y},
	},
	{
		"action": "interact",
		"label": "交互",
		"default_binding": {"kind": "key", "keycode": KEY_F},
		"pad_binding": {"kind": "joy_button", "button_index": JOY_BUTTON_B},
	},
	{
		"action": "ui_cancel",
		"label": "暂停/取消",
		"default_binding": {"kind": "key", "keycode": KEY_ESCAPE},
		"pad_binding": {"kind": "joy_button", "button_index": JOY_BUTTON_START},
	},
	{
		"action": "toggle_minimap",
		"label": "按住查看小地图",
		"default_binding": {"kind": "key", "keycode": KEY_TAB},
		"pad_binding": {"kind": "joy_button", "button_index": JOY_BUTTON_RIGHT_STICK},
	},
	{
		"action": "open_map",
		"label": "区域地图",
		"default_binding": {"kind": "key", "keycode": KEY_M},
		"pad_binding": {"kind": "joy_button", "button_index": JOY_BUTTON_BACK},
	},
	{
		"action": "field_kit",
		"label": "徽记与雪具",
		"default_binding": {"kind": "key", "keycode": KEY_I},
		"pad_binding": {"kind": "joy_button", "button_index": JOY_BUTTON_DPAD_DOWN},
	},
	{
		"action": "open_pack",
		"label": "背包",
		"default_binding": {"kind": "key", "keycode": KEY_B},
		"pad_binding": {"kind": "joy_trigger", "axis": JOY_AXIS_TRIGGER_LEFT},
	},
	{
		"action": "open_story_log",
		"label": "回铃手记",
		"default_binding": {"kind": "key", "keycode": KEY_N},
		"pad_binding": {"kind": "joy_button", "button_index": JOY_BUTTON_DPAD_UP},
	},
	{
		"action": "minimap_zoom_in",
		"label": "小地图放大",
		"default_binding": {"kind": "key", "keycode": KEY_EQUAL},
		"fallback_bindings": [
			{"kind": "key", "keycode": KEY_KP_ADD},
		],
		"pad_binding": {"kind": "joy_button", "button_index": JOY_BUTTON_LEFT_SHOULDER},
	},
	{
		"action": "minimap_zoom_out",
		"label": "小地图缩小",
		"default_binding": {"kind": "key", "keycode": KEY_MINUS},
		"fallback_bindings": [
			{"kind": "key", "keycode": KEY_KP_SUBTRACT},
		],
		"pad_binding": {"kind": "joy_button", "button_index": JOY_BUTTON_RIGHT_SHOULDER},
	},
]

const _MOUSE_BUTTON_NAMES := {
	MOUSE_BUTTON_LEFT: "鼠标左键",
	MOUSE_BUTTON_RIGHT: "鼠标右键",
	MOUSE_BUTTON_MIDDLE: "鼠标中键",
	MOUSE_BUTTON_WHEEL_UP: "滚轮上",
	MOUSE_BUTTON_WHEEL_DOWN: "滚轮下",
	MOUSE_BUTTON_WHEEL_LEFT: "滚轮左",
	MOUSE_BUTTON_WHEEL_RIGHT: "滚轮右",
	MOUSE_BUTTON_XBUTTON1: "鼠标侧键1",
	MOUSE_BUTTON_XBUTTON2: "鼠标侧键2",
}

const _JOY_BUTTON_NAMES := {
	JOY_BUTTON_A: "手柄 A",
	JOY_BUTTON_B: "手柄 B",
	JOY_BUTTON_X: "手柄 X",
	JOY_BUTTON_Y: "手柄 Y",
	JOY_BUTTON_BACK: "手柄 Back",
	JOY_BUTTON_GUIDE: "手柄 Guide",
	JOY_BUTTON_START: "手柄 Start",
	JOY_BUTTON_LEFT_STICK: "左摇杆按下",
	JOY_BUTTON_RIGHT_STICK: "右摇杆按下",
	JOY_BUTTON_LEFT_SHOULDER: "左肩键",
	JOY_BUTTON_RIGHT_SHOULDER: "右肩键",
	JOY_BUTTON_DPAD_UP: "十字键上",
	JOY_BUTTON_DPAD_DOWN: "十字键下",
	JOY_BUTTON_DPAD_LEFT: "十字键左",
	JOY_BUTTON_DPAD_RIGHT: "十字键右",
}

var custom_bindings: Dictionary = {}
var _pad_bindings: Dictionary = {}
const EXTRA_BRAKE := {"kind": "joy_trigger", "axis": JOY_AXIS_TRIGGER_RIGHT}
var _action_meta: Dictionary = {}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Input.joy_connection_changed.connect(_on_joy_connection_changed)
	bindings_changed.connect(func(): prompt_changed.emit())
	for entry in ACTIONS:
		_action_meta[String(entry.get("action", ""))] = entry
	_load_bindings()
	apply_bindings()
	# Control focus uses the engine UI actions, not the skier's movement bindings.
	const MENU_BUTTONS := {"ui_accept":JOY_BUTTON_A, "ui_up":JOY_BUTTON_DPAD_UP,
			"ui_down":JOY_BUTTON_DPAD_DOWN, "ui_left":JOY_BUTTON_DPAD_LEFT, "ui_right":JOY_BUTTON_DPAD_RIGHT}
	for action in MENU_BUTTONS:
		_add_binding_event(action, {"kind":"joy_button", "button_index":MENU_BUTTONS[action]})
	_add_joy_axis_event("ui_left", JOY_AXIS_LEFT_X, -1.0)
	_add_joy_axis_event("ui_right", JOY_AXIS_LEFT_X, 1.0)
	_add_joy_axis_event("ui_up", JOY_AXIS_LEFT_Y, -1.0)
	_add_joy_axis_event("ui_down", JOY_AXIS_LEFT_Y, 1.0)

func get_actions() -> Array:
	return ACTIONS.duplicate(true)

func get_action_label(action_name: String) -> String:
	var entry: Dictionary = _action_meta.get(action_name, {})
	return String(entry.get("label", action_name))

func get_primary_keycode(action_name: String) -> int:
	var binding: Dictionary = _get_primary_binding(action_name)
	return int(binding.get("keycode", KEY_NONE)) if String(binding.get("kind", "")) == "key" else KEY_NONE

func get_primary_event(action_name: String) -> InputEvent:
	return _binding_to_event(_get_primary_binding(action_name))

func get_display_text(action_name: String) -> String:
	var binding: Dictionary = _get_primary_binding(action_name)
	return _binding_to_text(binding)

# A disconnected trigger may never send a neutral event. Forget just that
# device's presses so a new controller reusing its ID can act immediately.
func _on_joy_connection_changed(device: int, connected: bool) -> void:
	for axis in [JOY_AXIS_TRIGGER_LEFT, JOY_AXIS_TRIGGER_RIGHT]:
		_trigger_edges.erase(Vector2i(device, axis))
	if not connected and _pad_prompts and Input.get_connected_joypads().is_empty():
		_pad_prompts = false
		prompt_changed.emit()


# One squeeze may be delivered to several panels in the same input pass.
# Remember its leading event until the trigger returns to rest.
func fresh_press(event: InputEvent) -> bool:
	if event is InputEventJoypadMotion and event.axis in [JOY_AXIS_TRIGGER_LEFT, JOY_AXIS_TRIGGER_RIGHT]:
		if not _trigger_press(event): return false
	# A panel can consume this event before the autoload sees _input.
	# Set its prompt before opening it, even on the first squeeze.
	_track_device(event)
	return true


func _trigger_press(event: InputEventJoypadMotion) -> bool:
	var slot := Vector2i(event.device, event.axis)
	if event.axis_value <= 0.25:
		_trigger_edges.erase(slot)
	if event.axis_value < 0.65:
		return false
	if not _trigger_edges.has(slot):
		_trigger_edges[slot] = event.get_instance_id()
	return _trigger_edges[slot] == event.get_instance_id()

func _input(event: InputEvent) -> void:
	if not fresh_press(event):
		# Continuous gameplay (braking, steering) still polls Input directly.
		get_viewport().set_input_as_handled()


func _track_device(event: InputEvent) -> void:
	var pad := _pad_prompts
	if (event is InputEventJoypadButton and event.pressed) or (event is InputEventJoypadMotion and absf(event.axis_value) > 0.45):
		pad = true
	elif (event is InputEventKey or event is InputEventMouseButton) and event.is_pressed():
		pad = false
	if pad != _pad_prompts:
		_pad_prompts = pad
		prompt_changed.emit()

func get_prompt_text(action_name: String) -> String:
	for binding in _get_all_bindings(action_name):
		if (binding.kind in ["joy_button", "joy_trigger"]) == _pad_prompts:
			return _binding_to_text(binding).trim_prefix("手柄 ")
	return get_display_text(action_name)

func get_combined_display_text(action_name: String) -> String:
	var texts: Array[String] = []
	for binding in _get_all_bindings(action_name):
		var binding_text: String = _binding_to_text(binding)
		if binding_text == "未设置":
			continue
		if texts.has(binding_text):
			continue
		texts.append(binding_text)
	return " / ".join(texts) if not texts.is_empty() else "未设置"

func get_gamepad_text(action_name: String) -> String:
	var text := _binding_to_text(_pad_binding(action_name))
	if action_name == "brake" and _extra_brake():
		text += " / RT"
	return text

func _pad_binding(action: String) -> Dictionary:
	return _pad_bindings.get(action, _action_meta.get(action, {}).get("pad_binding", {}))

func _extra_brake() -> bool:
	return not _pad_bindings.has("brake") and EXTRA_BRAKE not in _pad_bindings.values()

func _assign_pad(action: String, binding: Dictionary) -> void:
	# Move the displaced action into the vacated slot, not onto the keyboard.
	var previous := _pad_binding(action)
	for other: String in _action_meta:
		if action != other and _pad_binding(other) == binding:
			_store_pad(other, previous)
			break
	_store_pad(action, binding)

func _store_pad(action: String, binding: Dictionary) -> void:
	if _action_meta[action].pad_binding == binding:
		_pad_bindings.erase(action)
	else:
		_pad_bindings[action] = binding

func input_device() -> String:
	return "gamepad" if _pad_prompts else "keyboard_mouse"

func page_step(event: InputEvent) -> int:
	if event is InputEventJoypadButton and event.pressed:
		if event.button_index == JOY_BUTTON_LEFT_SHOULDER: return -1
		if event.button_index == JOY_BUTTON_RIGHT_SHOULDER: return 1
	return int(event.is_action_pressed("ui_page_down")) - int(event.is_action_pressed("ui_page_up"))

func navigates(event: InputEvent) -> bool:
	for action in ["ui_left", "ui_right", "ui_up", "ui_down"]:
		if event.is_action_pressed(action): return true
	return false

func panel_back(event: InputEvent) -> bool:
	return (event.is_action_pressed("ui_cancel") and fresh_press(event)) or (event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_B)

# Directions and B are reserved for navigation. If a swap has placed the
# preferred action there, borrow a free field binding, leaving A for Accept.
func panel_shortcut(actions: Array[String]) -> String:
	for action in actions:
		var button: int = _pad_binding(action).get("button_index", -1)
		if button in [JOY_BUTTON_B, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT,
				JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN]:
			continue
		if button != JOY_BUTTON_A or action == actions[0]:
			return action
	return ""


func reserved_click(action: String, binding: Dictionary) -> bool:
	return action == "ui_cancel" and binding.get("kind") == "mouse_button" and binding.get("button_index") == MOUSE_BUTTON_LEFT

func restore_action(action: String) -> void:
	if not _action_meta.has(action): return
	_assign_pad(action, _action_meta[action].pad_binding)
	set_primary_key(action, KEY_NONE)

func conflict(action_name: String, event: InputEvent = null) -> String:
	var binding := _serialize_event(event) if event else _normalize_binding(_action_meta[action_name].default_binding)
	if binding.get("kind") in ["joy_button","joy_trigger"]:
		return ""
	for other: String in _action_meta:
		if other != action_name and _get_all_bindings(other).has(binding):
			return get_action_label(other)
	return ""

func set_primary_event(action_name: String, event: InputEvent) -> void:
	if not _action_meta.has(action_name):
		return
	var binding: Dictionary = _serialize_event(event)
	if binding.is_empty() or reserved_click(action_name, binding):
		return
	if binding.kind in ["joy_button","joy_trigger"]:
		_assign_pad(action_name, binding)
	else:
		custom_bindings[action_name] = binding
	apply_bindings()
	_save_bindings()

func set_primary_key(action_name: String, keycode: int) -> void:
	if not _action_meta.has(action_name):
		return
	if keycode == KEY_NONE:
		custom_bindings.erase(action_name)
	else:
		custom_bindings[action_name] = _make_key_binding(keycode)
	apply_bindings()
	_save_bindings()

func reset_to_default() -> void:
	custom_bindings.clear()
	_pad_bindings.clear()
	apply_bindings()
	_save_bindings()

func apply_bindings() -> void:
	for entry in ACTIONS:
		var action_name: String = String(entry.get("action", ""))
		if action_name.is_empty():
			continue
		if not InputMap.has_action(action_name):
			InputMap.add_action(action_name)
		InputMap.action_erase_events(action_name)
		for binding in _get_all_bindings(action_name):
			_add_binding_event(action_name, binding)
	# 始终为移动动作添加左摇杆轴绑定（不可自定义，确保模拟输入正常）
	_add_joy_axis_event("move_left",  JOY_AXIS_LEFT_X, -1.0)
	_add_joy_axis_event("move_right", JOY_AXIS_LEFT_X,  1.0)
	bindings_changed.emit()

func _add_joy_axis_event(action_name: String, axis: int, axis_value: float) -> void:
	if not InputMap.has_action(action_name):
		return
	for existing in InputMap.action_get_events(action_name):
		if existing is InputEventJoypadMotion:
			var joy_motion := existing as InputEventJoypadMotion
			if joy_motion.axis == axis and sign(joy_motion.axis_value) == sign(axis_value):
				return
	var motion_event := InputEventJoypadMotion.new()
	motion_event.device = -1
	motion_event.axis = axis
	motion_event.axis_value = axis_value
	InputMap.action_add_event(action_name, motion_event)

func _get_primary_binding(action_name: String) -> Dictionary:
	if custom_bindings.has(action_name):
		return _normalize_binding(custom_bindings[action_name])
	var entry: Dictionary = _action_meta.get(action_name, {})
	var binding := _normalize_binding(entry.get("default_binding", {}))
	# Existing saves may already have put a movement or combat action on B.
	# Respect that choice; the pack remains on both menus until rebound.
	if action_name == "open_pack" and binding in custom_bindings.values():
		return {}
	return binding

func _get_all_bindings(action_name: String) -> Array[Dictionary]:
	var bindings: Array[Dictionary] = []
	var primary_binding: Dictionary = _get_primary_binding(action_name)
	if not primary_binding.is_empty():
		bindings.append(primary_binding)
	var entry: Dictionary = _action_meta.get(action_name, {})
	for fallback_binding in entry.get("fallback_bindings", []):
		var normalized_binding: Dictionary = _normalize_binding(fallback_binding)
		if normalized_binding.is_empty():
			continue
		if bindings.has(normalized_binding):
			continue
		bindings.append(normalized_binding)
	if entry.has("pad_binding"):
		bindings.append(_pad_binding(action_name))
	if action_name == "brake" and _extra_brake():
		bindings.append(EXTRA_BRAKE)
	return bindings

func _add_binding_event(action_name: String, binding: Dictionary) -> void:
	if binding.is_empty():
		return
	for existing in InputMap.action_get_events(action_name):
		if _serialize_event(existing) == binding:
			return
	var event: InputEvent = _binding_to_event(binding)
	if event == null:
		return
	InputMap.action_add_event(action_name, event)

func _make_key_binding(keycode: int) -> Dictionary:
	return {"kind": "key", "keycode": keycode}

func _normalize_binding(value: Variant) -> Dictionary:
	if value is int:
		return {} if value == KEY_NONE else _make_key_binding(int(value))
	if not value is Dictionary:
		return {}
	var binding: Dictionary = value
	match String(binding.get("kind", "")):
		"key":
			return _normalize_binding(int(binding.get("keycode", KEY_NONE)))
		"mouse_button":
			return {"kind": "mouse_button", "button_index": int(binding.get("button_index", MOUSE_BUTTON_NONE))}
		"joy_trigger":
			var axis := int(binding.get("axis", -1))
			return {"kind": "joy_trigger", "axis": axis} if axis in [JOY_AXIS_TRIGGER_LEFT, JOY_AXIS_TRIGGER_RIGHT] else {}
		"joy_button":
			var index := int(binding.get("button_index", -1))
			return {"kind":"joy_button", "button_index":index} if index >= 0 and index < JOY_BUTTON_MAX else {}
		_:
			return {}

func _binding_to_event(binding: Dictionary) -> InputEvent:
	match String(binding.get("kind", "")):
		"key":
			var keycode: int = int(binding.get("keycode", KEY_NONE))
			if keycode == KEY_NONE:
				return null
			var key_event := InputEventKey.new()
			key_event.physical_keycode = keycode
			return key_event
		"mouse_button":
			var button_index: int = int(binding.get("button_index", MOUSE_BUTTON_NONE))
			if button_index == MOUSE_BUTTON_NONE:
				return null
			var mouse_event := InputEventMouseButton.new()
			mouse_event.button_index = button_index
			mouse_event.pressed = true
			return mouse_event
		"joy_trigger":
			var trigger := InputEventJoypadMotion.new()
			trigger.device = -1
			trigger.axis = binding.axis
			trigger.axis_value = 1.0
			return trigger
		"joy_button":
			var joy_button: int = int(binding.get("button_index", -1))
			if joy_button < 0:
				return null
			var joy_event := InputEventJoypadButton.new()
			joy_event.device = -1
			joy_event.button_index = joy_button
			joy_event.pressed = true
			return joy_event
		_:
			return null

func _serialize_event(event: InputEvent) -> Dictionary:
	if event is InputEventKey:
		var key_event := event as InputEventKey
		var keycode: int = int(key_event.physical_keycode if key_event.physical_keycode != KEY_NONE else key_event.keycode)
		return _make_key_binding(keycode) if keycode != KEY_NONE else {}
	if event is InputEventMouseButton:
		var mouse_event := event as InputEventMouseButton
		return {
			"kind": "mouse_button",
			"button_index": int(mouse_event.button_index),
		} if mouse_event.button_index != MOUSE_BUTTON_NONE else {}
	if event is InputEventJoypadMotion and event.axis_value >= 0.65:
		return _normalize_binding({"kind":"joy_trigger", "axis":event.axis})
	if event is InputEventJoypadButton:
		var joy_event := event as InputEventJoypadButton
		return {
			"kind": "joy_button",
			"button_index": int(joy_event.button_index),
		} if joy_event.button_index >= 0 else {}
	return {}

func _binding_to_text(binding: Dictionary) -> String:
	match String(binding.get("kind", "")):
		"key":
			var keycode: int = int(binding.get("keycode", KEY_NONE))
			if keycode == KEY_EQUAL: return "="
			if keycode == KEY_MINUS: return "-"
			return OS.get_keycode_string(keycode) if keycode != KEY_NONE else "未设置"
		"mouse_button":
			var mouse_button: int = int(binding.get("button_index", MOUSE_BUTTON_NONE))
			return String(_MOUSE_BUTTON_NAMES.get(mouse_button, "鼠标按键 %d" % mouse_button))
		"joy_trigger":
			return "左扳机 LT" if binding.axis == JOY_AXIS_TRIGGER_LEFT else "右扳机 RT"
		"joy_button":
			var joy_button: int = int(binding.get("button_index", -1))
			return String(_JOY_BUTTON_NAMES.get(joy_button, "手柄按钮 %d" % joy_button))
		_:
			return "未设置"

func _load_bindings() -> void:
	custom_bindings.clear()
	_pad_bindings.clear()
	if not FileAccess.file_exists(SETTINGS_PATH):
		return
	var file := FileAccess.open(SETTINGS_PATH, FileAccess.READ)
	if file == null:
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if not parsed is Dictionary:
		return
	# Older saves put the pad override in the only available slot.
	for action: String in _action_meta:
		var binding := _normalize_binding(parsed.get(action))
		if binding.get("kind") in ["joy_button", "joy_trigger"]:
			_assign_pad(action, binding)
		elif not binding.is_empty() and not reserved_click(action, binding):
			custom_bindings[action] = binding
	var pad = parsed.get("gamepad", {})
	if pad is Dictionary:
		for action: String in _action_meta:
			var binding := _normalize_binding(pad.get(action))
			if binding.get("kind") in ["joy_button", "joy_trigger"]:
				_assign_pad(action, binding)

func _save_bindings() -> void:
	var file := FileAccess.open(SETTINGS_PATH, FileAccess.WRITE)
	if file == null:
		return
	var keys := custom_bindings.duplicate()
	keys["gamepad"] = _pad_bindings
	file.store_string(JSON.stringify(keys, "\t"))
	file.close()
