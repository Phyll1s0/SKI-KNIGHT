extends CanvasLayer
# Minimap — 右上角小地图（升级版）
# 按键由 KeybindManager 管理：显隐 / 放大 / 缩小
# 图标：S=存档  P=传送  E=装备拾取  K=技能拾取  ¥=商店  橙点=敌人

const MINIMAP_ICON_PATH := "res://assets/sprites/ui/minimap_icons.png"
const MINIMAP_ICON_SOURCE_SIZE := Vector2(8.0, 8.0)
const MINIMAP_ICON_DRAW_SIZE := Vector2(12.0, 12.0)
const MAP_WIDTH := 300.0
const MAP_HEIGHT := 184.0
const EDGE_HINT_MARGIN := 10.0
const MARKER_GAP := 20.0
const SCALE_MIN := 0.04
const SCALE_MAX := 0.14
const SCALE_STEP := 0.01
const LOCAL_ZOOM := 0.06
const LOCAL_WIDTH := 2350.0
const _MARKER_LAYOUT := preload("res://scripts/ui/MapMarkerLayout.gd")

var _minimap_scale: float = LOCAL_ZOOM
var _player: Node2D = null
var _points: Array[Dictionary] = []
var _enemies: Array[Node2D] = []
var _rooms: Array[Dictionary] = []
var _area_name: String = ""
var _scene_path: String = ""
var _minimap_icon_sheet: Texture2D = null
var _ui_font: Font = null

@onready var panel: Panel = $Panel
@onready var draw_area: Control = $Panel/DrawArea
@onready var full_map: FullMap = $FullMap

func _ready() -> void:
	_minimap_icon_sheet = _load_optional_texture(MINIMAP_ICON_PATH)
	_ui_font = SceneManager.get_ui_font()
	draw_area.draw.connect(_on_draw)
	draw_area.tooltip_text = _get_help_text()
	KeybindManager.bindings_changed.connect(_on_bindings_changed)
	GameManager.room_discovered.connect(_on_room_discovered)
	GameManager.room_changed.connect(_on_room_changed)
	call_deferred("_find_nodes")

func _load_optional_texture(path: String) -> Texture2D:
	if path.is_empty():
		return null
	if ResourceLoader.exists(path):
		return load(path) as Texture2D
	var absolute_path := ProjectSettings.globalize_path(path)
	if not FileAccess.file_exists(absolute_path):
		return null
	var image := Image.load_from_file(absolute_path)
	if image != null and not image.is_empty():
		return ImageTexture.create_from_image(image)
	return null

func _unhandled_input(event: InputEvent) -> void:
	if InteractionFocus.has_open_panel() or get_tree().paused:
		return
	if full_map != null and full_map.is_open():
		return
	if event.is_action_pressed("open_map"):
		open_full_map()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("toggle_minimap"):
		panel.visible = not panel.visible
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("minimap_zoom_in"):
		_minimap_scale = minf(_minimap_scale + SCALE_STEP, SCALE_MAX)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("minimap_zoom_out"):
		_minimap_scale = maxf(_minimap_scale - SCALE_STEP, SCALE_MIN)
		get_viewport().set_input_as_handled()

func open_full_map() -> void:
	if full_map != null:
		full_map.open_map()

func _find_nodes() -> void:
	var players := get_tree().get_nodes_in_group("player")
	if players.size() > 0:
		_player = players[0]
	_collect_map_points()
	_collect_enemies()
	_collect_rooms()
	_collect_area_name()

func _collect_area_name() -> void:
	var scene := get_tree().current_scene
	_scene_path = scene.scene_file_path if scene else ""
	if GameManager.current_room_scene == _scene_path and not GameManager.current_room_name.is_empty():
		_area_name = GameManager.current_room_name
	else:
		_area_name = scene.name if scene else ""

