extends CanvasLayer
# Player-local terrain profile; the atlas uses the same world-space survey.

const MINIMAP_ICON_DRAW_SIZE := Vector2(16.0, 16.0)
const MAP_WIDTH := 252.0
const MAP_HEIGHT := 146.0
const PLOT := Rect2(12,12,MAP_WIDTH-24,MAP_HEIGHT-24)
const MARKER_GAP := 20.0
const SCALE_MIN := 0.04
const SCALE_MAX := 0.14
const SCALE_STEP := 0.01
const LOCAL_ZOOM := 0.06
const LOCAL_WIDTH := 1240.0
const _MARKER_LAYOUT := preload("res://scripts/ui/MapMarkerLayout.gd")
const CHART := preload("res://scripts/ui/MountainChart.gd")
const INK := preload("res://scripts/ui/TrailChartInk.gd")
const TRAIL_SPACING := 18.0
const TRAIL_LIMIT := 16

var _minimap_scale: float = LOCAL_ZOOM
var _player: Node2D = null
var _points: Array[Dictionary] = []
var _enemies: Array[Node2D] = []
var _rooms: Array[Dictionary] = []
var _area_name: String = ""
var _scene_path: String = ""
var _ski_track := PackedVector2Array()
var _survey := preload("res://scripts/ui/TerrainSurvey.gd").new()
var _map: Node
var _marker_refresh := 0.0
var _departure := Vector2.INF
var _last_ink := Vector2.INF
var _ink_room := ""

@onready var panel: Panel = $Panel
@onready var draw_area: Control = $Panel/DrawArea
@onready var full_map: FullMap = $FullMap

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	panel.hide()
	full_map.map_opened.connect(_stow)
	_survey.measure_relief = true
	draw_area.draw.connect(_on_draw)
	draw_area.gui_input.connect(_on_chart_input)
	draw_area.tooltip_text = _get_help_text()
	KeybindManager.bindings_changed.connect(_on_bindings_changed)
	GameManager.room_discovered.connect(_on_room_discovered)
	GameManager.room_changed.connect(_on_room_changed)
	call_deferred("_find_nodes")

func _stow() -> void:
	panel.hide()
	_ski_track.clear()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_instance_valid(panel):
		_stow()

func _input(event: InputEvent) -> void:
	if event.is_action_released("toggle_minimap"):
		_stow()

func _unhandled_input(event: InputEvent) -> void:
	if InteractionFocus.has_open_panel() or get_tree().paused or SceneManager.is_world_input_blocked():
		return
	if full_map != null and full_map.is_open():
		return
	if event.is_action_pressed("open_map"):
		open_full_map()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("toggle_minimap"):
		if not panel.visible:
			panel.show()
			_marker_refresh = 1.0
			draw_area.queue_redraw()
		get_viewport().set_input_as_handled()
	elif panel.visible and event.is_action_pressed("minimap_zoom_in"):
		_zoom_by(SCALE_STEP)
		get_viewport().set_input_as_handled()
	elif panel.visible and event.is_action_pressed("minimap_zoom_out"):
		_zoom_by(-SCALE_STEP)
		get_viewport().set_input_as_handled()

func open_full_map() -> void:
	if full_map != null:
		full_map.open_map()

func _zoom_by(step: float) -> void:
	_minimap_scale = clampf(_minimap_scale+step,SCALE_MIN,SCALE_MAX)
	draw_area.queue_redraw()

func _on_chart_input(event: InputEvent) -> void:
	if not panel.visible or not event is InputEventMouseButton or not event.pressed:
		return
	if get_tree().paused or InteractionFocus.has_open_panel() or SceneManager.is_world_input_blocked():
		return
	match event.button_index:
		MOUSE_BUTTON_LEFT:
			if _rooms.is_empty():
				return
			open_full_map()
		MOUSE_BUTTON_WHEEL_UP: _zoom_by(SCALE_STEP)
		MOUSE_BUTTON_WHEEL_DOWN: _zoom_by(-SCALE_STEP)
		_: return
	draw_area.accept_event()

func _find_nodes() -> void:
	_map = get_parent()
	while _map != null and not _map.has_node("Player"):
		_map = _map.get_parent()
	if _map == null:
		return
	_player = _map.get_node("Player")
	_collect_map_points()
	_collect_enemies()
	_collect_rooms()
	draw_area.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if not _rooms.is_empty() else Control.CURSOR_ARROW
	_collect_area_name()
	draw_area.tooltip_text = _get_help_text()
	_survey.collect(_map, _rooms)

