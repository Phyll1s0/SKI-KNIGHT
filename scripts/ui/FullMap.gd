extends CanvasLayer
class_name FullMap

signal map_opened
signal map_closed

enum MapFilter { ALL, UNKNOWN_EXIT, ABILITY_GATE }

const Nearby := preload("res://scripts/ui/TrailPage.gd")
var _nearby: Nearby
var _back_to_slope: Button
var _world: Node
var _from_slope := false

const FILTER_NAMES := ["全部路线", "通往新区域", "需要招式"]
const FOLIO := preload("res://scripts/ui/FieldFolio.gd")
const CHART := preload("res://scripts/ui/MountainChart.gd")
const INK := preload("res://scripts/ui/TrailChartInk.gd")
const APPROACH := preload("res://scripts/ui/PassApproach.gd")
const SHEET := preload("res://assets/generated/backgrounds/survey_night.webp")
const SURVEY_ZOOM := 1.8
const CLOSE_ZOOM := 2.8
const EXIT_DIRECTION := {"up":Vector2.UP, "down":Vector2.DOWN, "left":Vector2.LEFT, "right":Vector2.RIGHT}
var _approach := {}
var _kit := {}
var _arrival := Vector2.INF
var _hover_mouth := Vector2.INF
var _near_gate := {}
var _mouth_links: Array[Dictionary] = []
var _site_links: Array[Dictionary] = []
var _site_markers: Array[Dictionary] = []
const Paper := preload("res://scripts/ui/SurveyPaper.gd")
var _paper: Paper
var _paper_button: Button
var _has_paper := false
var _paper_from_atlas := false
var _underlay: Array[Dictionary] = []
const Atlas := preload("res://scripts/ui/MountainAtlas.gd")
const Pin := preload("res://scripts/ui/BookPin.gd")
var _pin: Pin
var _step := {}
var _showing_step := false
var _page_address := {}
var _atlas: Atlas
var _overview: Button
var _switch_view: Button
var _locate: Button
var _heading_for := ""
var _pan := Vector2.ZERO
const DRAG_THRESHOLD := 5.0
var _pressed := Vector2.ZERO
var _dragging := false
var _panning := false
var _view := Transform2D.IDENTITY
var _home := ""
var _centers := {}
var _station_hits := {}
var _caption_hits := {}
var _hover := ""
var _exit_pin := Vector2.INF
var _clicked_pin := false
var _clicked_room := ""

var _rooms: Array[Dictionary] = []
var _scene_path := ""
var _room_ids: Dictionary = {}
var _selected_room_id := ""
var _active_filter: MapFilter = MapFilter.ALL
var _zoom := 1.0
var _frontiers: Array[Dictionary] = []
var _passes: Array[Dictionary] = []
var _cursor := 0
var _guide: Control
var _previous: Button
var _next: Button
var _legend: Label
const PLACES := preload("res://scripts/ui/ChartPlaces.gd")
var _sites: Array[Dictionary] = []
var _prints := preload("res://scripts/ui/PrintChart.gd").new()
var _survey := preload("res://scripts/ui/TerrainSurvey.gd").new()
var _did_pause_tree := false
var _font: Font = null
var _player_facing := 1.0
var _has_player := false
var _player_grounded := false
var _player_position := Vector2.ZERO

var _screen: Control = null
var _map_canvas: Control = null
var _tabs: TabBar = null
var _title_label: Label = null
var _keys: Label

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 210
	_font = SceneManager.get_ui_font()
	if _font == null:
		_font = ThemeDB.fallback_font
	_build_ui()
	KeybindManager.prompt_changed.connect(_map_canvas.queue_redraw)
	visible = false
	add_to_group("full_map_ui")

func open_nearby() -> void:
	open_map(true)


func open_map(nearby := false) -> void:
	if visible or get_tree().has_group("victory_sequence"):
		return
	_page_address.clear()
	_collect_map_data()
	_has_paper = not Paper.Rolls.library().is_empty()
	_from_slope = nearby and _has_player and is_instance_valid(_world)
	if not _from_slope and _rooms.is_empty() and not _has_paper:
		return
	_screen.visible = not _from_slope
	_back_to_slope.visible = _from_slope
	_title_label.offset_left = 107 if _from_slope else 76
	_paper.hide()
	_paper_from_atlas = false
	_underlay = Paper.outline(_scene_path.get_file().get_basename(), _rooms)
	_select_initial_room()
	_home = _selected_room_id
	_atlas.hide()
	_heading_for = ""
	set_filter(MapFilter.ALL)
	_index_exits()
	_atlas.chart.build(_scene_path, _home, _get_discovered_rooms())
	if _rooms.is_empty():
		if not _from_slope:
			_toggle_paper()
	else:
		if not _underlay.is_empty():
			_zoom = 1.0
		_trace_pass(GameManager.atlas_goal)
		_refresh_step()
	_hover = ""
	_clicked_pin = false
	_clicked_room = ""
	_exit_pin = Vector2.INF
	_dragging = false
	_panning = false
	if _from_slope:
		_nearby.prepare(_world, _player_position, _player_facing, _survey, _sites,
				not _home.is_empty() or _has_paper)
	visible = true
	if not get_tree().paused:
		get_tree().paused = true
		_did_pause_tree = true
	else:
		_did_pause_tree = false
	_map_canvas.queue_redraw()
	_key_guide()
	SoundManager.play_page()
	map_opened.emit()

# Reading the address is a preview. It does not move the persistent pin.
func preview_page(zone: String, room: String) -> void:
	if not GameManager.can_mark(zone, room):
		return
	if zone == _atlas.chart.here:
		if select_room(room):
			_zoom = 1.0
	elif _atlas.chart.zones.has(zone) and _atlas.chart.zones.has(_atlas.chart.here):
		_page_address[zone] = room
		_toggle_atlas()
		_atlas.selected = zone
		_atlas.queue_redraw()


func _browse_records() -> void:
	_nearby.hide()
	_screen.show()
	if _rooms.is_empty() and not _paper.visible:
		_toggle_paper()
	_map_canvas.queue_redraw()
	SoundManager.play_page()


func _return_to_slope() -> void:
	_dragging = false
	_panning = false
	_screen.hide()
	_nearby._overview(false, false)
	_nearby.show()
	SoundManager.play_page()


func close_map() -> void:
	if not visible:
		return
	visible = false
	_nearby.hide()
	_screen.show()
	_atlas.hide()
	_paper.hide()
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
			if _active_filter != MapFilter.ALL:
				for i in _matches().size():
					if _matches()[i].room == room_id:
						_cursor = i
						_focus_exit(0)
						return true
				set_filter(MapFilter.ALL)
			_heading_for = ""
			_selected_room_id = room_id
			_clear_survey_links()
			_showing_step = false
			_arrival = Vector2.INF
			_pan = Vector2.ZERO
			_map_canvas.queue_redraw()
			return true
	return false

func _index_exits() -> void:
	# Only index inked exits. Two sides of the same gate are one landmark.
	_frontiers.clear()
	_passes.clear()
	var seen := {}
	for room in _get_discovered_rooms():
		for edge in room.exits:
			var mark := {"room":room.id, "edge":edge}
			if _is_unknown_exit(edge):
				_frontiers.append(mark)
			if not CHART.skill_pass(edge):
				continue
			var pair := [room.id, edge.target_room]
			pair.sort()
			var key := "%s:%s:%s" % [pair[0], pair[1], edge.requirement]
			if not seen.has(key):
				seen[key] = _passes.size()
				_passes.append(mark)
			elif room.id == _home:
				_passes[seen[key]] = mark
	_tabs.set_tab_hidden(MapFilter.UNKNOWN_EXIT, _frontiers.is_empty())
	_tabs.set_tab_hidden(MapFilter.ABILITY_GATE, _passes.is_empty())
	_tabs.visible = not _passes.is_empty() or not _frontiers.is_empty()

func _matches() -> Array[Dictionary]:
	return _passes if _active_filter == MapFilter.ABILITY_GATE else _frontiers

func set_filter(index: int) -> void:
	_heading_for = ""
	_clear_survey_links()
	_showing_step = false
	if index < 0 or index >= FILTER_NAMES.size() or _tabs.is_tab_hidden(index):
		index = MapFilter.ALL
	_arrival = Vector2.INF
	_hover_mouth = Vector2.INF
	_active_filter = index as MapFilter
	_tabs.current_tab = index
	_zoom = 1.0
	_pan = Vector2.ZERO
	_cursor = 0
	if index == MapFilter.ALL:
		_selected_room_id = _home
		_zoom = SURVEY_ZOOM
		_guide.hide()
		_map_canvas.queue_redraw()
		return
	var marks := _matches()
	for i in marks.size():
		if marks[i].room == _selected_room_id:
			_cursor = i
			break
	_focus_exit(0)

