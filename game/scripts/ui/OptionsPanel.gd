extends Control

signal back

const INK := preload("res://scripts/ui/SummitUI.gd")
const PAPER := preload("res://assets/generated/backgrounds/survey_night.webp")
var first: Control

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var backdrop := TextureRect.new()
	backdrop.texture = PAPER
	backdrop.modulate = Color("#a9b1bf")
	backdrop.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	backdrop.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var stack := VBoxContainer.new()
	center.add_child(stack)
	stack.add_theme_constant_override("separation",24)
	var title := _label(stack,"设置")
	INK.heading(title,52)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation",86)
	grid.add_theme_constant_override("v_separation",20)
	stack.add_child(grid)
	var screen := _section(grid,"显示")
	var sound := _section(grid,"声音")
	var input := _section(grid,"操控")
	var assist := _section(grid,"辅助")
	if not OS.has_feature("web"): _toggle(screen,"全屏","fullscreen")
	_toggle(screen,"飘雪","snow")
	_toggle(screen,"房间名","titles")
	_slider(sound,"音乐","music")
	_slider(sound,"音效与风雪","effects")
	_bindings(input,"按键设置",$"../KeybindSettings")
	_bindings(input,"手柄与摇杆",$"../GamepadSettings")
	_toggle(assist,"刹车不触发冲刺","steady_brake")
	_toggle(assist,"延长蓄势时间","long_edge")
	var close := _button(stack,"返回")
	close.size_flags_horizontal = SIZE_SHRINK_CENTER
	close.custom_minimum_size.x = 180
	close.pressed.connect(back.emit)
	visibility_changed.connect(func():
		if is_visible_in_tree(): first.grab_focus()
	)

func _label(parent: Control, text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size",19)
	parent.add_child(label)
	return label

func _section(grid: Control, title: String) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.custom_minimum_size.x = 332
	grid.add_child(column)
	var label := _label(column,title)
	label.add_theme_color_override("font_color",INK.GOLD)
	column.add_child(HSeparator.new())
	return column

func _toggle(column: Control, title: String, key: String) -> void:
	var check := CheckButton.new()
	check.text = title
	check.name = key
	check.custom_minimum_size.y = 39
	check.button_pressed = TrailOptions.values[key]
	check.toggled.connect(func(on): TrailOptions.change(key,on))
	column.add_child(check)
	if not first: first = check

func _slider(column: Control, title: String, key: String) -> void:
	var row := HBoxContainer.new()
	column.add_child(row)
	_label(row,title).size_flags_horizontal = SIZE_EXPAND_FILL
	var amount := _label(row,"%d%%" % TrailOptions.values[key])
	var slider := HSlider.new()
	slider.name = key
	slider.custom_minimum_size.y = 26
	slider.value = TrailOptions.values[key]
	slider.value_changed.connect(func(value):
		amount.text = "%d%%" % value
		TrailOptions.change(key,value)
	)
	column.add_child(slider)

func _button(column: Control, text: String) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size.y = 40
	column.add_child(button)
	INK.style_button(button)
	return button

func _bindings(column: Control, title: String, panel: Control) -> void:
	var button := _button(column,title)
	button.pressed.connect(panel.open_panel)
	panel.visibility_changed.connect(func():
		if not panel.visible and is_visible_in_tree(): button.grab_focus()
	)