func _collect_rooms() -> void:
	_rooms.clear()
	for node in get_tree().get_nodes_in_group("map_room"):
		if node.has_method("get_room_data"):
			var room_data: Variant = node.call("get_room_data")
			if room_data is Dictionary:
				_rooms.append(room_data)
	_rooms.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var a_rect: Rect2 = a.get("rect", Rect2())
		var b_rect: Rect2 = b.get("rect", Rect2())
		return a_rect.position.x < b_rect.position.x \
			or (is_equal_approx(a_rect.position.x, b_rect.position.x) and a_rect.position.y < b_rect.position.y)
	)

func _collect_enemies() -> void:
	_enemies.clear()
	for node in get_tree().get_nodes_in_group("enemy"):
		if node is Node2D:
			_enemies.append(node as Node2D)

func _collect_map_points() -> void:
	_points.clear()
	for node in get_tree().get_nodes_in_group("savepoint"):
		_points.append({"pos": node.global_position, "color": Color(0.3, 1.0, 0.5, 1.0), "symbol": "S", "icon": 1, "kind": "savepoint", "priority": 72})
	for node in get_tree().get_nodes_in_group("portal"):
		_points.append({"pos": node.global_position, "color": Color(0.4, 0.6, 1.0, 1.0), "symbol": "P", "icon": 2, "kind": "portal", "priority": 64})
	for node in get_tree().get_nodes_in_group("equipment_pickup"):
		_points.append({"pos": node.global_position, "color": Color(1.0, 0.9, 0.2, 1.0), "symbol": "E", "kind": "equipment", "priority": 48})
	for node in get_tree().get_nodes_in_group("skill_pickup"):
		_points.append({"pos": node.global_position, "color": Color(0.4, 1.0, 1.0, 1.0), "symbol": "K", "kind": "skill", "priority": 50})
	for node in get_tree().get_nodes_in_group("shop"):
		_points.append({"pos": node.global_position, "color": Color(1.0, 0.78, 0.0, 1.0), "symbol": "¥", "kind": "shop", "priority": 70})
	for node in get_tree().get_nodes_in_group("supply_point"):
		_points.append({"pos": node.global_position, "color": Color(0.35, 1.0, 0.72, 1.0), "symbol": "+", "kind": "supply", "priority": 68})
	for node in get_tree().get_nodes_in_group("story_point"):
		_points.append({"pos": node.global_position, "color": Color(0.82, 0.92, 1.0, 1.0), "symbol": "!", "kind": "story", "priority": 44})

func _process(_delta: float) -> void:
	draw_area.queue_redraw()

func _on_draw() -> void:
	if not is_instance_valid(_player):
		return
	if _ui_font == null:
		return
	var font: Font = _ui_font
	draw_area.draw_rect(Rect2(Vector2.ZERO, Vector2(MAP_WIDTH, MAP_HEIGHT)), Color(0.04, 0.05, 0.14, 0.88))
	if _rooms.is_empty():
		_draw_radar_map(font)
	else:
		_draw_discovered_room_map(font)

	draw_area.draw_rect(Rect2(0, MAP_HEIGHT - 26, MAP_WIDTH, 26), Color(0.065, 0.10, 0.15, 0.97))
	if not _area_name.is_empty():
		draw_area.draw_string(font, Vector2(10, MAP_HEIGHT - 7), _area_name, HORIZONTAL_ALIGNMENT_LEFT, MAP_WIDTH - 20, 14, Color(0.85, 0.94, 0.98))
	draw_area.draw_rect(Rect2(Vector2.ZERO, Vector2(MAP_WIDTH, MAP_HEIGHT)), Color(0.5, 0.78, 1.0, 0.72), false, 1.5)