func _cycle_filter() -> void:
	if not _tabs.visible:
		return
	for i in range(1, FILTER_NAMES.size() + 1):
		var next := (int(_active_filter) + i) % FILTER_NAMES.size()
		if not _tabs.is_tab_hidden(next):
			set_filter(next)
			return

func _focus_exit(step: int) -> void:
	var marks := _matches()
	if marks.is_empty() or _active_filter == MapFilter.ALL:
		return
	_cursor = posmod(_cursor + step, marks.size())
	var mark := marks[_cursor]
	_selected_room_id = mark.room
	_pan = Vector2.ZERO
	_guide.show()
	_previous.visible = marks.size() > 1
	_next.visible = _previous.visible
	if _active_filter == MapFilter.ABILITY_GATE:
		var skill: String = "卡宾转向" if mark.edge.requirement == "卡宾" else mark.edge.requirement
		_legend.text = ("尚缺 · " if CHART.missing_skill(mark.edge) else "可用 · ") + skill
	else:
		_legend.text = "%d  /  %d" % [_cursor + 1, marks.size()]
	_map_canvas.queue_redraw()

func _is_pointed(edge: Dictionary) -> bool:
	return _active_filter != MapFilter.ALL and edge == _matches()[_cursor].edge

func _show_edge(edge: Dictionary) -> bool:
	match _active_filter:
		MapFilter.UNKNOWN_EXIT: return _is_unknown_exit(edge)
		MapFilter.ABILITY_GATE: return CHART.skill_pass(edge)
	return true

func navigate_rooms(direction: Vector2) -> bool:
	_hover = ""
	_hover_mouth = Vector2.INF
	if _active_filter != MapFilter.ALL:
		_focus_exit(1 if direction.x + direction.y > 0 else -1)
		return true
	var rooms := _get_discovered_rooms()
	var current := _get_selected_room(rooms)
	if current.is_empty():
		return false
	var current_center: Vector2 = CHART.station(current)
	var best_room: Dictionary = {}
	var best_score := INF
	for candidate in rooms:
		if String(candidate.get("id", "")) == _selected_room_id:
			continue
		var delta: Vector2 = CHART.station(candidate) - current_center
		var primary := delta.dot(direction)
		if primary <= 1.0:
			continue
		var score := CHART.cursor_cost(delta, direction)
		# A tunnel can bend away from its door. Ignore lateral drift
		# only on the axis of a reasonably aligned passage.
		if absf(delta.cross(direction)) <= primary * 1.5:
			for edge in current.exits:
				if edge.has("destination_scene") or edge.target_room != candidate.id:
					continue
				if EXIT_DIRECTION.get(edge.direction) == direction:
					score = delta.length()
					break
		if score < best_score:
			best_score = score
			best_room = candidate
	if best_room.is_empty():
		return false
	var from := _player_position if current.id == _home else _arrival
	if not select_room(String(best_room.get("id", ""))): return false
	# An overview selection should frame the same prints by D-pad and by mouse.
	# Following a door on the close-up sheet still lands on the opposite sill.
	if _zoom < SURVEY_ZOOM - 0.001 and _prints.center(_selected_room_id).is_finite():
		return true
	_arrival = CHART.departure(current, _selected_room_id, from).get("passage_peer", Vector2.INF)
	return true


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if _nearby.visible:
		_nearby.read_key(event)
		get_viewport().set_input_as_handled()
		return
	if _from_slope and event.is_action_pressed("ui_page_up"):
		_return_to_slope()
		get_viewport().set_input_as_handled()
		return
	if _paper.visible:
		_paper_input(event)
		return
	# On either sheet a direction belongs to the chart, not a rebound field shortcut.
	for key in EXIT_DIRECTION:
		if event.is_action_pressed("ui_" + key):
			if _atlas.visible:
				_atlas.navigate(EXIT_DIRECTION[key])
			elif not (_zoom > 1.001 and event is InputEventKey and event.shift_pressed):
				navigate_rooms(EXIT_DIRECTION[key])
			get_viewport().set_input_as_handled()
			return
	if _atlas.visible:
		_atlas_input(event)
		return
	# In the chart B always goes back, including after a binding swap.
	if event.is_action_pressed("open_map") or KeybindManager.panel_back(event):
		close_map()
		get_viewport().set_input_as_handled()
		return
	var pad := event is InputEventJoypadButton or event is InputEventJoypadMotion
	if event.is_action_pressed(_mouth_action() if pad else "interact") and KeybindManager.fresh_press(event):
		if _follow_mouth(_near_gate) or _focus_site(_site_links):
			get_viewport().set_input_as_handled()
			return
	if event.is_action_pressed("toggle_minimap") and not event.is_action_pressed("ui_accept"):
		_locate_rider()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("minimap_zoom_in") or event.is_action_pressed("minimap_zoom_out"):
		_step_zoom(event.is_action_pressed("minimap_zoom_in"))
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("skill") and not event is InputEventMouseButton and _pin.is_visible_in_tree():
		_pin.toggle()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("ui_accept"):
		_cycle_filter()
		get_viewport().set_input_as_handled()
		return

func _build_ui() -> void:
	_screen = Control.new()
	_screen.name = "Screen"
	_screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_screen)

	var paper := TextureRect.new()
	paper.texture = SHEET
	paper.self_modulate = Color("#a2b5c8")
	paper.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	paper.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	paper.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_screen.add_child(paper)
	_nearby = Nearby.new()
	_nearby.name = "Nearby"
	add_child(_nearby)
	_nearby.dismissed.connect(close_map)
	_nearby.records_requested.connect(_browse_records)
	_back_to_slope = FOLIO.button(_screen, "附近", Rect2(23, 18, 76, 53), _return_to_slope)
	_back_to_slope.focus_mode = Control.FOCUS_NONE
	_back_to_slope.hide()
	_title_label = _label("Title", 34, Color("#f2e5cb"), Vector4(76,12,400,72))
	FOLIO.INK.heading(_title_label, 38)
	_title_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_tabs = TabBar.new()
	_tabs.name = "Filters"
	_tabs.position = Vector2(337,22)
	_tabs.size = Vector2(389,46)
	_tabs.focus_mode = Control.FOCUS_NONE
	_tabs.add_theme_font_override("font",_font)
	_tabs.add_theme_font_size_override("font_size",20)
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
	_build_guide()
	_pin = Pin.new()
	_pin.position = Vector2(838, 16)
	_pin.size = Vector2(56, 56)
	_screen.add_child(_pin)
	_pin.switched.connect(_pin_pressed)
	_paper_button = FOLIO.button(_screen, "山景图", Rect2(732,18,100,53), _toggle_paper)
	_paper_button.focus_mode = Control.FOCUS_NONE
	_paper_button.hide()
	_overview = FOLIO.button(_screen,"全山",Rect2(1006,18,98,53),_return_or_atlas)
	_overview.focus_mode = Control.FOCUS_NONE
	_overview.hide()
	_switch_view = FOLIO.button(_screen,"区域",Rect2(898,18,98,53),_toggle_survey)
	_switch_view.focus_mode = Control.FOCUS_NONE
	_switch_view.hide()

	_locate = FOLIO.button(_screen, "", Rect2(1110,16,56,56), _locate_rider)
	_locate.name = "LocateRider"
	_locate.focus_mode = Control.FOCUS_NONE
	_locate.draw.connect(_draw_locator)
	_locate.hide()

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
	_atlas = Atlas.new()
	_map_canvas.add_child(_atlas)
	_paper = Paper.new()
	_map_canvas.add_child(_paper)
	_paper.dismissed.connect(_toggle_paper)
	_keys = FOLIO.label(_screen,"",Rect2(60,677,1160,32),19,Color("#b7cdcf"),HORIZONTAL_ALIGNMENT_CENTER)
	_keys.mouse_filter = Control.MOUSE_FILTER_IGNORE
	KeybindManager.prompt_changed.connect(_key_guide)
	_atlas.visibility_changed.connect(_key_guide)
	_atlas.chosen.connect(_focus_pass)
	_atlas.dismissed.connect(_toggle_atlas)
	_atlas.paper_requested.connect(_toggle_paper)
	_map_canvas.draw.connect(_draw_full_map)
	_map_canvas.draw.connect(_key_guide)
	_map_canvas.gui_input.connect(_on_map_canvas_input)
	_map_canvas.mouse_exited.connect(func(): _hover = ""; _hover_mouth = Vector2.INF; _map_canvas.queue_redraw())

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
	_approach.clear()
	_kit.clear()
	var scene := get_parent()
	while scene != null and not scene.has_method("setup_map_rooms"):
		scene = scene.get_parent()
	if scene == null:
		scene = get_tree().current_scene
	_world = scene
	_scene_path = scene.scene_file_path if scene != null else ""
	if scene == null:
		return
	for node in get_tree().get_nodes_in_group("map_room"):
		if not scene.is_ancestor_of(node) or not node.has_method("get_room_data"):
			continue
		var data: Variant = node.call("get_room_data")
		if data is Dictionary:
			if scene.has_method("survey_routes"):
				var lane: Dictionary = scene.book.routes.get(data.id, {})
				data.trunk = lane.get("category", -1) == scene.book.MAIN
				data.descent = lane.get("category", -1) == scene.book.DESCENT
			_rooms.append(data)
			_room_ids[String(data.get("id", ""))] = true
	_rooms.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return (a.get("rect", Rect2()) as Rect2).position.x < (b.get("rect", Rect2()) as Rect2).position.x
	)
	_survey.collect(scene, _rooms)
	_prints.collect(scene)
	_sites = PLACES.collect(scene,_survey)
	for node in get_tree().get_nodes_in_group("player"):
		if scene.is_ancestor_of(node) and node is Node2D:
			_player_facing = -1.0 if node.get("_facing") == -1 else 1.0
			_player_position = node.global_position
			_player_grounded = node is CharacterBody2D and node.is_on_floor()
			_has_player = true
			_approach = APPROACH.at(scene, node, _survey, _sites)
			_kit = APPROACH.aid(scene, node, _survey, _approach)
			break
	FOLIO.INK.set_title(_title_label, _get_area_display_name(scene))

