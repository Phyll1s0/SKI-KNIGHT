extends CanvasLayer
class_name FullMap

signal map_opened
signal map_closed

enum MapFilter { ALL, UNKNOWN_EXIT, ABILITY_GATE, INCOMPLETE_CHALLENGE }

const FILTER_NAMES := ["全部", "未探索出口", "能力门", "未完成挑战"]
const MAP_COLOR := Color(0.08, 0.18, 0.25, 0.94)
const MAP_DIM_COLOR := Color(0.06, 0.10, 0.14, 0.50)
const MAP_OUTLINE := Color(0.40, 0.74, 0.86, 0.90)
const MAP_SELECTED := Color(0.76, 0.96, 1.0, 1.0)
const MAP_HIGHLIGHT := Color(1.0, 0.82, 0.34, 1.0)
const _MARKER_LAYOUT := preload("res://scripts/ui/MapMarkerLayout.gd")

var _rooms: Array[Dictionary] = []
var _points: Array[Dictionary] = []
var _scene_path := ""
var _room_ids: Dictionary = {}
var _selected_room_id := ""
var _active_filter: MapFilter = MapFilter.ALL
var _zoom := 1.0
var _survey := preload("res://scripts/ui/TerrainSurvey.gd").new()
var _did_pause_tree := false
var _font: Font = null
var _last_transform: Dictionary = {}
var _player_position := Vector2.ZERO
var _player_facing := 1.0
var _has_player := false

var _screen: Control = null
var _map_canvas: Control = null
var _tabs: TabBar = null
var _title_label: Label = null
var _room_name_label: Label = null
var _landmark_label: Label = null
var _challenge_label: Label = null
var _exits_label: Label = null
var _services_label: Label = null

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
	visible = true
	if not get_tree().paused:
		get_tree().paused = true
		_did_pause_tree = true
	else:
		_did_pause_tree = false
	_refresh_details()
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
	if not GameManager.is_room_discovered(_scene_path, room_id):
		return false
	for room in _rooms:
		if String(room.get("id", "")) == room_id:
			_selected_room_id = room_id
			_refresh_details()
			_map_canvas.queue_redraw()
			return true
	return false

func set_filter(filter_index: int) -> void:
	_active_filter = filter_index as MapFilter
	if _tabs != null and _tabs.current_tab != filter_index:
		_tabs.current_tab = filter_index
	_refresh_details()
	_map_canvas.queue_redraw()

func navigate_rooms(direction: Vector2) -> bool:
	var current := _get_selected_room()
	if current.is_empty():
		return false
	var current_center: Vector2 = (current.get("rect", Rect2()) as Rect2).get_center()
	var best_room: Dictionary = {}
	var best_score := INF
	for candidate in _get_discovered_rooms():
		if String(candidate.get("id", "")) == _selected_room_id:
			continue
		var delta: Vector2 = (candidate.get("rect", Rect2()) as Rect2).get_center() - current_center
		var primary := delta.dot(direction)
		if primary <= 1.0:
			continue
		var perpendicular := absf(delta.cross(direction))
		var score := delta.length() + perpendicular * 1.35
		if score < best_score:
			best_score = score
			best_room = candidate
	if best_room.is_empty():
		return false
	return select_room(String(best_room.get("id", "")))