func _collect_area_name() -> void:
	var scene := _map
	_scene_path = scene.scene_file_path if scene else ""
	if GameManager.current_room_scene == _scene_path and not GameManager.current_room_name.is_empty():
		_area_name = GameManager.current_room_name
	else:
		_area_name = scene.name if scene else ""

func _collect_rooms() -> void:
	_rooms.clear()
	for node in get_tree().get_nodes_in_group("map_room"):
		if _map.is_ancestor_of(node) and node.has_method("get_room_data"):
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
		if node is Node2D and _map.is_ancestor_of(node) and node.is_visible_in_tree():
			_enemies.append(node as Node2D)

func _collect_map_points() -> void:
	_points.clear()
	for data in [
		["savepoint", "savepoint", 78],
		["portal", "portal", 75],
		["supply_point", "supply", 66],
		["shop", "shop", 72],
		["world_interaction", "repair", 62],
		["hidden_cache", "cache", 54],
		["room_shortcut", "shortcut", 64],
		["equipment_pickup", "equipment", 48],
		["skill_pickup", "skill", 50],
		["story_point", "story", 44],
	]:
		for node: Node2D in get_tree().get_nodes_in_group(data[0]):
			if _map.is_ancestor_of(node) and node.is_visible_in_tree():
				_points.append({"node":node, "pos":node.global_position, "kind":data[1], "priority":data[2]})

func _point_visible(point: Dictionary) -> bool:
	var node: Node2D = point.node if is_instance_valid(point.node) else null
	if node == null or not node.is_visible_in_tree():
		return false
	match point.kind:
		"cache": return not node._opened
		"repair": return not node.is_completed()
	return true

func _survey_position(at: Vector2) -> void:
	if _departure == Vector2.INF: _departure = at
	# Ignore the short vertical fall while a new game settles onto snow.
	if _last_ink == Vector2.INF and not GameManager.charted_tracks.has(_scene_path) and absf(at.x-_departure.x)<60:
		return
	var id := GameManager.current_room_id
	if GameManager.current_room_scene != _scene_path or not GameManager.is_room_discovered(_scene_path,id): return
	var cell := (at/GameManager.CHART_CELL).floor()
	if cell == _last_ink and _ink_room == id: return
	GameManager.chart_ground(_scene_path,id,at)
	_last_ink = cell
	_ink_room = id

func _process(delta: float) -> void:
	if is_instance_valid(_player) and not _rooms.is_empty() and not get_tree().paused and not SceneManager.is_world_input_blocked():
		_survey_position(_player.global_position)
	if not panel.visible:
		return
	if get_tree().paused or SceneManager.is_world_input_blocked() or InteractionFocus.has_open_panel():
		_stow()
		return
	if not is_instance_valid(_map):
		return
	if is_instance_valid(_player):
		_record_track(_player.global_position)
	_marker_refresh += delta
	if _marker_refresh >= 1.0:
		_marker_refresh = 0.0
		_collect_enemies()
		_collect_map_points()
	draw_area.queue_redraw()

func _record_track(at: Vector2) -> void:
	if not _ski_track.is_empty():
		var distance := at.distance_to(_ski_track[-1])
		if distance < TRAIL_SPACING:
			return
		if distance > 145.0:
			_ski_track.clear()
	_ski_track.append(at)
	if _ski_track.size() > TRAIL_LIMIT:
		_ski_track.remove_at(0)

func _ink_ground(offset: Vector2, scale: float) -> void:
	INK.terrain(draw_area,_survey,offset,scale,PLOT,_scene_path,GameManager.current_room_id)
	for i in range(1,_ski_track.size()):
		if not _rooms.is_empty() and (not _is_position_in_discovered_room(_ski_track[i-1]) or not _is_position_in_discovered_room(_ski_track[i])):
			continue
		var a := offset + _ski_track[i-1]*scale
		var b := offset + _ski_track[i]*scale
		if i%2 == 0 and PLOT.has_point(a) and PLOT.has_point(b):
			var pigment := INK.TRAIL
			pigment.a *= float(i)/_ski_track.size()
			draw_area.draw_line(a,b,pigment,2.0,true)