func _get_area_display_name(scene: Node) -> String:
	var area := scene.scene_file_path.get_file().get_basename()
	return GameManager.AREA_NAMES.get(area if not area.is_empty() else String(scene.name),"山中")

func _select_initial_room() -> void:
	if GameManager.current_room_scene == _scene_path \
			and GameManager.chart_has_room(_scene_path, GameManager.current_room_id):
		_selected_room_id = GameManager.current_room_id
		return
	var discovered := _get_discovered_rooms()
	_selected_room_id = String(discovered[0].get("id", "")) if not discovered.is_empty() else ""

func _get_discovered_rooms() -> Array[Dictionary]:
	return CHART.surveyed(_scene_path, _rooms)

func _get_selected_room(rooms: Array[Dictionary] = _get_discovered_rooms()) -> Dictionary:
	for room in rooms:
		if String(room.get("id", "")) == _selected_room_id:
			return room
	return {}

func _survey_center(room: Dictionary, runs: Array) -> Vector2:
	if _active_filter != MapFilter.ALL:
		return _matches()[_cursor].edge.position
	if _arrival.is_finite(): return _arrival
	if _has_player and room.id == _home:
		return _player_position
	var imprint := _prints.center(room.id)
	if imprint.is_finite(): return imprint
	var box := Rect2(runs[0][0],Vector2.ZERO)
	for run in runs:
		box = box.expand(run[0]).expand(run[1])
	# The midpoint of a very long switchback may be untouched. Frame a real run.
	var closest := box.position
	for run in runs:
		var foot := Geometry2D.get_closest_point_to_segment(box.get_center(),run[0],run[1])
		if foot.distance_squared_to(box.get_center()) < closest.distance_squared_to(box.get_center()):
			closest = foot
	return closest

func _survey_markers(known: Array[Dictionary], offset: Vector2, scale: float, plot: Rect2) -> Array[Dictionary]:
	var markers: Array[Dictionary] = []
	var names := {}
	for room in known: names[room.id] = room.name
	var seen := _sites.filter(func(site): return PLACES.visible(_scene_path,site,_rooms))
	for site in seen:
		var pin := PLACES.marker(site,offset,scale,false)
		if not plot.has_point(pin.toe): continue
		if site.kind in ["cave","boss"]:
			var gap := 78.0
			for room in known:
				for edge in room.exits:
					if not edge.has("passage_peer") or not names.has(edge.target_room): continue
					var d: float = edge.position.distance_to(site.pos)
					if d>=gap: continue
					# Knowing the target room by another route isn't a visit to this sill.
					if not seen.any(func(peer):
						return peer.kind in ["boss","cave"] and peer.pos.distance_to(edge.passage_peer)<78
					): continue
					gap = d
					pin.target = edge.target_room
					pin.destination = names[edge.target_room]
					pin.peer = edge.passage_peer
					pin.sill = edge.position
		markers.append(pin)
	return markers

func _local_job() -> bool:
	return _arrival.is_finite() and _has_player and _active_filter == MapFilter.ALL \
			and _selected_room_id == _home and GameManager.current_room_id == _home \
			and GameManager.current_room_scene == _scene_path and _prints.is_target(_home, _arrival)


# Include only surveyed, unfinished flags on one run. A distant ridge
# must not pull the camera off the skier until a flag is selected.
func _flag_span(boot: Vector2) -> Rect2:
	for site in _prints.directions(_home):
		if not site.has("targets") or site.targets.size() < 2:
			continue
		var targets: PackedVector2Array = site.targets
		var span := Rect2(targets[0], Vector2.ZERO)
		for point in targets:
			span = span.expand(point)
		if _arrival in targets or (not _arrival.is_finite() and span.grow(480).has_point(boot)):
			return span.expand(boot)
	return Rect2()


func _follows_rider() -> bool:
	return _active_filter == MapFilter.ALL and _has_player and _selected_room_id == _home \
			and not _arrival.is_finite() and _heading_for.is_empty() and _step.is_empty() \
			and not _home.is_empty() and GameManager.chart_has_room(_scene_path, _home)


# Reading a local address should show which side of the rider it is on.
# Use one uniform scale and leave unvisited snow blank, even on the long
# haul back to the scales. Zooming in settles on the working floor.
func _survey_view(center: Vector2, zoom: float) -> Transform2D:
	var size := _map_canvas.size.max(Vector2.ONE)
	var base := size.x / 3280.0
	# A new room may have only a few ski lengths of ink, even late in a run.
	# Fit the current bank until enough terrain is known to fill a normal view.
	var follow := _follows_rider()
	if follow:
		var surveyed := _survey.inked_runs(_scene_path, _home)
		if not GameManager.charted_tracks[_scene_path][_home].has("*"):
			var reach := Vector2(420, 1)
			for run in surveyed:
				if not run[2]:
					reach = reach.max((run[0] - center).abs()).max((run[1] - center).abs())
			base = maxf(base, minf(size.x * 0.43 / reach.x, size.y * 0.38 / reach.y))
		# A ride can end in a different room. Leave both known stops in
		# frame at the normal zoom without fitting distant machinery.
		var boot := _player_position + Vector2.DOWN * 24
		var riding := false
		for line in _survey.known_winches(_scene_path, _home):
			var near := Geometry2D.get_closest_point_to_segment(boot, line[0], line[1])
			if near.distance_to(boot) < 180:
				riding = true
				var arm := (line[0] - center).abs().max((line[1] - center).abs()).max(Vector2.ONE)
				base = minf(base, minf(size.x * 0.43 / arm.x, size.y * 0.38 / arm.y))
		if not riding:
			center.y = _prints.elevation(_home, surveyed, center, size / base)
	var scale := base * maxf(zoom / SURVEY_ZOOM, 1.0)
	var selected := _local_job()
	if selected or follow:
		var boot := _player_position + Vector2.DOWN * 24
		var run := _flag_span(boot)
		if selected and run.size == Vector2.ZERO:
			run = Rect2(boot, Vector2.ZERO).expand(center)
		if run.size != Vector2.ZERO:
			var span := run.size.max(Vector2.ONE)
			var fit := minf(base, minf(0.72 * size.x / span.x, 0.56 * size.y / span.y))
			var close := clampf(inverse_lerp(SURVEY_ZOOM, CLOSE_ZOOM, zoom), 0.0, 1.0)
			scale = fit * pow(base * CLOSE_ZOOM / (SURVEY_ZOOM * fit), close)
			center = center.lerp(run.get_center(), (1.0 - close) * fit / scale)
	return Transform2D(0, Vector2.ONE * scale, 0, size * Vector2(0.5, 0.54) - center * scale)