func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("open_map") or event.is_action_pressed("ui_cancel"):
		close_map()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("minimap_zoom_in"):
		_zoom = minf(_zoom + 0.18, 2.40)
		_map_canvas.queue_redraw()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("minimap_zoom_out"):
		_zoom = maxf(_zoom - 0.18, 0.72)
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

	var background := ColorRect.new()
	background.name = "Background"
	background.color = Color(0.018, 0.032, 0.052, 0.985)
	background.mouse_filter = Control.MOUSE_FILTER_STOP
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_screen.add_child(background)

	_title_label = Label.new()
	_title_label.name = "Title"
	_title_label.position = Vector2(28, 18)
	_title_label.size = Vector2(520, 42)
	_title_label.add_theme_font_override("font", _font)
	_title_label.add_theme_font_size_override("font_size", 28)
	_title_label.add_theme_color_override("font_color", Color(0.88, 0.96, 1.0, 1.0))
	_screen.add_child(_title_label)

	_tabs = TabBar.new()
	_tabs.name = "Filters"
	_tabs.position = Vector2(28, 66)
	_tabs.size = Vector2(620, 38)
	_tabs.add_theme_font_override("font", _font)
	_tabs.add_theme_font_size_override("font_size", 15)
	for filter_name in FILTER_NAMES:
		_tabs.add_tab(filter_name)
	_tabs.tab_changed.connect(_on_filter_changed)
	_screen.add_child(_tabs)

	var close_button := Button.new()
	close_button.name = "Close"
	close_button.text = "×"
	close_button.tooltip_text = "关闭地图"
	close_button.anchor_left = 1.0
	close_button.anchor_right = 1.0
	close_button.offset_left = -66.0
	close_button.offset_top = 18.0
	close_button.offset_right = -24.0
	close_button.offset_bottom = 60.0
	close_button.add_theme_font_override("font", _font)
	close_button.add_theme_font_size_override("font_size", 24)
	close_button.pressed.connect(close_map)
	_screen.add_child(close_button)

	_map_canvas = Control.new()
	_map_canvas.name = "MapCanvas"
	_map_canvas.anchor_right = 0.75
	_map_canvas.anchor_bottom = 1.0
	_map_canvas.offset_left = 28.0
	_map_canvas.offset_top = 118.0
	_map_canvas.offset_right = -18.0
	_map_canvas.offset_bottom = -52.0
	_map_canvas.clip_contents = true
	_map_canvas.mouse_filter = Control.MOUSE_FILTER_STOP
	_map_canvas.draw.connect(_draw_full_map)
	_map_canvas.gui_input.connect(_on_map_canvas_input)
	_screen.add_child(_map_canvas)

	var legend := Label.new()
	legend.name = "Key"
	legend.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	legend.offset_left = 40
	legend.offset_top = -48
	legend.offset_bottom = -14
	legend.text = "实线  雪道     · · ·  索道     ?  未探索出口"
	legend.add_theme_font_override("font", _font)
	legend.add_theme_font_size_override("font_size", 16)
	legend.add_theme_color_override("font_color", Color("#bfd6d6"))
	_screen.add_child(legend)

	var divider := ColorRect.new()
	divider.name = "Divider"
	divider.color = Color(0.32, 0.58, 0.70, 0.48)
	divider.anchor_left = 0.75
	divider.anchor_right = 0.75
	divider.anchor_bottom = 1.0
	divider.offset_left = 0.0
	divider.offset_top = 118.0
	divider.offset_right = 1.0
	divider.offset_bottom = -26.0
	_screen.add_child(divider)

	var details_scroll := ScrollContainer.new()
	details_scroll.name = "Details"
	details_scroll.anchor_left = 0.75
	details_scroll.anchor_right = 1.0
	details_scroll.anchor_bottom = 1.0
	details_scroll.offset_left = 24.0
	details_scroll.offset_top = 118.0
	details_scroll.offset_right = -28.0
	details_scroll.offset_bottom = -26.0
	details_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_screen.add_child(details_scroll)

	var details_box := VBoxContainer.new()
	details_box.name = "DetailsBox"
	details_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	details_box.add_theme_constant_override("separation", 16)
	details_scroll.add_child(details_box)
	_room_name_label = _make_detail_label(details_box, "RoomName", 25, Color(0.90, 0.97, 1.0, 1.0))
	_landmark_label = _make_detail_label(details_box, "Landmark", 16, Color(0.70, 0.86, 0.94, 1.0))
	_challenge_label = _make_detail_label(details_box, "Challenge", 16, Color(1.0, 0.84, 0.42, 1.0))
	_exits_label = _make_detail_label(details_box, "Exits", 15, Color(0.78, 0.90, 0.96, 1.0))
	_services_label = _make_detail_label(details_box, "Services", 15, Color(0.62, 0.92, 0.78, 1.0))