func _draw_radar_map(font: Font) -> void:
	var origin := _player.global_position
	var cx := MAP_WIDTH * 0.5
	var cy := (MAP_HEIGHT - 22.0) * 0.5
	var markers: Array[Dictionary] = []
	for enemy: Node2D in _enemies:
		if not is_instance_valid(enemy):
			continue
		var enemy_pos := Vector2(cx, cy) + (enemy.global_position - origin) * _minimap_scale
		if _in_bounds(enemy_pos):
			markers.append({
				"anchor": enemy_pos, "kind": "enemy", "draw_kind": "enemy",
				"priority": 20, "color": Color(1.0, 0.45, 0.1, 0.82),
			})

	for point: Dictionary in _points:
		var point_pos: Vector2 = Vector2(cx, cy) + (point["pos"] - origin) * _minimap_scale
		if not _in_bounds(point_pos):
			markers.append({
				"anchor": _get_edge_hint_position(point_pos),
				"kind": "edge_%s" % String(point.get("kind", "point")),
				"draw_kind": "edge", "priority": int(point.get("priority", 40)),
				"color": point["color"],
			})
			continue
		markers.append({
			"anchor": point_pos, "kind": String(point.get("kind", "point")),
			"draw_kind": "point", "priority": int(point.get("priority", 40)),
			"point": point,
		})
	markers.append({
		"anchor": Vector2(cx, cy), "kind": "player", "draw_kind": "player",
		"priority": 100, "locked": true,
	})
	var marker_bounds := Rect2(Vector2(10.0, 10.0), Vector2(MAP_WIDTH - 20.0, MAP_HEIGHT - 38.0))
	for marker in _MARKER_LAYOUT.layout(markers, marker_bounds, MARKER_GAP, 10.0):
		_draw_layout_marker(marker, font)

func _draw_discovered_room_map(font: Font) -> void:
	var transform := _get_room_map_transform()
	if transform.is_empty():
		return
	var content_rect := Rect2(Vector2(9, 8), Vector2(MAP_WIDTH - 18.0, MAP_HEIGHT - 38.0))
	var markers: Array[Dictionary] = []
	if SnowOathManager.reveals_unknown_requirements():
		for preview_room in _get_pathfinding_preview_rooms():
			var preview_rect: Rect2 = preview_room.get("rect", Rect2())
			var preview_top_left := _world_to_room_map(preview_rect.position, transform)
			var preview_bottom_right := _world_to_room_map(preview_rect.end, transform)
			var preview_draw_rect := Rect2(preview_top_left, preview_bottom_right - preview_top_left)
			draw_area.draw_rect(preview_draw_rect, Color(0.28, 0.58, 0.70, 0.08))
			draw_area.draw_rect(preview_draw_rect, Color(0.52, 0.82, 0.92, 0.24), false, 0.8)
	for room in _rooms:
		var room_id := String(room.get("id", ""))
		if not GameManager.is_room_discovered(_scene_path, room_id):
			continue
		var room_rect: Rect2 = room.get("rect", Rect2())
		var top_left := _world_to_room_map(room_rect.position, transform)
		var bottom_right := _world_to_room_map(room_rect.end, transform)
		var draw_rect := Rect2(top_left, bottom_right - top_left)
		if not content_rect.intersects(draw_rect, true):
			continue
		var is_current := room_id == GameManager.current_room_id and GameManager.current_room_scene == _scene_path
		var fill := Color(0.16, 0.43, 0.54, 0.76) if is_current else Color(0.09, 0.22, 0.31, 0.76)
		var outline := Color(0.66, 0.94, 1.0, 0.96) if is_current else Color(0.38, 0.68, 0.80, 0.82)
		draw_area.draw_rect(draw_rect, fill)
		draw_area.draw_rect(draw_rect, outline, false, 1.4 if is_current else 1.0)
		if content_rect.has_point(draw_rect.get_center()):
			_collect_room_challenge_marker(room, draw_rect, markers)
		_draw_room_exits(room, transform, markers, content_rect)

	var current_room := _get_current_room_data()
	for enemy: Node2D in _enemies:
		if not is_instance_valid(enemy) or current_room.is_empty():
			continue
		var current_rect: Rect2 = current_room.get("rect", Rect2())
		if not current_rect.has_point(enemy.global_position):
			continue
		var enemy_pos := _world_to_room_map(enemy.global_position, transform)
		if content_rect.has_point(enemy_pos):
			markers.append({
				"anchor": enemy_pos, "kind": "enemy", "draw_kind": "enemy",
				"priority": 20, "color": Color(1.0, 0.45, 0.12, 0.82),
			})

	for point in _points:
		var world_position: Vector2 = point["pos"]
		if not _is_position_in_discovered_room(world_position):
			continue
		var point_pos := _world_to_room_map(world_position, transform)
		if content_rect.has_point(point_pos):
			markers.append({
				"anchor": point_pos, "kind": String(point.get("kind", "point")),
				"draw_kind": "point", "priority": int(point.get("priority", 40)),
				"point": point,
			})

	var player_pos := _world_to_room_map(_player.global_position, transform)
	if content_rect.has_point(player_pos):
		markers.append({
			"anchor": player_pos, "kind": "player", "draw_kind": "player",
			"priority": 100, "locked": true,
		})
	for marker in _MARKER_LAYOUT.layout(markers, content_rect.grow(-7.0), MARKER_GAP, 9.0):
		_draw_layout_marker(marker, font)