func _draw_survey(room: Dictionary) -> void:
	var runs: Array = _survey.inked_runs(_scene_path,room.id)
	var size := _map_canvas.size
	var view := _survey_view(_survey_center(room,runs), _zoom)
	var scale := view.x.x
	var offset := view.origin + _pan
	var plot := Rect2(Vector2.ZERO,size)
	var known := _get_discovered_rooms()
	var skier := Vector2.INF
	if _has_player and GameManager.chart_has_room(_scene_path,_home):
		skier = offset + (_player_position + Vector2.DOWN * 24) * scale - Vector2.DOWN * 26
	if _active_filter == MapFilter.ALL:
		_prints.draw_landmark(_map_canvas, room.id, offset, scale, plot, skier)
	var trails := INK.terrain(_map_canvas, _survey, offset, scale, plot, _scene_path, room.id, _active_filter == MapFilter.ALL, skier)
	var markers: Array[Dictionary] = []
	if _active_filter == MapFilter.ALL:
		markers = _survey_markers(known, offset, scale, plot)
		var boot := _player_position + Vector2.DOWN * 24 if _has_player and _player_grounded and room.id == _home else Vector2.INF
		_prints.trace(_map_canvas, room.id, boot, offset, scale, plot, trails)
		if room.id == _home:
			PLACES.guide(markers, _step, offset, scale, plot)
			if _step.is_empty() and not _arrival.is_finite() and _heading_for.is_empty():
				APPROACH.offer_aid(markers, _kit, offset, scale, plot)
				PLACES.shutters(markers, _survey, offset, scale, plot)
		_prints.add_markers(markers, room.id, offset, scale, plot, false, _arrival)
	if skier.is_finite():
		markers.append({"anchor":skier, "kind":"player","priority":100,"locked":true})
	for other in known:
		if other.id != room.id or _active_filter == MapFilter.ALL:
			continue
		for edge in other.exits:
			if not _show_edge(edge):
				continue
			var dir: Vector2 = EXIT_DIRECTION.get(edge.direction,Vector2.RIGHT)
			var takeoff: Vector2 = edge.position
			var pointed := _is_pointed(edge)
			if _active_filter!=MapFilter.ALL and not pointed: continue
			if pointed:
				var distance := 152.0
				for run in runs:
					if run[2]: continue
					var foot := Geometry2D.get_closest_point_to_segment(edge.position,run[0],run[1])
					if foot.distance_to(edge.position) < distance:
						distance = foot.distance_to(edge.position)
						takeoff = foot
			var toe := offset + takeoff * scale
			if pointed:
				var at := toe + dir * 51.0 + Vector2.UP * absf(dir.x) * 32.0
				markers.append({"anchor":at,"kind":"focus","symbol":_marker_kind(edge),
					"toe":toe,"priority":90})
				continue
	markers.assign(markers.filter(func(m): return plot.has_point(m.anchor)))
	# A selected crossing may already be a stamped cave at the same point.
	if not _heading_for.is_empty() and _arrival.is_finite() and room.id != _home:
		for mark in markers:
			if mark.has("point") and mark.point.kind in ["boss", "cave"] and mark.point.pos.distance_to(_arrival) < 81:
				mark.guided = true
				mark.priority = 94
				break
	var placed := preload("res://scripts/ui/MapMarkerLayout.gd").layout(markers,plot.grow(-26),48,9,trails)
	var blocked: Array[Rect2] = [Rect2(30,7,310,48)]
	for mark in placed:
		blocked.append(Rect2(mark.position-Vector2(20,20),Vector2(40,40)))
		if mark.has("impression"):
			_prints.leader(_map_canvas, mark, false)
	for trail in trails:
		for i in range(1,trail.size()):
			blocked.append(Rect2(trail[i-1],Vector2.ZERO).expand(trail[i]).grow(8))
	for mark in placed:
		var p: Vector2 = mark.position
		if mark.get("selected", false):
			_map_canvas.draw_circle(p, 21.5, CHART.GOLD, false, 2.0, true)
		if mark.has("impression"):
			_prints.symbol(_map_canvas, mark.impression, p, 36)
			# Layout can move a symbol away from the track. Hit the ink,
			# but focus its original floor, including each individual flag.
			if not mark.impression.done:
				_site_markers.append({"room":room.id, "rect":Rect2(p - Vector2.ONE * 21, Vector2.ONE * 42),
					"points":PackedVector2Array([mark.address])})
			continue
		if mark.kind!="player" and mark.kind!="focus" and mark.anchor.distance_to(p)>7:
			_map_canvas.draw_line(mark.toe,p,INK.FADED,1.3,true)
		if mark.kind == "focus":
			_map_canvas.draw_dashed_line(mark.toe,p,CHART.GOLD,2.3,5.0,true)
			_map_canvas.draw_circle(mark.toe,4,CHART.GOLD,true,-1,true)
			_draw_exit_focus(p,mark.symbol)
			continue
		if mark.has("aid"):
			APPROACH.paint_aid(_map_canvas, mark.aid, p, false)
		elif mark.kind=="player":
			INK.rider(_map_canvas,p,_player_facing,1.6)
		else:
			if mark.get("guided", false):
				Pin.paint(_map_canvas, p, 43.0)
			else:
				INK.landmark(_map_canvas,mark,p,36.0)
			if mark.get("destination", "") != "":
				_register_mouth(p,mark)
	_draw_pair(blocked)
	_survey_title(room.name)
	if _active_filter == MapFilter.ALL:
		var start := 75.0 + _font.get_string_size(room.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 23).x
		_site_links = _prints.caption(_map_canvas, _font, room.id, Vector2(start, 42))


func _survey_title(title: String) -> void:
	_map_canvas.draw_string_outline(_font,Vector2(45,43),title,HORIZONTAL_ALIGNMENT_LEFT,-1,23,6,Color("#101820"))
	_map_canvas.draw_string(_font,Vector2(45,43),title,HORIZONTAL_ALIGNMENT_LEFT,-1,23,CHART.GOLD)


func _clear_survey_links() -> void:
	_site_links.clear()
	_site_markers.clear()
	_mouth_links.clear()
	_near_gate = {}


func _site_at(point: Vector2) -> Dictionary:
	# Only captions participate in the keyboard and controller cycle.
	for link in _site_links:
		if link.rect.has_point(point):
			return link
	for mark in _site_markers:
		if mark.rect.has_point(point):
			return mark
	return {}

func _focus_site(links: Array[Dictionary]) -> bool:
	if _active_filter != MapFilter.ALL:
		return false
	var points := PackedVector2Array()
	for link in links:
		if link.room != _selected_room_id:
			continue
		var stop: Dictionary = link.get("destination", {})
		if not stop.is_empty():
			# Preview a known job in another room without moving the skier or pin.
			if not GameManager.chart_shows(_scene_path, stop.room, stop.pos) or not select_room(stop.room):
				return false
			_arrival = stop.pos
			_hover = ""
			_hover_mouth = Vector2.INF
			return true
		points.append_array(link.points)
	if points.is_empty():
		return false
	# E.g. cycle through the flags still standing on the last ridge.
	# This is a local view only. The journal's pinned room stays intact.
	_arrival = points[(points.find(_arrival) + 1) % points.size()]
	if _selected_room_id == _home:
		_zoom = SURVEY_ZOOM
	_pan = Vector2.ZERO
	_map_canvas.queue_redraw()
	return true

func _register_mouth(at: Vector2, mark: Dictionary) -> void:
	_mouth_links.append({"rect":Rect2(at-Vector2.ONE*22,Vector2.ONE*44),"room":mark.target,
		"title":mark.destination,"kind":mark.get("kind","cave"),"at":at,"toe":mark.get("toe",at),"to":mark.peer,"from":mark.sill})

func _mouth_at(point: Vector2) -> Dictionary:
	for entry in _mouth_links:
		if entry.rect.has_point(point): return entry
	return {}

func _follow_mouth(entry: Dictionary) -> bool:
	if entry.is_empty() or not select_room(entry.room): return false
	_arrival = entry.to
	_hover_mouth = Vector2.INF
	_hover = ""
	return true

# A swap can put Attack on B or a direction, which belong to navigation.
# Use the displaced button when possible. These field shortcuts have no
# other job on this sheet. The caption and the input must pick the same one.
func _mouth_action() -> String:
	return KeybindManager.panel_shortcut(["attack", "interact", "field_kit", "open_story_log",
		"move_left", "move_right", "toggle_minimap", "open_pack"])