func _make_detail_label(parent: VBoxContainer, node_name: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.name = node_name
	label.custom_minimum_size = Vector2(232, 36)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_override("font", _font)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	parent.add_child(label)
	return label

func _collect_map_data() -> void:
	_rooms.clear()
	_points.clear()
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
	_survey.collect(scene, _rooms)
	for point_data in [
		["savepoint", "存档", "S", "savepoint", 72, Color(0.34, 1.0, 0.58, 1.0)],
		["supply_point", "补给", "+", "supply", 68, Color(0.30, 1.0, 0.76, 1.0)],
		["shop", "商店", "¥", "shop", 70, Color(1.0, 0.78, 0.20, 1.0)],
		["story_point", "记录", "!", "story", 44, Color(0.78, 0.90, 1.0, 1.0)],
		["portal", "传送", "P", "portal", 64, Color(0.50, 0.64, 1.0, 1.0)],
		["world_interaction", "设施", "◇", "repair", 63, Color("#ffc67e")],
		["hidden_cache", "藏物", "箱", "cache", 54, Color("#f4cd79")],
	]:
		for node in get_tree().get_nodes_in_group(String(point_data[0])):
			if scene.is_ancestor_of(node) and node is Node2D and node.is_visible_in_tree():
				if point_data[3] == "repair" and node.is_completed() or point_data[3] == "cache" and node._opened:
					continue
				_points.append({
					"position": (node as Node2D).global_position,
					"type": String(point_data[1]),
					"symbol": String(point_data[2]),
					"kind": String(point_data[3]),
					"priority": int(point_data[4]),
					"color": point_data[5],
				})
	for node in get_tree().get_nodes_in_group("player"):
		if scene.is_ancestor_of(node) and node is Node2D:
			_player_position = (node as Node2D).global_position
			_player_facing = -1.0 if node.get("_facing") == -1 else 1.0
			_has_player = true
			break
	_title_label.text = "%s · 区域地图" % _get_area_display_name(scene)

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
			and GameManager.is_room_discovered(_scene_path, GameManager.current_room_id):
		_selected_room_id = GameManager.current_room_id
		return
	var discovered := _get_discovered_rooms()
	_selected_room_id = String(discovered[0].get("id", "")) if not discovered.is_empty() else ""

func _get_discovered_rooms() -> Array[Dictionary]:
	var discovered: Array[Dictionary] = []
	for room in _rooms:
		if GameManager.is_room_discovered(_scene_path, String(room.get("id", ""))):
			discovered.append(room)
	return discovered

func _get_selected_room() -> Dictionary:
	for room in _rooms:
		if String(room.get("id", "")) == _selected_room_id:
			return room
	return {}

func _draw_full_map() -> void:
	var discovered := _get_discovered_rooms()
	if discovered.is_empty() or _font == null:
		return
	var preview_rooms := _get_pathfinding_preview_rooms()
	var transform_rooms := discovered.duplicate()
	transform_rooms.append_array(preview_rooms)
	_last_transform = _make_map_transform(transform_rooms)
	if _last_transform.is_empty():
		return
	var markers: Array[Dictionary] = []
	for preview in preview_rooms:
		var preview_rect: Rect2 = preview.get("rect", Rect2())
		var preview_draw_rect := Rect2(
			_world_to_map(preview_rect.position),
			_world_to_map(preview_rect.end) - _world_to_map(preview_rect.position)
		)
		_map_canvas.draw_rect(preview_draw_rect, Color(0.28, 0.58, 0.70, 0.10))
		_map_canvas.draw_rect(preview_draw_rect, Color(0.52, 0.82, 0.92, 0.28), false, 1.0)
	for room in discovered:
		var room_id := String(room.get("id", ""))
		var room_rect: Rect2 = room.get("rect", Rect2())
		var draw_rect := Rect2(
			_world_to_map(room_rect.position),
			_world_to_map(room_rect.end) - _world_to_map(room_rect.position)
		)
		var selected := room_id == _selected_room_id
		var matches_filter := _room_matches_filter(room)
		var fill := MAP_COLOR if matches_filter else MAP_DIM_COLOR
		if selected:
			fill = Color(0.18, 0.43, 0.52, 0.96)
		_map_canvas.draw_rect(draw_rect, fill)
		_map_canvas.draw_rect(draw_rect, MAP_SELECTED if selected else MAP_OUTLINE, false, 3.0 if selected else 1.4)
		if draw_rect.size.x >= 78.0 and draw_rect.size.y >= 34.0:
			_map_canvas.draw_string(
				_font,
				draw_rect.position + Vector2(8, 22),
				String(room.get("name", room_id)),
				HORIZONTAL_ALIGNMENT_LEFT,
				draw_rect.size.x - 16.0,
				14,
				Color(0.84, 0.95, 1.0, 0.96 if matches_filter or selected else 0.44)
			)
		_collect_room_exit_markers(room, markers)
		if _room_has_incomplete_challenge(room):
			markers.append({
				"anchor": draw_rect.get_center(), "kind": "challenge", "draw_kind": "challenge",
				"priority": 38, "color": MAP_HIGHLIGHT,
			})

	_survey.draw_on(_map_canvas, _world_to_map(Vector2.ZERO), _last_transform.scale, Rect2(Vector2.ZERO, _map_canvas.size), _scene_path)
	_draw_passage_connections()
	for point in _points:
		if not _is_position_in_discovered_room(point["position"]):
			continue
		markers.append({
			"anchor": _world_to_map(point["position"]),
			"kind": String(point.get("kind", "service")), "draw_kind": "service",
			"priority": int(point.get("priority", 50)), "color": point["color"],
			"symbol": point.get("symbol", "•"),
		})
	if _has_player and _is_position_in_discovered_room(_player_position):
		markers.append({
			"anchor": _world_to_map(_player_position), "kind": "player", "draw_kind": "player",
			"priority": 100, "locked": true, "color": Color(0.96, 0.99, 1.0, 1.0),
		})
	var marker_bounds := Rect2(Vector2(15.0, 15.0), _map_canvas.size - Vector2(30.0, 30.0))
	markers.assign(markers.filter(func(marker: Dictionary): return Rect2(Vector2.ZERO, _map_canvas.size).has_point(marker.anchor)))
	for marker in _MARKER_LAYOUT.layout(markers, marker_bounds, 28.0, 12.0):
		_draw_full_map_marker(marker)

func _make_map_transform(discovered: Array[Dictionary]) -> Dictionary:
	var bounds: Rect2 = discovered[0].get("rect", Rect2())
	for index in range(1, discovered.size()):
		bounds = bounds.merge(discovered[index].get("rect", Rect2()))
	if bounds.size.x <= 0.0 or bounds.size.y <= 0.0:
		return {}
	var content_size := _map_canvas.size - Vector2(40, 40)
	var fit_scale := minf(content_size.x / bounds.size.x, content_size.y / bounds.size.y)
	var scale := fit_scale * _zoom
	var focus_world := bounds.get_center()
	if _zoom > 1.01:
		var selected := _get_selected_room()
		if not selected.is_empty():
			focus_world = (selected.get("rect", bounds) as Rect2).get_center()
	var offset := _map_canvas.size * 0.5 - (focus_world - bounds.position) * scale
	return {"bounds": bounds, "scale": scale, "offset": offset}

func _world_to_map(world_position: Vector2) -> Vector2:
	var bounds: Rect2 = _last_transform.get("bounds", Rect2())
	return _last_transform.get("offset", Vector2.ZERO) \
		+ (world_position - bounds.position) * float(_last_transform.get("scale", 1.0))

func _draw_passage_connections() -> void:
	var room := _get_selected_room()
	for exit: Dictionary in room.get("exits",[]):
		if not exit.has("passage_peer") or not GameManager.is_room_discovered(_scene_path,exit.target_room):
			continue
		var a := _world_to_map(exit.position)
		var b := _world_to_map(exit.passage_peer)
		if a.distance_to(b) < 2:
			continue
		var latched := not String(exit.unlock_flag).is_empty() and not GameManager.has_story_flag(exit.unlock_flag)
		var color := Color("#a0907d") if latched else Color("#80c7ab")
		_map_canvas.draw_dashed_line(a,b,color,1.4,5.0)
		_map_canvas.draw_circle(a,4,color,false,1.5,true)
		_map_canvas.draw_circle(b,4,color,false,1.5,true)

func _map_to_world(map_position: Vector2) -> Vector2:
	var bounds: Rect2 = _last_transform.get("bounds", Rect2())
	return bounds.position + (map_position - _last_transform.get("offset", Vector2.ZERO)) \
		/ float(_last_transform.get("scale", 1.0))

func _collect_room_exit_markers(room: Dictionary, markers: Array[Dictionary]) -> void:
	for exit_data in room.get("exits", []):
		if not exit_data is Dictionary:
			continue
		var position := _world_to_map(exit_data.get("position", Vector2.ZERO))
		var kind := String(exit_data.get("kind", "main"))
		var color := Color(0.68, 0.90, 1.0, 0.96)
		match kind:
			"ability":
				color = Color(0.92, 0.66, 1.0, 1.0)
			"shortcut":
				color = Color(0.52, 1.0, 0.66, 1.0)
			"portal", "boss":
				color = Color(1.0, 0.76, 0.30, 1.0)
		var unknown := _is_unknown_exit(exit_data)
		if not unknown and kind in ["main", "branch"]:
			# Both rooms describe this crossing; a shared tick needs no count badge.
			_map_canvas.draw_line(position+Vector2.UP*5, position+Vector2.DOWN*5, color, 2)
			continue
		markers.append({
			"anchor": position, "kind": "exit_%s" % kind, "draw_kind": "exit",
			"priority": 58 if unknown else 52, "color": color,
			"symbol": "?" if unknown else _direction_symbol(String(exit_data.get("direction", ""))),
		})

func _draw_full_map_marker(marker: Dictionary) -> void:
	var anchor: Vector2 = marker.get("anchor", Vector2.ZERO)
	var position: Vector2 = marker.get("position", anchor)
	var tint: Color = marker.get("color", Color.WHITE)
	var draw_kind := String(marker.get("draw_kind", "service"))
	if anchor.distance_to(position) > 4.0:
		_map_canvas.draw_line(anchor, position, Color(tint.r, tint.g, tint.b, 0.40), 1.4)
	match draw_kind:
		"player":
			_survey.draw_rider(_map_canvas, position, _player_facing)
		"challenge":
			_map_canvas.draw_colored_polygon(PackedVector2Array([
				position + Vector2(0, -8), position + Vector2(8, 0),
				position + Vector2(0, 8), position + Vector2(-8, 0),
			]), tint)
		"exit":
			_map_canvas.draw_circle(position, 9.0, Color(tint.r, tint.g, tint.b, 0.22))
			_map_canvas.draw_circle(position, 6.5, Color(0.04, 0.09, 0.12, 0.96))
			_draw_centered_marker_text(position, String(marker.get("symbol", "?")), 12, tint)
		_:
			_map_canvas.draw_circle(position, 9.0, Color(tint.r, tint.g, tint.b, 0.22))
			_map_canvas.draw_circle(position, 6.7, tint)
			_draw_centered_marker_text(position, String(marker.get("symbol", "•")), 11, Color(0.02, 0.05, 0.07, 1.0))
	var count := int(marker.get("count", 1))
	if count > 1 and draw_kind != "player":
		_draw_full_map_count_badge(position, count)

func _draw_centered_marker_text(position: Vector2, text: String, font_size: int, color: Color) -> void:
	var text_width := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	_map_canvas.draw_string(
		_font, position + Vector2(-text_width * 0.5, float(font_size) * 0.36),
		text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color
	)

func _draw_full_map_count_badge(position: Vector2, count: int) -> void:
	var badge_position := position + Vector2(8.0, -8.0)
	var text := str(mini(count, 99))
	_map_canvas.draw_circle(badge_position, 7.0, Color(0.02, 0.04, 0.07, 0.98))
	_map_canvas.draw_circle(badge_position, 7.0, Color(0.80, 0.94, 1.0, 0.88), false, 1.2)
	_draw_centered_marker_text(badge_position, text, 9, Color.WHITE)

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
		MapFilter.INCOMPLETE_CHALLENGE:
			return _room_has_incomplete_challenge(room)
	return true

func _room_has_incomplete_challenge(room: Dictionary) -> bool:
	var flag := String(room.get("challenge_flag", ""))
	return not flag.is_empty() and not GameManager.has_story_flag(flag)

func _is_unknown_exit(exit_data: Dictionary) -> bool:
	var target := String(exit_data.get("target_room", ""))
	if exit_data.has("destination_scene"):
		return not GameManager.is_room_discovered(exit_data.destination_scene,target)
	if not _room_ids.has(target):
		return false
	return not GameManager.is_room_discovered(_scene_path, target)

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

func _refresh_details() -> void:
	if _room_name_label == null:
		return
	var room := _get_selected_room()
	if room.is_empty():
		_room_name_label.text = ""
		_landmark_label.text = ""
		_challenge_label.text = ""
		_exits_label.text = ""
		_services_label.text = ""
		return
	_room_name_label.text = String(room.get("name", "未命名房间"))
	_landmark_label.text = "地标\n%s" % String(room.get("landmark", "尚无记录"))
	var challenge := String(room.get("challenge", ""))
	var flag := String(room.get("challenge_flag", ""))
	var challenge_status := "已完成" if not flag.is_empty() and GameManager.has_story_flag(flag) else "未完成"
	if challenge.is_empty():
		_challenge_label.text = "挑战\n无"
	elif flag.is_empty():
		_challenge_label.text = "挑战\n%s" % challenge
	else:
		_challenge_label.text = "挑战 · %s\n%s" % [challenge_status, challenge]

	var exit_lines: Array[String] = []
	for exit_data in room.get("exits", []):
		if not exit_data is Dictionary:
			continue
		var target_id := String(exit_data.get("target_room", ""))
		var target_name := String(exit_data.get("destination_name",_get_room_display_name(target_id)))
		if _is_unknown_exit(exit_data):
			target_name = "未探索"
		var direction_text := _direction_symbol(String(exit_data.get("direction", "")))
		var requirement := String(exit_data.get("requirement", ""))
		var line := "%s %s" % [direction_text, target_name]
		if not requirement.is_empty() \
				and (not _is_unknown_exit(exit_data) or SnowOathManager.reveals_unknown_requirements()):
			line += " · %s" % requirement
		var unlock_flag := String(exit_data.get("unlock_flag", ""))
		if not unlock_flag.is_empty() and not GameManager.has_story_flag(unlock_flag):
			line += " · 未开启"
		exit_lines.append(line)
	_exits_label.text = "出口\n%s" % ("\n".join(exit_lines) if not exit_lines.is_empty() else "无")

	var counts: Dictionary = {}
	for point in _points:
		if _survey.room_at(point["position"]) == _selected_room_id:
			var point_type := String(point["type"])
			counts[point_type] = int(counts.get(point_type, 0)) + 1
	var service_lines: Array[String] = []
	for point_type in ["存档", "补给", "商店", "记录", "传送", "设施", "藏物"]:
		if counts.has(point_type):
			service_lines.append("%s ×%d" % [point_type, int(counts[point_type])])
	_services_label.text = "休息与服务\n%s" % ("\n".join(service_lines) if not service_lines.is_empty() else "无")

func _get_room_display_name(room_id: String) -> String:
	for room in _rooms:
		if String(room.get("id", "")) == room_id:
			return String(room.get("name", room_id))
	match room_id:
		"training_map": return "雪线入口"
		"glacier_maze": return "冰川迷宫"
		"blizzard_highlands": return "暴风雪高地"
		"ice_cave": return "地下冰窟"
		"snowy_peak": return "雪山顶峰"
		"ending_village": return "新雪村"
	return room_id.replace("_", " ")

func _direction_symbol(direction: String) -> String:
	match direction:
		"left": return "←"
		"right": return "→"
		"up": return "↑"
		"down": return "↓"
	return "•"

func _on_filter_changed(tab: int) -> void:
	_active_filter = tab as MapFilter
	_refresh_details()
	_map_canvas.queue_redraw()

func _on_map_canvas_input(event: InputEvent) -> void:
	if not event is InputEventMouseButton:
		return
	var mouse_event := event as InputEventMouseButton
	if not mouse_event.pressed:
		return
	if mouse_event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		var zoom_delta := 0.18 if mouse_event.button_index == MOUSE_BUTTON_WHEEL_UP else -0.18
		_zoom = clampf(_zoom + zoom_delta, 0.72, 2.40)
		_map_canvas.queue_redraw()
		_map_canvas.accept_event()
		return
	if mouse_event.button_index != MOUSE_BUTTON_LEFT or _last_transform.is_empty():
		return
	var world_position := _map_to_world(mouse_event.position)
	var selected: Dictionary = {}
	var selected_area := INF
	for room in _get_discovered_rooms():
		var room_rect: Rect2 = room.get("rect", Rect2())
		if not room_rect.has_point(world_position):
			continue
		var room_area := room_rect.size.x * room_rect.size.y
		if room_area < selected_area:
			selected = room
			selected_area = room_area
	if not selected.is_empty():
		select_room(String(selected.get("id", "")))
