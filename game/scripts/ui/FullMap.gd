extends CanvasLayer
class_name FullMap

signal map_opened
signal map_closed

enum MapFilter { ALL, UNKNOWN_EXIT, ABILITY_GATE }

const FILTER_NAMES := ["全部", "未探索出口", "能力门"]
const CHART := preload("res://scripts/ui/MountainChart.gd")
const INK := preload("res://scripts/ui/TrailChartInk.gd")
const SHEET := preload("res://assets/generated/backgrounds/survey_night.webp")
const SURVEY_ZOOM := 1.8
var _pan := Vector2.ZERO
var _pressed := Vector2.ZERO
var _dragging := false
var _panning := false
var _view := Transform2D.IDENTITY
var _home := ""
var _centers := {}
var _hover := ""

var _rooms: Array[Dictionary] = []
var _scene_path := ""
var _room_ids: Dictionary = {}
var _selected_room_id := ""
var _active_filter: MapFilter = MapFilter.ALL
var _zoom := 1.0
var _survey := preload("res://scripts/ui/TerrainSurvey.gd").new()
var _did_pause_tree := false
var _font: Font = null
var _player_facing := 1.0
var _has_player := false
var _player_position := Vector2.ZERO

var _screen: Control = null
var _map_canvas: Control = null
var _tabs: TabBar = null
var _title_label: Label = null

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 200
	_font = SceneManager.get_ui_font()
	if _font == null:
		_font = ThemeDB.fallback_font
	_build_ui()
	visible = false
	add_to_group("full_map_ui")

func open_map() -> void:
	_collect_map_data()
	if _rooms.is_empty():
		return
	_select_initial_room()
	_home = _selected_room_id
	_zoom = 1.0
	_pan = Vector2.ZERO
	_hover = ""
	_dragging = false
	visible = true
	if not get_tree().paused:
		get_tree().paused = true
		_did_pause_tree = true
	else:
		_did_pause_tree = false
	_map_canvas.queue_redraw()
	map_opened.emit()

func close_map() -> void:
	if not visible:
		return
	visible = false
	if _did_pause_tree:
		get_tree().paused = false
		_did_pause_tree = false
	map_closed.emit()

func is_open() -> bool:
	return visible

func get_selected_room_id() -> String:
	return _selected_room_id

func get_filter() -> int:
	return int(_active_filter)

func get_discovered_room_count() -> int:
	return _get_discovered_rooms().size()

func select_room(room_id: String) -> bool:
	if not GameManager.chart_has_room(_scene_path, room_id):
		return false
	for room in _rooms:
		if String(room.get("id", "")) == room_id:
			_selected_room_id = room_id
			_pan = Vector2.ZERO
			_map_canvas.queue_redraw()
			return true
	return false

func set_filter(filter_index: int) -> void:
	_active_filter = filter_index as MapFilter
	if _tabs != null and _tabs.current_tab != filter_index:
		_tabs.current_tab = filter_index
	_map_canvas.queue_redraw()

func navigate_rooms(direction: Vector2) -> bool:
	var current := _get_selected_room()
	if current.is_empty():
		return false
	var current_center: Vector2 = CHART.station(current)
	var best_room: Dictionary = {}
	var best_score := INF
	for candidate in _get_discovered_rooms():
		if String(candidate.get("id", "")) == _selected_room_id:
			continue
		var delta: Vector2 = CHART.station(candidate) - current_center
		var primary := delta.dot(direction)
		if primary <= 1.0:
			continue
		var perpendicular := absf(delta.cross(direction))
		var score := delta.length() + perpendicular * 1.35
		if current.exits.any(func(edge): return edge.target_room == candidate.id): score *= 0.32
		if score < best_score:
			best_score = score
			best_room = candidate
	if best_room.is_empty():
		return false
	return select_room(String(best_room.get("id", "")))

func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("open_map") or KeybindManager.panel_back(event):
		close_map()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("minimap_zoom_in"):
		_change_zoom(0.2)
		_map_canvas.queue_redraw()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("minimap_zoom_out"):
		_change_zoom(-0.2)
		_map_canvas.queue_redraw()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("ui_accept"):
		set_filter((int(_active_filter) + 1) % FILTER_NAMES.size())
		get_viewport().set_input_as_handled()
		return
	for action_data in [
		["ui_left", Vector2.LEFT],
		["ui_right", Vector2.RIGHT],
		["ui_up", Vector2.UP],
		["ui_down", Vector2.DOWN],
	]:
		if event.is_action_pressed(String(action_data[0])):
			navigate_rooms(action_data[1])
			get_viewport().set_input_as_handled()
			return