func _on_draw() -> void:
	if not is_instance_valid(_player):
		return
	if _rooms.is_empty():
		_draw_radar_map()
	else:
		_draw_discovered_room_map()

func _draw_radar_map() -> void:
	var origin := _player.global_position
	var cx := MAP_WIDTH * 0.5
	var cy := MAP_HEIGHT * 0.5
	var markers: Array[Dictionary] = []
	var edge_hints := {}
	_ink_ground(Vector2(cx,cy)-origin*_minimap_scale,_minimap_scale)
	for enemy: Node2D in _enemies:
		if not is_instance_valid(enemy):
			continue
		var enemy_pos := Vector2(cx, cy) + (enemy.global_position - origin) * _minimap_scale
		if PLOT.has_point(enemy_pos):
			markers.append({
				"anchor": enemy_pos, "kind": "enemy", "draw_kind": "enemy",
				"priority": 20, "color": Color(1.0, 0.45, 0.1, 0.82),
			})

	for point: Dictionary in _points:
		if not _point_visible(point):
			continue
		var point_pos: Vector2 = Vector2(cx, cy) + (point["pos"] - origin) * _minimap_scale
		if not PLOT.has_point(point_pos):
			var delta := point_pos-PLOT.get_center()
			var side := ("right" if delta.x>0 else "left") if absf(delta.x/PLOT.size.x)>absf(delta.y/PLOT.size.y) else ("down" if delta.y>0 else "up")
			var distance := delta.length_squared()
			if not edge_hints.has(side) or distance < edge_hints[side].distance:
				var span := _survey.clip_interval(PLOT.get_center(),point_pos,PLOT.grow(-8))
				edge_hints[side] = {"kind":"edge_"+side, "draw_kind":"bearing","priority":40,"distance":distance,
					"dir":delta.normalized(),"anchor":PLOT.get_center().lerp(point_pos,span.y)}
			continue
		markers.append({
			"anchor": point_pos, "kind": String(point.get("kind", "point")),
			"draw_kind": "point", "priority": int(point.get("priority", 40)),
			"point": point,
		})
	for hint: Dictionary in edge_hints.values():
		markers.append(hint)
	markers.append({
		"anchor": Vector2(cx, cy), "kind": "player", "draw_kind": "player",
		"priority": 100, "locked": true,
	})
	_draw_markers(markers)

func _overview() -> bool:
	var known: Array[Dictionary] = []
	for room in _rooms:
		if GameManager.chart_has_room(_scene_path,room.id): known.append(room)
	if known.size()<2: return false
	var view := CHART.frame(known,PLOT.size,1,"",true)
	view.origin += PLOT.position
	CHART.stroke(draw_area,CHART.paths(known),view,[],true)
	for room in known:
		var at := view*CHART.station(room)
		draw_area.draw_circle(at,4.7,CHART.ROCK,true,-1,true)
		draw_area.draw_circle(at,3.0,CHART.EDGE,true,-1,true)
		if room.id == GameManager.current_room_id:
			INK.rider(draw_area,at,_get_player_facing())
	return true

func _draw_discovered_room_map() -> void:
	if not GameManager.charted_tracks.has(_scene_path):
		INK.rider(draw_area,PLOT.get_center(),_get_player_facing())
		return
	if is_equal_approx(_minimap_scale,SCALE_MIN) and _overview(): return
	var transform := _get_room_map_transform()
	if transform.is_empty():
		return
	var content_rect := PLOT
	var markers: Array[Dictionary] = []
	if SnowOathManager.reveals_unknown_requirements():
		for preview_room in _get_pathfinding_preview_rooms():
			var preview_rect: Rect2 = preview_room.get("rect", Rect2())
			var preview_top_left := _world_to_room_map(preview_rect.position, transform)
			var preview_bottom_right := _world_to_room_map(preview_rect.end, transform)
			var preview_draw_rect := Rect2(preview_top_left, preview_bottom_right - preview_top_left)
			var glimpse := content_rect.intersection(preview_draw_rect)
			if glimpse.has_area():
				draw_area.draw_rect(glimpse,Color("#71918819"))
				for side in [Vector2.RIGHT,Vector2.DOWN]:
					draw_area.draw_line(glimpse.position,glimpse.position+side*minf(9.0,glimpse.size.dot(side)),INK.FADED,1.1,true)
	_ink_ground(transform.offset,transform.scale)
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
		_draw_room_exits(room, transform, markers, content_rect)

	var current_room := _get_current_room_data()
	for enemy: Node2D in _enemies:
		if not is_instance_valid(enemy) or current_room.is_empty():
			continue
		var current_rect: Rect2 = current_room.get("rect", Rect2())
		if not current_rect.has_point(enemy.global_position) or not GameManager.chart_shows(_scene_path,current_room.id,enemy.global_position):
			continue
		var enemy_pos := _world_to_room_map(enemy.global_position, transform)
		if content_rect.has_point(enemy_pos):
			markers.append({
				"anchor": enemy_pos, "kind": "enemy", "draw_kind": "enemy",
				"priority": 20, "color": Color(1.0, 0.45, 0.12, 0.82),
			})

	for point in _points:
		if not _point_visible(point):
			continue
		var world_position: Vector2 = point["pos"]
		if not GameManager.chart_shows(_scene_path,_survey.room_at(world_position),world_position):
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
	_draw_markers(markers)

