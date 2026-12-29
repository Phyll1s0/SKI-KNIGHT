extends Control

# One set of action names for both leaves of the controls menu. The bindings
# themselves always come from KeybindManager, including any trigger swaps.
const Book := preload("res://scripts/ui/RidgeLedger.gd")
const INK := preload("res://scripts/ui/SummitUI.gd")
const GROUPS := [
	["滑行", ["move_left", "move_right", "jump", "brake"]],
	["战斗与交互", ["attack", "skill", "interact", "ui_cancel"]],
	["随身物品", ["open_pack", "field_kit", "open_story_log"]],
	["地图", ["open_map", "toggle_minimap", "minimap_zoom_in", "minimap_zoom_out"]],
]

@onready var leaf := Control.new()
var heading: Label
var page_number: Label
var device: Label
var binding: Label
var hint_label: Label
var reset: Button
var back: Button
var page := 0
var selected := ""
var _buttons: Dictionary = {}
var _art: TextureRect
var _arrows: Array[Button] = []
var _slider: HSlider
var _slider_label: Label
var _using_pad := false

func _build(reset_title: String, restore: Callable, dismiss: Callable, slider: HSlider = null) -> void:
	hide()
	process_mode = Node.PROCESS_MODE_ALWAYS
	_slider = slider
	add_child(leaf)
	Book.bind(self, leaf)
	heading = Book.label(leaf, "", Rect2(134,82,426,77), 46, INK.IVORY)
	Book.band(leaf, 166, 126, 544)
	page_number = Book.label(leaf, "", Rect2(191,553,288,60), 28, Book.TEAL, HORIZONTAL_ALIGNMENT_CENTER)
	for step in [-1, 1]:
		var arrow := Book.button(leaf, "", Rect2(111 if step < 0 else 473,549,86,68), _turn.bind(step))
		arrow.focus_mode = FOCUS_NONE
		arrow.tooltip_text = "上一页" if step < 0 else "下一页"
		var art := Book.image(arrow, Book.emblem(Book.ARROW), Rect2(13,16,60,36))
		art.flip_h = step < 0
		_arrows.append(arrow)
	_art = Book.image(leaf, Book.icon(Book.WIND), Rect2(866,82,156,156))
	device = Book.label(leaf, "", Rect2(710,244,468,52), 30, Book.TEAL, HORIZONTAL_ALIGNMENT_CENTER)
	binding = Book.label(leaf, "", Rect2(710,296,468,120), 78, INK.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	hint_label = Book.label(leaf, "", Rect2(700,432,488,54), 28, INK.IVORY, HORIZONTAL_ALIGNMENT_CENTER)
	var emphasis := FontVariation.new()
	emphasis.base_font = INK.PRINT_FACE
	emphasis.variation_embolden = 0.45
	heading.add_theme_font_override("font", emphasis)
	binding.add_theme_font_override("font", emphasis)
	reset = Book.button(leaf, reset_title, Rect2(720,553,240,60), restore)
	back = Book.button(leaf, "返回", Rect2(996,553,156,60), dismiss)
	for control in [reset, back]:
		control.add_theme_font_size_override("font_size", 28)
	if _slider:
		_slider_label = Book.label(leaf, "左摇杆", Rect2(163,180,124,64), 32, Book.TEAL)
		leaf.add_child(_slider)
		_slider.position = Vector2(301,183)
		_slider.size = Vector2(233,58)
		Book.style_slider(_slider, _slider_label)
		_slider.focus_entered.connect(_select.bind(""))
	for group in GROUPS:
		var actions: Array = group[1]
		var top := 246 if _slider and group == GROUPS[0] else 208 + 34 * (4 - actions.size())
		for i in actions.size():
			var action: String = actions[i]
			var button := Book.button(leaf, KeybindManager.get_action_label(action),
					Rect2(126,top + i * 68,418,62), _activate.bind(action))
			button.alignment = HORIZONTAL_ALIGNMENT_LEFT
			button.add_theme_font_size_override("font_size", 32)
			var indent := StyleBoxEmpty.new()
			indent.content_margin_left = 37
			for state in ["normal", "pressed", "hover", "focus", "disabled", "hover_pressed"]:
				button.add_theme_stylebox_override(state, indent)
			button.focus_entered.connect(_select.bind(action))
			_buttons[action] = button
	KeybindManager.bindings_changed.connect(_refresh)
	Input.joy_connection_changed.connect(_controller_changed)

func _controller_changed(_device: int, connected: bool) -> void:
	if visible and _using_pad and not connected and Input.get_connected_joypads().is_empty():
		_using_pad = false
		_refresh()

func _open() -> void:
	_using_pad = KeybindManager.input_device() == "gamepad"
	show()
	move_to_front()
	_show_page(0)

func _turn(step: int) -> void:
	_show_page(posmod(page + step, GROUPS.size()))

func _show_page(index: int) -> void:
	page = index
	heading.text = GROUPS[page][0]
	_art.texture = [Book.icon(Book.WIND), Book.icon(Book.STEEL), Book.emblem(Book.QUILL), Book.icon(Book.COMPASS)][page]
	var items: Array[Control] = []
	if _slider:
		_slider.visible = page == 0
		_slider_label.visible = page == 0
		if _slider.visible: items.append(_slider)
	for action in _buttons:
		_buttons[action].visible = action in GROUPS[page][1]
		if _buttons[action].visible: items.append(_buttons[action])
	for i in items.size():
		items[i].focus_neighbor_top = items[i].get_path_to(items[i-1] if i else back)
		items[i].focus_neighbor_bottom = items[i].get_path_to(items[i+1] if i+1 < items.size() else reset)
	for footer in [reset, back]:
		footer.focus_neighbor_top = footer.get_path_to(items.back())
		footer.focus_neighbor_bottom = footer.get_path_to(items.front())
	# A previous page's overlapping button may retain the mouse position.
	items.front().grab_focus()
	_select("" if items.front() == _slider else GROUPS[page][1][0])

func _activate(action: String) -> void:
	_select(action)

func _select(action: String) -> void:
	selected = action
	for key in _buttons:
		_buttons[key].add_theme_color_override("font_color", INK.GOLD if key == action else INK.IVORY)
	_refresh()

func _value(text: String) -> void:
	# Leave room for long names such as "左摇杆按下 / RT" and keypad keys.
	var width := binding.get_theme_font("font").get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 78).x
	binding.add_theme_font_size_override("font_size", clampi(floori(78.0 * 448 / maxf(width, 1)), 28, 78))
	binding.text = text

