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
	_note = Page.paragraph(leaf, Rect2(111, 439, 454, 106), 21, Page.INK.IVORY, 3)
	_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	Page.band(leaf, 558, 202, 470)
	Page.label(leaf, "山邮橇", Rect2(110, 571, 450, 42), 20, Page.TEAL, HORIZONTAL_ALIGNMENT_CENTER)
	_map = Control.new()
	leaf.add_child(_map)
	_map.position = Vector2(702, 113)
	_map.size = Vector2(490, 328)
	_map.draw.connect(_chart)
	_map.gui_input.connect(_on_chart)
	_destination = Page.label(leaf, "", Rect2(782, 455, 330, 70), 36, Page.INK.IVORY, HORIZONTAL_ALIGNMENT_CENTER)
	_control(leaf, "〈", Rect2(701, 461, 78, 58), _step.bind(-1), "前一站")
	_control(leaf, "〉", Rect2(1114, 461, 78, 58), _step.bind(1), "后一站")
	_control(leaf, "出发", Rect2(833, 559, 225, 64), _depart, "")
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
	_roads.clear()
	for lane in route.routes.values():
		if GameManager.chart_has_room(scene, lane.id):
			var entry: Dictionary = lane.duplicate()
			entry.exits = lane.exits.filter(func(edge): return not Chart.unseen_secret(scene, edge))
			_roads.append(entry)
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
	_destination.text = _stops[_index].name
	_map.queue_redraw()


func _chart() -> void:
	if _roads.is_empty():
		return
	var roads := Chart.paths(_roads)
	var view := Chart.frame(_roads, _map.size - Vector2(56, 56), 1.0, "", true, roads)
	view.origin += Vector2(28, 28)
	var path: Array[String] = []
	Chart.stroke(_map, roads, view, path, true)
	_pins.clear()
	for lane in _roads:
		var point := view * Chart.station(lane)
		_map.draw_circle(point, 6, Chart.ROCK, true, -1, true)
		_map.draw_circle(point, 4.5, Page.TEAL, false, 1.6, true)
	for i in _stops.size():
		var room := _stops[i].id as String
		var point := Vector2.ZERO
		for line in _roads:
			if line.id == room:
				point = view * Chart.station(line)
				break
		_pins.append(point)
		var tint := GOLD if i == _index else Page.INK.IVORY
		_map.draw_circle(point, 17, Chart.ROCK, true, -1, true)
		_map.draw_circle(point, 15, tint, false, 1.6, true)
		if i == _index:
			_map.draw_arc(point, 20, -PI * 0.96, PI * 0.96, 38, GOLD, 1.6, true)
		Page.lozenge(_map, point, 8, tint)


func _on_chart(event: InputEvent) -> void:
	if event is InputEventMouseMotion or event is InputEventMouseButton:
		for i in _pins.size():
			if event.position.distance_squared_to(_pins[i]) >= 26 * 26:
				continue
			_map.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
				_step(i - _index)
				_map.accept_event()
			return
		_map.mouse_default_cursor_shape = Control.CURSOR_ARROW


func _input(event: InputEvent) -> void:
	if not KeybindManager.fresh_press(event): return
	# A remapped field action must not swallow a click before it reaches the page.
	if not visible or (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT):
		return
	if KeybindManager.panel_back(event):
		_close()
	elif event.is_action_pressed("ui_accept") or event.is_action_pressed("interact"):
		_depart()
	elif event.is_action_pressed("ui_left") or event.is_action_pressed("ui_up"):
		_step(-1)
	elif event.is_action_pressed("ui_right") or event.is_action_pressed("ui_down"):
		_step(1)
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
