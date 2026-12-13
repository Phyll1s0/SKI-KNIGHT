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
	_section(LEFT,88,Book.VISTA,"显示")
	var y := 172.0 if not OS.has_feature("web") else 190.0
	if not OS.has_feature("web"):
		_toggle(LEFT,y,"全屏","fullscreen")
		y += 49
	_toggle(LEFT,y,"飘雪","snow")
	_toggle(LEFT,y+49,"房间名","titles")
	_section(LEFT,350,Book.PAD,"操控")
	_bindings(LEFT,434,"按键设置",$"../KeybindSettings")
	_bindings(LEFT,492,"手柄与摇杆",$"../GamepadSettings")
	_section(RIGHT,88,Book.LYRE,"声音")
	_slider(RIGHT,171,"音乐","music")
	_slider(RIGHT,255,"音效与风雪","effects")
	_section(RIGHT,350,Book.POLES,"辅助")
	_toggle(RIGHT,434,"刹车不触发冲刺","steady_brake")
	_toggle(RIGHT,492,"延长蓄势时间","long_edge")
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
	check.toggled.connect(func(on): TrailOptions.change(key,on))
	var gem := Book.emblem(Book.GEM)
	check.draw.connect(func():
		var on := check.button_pressed
		var a := Vector2(WIDTH-62,23)
		var b := Vector2(WIDTH-18,23)
		check.draw_line(a,b,Book.STITCH,6,true)
		check.draw_line(a,b,INK.GOLD if on else Book.SOFT,2,true)
		Book.lozenge(check,a if on else b,4,Book.SOFT)
		var tint := Color.WHITE if on else Color("#939b9d")
		check.draw_texture_rect(gem,Rect2((b if on else a)-Vector2(14,14),Vector2(28,28)),false,tint)
	)
	if not first: first = check

func _slider(x: float, y: float, title: String, key: String) -> void:
	var caption := Book.label(page,title,Rect2(x+12,y,269,37),22,INK.IVORY)
	var amount := Book.label(page,"%d%%" % TrailOptions.values[key],Rect2(x+295,y,117,37),20,Book.TEAL,HORIZONTAL_ALIGNMENT_RIGHT)
	var slider := HSlider.new()
	slider.name = key
	slider.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	slider.texture_filter = TEXTURE_FILTER_LINEAR
	slider.value = TrailOptions.values[key]
	var gap := GradientTexture2D.new()
	gap.width = 26
	gap.height = 26
	gap.gradient = Gradient.new()
	gap.gradient.colors = PackedColorArray([Color.TRANSPARENT,Color.TRANSPARENT])
	for state in ["grabber","grabber_highlight","grabber_disabled"]:
		slider.add_theme_icon_override(state,gap)
	for state in ["slider","grabber_area","grabber_area_highlight","focus"]:
		slider.add_theme_stylebox_override(state,StyleBoxEmpty.new())
	page.add_child(slider)
	slider.position = Vector2(x,y+36)
	slider.size = Vector2(WIDTH,36)
	slider.mouse_entered.connect(slider.grab_focus)
	slider.value_changed.connect(func(value):
		amount.text = "%d%%" % value
		TrailOptions.change(key,value)
	)
	var gem := Book.emblem(Book.GEM)
	slider.draw.connect(func():
		var ink := INK.GOLD if slider.has_focus() else Book.TEAL
		caption.add_theme_color_override("font_color",ink)
		Book.gauge(slider,Rect2(13,15,WIDTH-26,5),slider.ratio,ink.darkened(0.2))
		slider.draw_texture_rect(gem,Rect2(slider.ratio*(WIDTH-26),4,26,27),false)
	)

func _bindings(x: float, y: float, title: String, panel: Control) -> void:
	var button := _row(x,y,title)
	Book.image(button,Book.emblem(Book.ARROW),Rect2(WIDTH-59,7,45,31))
	button.pressed.connect(panel.open_panel)
	panel.visibility_changed.connect(func():
		if not panel.visible and is_visible_in_tree(): button.grab_focus()
	)