func _get_room_map_transform() -> Dictionary:
	if _rooms.is_empty():
		return {}
	var map_bounds: Rect2 = _rooms[0].get("rect", Rect2())
	for room_index in range(1, _rooms.size()):
		map_bounds = map_bounds.merge(_rooms[room_index].get("rect", Rect2()))
	if map_bounds.size.x <= 0.0 or map_bounds.size.y <= 0.0:
		return {}
	var content_size := Vector2(MAP_WIDTH - 18.0, MAP_HEIGHT - 38.0)
	var fit_scale := minf(content_size.x / map_bounds.size.x, content_size.y / map_bounds.size.y)
	var local_scale := maxf(fit_scale, content_size.x / LOCAL_WIDTH)
	var draw_scale := lerpf(fit_scale, local_scale, inverse_lerp(SCALE_MIN, LOCAL_ZOOM, _minimap_scale)) if _minimap_scale <= LOCAL_ZOOM else local_scale * _minimap_scale / LOCAL_ZOOM
	var content_center := Vector2(9.0, 8.0) + content_size * 0.5
	var half_view := content_size * 0.5 / draw_scale
	var center := map_bounds.get_center()
	for axis in range(2):
		if map_bounds.size[axis] > 2.0 * half_view[axis]:
			center[axis] = clampf(_player.global_position[axis], map_bounds.position[axis] + half_view[axis], map_bounds.end[axis] - half_view[axis])
	return {
		"offset": content_center - center * draw_scale,
		"scale": draw_scale,
	}

func _world_to_room_map(world_position: Vector2, transform: Dictionary) -> Vector2:
	return transform["offset"] + world_position * float(transform["scale"])

func _collect_room_challenge_marker(room: Dictionary, draw_rect: Rect2, markers: Array[Dictionary]) -> void:
	var challenge_flag := String(room.get("challenge_flag", ""))
	if challenge_flag.is_empty() or GameManager.has_story_flag(challenge_flag):
		return
	markers.append({
		"anchor": draw_rect.get_center(), "kind": "challenge", "draw_kind": "challenge",
		"priority": 38, "color": Color(1.0, 0.78, 0.28, 0.94),
	})

func _draw_room_exits(room: Dictionary, transform: Dictionary, markers: Array[Dictionary], content_rect: Rect2) -> void:
	for exit_data in room.get("exits", []):
		if not exit_data is Dictionary:
			continue
		var world_position: Vector2 = exit_data.get("position", Vector2.ZERO)
		var exit_pos := _world_to_room_map(world_position, transform)
		if not content_rect.has_point(exit_pos):
			continue
		var direction := String(exit_data.get("direction", "right"))
		var kind := String(exit_data.get("kind", "main"))
		var target_room := String(exit_data.get("target_room", ""))
		var requirement := String(exit_data.get("requirement", ""))
		var unlock_flag := String(exit_data.get("unlock_flag", ""))
		var target_discovered := GameManager.is_room_discovered(_scene_path, target_room)
		var shortcut_unlocked := unlock_flag.is_empty() or GameManager.has_story_flag(unlock_flag)
		var color := Color(0.74, 0.94, 1.0, 0.92)
		if kind == "ability":
			color = Color(0.90, 0.68, 1.0, 0.96)
		elif kind == "shortcut":
			color = Color(1.0, 0.78, 0.30, 0.94)
		elif kind == "portal":
			color = Color(0.48, 0.68, 1.0, 0.96)
		var tangent := Vector2(0, 4)
		if direction == "up" or direction == "down":
			tangent = Vector2(4, 0)
		draw_area.draw_line(exit_pos - tangent, exit_pos + tangent, color, 2.2)
		if (target_discovered and shortcut_unlocked) or kind == "portal":
			continue
		var marker_color := color if not requirement.is_empty() else Color(0.78, 0.90, 0.96, 0.88)
		markers.append({
			"anchor": exit_pos, "kind": "unknown_exit", "draw_kind": "unknown_exit",
			"priority": 58, "color": marker_color,
		})