func _draw_pair(blocked: Array[Rect2]) -> void:
	var size := _map_canvas.size
	var entry := {}
	var gap := 39.0
	for mark in _mouth_links:
		if mark.from == _hover_mouth:
			entry = mark
			break
		var distance: float = mark.toe.distance_to(size*Vector2(0.5,0.54))
		if distance < gap:
			entry = mark
			gap = distance
	if entry.is_empty(): return
	_near_gate = entry
	var c := _map_canvas
	var key := KeybindManager.get_prompt_text(_mouth_action() if KeybindManager.input_device() == "gamepad" else "interact")
	var hint := "%s  另一端" % key
	var foot := Vector2(48, size.y-26)
	c.draw_string_outline(_font,foot,hint,HORIZONTAL_ALIGNMENT_LEFT,-1,18,6,Color("#101820"))
	c.draw_string(_font,foot,hint,HORIZONTAL_ALIGNMENT_LEFT,-1,18,CHART.GOLD)
	c.draw_circle(entry.at,22,CHART.GOLD,false,1.65,true)
	var caption := Vector2(43,78)
	var inset := Rect2(47,92,296,102)
	var target: Vector2 = entry.to
	var name_start := Vector2(69,caption.y)
	c.draw_set_transform(Vector2(54,caption.y-6),0,Vector2.ONE*1.24)
	INK.place(c,entry.kind,Vector2.ZERO,18)
	c.draw_set_transform(Vector2.ZERO)
	c.draw_string_outline(_font,name_start,entry.title,HORIZONTAL_ALIGNMENT_LEFT,-1,19,6,Color("#101820"))
	c.draw_string(_font,name_start,entry.title,HORIZONTAL_ALIGNMENT_LEFT,-1,19,INK.PROFILE.SNOW)
	if blocked.any(func(r):return inset.grow(6).intersects(r)): return
	var place := inset.get_center()
	var scale := 0.147
	var folded := INK.PROFILE.collect(_survey,place-scale*target,scale,inset,_scene_path,entry.room)
	if folded.is_empty(): return
	INK.PROFILE.snowline(c,folded,true)
	INK.place(c,entry.kind,place,20)
	c.draw_circle(place,11,CHART.GOLD,false,1.4,true)
	for d: int in [-1,1]:
		var x := 148*d
		c.draw_line(place+Vector2(x,-14),place+Vector2(x,14),Color("#a8c5ce99"),1.6,true)

func _marker_kind(edge: Dictionary) -> String:
	if _active_filter == MapFilter.ABILITY_GATE:
		return "lock" if CHART.missing_skill(edge) else "skill"
	return "portal"

func _draw_exit_focus(at: Vector2, kind: String) -> void:
	_exit_pin = at
	var gold := CHART.GOLD
	var c := _map_canvas
	c.draw_circle(at,16.5,CHART.ROCK,true,-1,true)
	c.draw_arc(at,15.5,0,TAU,40,gold,2.2,true)
	c.draw_set_transform(at,0,Vector2.ONE*1.43)
	INK.glyph(c,kind,Vector2.ZERO)
	c.draw_set_transform(Vector2.ZERO)

# Draw the actual pass between inked rooms. At the fog boundary, draw a
# short outward bearing instead; only the bell can reveal the far outline.
func _point_exit(links: Array[Dictionary], taken: Array[Rect2]) -> void:
	var entry := _matches()[_cursor]
	var edge: Dictionary = entry.edge
	var from: Vector2 = _centers[entry.room]
	var dir: Vector2 = EXIT_DIRECTION.get(edge.direction,Vector2.RIGHT)
	var at := from
	if not edge.has("destination_scene") and CHART.STATIONS.has(edge.target_room):
		dir = from.direction_to(_view * CHART.STATIONS[edge.target_room])
	for link in links:
		if entry.room in [link.a, link.b] and edge.target_room in [link.a, link.b] and link.kinds.has(edge.kind):
			var trail := CHART.curve(link, _view)
			if entry.room == link.b:
				trail.reverse()
			var approach := CHART.to_gate(trail)
			at = approach[-1]
			if CHART.locked(edge):
				trail = approach
			INK.PROFILE.stroke(_map_canvas, trail, INK.PROFILE.SHADE, 10.0)
			INK.PROFILE.stroke(_map_canvas, trail, CHART.GOLD, 4.6)
			break
	if at == from:
		if not edge.has("destination_scene") and SnowOathManager.reveals_unknown_requirements() and CHART.STATIONS.has(edge.target_room):
			at = _view * CHART.STATIONS[edge.target_room]
		else:
			at += dir * (75.0 if absf(dir.x)>0.6 else 60.0)
		_map_canvas.draw_dashed_line(from, at, CHART.GOLD, 3.2, 6, true)
	var p := at.clamp(Vector2(19,19), _map_canvas.size - Vector2(19,19))
	_draw_exit_focus(p, _marker_kind(edge))
	taken.append(Rect2(p-Vector2(19,19),Vector2(38,38)))

# Only fan out exits already inked on this visit. An undiscovered second
# portal must not shift the first one or give away its existence.
func _exit_bearing(room: Dictionary, edge: Dictionary) -> Vector2:
	if edge.has("destination_scene") and edge.direction=="up":
		for other in room.exits:
			if other.has("destination_scene") and other.direction=="up" and other.position.x!=edge.position.x:
				return Vector2(signf(edge.position.x-other.position.x),-0.83).normalized()
	return EXIT_DIRECTION.get(edge.direction,Vector2.RIGHT)

# Stamps and the rider keep their pixel size when the room symbols shrink.
# Reserve the same space for clicks that we already keep clear of captions.
func _station_bounds(stops: Dictionary) -> Array[Rect2]:
	var taken: Array[Rect2] = []
	var ink_scale := CHART.symbol_scale(_view)
	_station_hits.clear()
	for id in _centers:
		var space := Vector2(21,21) * ink_scale
		if id == _home and _has_player:
			space = space.max(Vector2(21,20))
		elif stops.has(id):
			space = space.max(Vector2(12 * stops[id].size() + 4, 18))
		taken.append(Rect2(_centers[id] - space, space * 2))
		var hit := space.max(Vector2(22,22) * ink_scale)
		# A single finished stamp may be 31 px wide. Keep its tick
		# clickable without moving labels or widening adjoining stops.
		var pins: Array = stops.get(id, [])
		if (id != _home or not _has_player) and pins.size() == 1 and pins[0] is Dictionary and pins[0].get("done", false):
			hit.x = maxf(hit.x, 18.0)
		_station_hits[id] = hit
	return taken


