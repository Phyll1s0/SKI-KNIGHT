extends Control

signal back

const Book := preload("res://scripts/ui/RidgeLedger.gd")
const INK := preload("res://scripts/ui/SummitUI.gd")
const SECTIONS := ["显示", "声音", "操控", "辅助"]
const ICONS := [Book.VISTA, Book.LYRE, Book.PAD, Book.POLES]
const WIDTH := 418.0
const RIGHT := 736.0

var first: Control
@onready var page := Control.new()
var heading: Label
var _tabs: Array[Button] = []
var _rows := [[], [], [], []]
var _section := 0
var _back: Button

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(page)
	Book.bind(self, page)
	var emphasis := FontVariation.new()
	emphasis.base_font = INK.PRINT_FACE
	emphasis.variation_embolden = 0.45
	var title := Book.label(page, "设置", Rect2(134,82,418,77), 46, INK.IVORY)
	heading = Book.label(page, "", Rect2(RIGHT+8,82,418,77), 46, INK.IVORY)
	for label in [title, heading]: label.add_theme_font_override("font", emphasis)
	Book.band(page, 166, 126, 544)
	Book.band(page, 166, RIGHT, RIGHT+WIDTH)
	for i in SECTIONS.size():
		var tab := _button(SECTIONS[i], true)
		tab.position = Vector2(126, 198 + 80*i)
		Book.image(tab, Book.emblem(ICONS[i]), Rect2(36,8,54,54))
		Book.image(tab, Book.emblem(Book.ARROW), Rect2(333,22,45,26)).name = "Arrow"
		tab.focus_entered.connect(_select.bind(i))
		tab.pressed.connect(_enter.bind(i))
		_tabs.append(tab)

	if not OS.has_feature("web"):
		TrailOptions.refresh_window()
		_toggle(0, "全屏", "fullscreen")
		visibility_changed.connect(TrailOptions.refresh_window)
	_toggle(0, "飘雪", "snow")
	_toggle(0, "房间名", "titles")
	first = _rows[0][0]
	_slider("音乐", "music")
	_slider("环境", "effects")
	_slider("招式", "combat")
	_bindings("按键设置", $"../KeybindSettings")
	_bindings("手柄与摇杆", $"../GamepadSettings")
	_toggle(3, "刹车不触发冲刺", "steady_brake")
	_toggle(3, "延长蓄势时间", "long_edge")
	_toggle(3, "按键提示", "input_hints")
	_back = Book.button(page, "返回", Rect2(996,553,156,60), back.emit)
	_back.name = "Back"
	_back.add_theme_font_size_override("font_size", 28)
	_link_controls()
	_select(0)
	visibility_changed.connect(TrailOptions.flush)
	visibility_changed.connect(func():
		if is_visible_in_tree(): _enter(0)
	)

func _link_controls() -> void:
	for i in _tabs.size():
		var tab := _tabs[i]
		var group: Array = _rows[i]
		tab.focus_neighbor_top = tab.get_path_to(_tabs[i-1])
		tab.focus_neighbor_bottom = tab.get_path_to(_tabs[(i+1) % _tabs.size()])
		tab.focus_neighbor_right = tab.get_path_to(group[0])
		tab.focus_next = tab.focus_neighbor_right
		tab.focus_previous = tab.get_path_to(_back)
		for j in group.size():
			var row: Control = group[j]
			row.position.y = 218 + 49*(3-group.size()) + 98*j
			row.focus_neighbor_top = row.get_path_to(group[j-1] if j else tab)
			row.focus_neighbor_bottom = row.get_path_to(group[j+1] if j+1 < group.size() else _back)
			row.focus_neighbor_left = row.get_path_to(tab)
			row.focus_next = row.focus_neighbor_bottom
			row.focus_previous = row.focus_neighbor_top

func _select(index: int) -> void:
	_section = index
	heading.text = SECTIONS[index]
	for i in _tabs.size():
		var current := i == index
		_tabs[i].add_theme_color_override("font_color", INK.GOLD if current else INK.IVORY)
		_tabs[i].get_node("Arrow").visible = current
		for row in _rows[i]: row.visible = current
	_back.focus_neighbor_top = _back.get_path_to(_rows[index].back())
	_back.focus_neighbor_left = _back.get_path_to(_tabs[index])
	_back.focus_neighbor_bottom = _back.get_path_to(_tabs[(index+1) % _tabs.size()])
	_back.focus_previous = _back.focus_neighbor_top
	_back.focus_next = _back.focus_neighbor_bottom

func _enter(index: int) -> void:
	_select(index)
	_rows[index][0].grab_focus()