func _build_ui() -> void:
	_screen = Control.new()
	_screen.name = "Screen"
	_screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_screen)

	var paper := TextureRect.new()
	paper.texture = SHEET
	paper.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	paper.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	paper.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_screen.add_child(paper)
	_title_label = _label("Title",29,Color("#f2e5cb"),Vector4(76,23,400,69))
	_tabs = TabBar.new()
	_tabs.name = "Filters"
	_tabs.position = Vector2(420,28)
	_tabs.size = Vector2(600,42)
	_tabs.focus_mode = Control.FOCUS_NONE
	_tabs.add_theme_font_override("font",_font)
	_tabs.add_theme_font_size_override("font_size",17)
	for state in ["selected","unselected","hovered","disabled"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Color.TRANSPARENT
		style.content_margin_left = 17
		style.content_margin_right = 17
		style.border_color = CHART.GOLD
		style.border_width_bottom = 2 if state=="selected" else 0
		_tabs.add_theme_stylebox_override("tab_"+state,style)
		_tabs.add_theme_color_override("font_"+state+"_color",CHART.GOLD if state=="selected" else Color("#b5c7cf"))
	for filter_name in FILTER_NAMES: _tabs.add_tab(filter_name)
	_tabs.tab_changed.connect(_on_filter_changed)
	_screen.add_child(_tabs)

	var close := Button.new()
	close.text = "×"
	close.flat = true
	close.focus_mode = Control.FOCUS_NONE
	close.tooltip_text = "关闭地图"
	close.add_theme_font_size_override("font_size",31)
	close.pressed.connect(close_map)
	_screen.add_child(close)
	close.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	close.offset_left = -109
	close.offset_right = -58
	close.offset_top = 20
	close.offset_bottom = 69

	_map_canvas = Control.new()
	_map_canvas.name = "MapCanvas"
	_screen.add_child(_map_canvas)
	_map_canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_map_canvas.offset_left = 28
	_map_canvas.offset_right = -28
	_map_canvas.offset_top = 85
	_map_canvas.offset_bottom = -18
	_map_canvas.clip_contents = true
	_map_canvas.draw.connect(_draw_full_map)
	_map_canvas.gui_input.connect(_on_map_canvas_input)
	_map_canvas.mouse_exited.connect(func(): _hover = ""; _map_canvas.queue_redraw())

	var rule := ColorRect.new()
	rule.color = Color("#bba58070")
	_screen.add_child(rule)
	rule.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	rule.offset_left = 59
	rule.offset_right = -59
	rule.offset_top = 80
	rule.offset_bottom = 81

func _label(id: String, pixels: int, color: Color, box: Vector4) -> Label:
	var label := Label.new()
	label.name = id
	_screen.add_child(label)
	label.offset_left = box.x
	label.offset_top = box.y
	label.offset_right = box.z
	label.offset_bottom = box.w
	label.add_theme_font_override("font",_font)
	label.add_theme_font_size_override("font_size",pixels)
	label.add_theme_color_override("font_color",color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.clip_text = true
	return label

func _collect_map_data() -> void:
	_rooms.clear()
	_room_ids.clear()
	_has_player = false
	var scene := get_parent()
	while scene != null and not scene.has_method("setup_map_rooms"):
		scene = scene.get_parent()
	if scene == null:
		scene = get_tree().current_scene
	_scene_path = scene.scene_file_path if scene != null else ""
	if scene == null:
		return
	for node in get_tree().get_nodes_in_group("map_room"):
		if not scene.is_ancestor_of(node) or not node.has_method("get_room_data"):
			continue
		var data: Variant = node.call("get_room_data")
		if data is Dictionary:
			_rooms.append(data)
			_room_ids[String(data.get("id", ""))] = true
	_rooms.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return (a.get("rect", Rect2()) as Rect2).position.x < (b.get("rect", Rect2()) as Rect2).position.x
	)
	_survey.measure_relief = true
	_survey.collect(scene, _rooms)
	for node in get_tree().get_nodes_in_group("player"):
		if scene.is_ancestor_of(node) and node is Node2D:
			_player_facing = -1.0 if node.get("_facing") == -1 else 1.0
			_player_position = node.global_position
			_has_player = true
			break
	_title_label.text = _get_area_display_name(scene)

func _get_area_display_name(scene: Node) -> String:
	match scene.name:
		"TestMap": return "雪线入口"
		"GlacierMaze": return "冰川迷宫"
		"BlizzardHighlands": return "暴风雪高地"
		"IceCave": return "地下冰窟"
		"SnowyPeak": return "雪山顶峰"
	return scene.name

func _select_initial_room() -> void:
	if GameManager.current_room_scene == _scene_path \
			and GameManager.chart_has_room(_scene_path, GameManager.current_room_id):
		_selected_room_id = GameManager.current_room_id
		return
	var discovered := _get_discovered_rooms()
	_selected_room_id = String(discovered[0].get("id", "")) if not discovered.is_empty() else ""

func _get_discovered_rooms() -> Array[Dictionary]:
	var discovered: Array[Dictionary] = []
	for room in _rooms:
		if GameManager.chart_has_room(_scene_path, String(room.get("id", ""))):
			var entry := room.duplicate()
			entry.exits = room.exits.filter(func(edge):
				return GameManager.chart_shows(_scene_path,room.id,edge.position) or SnowOathManager.reveals_unknown_requirements() or (
					not edge.has("destination_scene") and GameManager.chart_has_room(_scene_path,edge.target_room)))
			discovered.append(entry)
	return discovered

func _get_selected_room() -> Dictionary:
	for room in _get_discovered_rooms():
		if String(room.get("id", "")) == _selected_room_id:
			return room
	return {}

# A lone station has no known neighbours yet. Show its actual terrain and
# landmarks at ski scale instead of centering a single dot on an empty atlas.
func _draw_survey(room: Dictionary, magnification: float) -> void:
	var runs: Array = _survey.inked_runs(_scene_path,room.id)
	var here: bool = _has_player and room.id == _home
	var bounds := Rect2(_player_position if here else runs[0][0],Vector2.ZERO)
	for edge in room.exits: bounds = bounds.expand(edge.position)
	for run in runs:
		bounds = bounds.expand(run[0]).expand(run[1])
	var size := _map_canvas.size
	var fit := (size-Vector2(240,210))/bounds.size.max(Vector2(1,1))
	var scale := minf(1.45,minf(fit.x,fit.y))*magnification
	var center := bounds.get_center()
	if here:
		center = center.lerp(_player_position, smoothstep(1.0,1.5,magnification))
	var offset := size*0.5-center*scale+_pan
	var plot := Rect2(Vector2.ZERO,size)
	INK.terrain(_map_canvas,_survey,offset,scale,plot,_scene_path,room.id)
	var markers: Array[Dictionary] = []
	if here:
		markers.append({"anchor":offset+_player_position*scale,
			"kind":"player","priority":100,"locked":true})
	_map_canvas.draw_string_outline(_font,Vector2(50,43),room.name,HORIZONTAL_ALIGNMENT_LEFT,-1,21,5,Color("#101820"))
	_map_canvas.draw_string(_font,Vector2(50,43),room.name,HORIZONTAL_ALIGNMENT_LEFT,-1,21,CHART.GOLD)
	for edge in room.exits:
		var dir: Vector2 = {"up":Vector2.UP,"down":Vector2.DOWN,"left":Vector2.LEFT}.get(edge.direction,Vector2.RIGHT)
		var at: Vector2 = offset+edge.position*scale+dir*25.0
		var kind := "exit"
		if CHART.locked(edge) and (not _is_unknown_exit(edge) or SnowOathManager.reveals_unknown_requirements()): kind = "lock"
		elif edge.has("destination_scene") or not _room_ids.has(edge.target_room): kind = "portal"
		markers.append({"anchor":at,"dir":dir,"kind":kind,"priority":75})
	markers.assign(markers.filter(func(m): return plot.has_point(m.anchor)))
	var placed := preload("res://scripts/ui/MapMarkerLayout.gd").layout(markers,plot.grow(-15),30,10)
	for mark in placed:
		var p: Vector2 = mark.position
		if mark.anchor.distance_to(p)>6: _map_canvas.draw_line(mark.anchor,p,INK.FADED,1.2,true)
		_map_canvas.draw_set_transform(p,0,Vector2.ONE*1.35)
		if mark.kind=="player": INK.rider(_map_canvas,p,_player_facing)
		elif mark.kind=="exit": INK.fork(_map_canvas,p,mark.dir,false)
		else: INK.glyph(_map_canvas,mark.kind,Vector2.ZERO)
		_map_canvas.draw_set_transform(Vector2.ZERO)

func _draw_full_map() -> void:
	var rooms := _get_discovered_rooms()
	_centers.clear()
	if rooms.is_empty():
		INK.rider(_map_canvas,_map_canvas.size*0.5,_player_facing)
		return
	# At close range use the explored collision profile, not a magnified room icon.
	var single := rooms.size()==1 and _get_pathfinding_preview_rooms().is_empty()
	if single or _zoom >= SURVEY_ZOOM-0.001:
		var focus_room := _get_selected_room()
		if not focus_room.is_empty() and not _survey.inked_runs(_scene_path,focus_room.id).is_empty():
			_draw_survey(focus_room,_zoom if single else _zoom/SURVEY_ZOOM)
			return
	var extent := rooms.duplicate()
	extent.append_array(_get_pathfinding_preview_rooms())
	_view = CHART.frame(extent,_map_canvas.size,_zoom,_selected_room_id,false)
	_view.origin += _pan
	var route := CHART.route(rooms,_home,_selected_room_id)
	var links := CHART.paths(rooms)
	CHART.stroke(_map_canvas,links,_view,route,false)
	for room in rooms:
		_centers[room.id] = _view * CHART.station(room)
	var taken: Array[Rect2] = []
	for center: Vector2 in _centers.values():
		taken.append(Rect2(center-Vector2(45,24),Vector2(90,48)))
	for link in links:
		if link.locked:
			var mid: Vector2 = _view*link.line[1].lerp(link.line[2],0.5)
			taken.append(Rect2(mid-Vector2(12,12),Vector2(24,24)))
	for room in rooms:
		var p: Vector2 = _centers[room.id]
		var selected: bool = room.id == _selected_room_id
		for edge in room.exits:
			if not _is_unknown_exit(edge) and not edge.has("destination_scene") and _room_ids.has(edge.target_room): continue
			var dir: Vector2 = {"up":Vector2.UP,"down":Vector2.DOWN,"left":Vector2.LEFT}.get(edge.direction,Vector2.RIGHT)
			if not edge.has("destination_scene") and CHART.STATIONS.has(edge.target_room):
				dir = CHART.station(room).direction_to(CHART.STATIONS[edge.target_room])
			var end := p + dir * (59 if absf(dir.x)>0.6 else 43)
			var preview: bool = not edge.has("destination_scene") and _is_unknown_exit(edge) and SnowOathManager.reveals_unknown_requirements()
			if preview and CHART.STATIONS.has(edge.target_room):
				end = _view * CHART.STATIONS[edge.target_room]
			var rect := Rect2(end-Vector2(10,10),Vector2(20,20))
			if taken.any(func(r): return r.intersects(rect)): continue
			taken.append(rect)
			_map_canvas.draw_dashed_line(p,end,CHART.GOLD if selected else INK.FADED,2.4,5,true)
			if CHART.locked(edge) and (not _is_unknown_exit(edge) or preview):
				INK.glyph(_map_canvas,"lock",end)
			elif edge.has("destination_scene") or not _room_ids.has(edge.target_room):
				INK.glyph(_map_canvas,"portal",end)
			else:
				INK.fork(_map_canvas,end,dir,false)
	var labels: Array[Dictionary] = []
	for room in rooms:
		var id: String = room.id
		var p: Vector2 = _centers[id]
		var focus := id == _selected_room_id or id == _hover
		var lit := _room_matches_filter(room)
		var width := clampf(27+room.rect.size.x*0.009,30,46)
		CHART.relief(_map_canvas,room,p,focus,lit,width)
		taken.append(Rect2(p-Vector2(width,23),Vector2(width*2,46)))
		if id==_home and _has_player:
			INK.rider(_map_canvas,p,_player_facing)
		else:
			_map_canvas.draw_circle(p,3.2,CHART.GOLD if focus else INK.FADED,true,-1,true)
		labels.append({"room":room, "rank":5 if focus else (4 if id==_home else 1)})
	labels.sort_custom(func(a,b): return a.rank>b.rank)
	for item in labels:
		var room: Dictionary = item.room
		if item.rank<4 and not _room_matches_filter(room): continue
		var p: Vector2 = _centers[room.id]
		var px := 19 if item.rank>=4 else 16
		var width := _font.get_string_size(room.name,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
		for shift: Vector2 in [Vector2(0,-42),Vector2(0,40),Vector2(-31,-43),Vector2(31,40),Vector2(31,-43),Vector2(-31,40)]:
			var center := p+shift
			var bounds := Rect2(center-Vector2(width/2+5,13),Vector2(width+10,26))
			if not Rect2(Vector2.ZERO,_map_canvas.size).encloses(bounds): continue
			if taken.any(func(r): return r.intersects(bounds)): continue
			if _crosses_corridor(bounds,links): continue
			var start := center+Vector2(-width/2,px*0.36)
			_map_canvas.draw_string_outline(_font,start,room.name,HORIZONTAL_ALIGNMENT_LEFT,-1,px,6,Color("#09141e"))
			_map_canvas.draw_string(_font,start,room.name,HORIZONTAL_ALIGNMENT_LEFT,-1,px,CHART.GOLD if item.rank==5 else Color("#e1f1ee"))
			taken.append(bounds)
			break

func _crosses_corridor(rect: Rect2, links: Array[Dictionary]) -> bool:
	for link in links:
		var path: PackedVector2Array = _view*link.line
		for i in range(1,path.size()):
			var span := _survey.clip_interval(path[i-1],path[i],rect.grow(4))
			if span.y>span.x: return true
	return false

func _room_matches_filter(room: Dictionary) -> bool:
	match _active_filter:
		MapFilter.UNKNOWN_EXIT:
			for exit_data in room.get("exits", []):
				if exit_data is Dictionary and _is_unknown_exit(exit_data):
					return true
			return false
		MapFilter.ABILITY_GATE:
			for exit_data in room.get("exits", []):
				if exit_data is Dictionary and String(exit_data.get("kind", "")) == "ability":
					return true
			return false
	return true

func _is_unknown_exit(exit_data: Dictionary) -> bool:
	var target := String(exit_data.get("target_room", ""))
	if exit_data.has("destination_scene"):
		return not GameManager.chart_has_room(exit_data.destination_scene,target)
	if not _room_ids.has(target):
		return false
	return not GameManager.chart_has_room(_scene_path, target)

func _get_pathfinding_preview_rooms() -> Array[Dictionary]:
	var previews: Array[Dictionary] = []
	if not SnowOathManager.reveals_unknown_requirements():
		return previews
	var target_ids: Dictionary = {}
	for room in _get_discovered_rooms():
		for exit_data in room.get("exits", []):
			if exit_data is Dictionary and _is_unknown_exit(exit_data):
				target_ids[String(exit_data.get("target_room", ""))] = true
	for room in _rooms:
		if target_ids.has(String(room.get("id", ""))):
			previews.append(room)
	return previews

func _is_position_in_discovered_room(position: Vector2) -> bool:
	return GameManager.is_room_discovered(_scene_path, _survey.room_at(position))

func _on_filter_changed(tab: int) -> void:
	_active_filter = tab as MapFilter
	_map_canvas.queue_redraw()

func _change_zoom(amount: float) -> void:
	_zoom = clampf(_zoom+amount,1.0,2.8)
	_pan = Vector2.ZERO
	_map_canvas.queue_redraw()

func _at(point: Vector2) -> String:
	for id in _centers:
		var d: Vector2 = (_centers[id]-point).abs()
		if d.x<44 and d.y<25: return id
	return ""

func _on_map_canvas_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		if _dragging and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
			if _pressed.distance_to(event.position)>5: _panning = true
			if _panning:
				var limit := _map_canvas.size*(_zoom-0.55)
				_pan = (_pan+event.relative).clamp(-limit,limit)
				_map_canvas.queue_redraw()
		var over := _at(event.position)
		if over != _hover:
			_hover = over
			_map_canvas.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if over!="" else Control.CURSOR_ARROW
			_map_canvas.queue_redraw()
	if not event is InputEventMouseButton: return
	if event.button_index == MOUSE_BUTTON_LEFT:
		if event.double_click and event.pressed:
			_dragging = false
			_panning = true
			var id := _at(event.position)
			if id != "" and select_room(id):
				_change_zoom(SURVEY_ZOOM-_zoom)
			else:
				_change_zoom(1.0-_zoom)
			_map_canvas.accept_event()
			return
		_dragging = event.pressed
		if event.pressed:
			_pressed = event.position
			_panning = false
		elif not _panning:
			select_room(_at(event.position))
	elif event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		_change_zoom(0.2 if event.button_index==MOUSE_BUTTON_WHEEL_UP else -0.2)
	_map_canvas.accept_event()