func _draw_full_map() -> void:
	var rooms := _get_discovered_rooms()
	_centers.clear()
	_caption_hits.clear()
	_clear_survey_links()
	_pin.offer(_atlas.chart.here, _selected_room_id, _selected_room_id == _home or not _heading_for.is_empty())
	if _atlas.visible or _paper.visible or _active_filter != MapFilter.ALL:
		_pin.hide()
	_paper_button.visible = _has_paper and not _paper.visible and _active_filter == MapFilter.ALL
	_overview.visible = not _rooms.is_empty() and (_paper.visible or _can_browse_atlas())
	_overview.text = "返回" if _atlas.visible or _paper.visible else "全山"
	_switch_view.visible = not (_atlas.visible or _paper.visible) and _active_filter == MapFilter.ALL and (
		rooms.size() > 1 or (not _underlay.is_empty() and (not rooms.is_empty() or not _approach.is_empty())))
	_switch_view.text = "区域" if _zoom >= SURVEY_ZOOM-0.001 else "雪道"
	_locate.visible = _can_locate()
	if _atlas.visible or _paper.visible: return
	_exit_pin = Vector2.INF
	if _on_approach():
		APPROACH.paint(_map_canvas, _approach, _survey, Rect2(Vector2.ZERO, _map_canvas.size),
			_player_facing, false, _pan, maxf(1.0, _zoom / SURVEY_ZOOM), _kit)
		if _approach.has("landing"):
			_survey_title(_approach.landing)
		return
	if rooms.is_empty():
		# First landing: the field chart waits for 60 px of skiing before
		# recording ink. A purchased ridge is already legible at rest.
		if not _underlay.is_empty():
			_view = CHART.frame(_underlay, _map_canvas.size, 1.0, "", false, CHART.paths(_underlay))
			Paper.trace(_map_canvas, _underlay, _view, true)
			for point in _underlay:
				if point.id == GameManager.current_room_id and _scene_path == GameManager.current_room_scene:
					INK.rider(_map_canvas, _view * CHART.station(point), _player_facing, 1.2)
		else:
			INK.rider(_map_canvas,_map_canvas.size*0.5,_player_facing)
		return
	# At close range use the explored collision profile, not a magnified room icon.
	var previews := _get_pathfinding_preview_rooms()
	var paper := not _underlay.is_empty() and _active_filter == MapFilter.ALL
	var single := rooms.size()==1 and previews.is_empty() and not paper and _active_filter == MapFilter.ALL
	if single or _zoom >= SURVEY_ZOOM-0.001:
		var focus_room := _get_selected_room(rooms)
		if not focus_room.is_empty() and not _survey.inked_runs(_scene_path,focus_room.id).is_empty():
			_draw_survey(focus_room)
			return
	var extent := rooms.duplicate()
	extent.append_array(previews)
	if paper:
		extent.append_array(_underlay)
	var route := CHART.route(rooms,_home,_selected_room_id)
	var links := CHART.paths(rooms, route, _player_position)
	var visible_ink := links + CHART.paths(_underlay) if paper else links
	_view = CHART.frame(extent, _map_canvas.size, _zoom, _selected_room_id, false, visible_ink)
	_view.origin += _pan
	# Keep the actual rounded ink for label placement, including purchased contours.
	var trails: Array[PackedVector2Array] = []
	if paper:
		trails = Paper.trace(_map_canvas, _underlay, _view, true)
		Paper.emphasize(links, _underlay)
	trails.append_array(CHART.stroke(_map_canvas, links, _view, false))
	for room in rooms:
		_centers[room.id] = _view * CHART.station(room)
	var stops := PLACES.services(_scene_path,_sites,_rooms) if _active_filter==MapFilter.ALL else {}
	if _active_filter == MapFilter.ALL:
		_prints.add_stops(stops)
	var marked := GameManager.atlas_room if _active_filter == MapFilter.ALL and GameManager.atlas_goal == _atlas.chart.here else ""
	if not marked.is_empty() and _centers.has(marked):
		var sites: Array = stops.get(marked, [])
		sites.append("bookmark")
		stops[marked] = sites
	var ink_scale := CHART.symbol_scale(_view)
	var taken := _station_bounds(stops)
	# A bell sketch is not an actual node: no title, contents, click target
	# or paths onward until the rider surveys the far side.
	var outlines: Array[Rect2] = []
	for room in previews:
		var tip: Vector2 = _view * CHART.station(room)
		var box := Rect2(tip-Vector2(17,17),Vector2(34,34))
		if taken.any(func(bounds): return bounds.intersects(box)):
			continue
		CHART.relief(_map_canvas,tip,false,false,30.0,true)
		outlines.append(box)
	if _active_filter != MapFilter.ALL:
		_point_exit(links,taken)
	for room in rooms:
		var p: Vector2 = _centers[room.id]
		var selected: bool = room.id == _selected_room_id
		for edge in room.exits:
			if _active_filter==MapFilter.ALL or not _show_edge(edge) or _is_pointed(edge):
				continue
			if not _is_unknown_exit(edge) and not edge.has("destination_scene") and _room_ids.has(edge.target_room): continue
			var dir := _exit_bearing(room,edge)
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
				_map_canvas.draw_circle(end,5.0,INK.INK,false,1.8,true)
	taken.append_array(outlines)
	var anchors: Array[Vector2] = []
	anchors.assign(_centers.values())
	for box in outlines:
		anchors.append(box.get_center())
	if paper:
		for point in _underlay:
			if not _centers.has(point.id):
				anchors.append(_view * CHART.station(point))
	var labels: Array[Dictionary] = []
	var wide := _zoom <= 1.2 and _active_filter == MapFilter.ALL and rooms.size() > 12
	for room in rooms:
		var id: String = room.id
		var p: Vector2 = _centers[id]
		var focus := id == _selected_room_id or id == _hover
		var lit := _room_matches_filter(room)
		var width := CHART.node_radius(room)*ink_scale
		var junction: bool = room.exits.size() >= 3
		if focus or stops.has(id) or (id == _home and _has_player):
			CHART.relief(_map_canvas,p,focus,lit,width)
		else:
			CHART.stop(_map_canvas, p, ink_scale, junction, lit, route.has(id))
		if id==_home and _has_player:
			INK.rider(_map_canvas,p,_player_facing,1.17)
		elif stops.has(id):
			var stamps: Array = stops[id]
			var size := clampf(width*0.9,22.0,31.0) if stamps.size()==1 else 24.0
			var start := p - Vector2.RIGHT * (stamps.size() - 1) * 0.5 * size
			if stamps.size() > 1:
				for n in stamps.size():
					_map_canvas.draw_circle(start + Vector2.RIGHT * n * size, 13, CHART.ROCK, true, -1, true)
			for n in stamps.size():
				var spot := start + Vector2.RIGHT * n * size
				if stamps[n] is Dictionary:
					# Keep the lower-right tick inside the 24 px station spacing.
					_prints.symbol(_map_canvas, stamps[n], spot, 20 if stamps.size() > 1 else size)
				elif stamps[n] == "bookmark":
					Pin.paint(_map_canvas, spot, 36.0)
				else:
					INK.place(_map_canvas,stamps[n],spot,size)
		elif focus:
			_map_canvas.draw_circle(p,4.2,CHART.GOLD,true,-1,true)
		var rank := 5 if id == _selected_room_id else (4 if id in [_home, marked] else 1)
		if rank < 4:
			if stops.has(id) or room.get("descent", false) or (junction and route.has(id)) \
					or room.exits.any(func(e): return e.has("destination_scene")):
				rank = 3
			elif room.get("trunk", false) or junction or route.has(id):
				rank = 2
			# The wide view is for finding the next junction. Individual
			# room names remain available on hover, focus, or zooming in.
			if wide and rank < 2 and not focus:
				continue
		labels.append({"room":room, "rank":rank})
	labels.sort_custom(func(a,b): return a.rank>b.rank)
	var hover: Dictionary = {}
	for item in labels:
		var room: Dictionary = item.room
		if room.id == _hover: hover = room
		if item.rank<4 and not _room_matches_filter(room): continue
		if wide and _caption_hits.size() >= 8: continue
		var p: Vector2 = _centers[room.id]
		if wide and item.rank < 4 and _caption_hits.keys().any(func(id): return p.distance_to(_centers[id]) < 128):
			continue
		_draw_name(room, 24 if item.rank >= 4 else 20, item.rank == 5, taken, trails, anchors)
	# Keep existing names still under the mouse. Only add a temporary name
	# for a station that did not have room in the normal layout.
	if not hover.is_empty() and not _caption_hits.has(_hover):
		_draw_name(hover, 24, true, taken, trails, anchors)