func _get_pathfinding_preview_rooms() -> Array[Dictionary]:
	var target_ids: Dictionary = {}
	for room in _rooms:
		var room_id := String(room.get("id", ""))
		if not GameManager.is_room_discovered(_scene_path, room_id):
			continue
		for exit_data in room.get("exits", []):
			if not exit_data is Dictionary:
				continue
			var target_id := String(exit_data.get("target_room", ""))
			if not GameManager.is_room_discovered(_scene_path, target_id):
				target_ids[target_id] = true
	var previews: Array[Dictionary] = []
	for room in _rooms:
		if target_ids.has(String(room.get("id", ""))):
			previews.append(room)
	return previews

func _is_position_in_discovered_room(world_position: Vector2) -> bool:
	for room in _rooms:
		var room_id := String(room.get("id", ""))
		var room_rect: Rect2 = room.get("rect", Rect2())
		if room_rect.has_point(world_position):
			return GameManager.is_room_discovered(_scene_path, room_id)
	return false

func _get_current_room_data() -> Dictionary:
	for room in _rooms:
		if String(room.get("id", "")) == GameManager.current_room_id:
			return room
	return {}

func _draw_minimap_icon(icon_index: int, center: Vector2) -> void:
	var source_rect := Rect2(Vector2(icon_index * MINIMAP_ICON_SOURCE_SIZE.x, 0.0), MINIMAP_ICON_SOURCE_SIZE)
	var target_rect := Rect2(center - MINIMAP_ICON_DRAW_SIZE * 0.5, MINIMAP_ICON_DRAW_SIZE)
	draw_area.draw_texture_rect_region(_minimap_icon_sheet, target_rect, source_rect)

