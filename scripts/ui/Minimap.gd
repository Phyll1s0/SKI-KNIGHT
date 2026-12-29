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
const RIDER_HALF_HEIGHT := 13.0
const RIDER_MARGIN := Vector2(15, 15)
const _MARKER_LAYOUT := preload("res://scripts/ui/MapMarkerLayout.gd")
const CHART := preload("res://scripts/ui/MountainChart.gd")
const INK := preload("res://scripts/ui/TrailChartInk.gd")
const APPROACH := preload("res://scripts/ui/PassApproach.gd")
const PLACES := preload("res://scripts/ui/ChartPlaces.gd")
const Passes := preload("res://scripts/systems/KnownPasses.gd")
const Pin := preload("res://scripts/ui/BookPin.gd")

var _pin: Sprite2D
var _step := {}
var _retrace := true
var _crossings: Array[Dictionary] = []
var _crossing := {}

var _minimap_scale: float = LOCAL_ZOOM
var _player: Node2D = null
var _points: Array[Dictionary] = []
var _rooms: Array[Dictionary] = []
var _scene_path: String = ""
var _prints := preload("res://scripts/ui/PrintChart.gd").new()
var _survey := preload("res://scripts/ui/TerrainSurvey.gd").new()
var _map: Node
var _marker_refresh := 0.0
var _departure := Vector2.INF
var _visited_from := Vector2.INF
var _on_trail := false
var _last_ink := Vector2.INF
var _ink_room := ""
var _holds := {}

@onready var panel: Panel = $Panel
@onready var draw_area: Control = $Panel/DrawArea
@onready var full_map: FullMap = $FullMap

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	panel.hide()
	panel.visibility_changed.connect(_reserve_corner)
	full_map.map_opened.connect(_stow)
	Input.joy_connection_changed.connect(_on_joy_connection_changed)
	GameManager.game_completed.connect(_stow_for_victory)
	draw_area.draw.connect(_on_draw)
	draw_area.gui_input.connect(_on_chart_input)
	GameManager.room_discovered.connect(_on_room_discovered)
	GameManager.room_changed.connect(_on_room_changed)
	GameManager.destination_changed.connect(_invalidate)
	GameManager.story_flag_changed.connect(_invalidate)
	SkillManager.skill_unlocked.connect(_invalidate)
	call_deferred("_find_nodes")

func _reserve_corner() -> void:
	if panel.is_visible_in_tree():
		panel.add_to_group("pocket_chart")
	elif panel.is_in_group("pocket_chart"):
		panel.remove_from_group("pocket_chart")

func _stow_for_victory() -> void:
	_stow()
	full_map.close_map()

func _stow() -> void:
	_holds.clear()
	panel.hide()

func _hold_source(event: InputEvent) -> int:
	return event.device if event is InputEventJoypadButton or event is InputEventJoypadMotion else -1

func _release_hold(source: int) -> void:
	if _holds.erase(source) and _holds.is_empty():
		_stow()

func _on_joy_connection_changed(device: int, connected: bool) -> void:
	if not connected:
		_release_hold(device)

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_instance_valid(panel):
		_stow()

func _input(event: InputEvent) -> void:
	if event.is_action_released("toggle_minimap"):
		_release_hold(_hold_source(event))

func _unhandled_input(event: InputEvent) -> void:
	if get_tree().has_group("victory_sequence") or InteractionFocus.has_open_panel() \
			or get_tree().paused or SceneManager.is_world_input_blocked():
		return
	if full_map != null and full_map.is_open():
		return
	if event.is_action_pressed("open_map"):
		open_full_map()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("toggle_minimap"):
		_holds[_hold_source(event)] = true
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
	_collect_rooms()
	draw_area.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if not _rooms.is_empty() else Control.CURSOR_ARROW
	_scene_path = _map.scene_file_path
	_survey.collect(_map, _rooms)
	_prints.collect(_map)
	# Chapter pauses can delay a portal's floor snap for several frames.
	for gate in get_tree().get_nodes_in_group("portal"):
		if _map.is_ancestor_of(gate) and gate.has_signal("grounded") and gate.is_physics_processing() \
				and not gate.is_connected("grounded", _collect_map_points):
			gate.connect("grounded", _collect_map_points, CONNECT_ONE_SHOT)
	_collect_map_points()
	_invalidate()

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

func _collect_map_points() -> void:
	_points = PLACES.collect(_map,_survey)

