extends CanvasLayer

signal embark(marker: String)

const Page := preload("res://scripts/ui/RidgeLedger.gd")
const Chart := preload("res://scripts/ui/MountainChart.gd")
const Trip := preload("res://scripts/patrol/PassBook.gd")
const PAINT := preload("res://assets/generated/backgrounds/mail_sleigh.webp")
const MARGINS := [
	"去程装满家书，回程捎人回家。\n师父那只旧邮袋，至今还替她占着半张座。",
	"车辙切过封冻的冰河。\n水轮每转满一圈，檐下铜铃就轻轻碰响一声。",
	"老车夫从不看怀表，只看檐上迎风的红鸢。\n它们掉头朝向山脚，便是该回程的风。",
	"空车下井，重车升崖。\n今天绞盘特意多转了半程，等最后一个归人上车。",
	"末班邮橇从不写发车时刻。\n只要山上还有一个人没下来，它就一直亮着灯等。"
]
const GOLD := Page.INK.GOLD
var _stops: Array[Dictionary] = []
var _roads: Array[Dictionary] = []
var _index := 0
var _map: Control
var _plate: TextureRect
var _title: Label
var _note: Label
var _destination: Label
var _pins: Array[Vector2] = []
var _names: Array[Label] = []
var _view := Transform2D.IDENTITY
var _roads_ink: Array[Dictionary] = []


func _ready() -> void:
	hide()
	layer = 209
	process_mode = Node.PROCESS_MODE_ALWAYS
	var host := Control.new()
	add_child(host)
	host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var leaf := Control.new()
	host.add_child(leaf)
	Page.bind(host, leaf)
	_title = Page.title(leaf, "", Rect2(86, 77, 500, 82), 43)
	_plate = Page.image(leaf, null, Rect2(81, 184, 510, 229))
	_plate.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	var wash := ShaderMaterial.new()
	wash.shader = preload("res://scripts/effects/AlbumWash.gdshader")
	_plate.material = wash
	_note = Page.paragraph(leaf, Rect2(72, 442, 528, 126), 23, Page.INK.IVORY, 3)
	_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	Page.band(leaf, 584, 214, 458)
	Page.title(leaf, "山邮橇", Rect2(701, 77, 490, 82), 43)
	_map = Control.new()
	leaf.add_child(_map)
	_map.position = Vector2(686, 158)
	_map.size = Vector2(520, 360)
	_map.draw.connect(_chart)
	_map.gui_input.connect(_on_chart)
	for i in 3:
		var caption := Page.label(_map, "", Rect2(), 26, Page.INK.IVORY, HORIZONTAL_ALIGNMENT_CENTER)
		caption.add_theme_color_override("font_outline_color", Chart.INK.PROFILE.SHADE)
		caption.add_theme_constant_override("outline_size", 7)
		_names.append(caption)
	Page.band(leaf, 584, 755, 873)
	Page.band(leaf, 584, 1019, 1137)
	_control(leaf, "出发", Rect2(833, 552, 225, 64), _depart, "")
	_control(leaf, "×", Rect2(1148, 45, 56, 53), _close, "收起")


func _control(page: Control, title: String, box: Rect2, action: Callable, tip: String) -> void:
	var key := Page.button(page, title, box, action)
	key.focus_mode = Control.FOCUS_NONE
	key.tooltip_text = tip
	key.add_theme_font_size_override("font_size", 27)


func open(route: Trip, scene: String, stops: Array[Dictionary]) -> void:
	if visible or get_tree().paused or stops.size() < 2:
		return
	_stops = stops
	var lanes: Array[Dictionary] = []
	lanes.assign(route.routes.values())
	_roads = Chart.surveyed(scene, lanes)
	_roads_ink = Chart.paths(_roads)
	_place_stations(route)
	var i := route.chapter - 1
	var art := AtlasTexture.new()
	art.atlas = PAINT
	art.region = Rect2((i % 2) * 768 + 6, floori(i / 2.0) * 341 + 6, 756, 328)
	art.filter_clip = true
	_plate.texture = art
	Page.INK.set_title(_title, route.title)
	_note.text = MARGINS[i]
	_index = 0
	_step(0)
	get_tree().paused = true
	show()


func _step(delta: int) -> void:
	_index = wrapi(_index + delta, 0, _stops.size())
	_destination = _names[_index]
	for caption in _names:
		caption.add_theme_color_override("font_color", GOLD if caption == _destination else Page.INK.IVORY)
	_map.queue_redraw()