func _draw_map_point(point: Dictionary, point_pos: Vector2, font: Font) -> void:
	var tint: Color = point["color"]
	draw_area.draw_circle(point_pos, 7.0, Color(tint.r, tint.g, tint.b, 0.2))
	if point.has("icon") and _minimap_icon_sheet != null:
		_draw_minimap_icon(int(point["icon"]), point_pos)
		return
	draw_area.draw_circle(point_pos, 5.2, tint)
	var symbol: String = point["symbol"]
	var text_width := font.get_string_size(symbol, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x
	draw_area.draw_string(font, Vector2(point_pos.x - text_width * 0.5, point_pos.y + 3.5), symbol, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color.BLACK)

func _draw_layout_marker(marker: Dictionary, font: Font) -> void:
	var anchor: Vector2 = marker.get("anchor", Vector2.ZERO)
	var position: Vector2 = marker.get("position", anchor)
	var draw_kind := String(marker.get("draw_kind", "point"))
	var tint: Color = marker.get("color", Color(0.76, 0.92, 1.0, 1.0))
	if draw_kind != "edge" and anchor.distance_to(position) > 3.0:
		draw_area.draw_line(anchor, position, Color(tint.r, tint.g, tint.b, 0.38), 1.0)
	match draw_kind:
		"player":
			_draw_player_marker(position)
		"enemy":
			draw_area.draw_circle(position, 4.2, Color(0.17, 0.08, 0.04, 0.82))
			draw_area.draw_circle(position, 2.8, tint)
		"challenge":
			draw_area.draw_colored_polygon(PackedVector2Array([
				position + Vector2(0, -5.0), position + Vector2(5.0, 0),
				position + Vector2(0, 5.0), position + Vector2(-5.0, 0),
			]), tint)
		"unknown_exit":
			draw_area.draw_circle(position, 6.0, Color(tint.r, tint.g, tint.b, 0.22))
			draw_area.draw_circle(position, 4.3, Color(0.05, 0.09, 0.13, 0.94))
			draw_area.draw_string(font, position + Vector2(-2.6, 3.2), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, tint)
		"edge":
			_draw_edge_hint_at(position, tint)
		_:
			_draw_map_point(marker.get("point", {}), position, font)
	var count := int(marker.get("count", 1))
	if count > 1 and draw_kind != "player":
		_draw_count_badge(position, count, font)

func _draw_player_marker(position: Vector2) -> void:
	draw_area.draw_circle(position, 7.2, Color(0.94, 0.99, 1.0, 0.24))
	if _minimap_icon_sheet != null:
		_draw_minimap_icon(0, position)
	else:
		draw_area.draw_circle(position, 4.4, Color(1.0, 0.26, 0.30, 1.0))
	var facing := _get_player_facing()
	var facing_tip := 9.0 * facing
	draw_area.draw_colored_polygon(PackedVector2Array([
		position + Vector2(facing_tip, 0.0),
		position + Vector2(facing_tip - 4.5 * facing, -3.2),
		position + Vector2(facing_tip - 4.5 * facing, 3.2),
	]), Color(1.0, 1.0, 1.0, 0.90))

func _draw_count_badge(position: Vector2, count: int, font: Font) -> void:
	var badge_position := position + Vector2(6.0, -6.0)
	var text := str(mini(count, 99))
	draw_area.draw_circle(badge_position, 5.4, Color(0.02, 0.04, 0.08, 0.96))
	draw_area.draw_circle(badge_position, 5.4, Color(0.84, 0.95, 1.0, 0.82), false, 1.0)
	var text_width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 7).x
	draw_area.draw_string(font, badge_position + Vector2(-text_width * 0.5, 2.5), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 7, Color.WHITE)

func _draw_edge_hint(point_pos: Vector2, tint: Color) -> void:
	_draw_edge_hint_at(_get_edge_hint_position(point_pos), tint)

func _get_edge_hint_position(point_pos: Vector2) -> Vector2:
	return Vector2(
		clampf(point_pos.x, EDGE_HINT_MARGIN, MAP_WIDTH - EDGE_HINT_MARGIN),
		clampf(point_pos.y, EDGE_HINT_MARGIN, MAP_HEIGHT - 30.0)
	)

func _draw_edge_hint_at(edge_pos: Vector2, tint: Color) -> void:
	draw_area.draw_colored_polygon(
		PackedVector2Array([
			edge_pos + Vector2(0.0, -4.0),
			edge_pos + Vector2(4.0, 0.0),
			edge_pos + Vector2(0.0, 4.0),
			edge_pos + Vector2(-4.0, 0.0)
		]),
		Color(tint.r, tint.g, tint.b, 0.72)
	)

func _in_bounds(pos: Vector2) -> bool:
	return pos.x >= 0.0 and pos.x <= MAP_WIDTH and pos.y >= 0.0 and pos.y <= MAP_HEIGHT

func _get_player_facing() -> float:
	if _player and _player.has_method("get"):
		var facing: Variant = _player.get("_facing")
		if facing != null:
			return float(facing)
	return 1.0

func refresh() -> void:
	call_deferred("_find_nodes")

func _on_room_discovered(scene_path: String, _room_id: String) -> void:
	if scene_path != _scene_path:
		return
	_collect_rooms()
	draw_area.queue_redraw()

func _on_room_changed(scene_path: String, _room_id: String, room_name: String) -> void:
	if scene_path != _scene_path:
		return
	_area_name = room_name
	draw_area.queue_redraw()

func _get_help_text() -> String:
	return "%s:显隐  %s/%s:缩放" % [
		KeybindManager.get_display_text("toggle_minimap"),
		KeybindManager.get_display_text("minimap_zoom_in"),
		KeybindManager.get_display_text("minimap_zoom_out")
	]

func _on_bindings_changed() -> void:
	draw_area.tooltip_text = _get_help_text()
	draw_area.queue_redraw()