func _refresh() -> void:
	page_number.text = ("LB     %d / %d     RB" if _using_pad else "%d / %d") % [page + 1, GROUPS.size()]
	if selected.is_empty():
		return
	var pad := _slider != null or _using_pad
	device.text = "手柄" if pad else "键盘与鼠标"
	_value(KeybindManager.get_gamepad_text(selected).trim_prefix("手柄 ") if pad else KeybindManager.get_display_text(selected))

func _navigation(event: InputEvent, dismiss: Callable) -> void:
	var pad := _using_pad
	if event is InputEventJoypadButton and event.pressed or event is InputEventJoypadMotion and absf(event.axis_value) > 0.45:
		pad = true
	elif (event is InputEventKey or event is InputEventMouseButton) and event.is_pressed():
		pad = false
	if _using_pad != pad:
		_using_pad = pad
		_refresh()
	if KeybindManager.panel_back(event):
		get_viewport().set_input_as_handled()
		dismiss.call()
		return
	var step := KeybindManager.page_step(event)
	var focus := get_viewport().gui_get_focus_owner()
	if focus != reset and focus != back and not event is InputEventJoypadMotion:
		if event.is_action_pressed("ui_left"): step = -1
		if event.is_action_pressed("ui_right"): step = 1
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP: step = -1
		if event.button_index == MOUSE_BUTTON_WHEEL_DOWN: step = 1
	if step:
		get_viewport().set_input_as_handled()
		_turn(step)