func _draw_name(room: Dictionary, px: int, active: bool, taken: Array[Rect2],
		trails: Array[PackedVector2Array], anchors: Array[Vector2]) -> void:
	var width := _font.get_string_size(room.name,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
	var center := _label_center(_centers[room.id], width, active, taken, trails, anchors)
	if not center.is_finite(): return
	_caption_hits[room.id] = taken[-1]
	var start := center+Vector2(-width/2,px*0.36)
	var color := CHART.GOLD if active or room.id == _hover else Color("#e1f1ee")
	_map_canvas.draw_string_outline(_font,start,room.name,HORIZONTAL_ALIGNMENT_LEFT,-1,px,6,Color("#09141e"))
	_map_canvas.draw_string(_font,start,room.name,HORIZONTAL_ALIGNMENT_LEFT,-1,px,color)

func _label_center(p: Vector2, width: float, reading: bool, taken: Array[Rect2],
		trails: Array[PackedVector2Array], anchors: Array[Vector2]) -> Vector2:
	var offsets := [
		Vector2(0,-39), Vector2(0,39), Vector2(0,-45), Vector2(0,45),
		Vector2(-26,-40), Vector2(26,40), Vector2(26,-40), Vector2(-26,40),
		Vector2(-31-width/2,0), Vector2(31+width/2,0)
	]
	var local_count := offsets.size()
	# Only the active name can leave its station for the title margin.
	if reading:
		var inset := 48 + width/2
		for y in [20, _map_canvas.size.y - 20]:
			for x in [inset, _map_canvas.size.x - inset, _map_canvas.size.x/2]:
				offsets.append(Vector2(x, y) - p)
	for i in offsets.size():
		var center: Vector2 = p + offsets[i]
		var bounds := Rect2(center - Vector2(width/2 + 5, 15), Vector2(width + 10, 30))
		if not Rect2(Vector2.ZERO, _map_canvas.size).encloses(bounds): continue
		if taken.any(func(r): return r.intersects(bounds)): continue
		if i < local_count and not _nearest_caption(p, bounds, anchors): continue
		if _crosses_corridor(bounds, trails): continue
		taken.append(bounds)
		return center
	return Vector2.INF

# A long name can be centered on the correct room but touch its neighbour.
func _nearest_caption(p: Vector2, bounds: Rect2, anchors: Array[Vector2]) -> bool:
	var center := bounds.get_center()
	var reach := p.distance_to(center) + 4.0
	var gap := p.distance_to(p.clamp(bounds.position, bounds.end)) + 3.0
	for at in anchors:
		if at.is_equal_approx(p): continue
		if at.distance_to(center) < reach or at.distance_to(at.clamp(bounds.position, bounds.end)) < gap:
			return false
	return true

func _crosses_corridor(rect: Rect2, trails: Array[PackedVector2Array]) -> bool:
	var padding := rect.grow(5)
	for path in trails:
		for i in range(1,path.size()):
			var span := _survey.clip_interval(path[i-1],path[i],padding)
			if span.y>span.x: return true
	return false

func _room_matches_filter(room: Dictionary) -> bool:
	return _active_filter == MapFilter.ALL or room.exits.any(_show_edge)

func _is_unknown_exit(exit_data: Dictionary) -> bool:
	var target := String(exit_data.get("target_room", ""))
	if exit_data.has("destination_scene"):
		return not GameManager.chart_has_room(exit_data.destination_scene,target)
	if not _room_ids.has(target):
		return false
	return not GameManager.chart_has_room(_scene_path, target)

func _get_pathfinding_preview_rooms() -> Array[Dictionary]:
	var previews: Array[Dictionary] = []
	if not SnowOathManager.reveals_unknown_requirements() or _active_filter == MapFilter.ALL:
		return previews
	var target_ids: Dictionary = {}
	for room in _get_discovered_rooms():
		for exit_data in room.get("exits", []):
			if exit_data is Dictionary and not exit_data.has("destination_scene") and _show_edge(exit_data) and _is_unknown_exit(exit_data):
				target_ids[String(exit_data.get("target_room", ""))] = true
	for room in _rooms:
		if target_ids.has(String(room.get("id", ""))):
			previews.append(room)
	return previews

func _is_position_in_discovered_room(position: Vector2) -> bool:
	return GameManager.is_room_discovered(_scene_path, _survey.room_at(position))

func _build_guide() -> void:
	_guide = Control.new()
	_guide.position = Vector2(746,18)
	_guide.size = Vector2(356,53)
	_screen.add_child(_guide)
	_guide.hide()
	_previous = FOLIO.button(_guide, "上一处", Rect2(0,0,94,53), _focus_exit.bind(-1))
	_next = FOLIO.button(_guide, "下一处", Rect2(262,0,94,53), _focus_exit.bind(1))
	_previous.focus_mode = Control.FOCUS_NONE
	_next.focus_mode = Control.FOCUS_NONE
	_previous.tooltip_text = "上一个路口"
	_next.tooltip_text = "下一个路口"
	_legend = FOLIO.label(_guide, "", Rect2(94,0,168,53), 20, CHART.GOLD, HORIZONTAL_ALIGNMENT_CENTER)

func _on_filter_changed(tab: int) -> void:
	if tab != _active_filter:
		set_filter(tab)

func _on_approach() -> bool:
	# A bought outline covers the region. Until the first push, the closer
	# view can still show the visible landing without awarding survey ink.
	return not _approach.is_empty() and _active_filter == MapFilter.ALL \
			and (_underlay.is_empty() or (_zoom >= SURVEY_ZOOM - 0.001 and (_home.is_empty() or _approach.has("landing")))) \
			and (_home.is_empty() or (_selected_room_id == _home and _prints.known(_home).is_empty())) \
			and _heading_for.is_empty() and not _arrival.is_finite() and _step.is_empty()

func _can_locate() -> bool:
	if _atlas.visible or _paper.visible or not _has_player:
		return false
	return not _pan.is_zero_approx() or _arrival.is_finite() or _selected_room_id != _home \
			or _active_filter != MapFilter.ALL or _zoom > SURVEY_ZOOM + 0.001

func _draw_locator() -> void:
	var center := _locate.size * 0.5
	_locate.draw_circle(center, 23, CHART.ROCK, true, -1, true)
	_locate.draw_circle(center, 23, CHART.GOLD if _locate.is_hovered() else INK.FADED, false, 1.8, true)
	INK.rider(_locate, center, _player_facing, 1.22)

func _locate_rider() -> void:
	if not _can_locate():
		return
	# Looking back at the skier must not cancel a signed destination.
	_dragging = false
	_panning = false
	_clicked_room = ""
	_clicked_pin = false
	_hover = ""
	set_filter(MapFilter.ALL)

func _step_zoom(closer: bool, at := Vector2.INF) -> void:
	if closer and _home.is_empty() and _approach.is_empty():
		return
	var single := _active_filter == MapFilter.ALL and _underlay.is_empty() and get_discovered_room_count() < 2
	var minimum := SURVEY_ZOOM if single else 1.0
	if not closer and _zoom <= minimum + 0.001:
		if _can_browse_atlas():
			_toggle_atlas()
		elif _active_filter == MapFilter.ALL and _has_paper:
			_toggle_paper()
		return
	if _zoom < SURVEY_ZOOM - 0.001 or (not closer and is_equal_approx(_zoom, SURVEY_ZOOM)):
		if at.is_finite() and not single and not _home.is_empty():
			_change_zoom(0.2 if closer else -0.2)
		else:
			_toggle_survey()
		return
	var previous := _zoom
	_zoom = clampf(_zoom + (0.2 if closer else -0.2), SURVEY_ZOOM, CLOSE_ZOOM)
	# On a run with several flags the view changes center and scale even
	# before a flag is selected. Keep the actual snow under the pointer.
	if _local_job() or (_follows_rider() and not _on_approach()):
		var center := _arrival if _arrival.is_finite() else _player_position
		var before := _survey_view(center, previous)
		var after := _survey_view(center, _zoom)
		if at.is_finite():
			var foot := before.affine_inverse() * (at - _pan)
			_pan_by(at - after * foot - _pan)
		else:
			_pan_by(_pan * (after.x.x / before.x.x - 1.0))
		return
	# Keep the same patch of snow under the pointer as the scale changes.
	var anchor := _map_canvas.size * Vector2(0.5, 0.54)
	if not at.is_finite() or _on_approach():
		at = anchor
	_pan_by((_pan + anchor - at) * (_zoom / previous - 1.0))

func _change_zoom(amount: float) -> void:
	_clear_survey_links()
	_zoom = clampf(_zoom+amount,1.0,CLOSE_ZOOM)
	_pan = Vector2.ZERO
	_map_canvas.queue_redraw()

func _can_browse_atlas() -> bool:
	return _active_filter == MapFilter.ALL and _atlas.chart.zones.size() > 1 and _atlas.chart.zones.has(_atlas.chart.here)


func _return_or_atlas() -> void:
	if _paper.visible:
		_toggle_paper()
	else:
		_toggle_atlas()


func _toggle_paper() -> void:
	if _paper.visible:
		if _rooms.is_empty():
			close_map()
			return
		_paper.hide()
		if _paper_from_atlas:
			# Keep the browsed zone, including an unpinned selection.
			_atlas.show()
			FOLIO.INK.set_title(_title_label, "雪山总览")
		else:
			_tabs.visible = not _passes.is_empty() or not _frontiers.is_empty()
			FOLIO.INK.set_title(_title_label, GameManager.AREA_NAMES.get(_atlas.chart.here, "山中"))
		_paper_from_atlas = false
	else:
		if not _has_paper:
			return
		_paper_from_atlas = _atlas.visible
		_atlas.hide()
		_tabs.hide()
		_dragging = false
		_panning = false
		# A fallback menu selection is not evidence the skier is there.
		var here := GameManager.current_room_id if GameManager.current_room_scene == _scene_path else ""
		_paper.open(_atlas.chart, here, _get_discovered_rooms(), _underlay, _player_facing, _player_position)
		FOLIO.INK.set_title(_title_label, "山脊全景")
	_key_guide()
	_map_canvas.queue_redraw()


func _paper_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_left") or event.is_action_pressed("ui_right"):
		_paper.flip(-1 if event.is_action_pressed("ui_left") else 1)
	elif KeybindManager.panel_back(event):
		_toggle_paper()
	elif event.is_action_pressed("open_map"):
		close_map()
	elif event.is_action_pressed("minimap_zoom_in"):
		_toggle_paper()
	else:
		return
	get_viewport().set_input_as_handled()


func _toggle_atlas() -> void:
	if _atlas.visible:
		_atlas.hide()
		_tabs.visible = not _passes.is_empty() or not _frontiers.is_empty()
		FOLIO.INK.set_title(_title_label, GameManager.AREA_NAMES.get(_atlas.chart.here, "山中"))
	elif _atlas.chart.zones.size() > 1 and _atlas.chart.zones.has(_atlas.chart.here):
		_dragging = false
		_panning = false
		_tabs.hide()
		_atlas.display()
		FOLIO.INK.set_title(_title_label, "雪山总览")
	_map_canvas.queue_redraw()

func _atlas_input(event: InputEvent) -> void:
	if KeybindManager.panel_back(event):
		_toggle_atlas()
	elif event.is_action_pressed("open_map"):
		close_map()
	elif event.is_action_pressed("minimap_zoom_out") and _has_paper:
		_toggle_paper()
	elif event.is_action_pressed("minimap_zoom_in"):
		_toggle_atlas()
	elif event.is_action_pressed("interact") or event.is_action_pressed("ui_accept"):
		_focus_pass(_atlas.selected)
	else:
		return
	get_viewport().set_input_as_handled()

func _focus_pass(target: String) -> void:
	if target == _atlas.chart.here:
		target = ""
		set_filter(MapFilter.ALL)
	elif not _trace_pass(target):
		return
	var room: String = _page_address.get(target, GameManager.atlas_room if target == GameManager.atlas_goal else "")
	if GameManager.mark_destination(target, room):
		SaveSystem.save_room_progress_only()
	_refresh_step()
	_toggle_atlas()


func _refresh_step() -> void:
	_step = PLACES.bearing(_scene_path, _home, _rooms, _player_position, _sites, _survey)


func _pin_pressed() -> void:
	_refresh_step()
	if GameManager.atlas_goal.is_empty():
		_heading_for = ""
		_showing_step = false
		_arrival = Vector2.INF
		_selected_room_id = _home
		_pan = Vector2.ZERO
	_map_canvas.queue_redraw()


# A bookmark remembers a room, never a door coordinate. Each arrival
# picks the next crossing again from the skier's side of the latch.
func _trace_pass(target: String) -> bool:
	if target == _atlas.chart.here and not GameManager.atlas_room.is_empty():
		if not select_room(GameManager.atlas_room):
			return false
		_zoom = 1.0
		return true
	var border: Dictionary = _atlas.chart.exits.get(target, {})
	if border.is_empty() or not select_room(border.room):
		return false
	_heading_for = target
	_arrival = border.at
	_zoom = SURVEY_ZOOM if _home == border.room else 1.0
	return true

func _toggle_survey() -> void:
	SoundManager.play_page()
	var close := _zoom >= SURVEY_ZOOM - 0.001
	if close and _showing_step:
		_trace_pass(GameManager.atlas_goal)
		_showing_step = false
	elif not close and not _step.is_empty() and _on_course():
		# A long postal gallery can span fifteen screens. Show the skier's
		# side of the next gate, not the midpoint of the distant room.
		select_room(_home)
		_arrival = _step.at
		_showing_step = true
	_change_zoom((1.0 if close else SURVEY_ZOOM) - _zoom)


func _on_course() -> bool:
	if GameManager.atlas_goal == _atlas.chart.here:
		return not GameManager.atlas_room.is_empty() and _selected_room_id == GameManager.atlas_room
	return not _heading_for.is_empty()

func _hits_pin(point: Vector2) -> bool:
	return _active_filter != MapFilter.ALL and point.distance_squared_to(_exit_pin) < 23.0 * 23.0

func _at(point: Vector2) -> String:
	for entry in _mouth_links:
		if entry.rect.has_point(point): return entry.room
	var hit := ""
	var closest := INF
	for id in _centers:
		var half: Vector2 = _station_hits[id]
		var d: Vector2 = (_centers[id]-point).abs()
		if d.x <= half.x and d.y <= half.y and d.length_squared() < closest:
			closest = d.length_squared()
			hit = id
	if hit.is_empty():
		for id in _caption_hits:
			if _caption_hits[id].has_point(point):
				return id
	return hit

func _key_guide() -> void:
	var home_key := KeybindManager.get_prompt_text("toggle_minimap")
	_locate.tooltip_text = "[%s] 回到当前位置" % home_key
	_keys.visible = TrailOptions.values.input_hints and not _atlas.visible and not _paper.visible
	_map_canvas.offset_bottom = -41 if _keys.visible else -18
	if not _keys.visible: return
	var pad := KeybindManager.input_device() == "gamepad"
	var hints: PackedStringArray = []
	if _can_locate():
		hints.append("%s 定位" % home_key)
	if _tabs.visible:
		hints.append("%s 筛选" % ("A" if pad else "Enter"))
	if _pin.visible:
		hints.append("%s 钉图" % KeybindManager.get_prompt_text("skill"))
	if not _site_links.is_empty() and _near_gate.is_empty():
		hints.append("%s 查看" % KeybindManager.get_prompt_text(_mouth_action() if pad else "interact"))
	hints.append("%s / %s 缩放" % [KeybindManager.get_prompt_text("minimap_zoom_in"),
		KeybindManager.get_prompt_text("minimap_zoom_out")])
	if _zoom > 1.001 and (not _on_approach() or _zoom > SURVEY_ZOOM + 0.001):
		hints.append("%s 平移" % ("右摇杆" if pad else "Shift + 方向键"))
	_keys.text = "      ".join(hints)

func _pan_by(offset: Vector2) -> void:
	if _zoom <= 1.001:
		return
	var size := _map_canvas.size
	var next := _pan + offset
	if _on_approach():
		next = APPROACH.limit_pan(_approach, size.x, _zoom / SURVEY_ZOOM, next)
	elif _zoom >= SURVEY_ZOOM - 0.001:
		var selected := _get_selected_room()
		if selected.is_empty():
			return
		var runs := _survey.inked_runs(_scene_path, selected.id)
		if runs.is_empty():
			return
		# An unvisited room can be many screens wide. Bound a drag by
		# the surveyed snow, including the upper and lower switchbacks.
		var view := _survey_view(_survey_center(selected, runs), _zoom)
		var center := view.affine_inverse() * (size * Vector2(0.5, 0.54))
		var span := Rect2(center, Vector2.ZERO)
		for run in runs:
			if not run[2]:
				span = span.expand(run[0]).expand(run[1])
		for line in _survey.known_winches(_scene_path, selected.id):
			span = span.expand(line[0]).expand(line[1])
		var scale := view.x.x
		next = next.clamp((center - span.end) * scale, (center - span.position) * scale)
	else:
		next = next.clamp(-size * 0.36, size * 0.36)
	_pan = next
	_map_canvas.queue_redraw()

func _process(delta: float) -> void:
	if not visible or _nearby.visible or _atlas.visible or _paper.visible or _zoom <= 1.001: return
	var axis := Vector2.ZERO
	for device in Input.get_connected_joypads():
		axis = Vector2(Input.get_joy_axis(device, JOY_AXIS_RIGHT_X), Input.get_joy_axis(device, JOY_AXIS_RIGHT_Y))
		if axis.length() > TrailOptions.values.deadzone: break
	if axis.length() <= TrailOptions.values.deadzone: axis = Vector2.ZERO
	if Input.is_key_pressed(KEY_SHIFT):
		axis += Input.get_vector("ui_left","ui_right","ui_up","ui_down")
	if not axis.is_zero_approx(): _pan_by(-axis.limit_length()*delta*615.0)

func _click_chart(point: Vector2) -> void:
	# Even a small motion can cross the edge of a button. Never apply
	# a release to a different symbol or to the room behind it.
	var site := _site_at(point)
	if site != _site_at(_pressed):
		return
	if not site.is_empty():
		_clicked_pin = _focus_site([site])
		return
	if _hits_pin(point) or _hits_pin(_pressed):
		_clicked_pin = _hits_pin(point) and _hits_pin(_pressed)
		if _clicked_pin:
			_toggle_survey()
		return
	var mouth := _mouth_at(point)
	if mouth != _mouth_at(_pressed):
		return
	if not mouth.is_empty():
		_clicked_pin = _follow_mouth(mouth)
		return
	var room := _at(point)
	if room != "" and room == _at(_pressed) and select_room(room):
		_clicked_room = room


func _on_map_canvas_input(event: InputEvent) -> void:
	if _atlas.visible or _paper.visible: return
	if event is InputEventMouseMotion:
		if _dragging and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
			if _pressed.distance_to(event.position) > DRAG_THRESHOLD: _panning = true
			if _panning:
				_pan_by(event.relative)
		var pin := _hits_pin(event.position)
		var over := "" if pin else _at(event.position)
		var sill: Vector2 = _mouth_at(event.position).get("from",Vector2.INF)
		var link := not _site_at(event.position).is_empty()
		_map_canvas.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if pin or sill.is_finite() or over != "" or link else Control.CURSOR_ARROW
		if over != _hover or sill != _hover_mouth:
			_hover_mouth = sill
			_hover = over
			_map_canvas.queue_redraw()
	if not event is InputEventMouseButton: return
	if event.button_index == MOUSE_BUTTON_LEFT:
		if event.canceled:
			_dragging = false
			_panning = false
			_clicked_pin = false
			_clicked_room = ""
		elif event.double_click and event.pressed:
			_dragging = false
			_panning = true
			# The first click on a pin has already changed scale.
			if _clicked_pin:
				_clicked_pin = false
				_map_canvas.accept_event()
				return
			# A successful first click may have recentered the chart between
			# frames. The original station still owns this double click.
			var id := _clicked_room if not _clicked_room.is_empty() and _clicked_room == _selected_room_id else _at(event.position)
			_clicked_room = ""
			if id != "" and select_room(id):
				_change_zoom(SURVEY_ZOOM-_zoom)
			else:
				_change_zoom(1.0-_zoom)
			_map_canvas.accept_event()
			return
		elif event.pressed:
			_dragging = true
			_pressed = event.position
			_panning = false
			_clicked_pin = false
			_clicked_room = ""
		elif _dragging:
			_dragging = false
			if not _panning and _pressed.distance_to(event.position) <= DRAG_THRESHOLD:
				_click_chart(event.position)
	elif event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		_step_zoom(event.button_index == MOUSE_BUTTON_WHEEL_UP, event.position)
	_map_canvas.accept_event()