func _point_visible(point: Dictionary) -> bool:
	return PLACES.visible(_scene_path,point,_rooms)

func _survey_position(at: Vector2) -> void:
	# A flight keeps the departure room active, but is not a skiable traverse.
	if is_instance_valid(_player) and (_player.aboard_balloon or _player.is_traversing_depth() or _player._is_dead):
		return
	if _departure == Vector2.INF: _departure = at
	# Ignore the short vertical fall while a new game settles onto snow.
	if _last_ink == Vector2.INF and not GameManager.charted_tracks.has(_scene_path) and absf(at.x-_departure.x)<60:
		return
	var id := GameManager.current_room_id
	if GameManager.current_room_scene != _scene_path or not GameManager.is_room_discovered(_scene_path,id): return
	var cell := (at/GameManager.CHART_CELL).floor()
	if cell == _last_ink and _ink_room == id:
		# Two doors can swap priority inside a single cell. Compare only
		# those doors here, without rebuilding a regional route each frame.
		if not _retrace and _crossings.size() > 1:
			var nearest := Passes.nearest_exit(_crossings, at)
			if nearest != _crossing:
				_place_clasp(nearest)
		return
	GameManager.chart_ground(_scene_path,id,at)
	# Survey the visible landing under a jump, never a lower room behind a deck.
	var landing := _survey.landing_below(id,at)
	if landing.y > at.y + GameManager.CHART_CELL.y:
		GameManager.chart_ground(_scene_path,id,landing)
	_last_ink = cell
	_ink_room = id
	# Even in the same room, new snow can expose a ramp or a nearer exit.
	if not GameManager.atlas_goal.is_empty():
		_invalidate()

func _invalidate(_event = null, _state = null) -> void:
	_retrace = true


func _hang_clasp() -> void:
	_retrace = false
	_crossings.clear()
	if _scene_path == GameManager.current_room_scene:
		_crossings = Passes.next_exits(_scene_path, GameManager.current_room_id, _rooms)
	_place_clasp({} if _crossings.is_empty() else Passes.nearest_exit(_crossings, _player.global_position))


func _place_clasp(crossing: Dictionary) -> void:
	_crossing = crossing
	_step = PLACES.locate_exit(_scene_path, GameManager.current_room_id, _rooms, crossing, _points, _survey)
	if not is_instance_valid(_step.get("node")):
		if is_instance_valid(_pin):
			_pin.hide()
			_pin.queue_free()
			_pin = null
		return
	var door: Node2D = _step.node
	if is_instance_valid(_pin):
		if _pin.get_parent() == door:
			return
		_pin.reparent(door, false)
	else:
		_pin = Sprite2D.new()
		_pin.name = "RouteClasp"
		_pin.texture = Pin.CLASP
		_pin.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		_pin.z_index = 1
		_pin.z_as_relative = false
		_pin.scale = Vector2.ONE * (46.0 / Pin.CLASP.get_height())
		_pin.offset.y = 97.0
		door.add_child(_pin)
	_pin.position = Vector2(56, -134) if door.has_node("RecessedMouth/Lintel") else Vector2(39, -132)


func _process(delta: float) -> void:
	if is_instance_valid(_player) and not get_tree().paused and not SceneManager.is_world_input_blocked():
		if not _rooms.is_empty(): _survey_position(_player.global_position)
		if not _visited_from.is_finite(): _visited_from = _player.global_position
		if absf(_player.global_position.x-_visited_from.x)>=54: _on_trail = true
		if _on_trail and not _player.aboard_balloon and not _player.is_traversing_depth() and not _player._is_dead:
			var stamped := _prints.encounter(_map, GameManager.current_room_id)
			if PLACES.encounter(_scene_path,_player.global_position,_points) or stamped:
				SaveSystem.save_room_progress_only()
				_invalidate()
		if _retrace:
			_hang_clasp()
		if is_instance_valid(_pin):
			var distance: float = _pin.get_parent().global_position.distance_to(_player.global_position)
			_pin.modulate.a = 1.0 - smoothstep(485.0, 670.0, distance)
			_pin.rotation = 0.048 * sin(Time.get_ticks_msec() * 0.0035)
	if not panel.visible:
		return
	if get_tree().paused or SceneManager.is_world_input_blocked() or InteractionFocus.has_open_panel():
		_stow()
		return
	if not is_instance_valid(_map):
		return
	_marker_refresh += delta
	if _marker_refresh >= 1.0:
		_marker_refresh = 0.0
		_collect_map_points()
	draw_area.queue_redraw()