func _get_room_map_transform() -> Dictionary:
	if _rooms.is_empty():
		return {}
	var map_bounds := Rect2()
	for room in _rooms:
		# The existence of a sealed interior must not zoom the surface survey out.
		if (String(room.id).begins_with("rescue_") or room.id=="star_vault") and not GameManager.chart_has_room(_scene_path,room.id):
			continue
		map_bounds = map_bounds.merge(room.rect) if map_bounds.has_area() else room.rect
	if map_bounds.size.x <= 0.0 or map_bounds.size.y <= 0.0:
		return {}
	var content_size := PLOT.size
	var fit_scale := minf(content_size.x / map_bounds.size.x, content_size.y / map_bounds.size.y)
	var width := LOCAL_WIDTH
	var current := _get_current_room_data()
	if not current.is_empty():
		width = clampf(current.rect.size.x*1.35,920.0,LOCAL_WIDTH)
	var local_scale := maxf(fit_scale, content_size.x / width)
	var draw_scale := lerpf(fit_scale, local_scale, inverse_lerp(SCALE_MIN, LOCAL_ZOOM, _minimap_scale)) if _minimap_scale <= LOCAL_ZOOM else local_scale * _minimap_scale / LOCAL_ZOOM
	var content_center := PLOT.get_center()
	var half_view := content_size * 0.5 / draw_scale
	var center := map_bounds.get_center()
	var focus := _player.global_position
	var reach := half_view.y*1.65
	if _minimap_scale <= LOCAL_ZOOM:
		reach = maxf(reach, 660.0)
	var floors := _survey.local_floor_span(focus, reach, _scene_path)
	if _minimap_scale <= LOCAL_ZOOM and floors.y > floors.x:
		draw_scale = minf(draw_scale, (content_size.y-44.0)/(floors.y-floors.x))
		half_view = content_size*0.5/draw_scale
	focus.y = (floors.x+floors.y)*0.5
	for axis in range(2):
		if map_bounds.size[axis] > 2.0 * half_view[axis]:
			center[axis] = clampf(focus[axis], map_bounds.position[axis] + half_view[axis], map_bounds.end[axis] - half_view[axis])
	return {
		"offset": content_center - center * draw_scale,
		"scale": draw_scale,
	}

func _world_to_room_map(world_position: Vector2, transform: Dictionary) -> Vector2:
	return transform["offset"] + world_position * float(transform["scale"])