func _place_stations(route: Trip) -> void:
	var inset := Vector2(64, 68)
	_view = Chart.frame(_roads, _map.size - inset * 2, 1.0, "", true, _roads_ink)
	_view.origin += inset
	_pins.clear()
	var mean := 0.0
	for stop in _stops:
		var p := _view * Chart.station(route.routes[stop.id])
		_pins.append(p)
		mean += p.y / _stops.size()
	# Leave the turns legible, including the two stops directly above
	# one another on the wind route. Names sit outside the surveyed ink.
	var bounds := Rect2(_pins[0], Vector2.ZERO)
	for lane in _roads:
		bounds = bounds.expand(_view * Chart.station(lane))
	for link in _roads_ink:
		for p in link.line:
			bounds = bounds.expand(_view * p)
	var top: Array[int] = []
	var bottom: Array[int] = []
	for i in _names.size():
		var caption := _names[i]
		caption.visible = i < _stops.size()
		if not caption.visible:
			continue
		caption.text = _stops[i].name
		caption.size = caption.get_minimum_size() + Vector2(16, 4)
		var above := top.size() <= bottom.size() if is_equal_approx(_pins[i].y, mean) else _pins[i].y < mean
		if above: top.append(i)
		else: bottom.append(i)
	_place_row(top, bounds.position.y - 52)
	_place_row(bottom, bounds.end.y + 52)


func _place_row(row: Array[int], y: float) -> void:
	row.sort_custom(func(a, b): return _pins[a].x < _pins[b].x)
	var left := 0.0
	for k in row.size():
		var i := row[k]
		var label := _names[i]
		var right := _map.size.x
		if k + 1 < row.size():
			var next := row[k + 1]
			var mid := (_pins[i].x + _pins[next].x) * 0.5
			right = clampf(mid - 10, label.size.x, _map.size.x - _names[next].size.x - 20)
		var x := clampf(_pins[i].x - label.size.x * 0.5, left, right - label.size.x)
		label.position = Vector2(x, y - label.size.y * 0.5)
		left = label.position.x + label.size.x + 20


func _chart() -> void:
	# This page sells passage to the surveyed platforms. Keep the rest of
	# the district in the background without inventing a direct ski run.
	for link in _roads_ink:
		var line := Chart.curve(link, _view, true)
		Chart.INK.PROFILE.stroke(_map, line, Chart.INK.PROFILE.SHADE, 6.0)
		Chart.INK.PROFILE.stroke(_map, line, Color("#405d68"), 2.1)
	for lane in _roads:
		var at := _view * Chart.station(lane)
		_map.draw_circle(at, 2.6, Color("#6a8a91"), true, -1, true)
	for i in _pins.size():
		var box := _names[i].get_rect()
		var end := box.get_center()
		end.y = box.end.y if end.y < _pins[i].y else box.position.y
		_map.draw_line(_pins[i], end, Chart.INK.PROFILE.SHADE, 4.0, true)
		_map.draw_line(_pins[i], end, GOLD if i == _index else Page.SOFT, 1.5, true)
	for i in _stops.size():
		var point := _pins[i]
		var tint := GOLD if i == _index else Page.INK.IVORY
		_map.draw_circle(point, 17, Chart.INK.PROFILE.SHADE, true, -1, true)
		_map.draw_circle(point, 13, tint, false, 2.5, true)
		if i == _index:
			_map.draw_circle(point, 20, GOLD, false, 2, true)
			_map.draw_circle(point, 7, GOLD, true, -1, true)


func _station_at(point: Vector2) -> int:
	var nearest := -1
	var distance := 26.0 * 26.0
	for i in _pins.size():
		if _names[i].get_rect().has_point(point):
			return i
		var gap := point.distance_squared_to(_pins[i])
		if gap < distance:
			distance = gap
			nearest = i
	return nearest


func _on_chart(event: InputEvent) -> void:
	if event is InputEventMouseMotion or event is InputEventMouseButton:
		var i := _station_at(event.position)
		_map.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if i >= 0 else Control.CURSOR_ARROW
		if i >= 0 and event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			_step(i - _index)
			_map.accept_event()


func _input(event: InputEvent) -> void:
	# A remapped field action must not swallow a click before it reaches the page.
	if not visible or (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT):
		return
	if not KeybindManager.fresh_press(event): return
	if event.is_action_pressed("ui_left") or event.is_action_pressed("ui_up"):
		_step(-1)
	elif event.is_action_pressed("ui_right") or event.is_action_pressed("ui_down"):
		_step(1)
	elif KeybindManager.panel_back(event):
		_close()
	elif event.is_action_pressed("ui_accept") or event.is_action_pressed("interact"):
		_depart()
	else:
		return
	get_viewport().set_input_as_handled()


func _close() -> void:
	if visible:
		hide()
		get_tree().paused = false


func _depart() -> void:
	if not visible:
		return
	_close()
	embark.emit(_stops[_index].spawn)