func _on_draw() -> void:
	if not is_instance_valid(_player):
		return
	if _rooms.is_empty():
		_draw_radar_map()
	else:
		_draw_discovered_room_map()

func _draw_radar_map() -> void:
	_draw_survey(PLOT.get_center()-_player.global_position*_minimap_scale,_minimap_scale)

func _overview() -> bool:
	var known := CHART.surveyed(_scene_path, _rooms)
	if known.size()<2: return false
	var links := CHART.paths(known)
	var view := CHART.frame(known, PLOT.size, 1, "", true, links)
	view.origin += PLOT.position
	CHART.stroke(draw_area, links, view, true)
	var rider_at := Vector2.INF
	for room in known:
		var at := view*CHART.station(room)
		draw_area.draw_circle(at,4.7,CHART.ROCK,true,-1,true)
		draw_area.draw_circle(at,3.0,CHART.EDGE,true,-1,true)
		if room.id == GameManager.current_room_id:
			rider_at = at
		elif room.id == GameManager.atlas_room and _scene_path.get_file().get_basename() == GameManager.atlas_goal:
			Pin.paint(draw_area, at, 21.0)
	if rider_at.is_finite(): INK.rider(draw_area,rider_at,_get_player_facing())
	return true

func _draw_discovered_room_map() -> void:
	var approach := APPROACH.at(_map, _player, _survey, _points)
	var kit := APPROACH.aid(_map, _player, _survey, approach) if _step.is_empty() else {}
	var blank: bool = GameManager.charted_tracks.get(_scene_path, {}).is_empty()
	if not approach.is_empty() and _step.is_empty() and _prints.known(GameManager.current_room_id).is_empty() \
			and (is_equal_approx(_minimap_scale, LOCAL_ZOOM) or blank):
		APPROACH.paint(draw_area, approach, _survey, PLOT, _get_player_facing(), true, Vector2.ZERO, 1.0, kit)
		return
	if blank:
		INK.rider(draw_area,PLOT.get_center(),_get_player_facing())
		return
	if is_equal_approx(_minimap_scale,SCALE_MIN) and _overview(): return
	var transform := _get_room_map_transform()
	if transform.is_empty():
		return
	_draw_survey(transform.offset,transform.scale,kit)

func _draw_survey(offset: Vector2, scale: float, kit := {}) -> void:
	var skier := _rider_anchor(offset,scale)
	var trails := INK.terrain(draw_area,_survey,offset,scale,PLOT,_scene_path,GameManager.current_room_id,true,skier)
	var boot := Vector2.INF
	if _player is CharacterBody2D and _player.is_on_floor():
		boot = _player.global_position + Vector2.DOWN * 24
	_prints.trace(draw_area, GameManager.current_room_id, boot, offset, scale, PLOT, trails)
	_draw_markers(_survey_markers(offset, scale, trails, kit))

func _survey_markers(offset: Vector2, scale: float, trails: Array, kit := {}) -> Array[Dictionary]:
	var markers: Array[Dictionary] = []
	for point in _points:
		if not _point_visible(point): continue
		var mark := PLACES.marker(point,offset,scale,true)
		if PLOT.has_point(mark.toe): markers.append(mark)
	# Resolve the clasp among real door markers before adding non-door icons.
	PLACES.guide(markers, _step, offset, scale, PLOT)
	APPROACH.offer_aid(markers, kit, offset, scale, PLOT, true)
	if _step.is_empty():
		PLACES.shutters(markers, _survey, offset, scale, PLOT, true)
	_prints.add_markers(markers, GameManager.current_room_id, offset, scale, PLOT, true)
	markers.append({"anchor":_rider_anchor(offset,scale),"kind":"player","draw_kind":"player","priority":100,"locked":true})
	var placed := _MARKER_LAYOUT.layout(markers,PLOT.grow(-13),26.0,6.0,trails)
	return placed

func _rider_anchor(offset: Vector2, scale: float) -> Vector2:
	# The small portrait has a fixed size. Keep its skis on the same
	# snow as the world-space boots, even at maximum magnification.
	return offset + (_player.global_position + Vector2.DOWN * 24) * scale - Vector2.DOWN * RIDER_HALF_HEIGHT