func _button(title: String, tab := false) -> Button:
	var button := Button.new()
	button.text = title
	button.flat = true
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	button.add_theme_font_override("font", INK.PRINT_FACE)
	button.add_theme_font_size_override("font_size", 36 if tab else 32)
	var blank := StyleBoxEmpty.new()
	blank.content_margin_left = 112 if tab else 32
	for state in ["normal", "hover", "focus", "pressed", "hover_pressed", "disabled"]:
		button.add_theme_stylebox_override(state, blank)
	for state in ["font_color", "font_pressed_color"]:
		button.add_theme_color_override(state, INK.IVORY)
	for state in ["font_hover_color", "font_focus_color", "font_hover_pressed_color"]:
		button.add_theme_color_override(state, INK.GOLD)
	page.add_child(button)
	button.position.x = RIGHT
	button.size = Vector2(WIDTH,70)
	# Crossing another category on the way to a switch must not change the page.
	if not tab: button.mouse_entered.connect(button.grab_focus)
	button.draw.connect(func():
		if button.has_focus():
			for x in [14, WIDTH-14]: Book.lozenge(button, Vector2(x,35), 6, INK.GOLD)
	)
	return button

func _toggle(group: int, title: String, key: String) -> void:
	var check := _button(title)
	_rows[group].append(check)
	check.name = key
	check.toggle_mode = true
	var state := Book.label(check, "", Rect2(349,0,38,70), 28, Book.TEAL, HORIZONTAL_ALIGNMENT_CENTER)
	var sync := _switch_state.bind(check, state)
	sync.call(TrailOptions.values[key])
	if key == "fullscreen": TrailOptions.fullscreen_changed.connect(sync)
	check.toggled.connect(sync)
	check.toggled.connect(func(on): TrailOptions.change(key, on))
	var gem := Book.emblem(Book.GEM)
	check.draw.connect(func():
		var a := Vector2(281,35)
		var b := Vector2(325,35)
		var on := check.button_pressed
		check.draw_line(a, b, Book.STITCH, 6, true)
		check.draw_line(a, b, INK.GOLD if on else Book.SOFT, 2, true)
		Book.lozenge(check, a if on else b, 4, Book.SOFT)
		var tint := Color.WHITE if on else Color("#8a979f")
		check.draw_texture_rect(gem, Rect2((b if on else a)-Vector2(16,16),Vector2(32,32)), false, tint)
	)

func _switch_state(on: bool, check: Button, state: Label) -> void:
	check.set_pressed_no_signal(on)
	state.text = "开" if on else "关"
	state.add_theme_color_override("font_color", INK.GOLD if on else Book.TEAL)

func _slider(title: String, key: String) -> void:
	var slider := HSlider.new()
	_rows[1].append(slider)
	slider.name = key
	slider.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	slider.value = TrailOptions.values[key]
	page.add_child(slider)
	slider.position.x = RIGHT+97
	slider.size = Vector2(217,70)
	var caption := Book.label(slider, title, Rect2(-89,0,76,70), 32, INK.IVORY)
	var amount := Book.label(slider, "%d%%" % slider.value, Rect2(222,0,91,70), 28, Book.TEAL, HORIZONTAL_ALIGNMENT_RIGHT)
	Book.style_slider(slider, caption)
	slider.drag_ended.connect(TrailOptions.flush.unbind(1))
	slider.value_changed.connect(func(value):
		amount.text = "%d%%" % value
		TrailOptions.change(key, value)
		if key != "music" and is_visible_in_tree():
			SoundManager.preview_level(key)
	)

func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or event is InputEventMouse or page.focus_behavior_recursive == FOCUS_BEHAVIOR_DISABLED:
		return
	var step := KeybindManager.page_step(event)
	if step:
		get_viewport().set_input_as_handled()
		_enter(posmod(_section + step, _tabs.size()))
		return
	var slider := get_viewport().gui_get_focus_owner() as HSlider
	if not slider or slider.get_parent() != page:
		return
	var direction := int(event.is_action_pressed("ui_right", true)) - int(event.is_action_pressed("ui_left", true))
	if direction:
		slider.value += direction * 5
		get_viewport().set_input_as_handled()

func _bindings(title: String, panel: Control) -> void:
	var button := _button(title)
	_rows[2].append(button)
	Book.image(button, Book.emblem(Book.ARROW), Rect2(333,22,45,26))
	button.pressed.connect(panel.open_panel)
	panel.visibility_changed.connect(func():
		page.focus_behavior_recursive = FOCUS_BEHAVIOR_DISABLED if panel.visible else FOCUS_BEHAVIOR_INHERITED
		if not panel.visible and is_visible_in_tree():
			_select(2)
			button.grab_focus()
	)