func _draw_room_exits(room: Dictionary, transform: Dictionary, markers: Array[Dictionary], content_rect: Rect2) -> void:
	var nearest_hint := {}
	var nearest_distance := INF
	for exit_data in room.get("exits", []):
		if not exit_data is Dictionary:
			continue
		var world_position: Vector2 = exit_data.get("position", Vector2.ZERO)
		if not GameManager.chart_shows(_scene_path,room.id,world_position) and not SnowOathManager.reveals_unknown_requirements(): continue
		var exit_pos := _world_to_room_map(world_position, transform)
		var target_scene := String(exit_data.get("destination_scene",_scene_path))
		var target_discovered := GameManager.is_room_discovered(target_scene,exit_data.target_room)
		if not content_rect.has_point(exit_pos):
			if room.id == GameManager.current_room_id and not target_discovered:
				var player_pos := _world_to_room_map(_player.global_position, transform)
				var distance := exit_pos.distance_to(player_pos)
				if distance < nearest_distance:
					nearest_distance = distance
					var inner := content_rect.grow(-9)
					var direction := player_pos.direction_to(exit_pos)
					var hit := _survey.clip_interval(player_pos,exit_pos,inner)
					nearest_hint = {"anchor":player_pos.lerp(exit_pos,clampf(hit.y,0,1)).clamp(inner.position,inner.end),
						"kind":"bearing", "draw_kind":"bearing", "dir":direction, "priority":59}
			continue
		var direction := String(exit_data.get("direction", "right"))
		var kind := String(exit_data.get("kind", "main"))
		var unlock_flag := String(exit_data.get("unlock_flag", ""))
		var shortcut_unlocked := unlock_flag.is_empty() or GameManager.has_story_flag(unlock_flag)
		var dir: Vector2 = {"left":Vector2.LEFT,"up":Vector2.UP,"down":Vector2.DOWN}.get(direction,Vector2.RIGHT)
		if kind=="portal" and exit_data.has("destination_scene") and shortcut_unlocked:
			markers.append({"anchor":exit_pos,"kind":"portal","draw_kind":"point","priority":75})
			continue
		if exit_data.has("passage_peer") and target_discovered:
			var sealed := CHART.locked(exit_data)
			markers.append({"anchor":exit_pos,"kind":"lock" if sealed else "portal","draw_kind":"point","priority":81})
			continue
		if (target_discovered and shortcut_unlocked) or (kind == "portal" and not exit_data.has("destination_scene")):
			var nib := dir.orthogonal()*3.2
			draw_area.draw_line(exit_pos-nib,exit_pos+nib,INK.CABLE if kind=="shortcut" else INK.FADED,1.6,true)
			continue
		var locked := not shortcut_unlocked
		markers.append({
			"anchor":exit_pos, "kind":"lock" if locked else "exit_"+direction,
			"draw_kind":"lock" if locked else "unknown_exit", "dir":dir,"priority":58,
		})
	if not nearest_hint.is_empty():
		markers.append(nearest_hint)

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
	return GameManager.is_room_discovered(_scene_path, _survey.room_at(world_position))

func _get_current_room_data() -> Dictionary:
	for room in _rooms:
		if String(room.get("id", "")) == GameManager.current_room_id:
			return room
	return {}

func _draw_markers(markers: Array[Dictionary]) -> void:
	var placed := _MARKER_LAYOUT.layout(markers,PLOT.grow(-8.0),MARKER_GAP,9.0)
	# Draw ink leaders first; the rider always sits above them at its true location.
	for mark in placed:
		if mark.position.distance_to(mark.anchor)>4.0:
			draw_area.draw_line(mark.anchor,mark.position,Color("#78908a"),1.1,true)
	for i in range(placed.size()-1,-1,-1):
		var mark := placed[i]
		var p: Vector2 = mark.position
		match String(mark.draw_kind):
			"player":
				INK.rider(draw_area,p,_get_player_facing())
			"enemy":
				draw_area.draw_circle(p,4.5,INK.PAPER,true,-1,true)
				draw_area.draw_colored_polygon(PackedVector2Array([p+Vector2(0,-3.6),p+Vector2(3.7,2.6),p+Vector2(-3.7,2.6)]),Color("#e6a3b6"))
			"bearing","unknown_exit":
				INK.fork(draw_area,p,mark.dir,mark.draw_kind=="bearing")
			"lock":
				INK.glyph(draw_area,"lock",p)
			_:
				INK.glyph(draw_area,mark.kind,p)
		if int(mark.get("count",1))>1 and mark.draw_kind!="player":
			draw_area.draw_circle(p+Vector2(6,-6),2.7,INK.PAPER,true,-1,true)
			draw_area.draw_circle(p+Vector2(6,-6),1.8,INK.INK,true,-1,true)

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
	draw_area.tooltip_text = _get_help_text()
	draw_area.queue_redraw()

func _get_help_text() -> String:
	return "%s  ·  %s 全图  ·  按住 %s 看图  ·  %s/%s 缩放" % [
		_area_name, KeybindManager.get_display_text("open_map"),
		KeybindManager.get_display_text("toggle_minimap"),
		KeybindManager.get_display_text("minimap_zoom_in"),
		KeybindManager.get_display_text("minimap_zoom_out")
	]

func _on_bindings_changed() -> void:
	draw_area.tooltip_text = _get_help_text()
	draw_area.queue_redraw()