func _get_room_map_transform() -> Dictionary:
	if _rooms.is_empty():
		return {}
	var map_bounds := Rect2()
	for room in _rooms:
		# The existence of a sealed interior must not zoom the surface survey out.
		if not GameManager.chart_has_room(_scene_path,room.id):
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
	var tram := Rect2()
	# Keep the overhead line, its hooks and the moving deck inside the frame.
	var stops := PLOT.grow_individual(-16, -40, -16, -16)
	if _minimap_scale <= LOCAL_ZOOM:
		# A return car may be just to one side of the end of a shelf.
		# Ease both stops into view before the skier steps onto it.
		var boot := focus + Vector2.DOWN * 24
		var closest := 180.0
		for shaft in _survey.known_winches(_scene_path, GameManager.current_room_id):
			if not is_equal_approx(shaft[0].x, shaft[1].x):
				var at := Geometry2D.get_closest_point_to_segment(boot, shaft[0], shaft[1])
				var distance := boot.distance_to(at)
				if distance < closest:
					closest = distance
					tram = Rect2(boot, Vector2.ZERO).expand(shaft[0]).expand(shaft[1])
				continue
			var dx := absf(focus.x - shaft[0].x)
			var weight := 1.0 - smoothstep(half_view.x * 0.64, half_view.x, dx)
			floors = floors.lerp(Vector2(minf(floors.x, shaft[1].y), maxf(floors.y, shaft[0].y)), weight)
	if _minimap_scale <= LOCAL_ZOOM and floors.y > floors.x:
		draw_scale = minf(draw_scale, (content_size.y-44.0)/(floors.y-floors.x))
	if tram.size.x > 0:
		var fit := stops.size / tram.size.max(Vector2.ONE)
		draw_scale = minf(draw_scale, minf(fit.x, fit.y))
	half_view = content_size*0.5/draw_scale
	focus.y = (floors.x+floors.y)*0.5
	for axis in range(2):
		if map_bounds.size[axis] > 2.0 * half_view[axis]:
			center[axis] = clampf(focus[axis], map_bounds.position[axis] + half_view[axis], map_bounds.end[axis] - half_view[axis])
	# At the end of a ridge, or above a deep drop, shift the paper just
	# enough to fit the skier. Clamping only the icon puts it on a lower run.
	var offset := content_center - center * draw_scale
	var anchor := _rider_anchor(offset, draw_scale)
	offset += anchor.clamp(PLOT.position + RIDER_MARGIN, PLOT.end - RIDER_MARGIN) - anchor
	if tram.size.x > 0:
		offset = offset.clamp(stops.position - tram.position * draw_scale, stops.end - tram.end * draw_scale)
	return {
		"offset": offset,
		"scale": draw_scale,
	}

func _world_to_room_map(world_position: Vector2, transform: Dictionary) -> Vector2:
	return transform["offset"] + world_position * float(transform["scale"])

func _get_pathfinding_preview_rooms() -> Array[Dictionary]:
	var target_ids: Dictionary = {}
	for room in _rooms:
		var room_id := String(room.get("id", ""))
		if not GameManager.chart_has_room(_scene_path, room_id):
			continue
		for exit_data in room.get("exits", []):
			if not exit_data is Dictionary or exit_data.has("destination_scene") or CHART.unseen_secret(_scene_path,exit_data):
				continue
			var target_id := String(exit_data.get("target_room", ""))
			if not GameManager.chart_has_room(_scene_path, target_id):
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

func _draw_markers(placed: Array[Dictionary]) -> void:
	for mark in placed:
		if mark.has("impression"):
			_prints.leader(draw_area, mark, true)
		elif mark.position.distance_to(mark.anchor)>6 and mark.kind!="player":
			draw_area.draw_line(mark.toe,mark.position,INK.FADED,1.1,true)
	for i in range(placed.size()-1,-1,-1):
		var mark := placed[i]
		if mark.kind=="player": INK.rider(draw_area,mark.position,_get_player_facing(),0.88)
		elif mark.has("aid"): APPROACH.paint_aid(draw_area, mark.aid, mark.position, true)
		elif mark.has("impression"): _prints.symbol(draw_area, mark.impression, mark.position, 20)
		elif mark.get("guided", false): Pin.paint(draw_area, mark.position, 25.0)
		else: INK.landmark(draw_area,mark,mark.position,21.0)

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

func _on_room_changed(scene_path: String, _room_id: String, _room_name: String) -> void:
	if scene_path != _scene_path:
		return
	_invalidate()
	draw_area.queue_redraw()
