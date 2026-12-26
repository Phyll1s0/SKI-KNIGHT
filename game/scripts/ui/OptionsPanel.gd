extends Control

signal back

const Book := preload("res://scripts/ui/RidgeLedger.gd")
const INK := preload("res://scripts/ui/SummitUI.gd")
const LEFT := 126.0
const RIGHT := 742.0
const WIDTH := 422.0
var first: Control
var page: Control

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	page = Control.new()
	add_child(page)
	Book.bind(self,page)
	visibility_changed.connect(TrailOptions.flush)
	_section(LEFT,88,Book.VISTA,"显示")
	var y := 172.0 if not OS.has_feature("web") else 190.0
	if not OS.has_feature("web"):
		TrailOptions.refresh_window()
		_toggle(LEFT,y,"全屏","fullscreen")
		visibility_changed.connect(TrailOptions.refresh_window)
		y += 49
	_toggle(LEFT,y,"飘雪","snow")
	_toggle(LEFT,y+49,"房间名","titles")
	_section(LEFT,350,Book.PAD,"操控")
	_bindings(LEFT,434,"按键设置",$"../KeybindSettings")
	_bindings(LEFT,492,"手柄与摇杆",$"../GamepadSettings")
	_section(RIGHT,88,Book.LYRE,"声音")
	_slider(RIGHT,172,"音乐","music")
	_slider(RIGHT,221,"环境","effects")
	_slider(RIGHT,270,"招式","combat")
	_section(RIGHT,350,Book.POLES,"辅助")
	_toggle(RIGHT,434,"刹车不触发冲刺","steady_brake")
	_toggle(RIGHT,482,"延长蓄势时间","long_edge")
	_toggle(RIGHT,530,"按键提示","input_hints")
	var close := Book.button(page,"返回",Rect2(888,573,140,56),back.emit)
	close.name = "Back"
	visibility_changed.connect(func():
		if is_visible_in_tree(): first.grab_focus()
	)

func _section(x: float, y: float, icon: int, text: String) -> void:
	Book.image(page,Book.emblem(icon),Rect2(x,y-1,54,54))
	var label := Book.title(page,text,Rect2(x+73,y-4,243,64),38)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	Book.band(page,y+65,x,x+WIDTH)

func _row(x: float, y: float, title: String) -> Button:
	var control := Button.new()
	control.text = title
	control.flat = true
	control.alignment = HORIZONTAL_ALIGNMENT_LEFT
	control.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	control.add_theme_font_override("font",SceneManager.get_ui_font())
	control.add_theme_font_size_override("font_size",22)
	control.add_theme_color_override("font_color",Color("#d4e4e7"))
	var blank := StyleBoxEmpty.new()
	blank.content_margin_left = 13
	for state in ["normal","hover","focus","pressed","hover_pressed","disabled"]:
		control.add_theme_stylebox_override(state,blank)
	for state in ["hover","pressed","focus","hover_pressed"]:
		control.add_theme_color_override("font_"+state+"_color",INK.GOLD)
	page.add_child(control)
	control.position = Vector2(x,y)
	control.size = Vector2(WIDTH,46)
	control.mouse_entered.connect(control.grab_focus)
	control.draw.connect(func():
		if control.has_focus():
			Book.lozenge(control,Vector2(-7,23),5,INK.GOLD)
			control.draw_line(Vector2(10,45),Vector2(WIDTH,45),Book.STITCH,1.0,true)
	)
	return control

func _toggle(x: float, y: float, title: String, key: String) -> void:
	var check := _row(x,y,title)
	check.name = key
	check.toggle_mode = true
	check.button_pressed = TrailOptions.values[key]
	if key == "fullscreen":
		TrailOptions.fullscreen_changed.connect(check.set_pressed_no_signal)
	check.toggled.connect(func(on): TrailOptions.change(key,on))
	var gem := Book.emblem(Book.GEM)
	check.draw.connect(func():
		var on := check.button_pressed
		var a := Vector2(WIDTH-62,23)
		var b := Vector2(WIDTH-18,23)
		check.draw_line(a,b,Book.STITCH,6,true)
		check.draw_line(a,b,INK.GOLD if on else Book.SOFT,2,true)
		Book.lozenge(check,a if on else b,4,Book.SOFT)
		var tint := Color.WHITE if on else Color("#747d83")
		check.draw_texture_rect(gem,Rect2((b if on else a)-Vector2(14,14),Vector2(28,28)),false,tint)
		if on:
			var tick := PackedVector2Array([a + Vector2(-30, 0), a + Vector2(-25, 5), a + Vector2(-16, -6)])
			check.draw_polyline(tick, INK.GOLD, 2.5, true)
	)
	if not first: first = check

func _slider(x: float, y: float, title: String, key: String) -> void:
	var caption := Book.label(page,title,Rect2(x+12,y,70,46),22,INK.IVORY)
	var amount := Book.label(page,"%d%%" % TrailOptions.values[key],Rect2(x+338,y,74,46),20,Book.TEAL,HORIZONTAL_ALIGNMENT_RIGHT)
	var slider := HSlider.new()
	slider.name = key
	slider.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	slider.value = TrailOptions.values[key]
	page.add_child(slider)
	slider.position = Vector2(x+78,y+3)
	slider.size = Vector2(258,40)
	Book.style_slider(slider, caption)
	slider.drag_ended.connect(TrailOptions.flush.unbind(1))
	slider.value_changed.connect(func(value):
		amount.text = "%d%%" % value
		TrailOptions.change(key,value)
		if key != "music" and is_visible_in_tree():
			SoundManager.preview_level(key)
	)

func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or event is InputEventMouse:
		return
	var slider := get_viewport().gui_get_focus_owner() as HSlider
	if not slider or slider.get_parent() != page:
		return
	var direction := int(event.is_action_pressed("ui_right", true)) - int(event.is_action_pressed("ui_left", true))
	if direction:
		slider.value += direction * 5
		get_viewport().set_input_as_handled()

func _bindings(x: float, y: float, title: String, panel: Control) -> void:
	var button := _row(x,y,title)
	Book.image(button,Book.emblem(Book.ARROW),Rect2(WIDTH-59,7,45,31))
	button.pressed.connect(panel.open_panel)
	panel.visibility_changed.connect(func():
		page.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED if panel.visible else Control.FOCUS_BEHAVIOR_INHERITED
		if not panel.visible and is_visible_in_tree(): button.grab_focus()
	)
