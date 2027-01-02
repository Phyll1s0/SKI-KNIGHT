extends Control

signal dismissed
signal records_requested
const UI := preload("res://scripts/ui/SummitUI.gd")
const Traverse := preload("res://scripts/systems/TraverseGuide.gd")
const Route := preload("res://scripts/systems/MountainRoute.gd")
const Journey := preload("res://scripts/ui/JourneySketch.gd")
const Plot := preload("res://scripts/ui/SlopeSketch.gd")
const NIGHT := preload("res://assets/generated/backgrounds/survey_night.webp")
const ACTS := ["山中", "第一幕", "第二幕", "第三幕", "第四幕", "第五幕"]
const KEYS := {
	"wind": "jump", "flag": "jump", "lift": "jump", "turn": "",
	"savepoint": "", "cave": "interact", "work": "interact", "lamp": "interact",
	"balloon": "interact", "boss": "interact",
}
const WALK := ["DoorPortal", "ReturnToPass", "PortalToGlacier", "PortalToBlizzard", "PortalToIceCave"]
const DEEP := Color("#112431")
const GOLD := Color("#ffda95")
const MIST := Color("#bfd6de")
const RESET := Rect2(1042, 540, 143, 52)
const SLOPE := Rect2(714, 52, 115, 56)
const TRIP := Rect2(826, 52, 127, 56)
const SHELF := Rect2(958, 52, 139, 56)
const CLOSE := Rect2(1124, 52, 62, 56)

var chart := Journey.new()
var plot := Plot.new()
var step := {}
var heading := ""
var location := ""
var _trip_name := "本幕"
var has_records := false
var _down := ""
var _hover := ""
var _grab := false
var _origin := Vector2.ZERO
var _last := Vector2.ZERO


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hide()
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(plot)
	plot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plot.clip_contents = true
	plot.position = Vector2(62, 140)
	plot.size = Vector2(1156, 363)
	add_child(chart)
	chart.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chart.position = plot.position
	chart.size = plot.size
	chart.hide()
	KeybindManager.prompt_changed.connect(queue_redraw)
	mouse_exited.connect(_clear_pointer)


func prepare(world, player: Vector2, facing: float, survey, sites: Array[Dictionary], records: bool) -> void:
	var scene: String = world.scene_file_path.get_file().get_basename()
	var act := Route.chapter(scene)
	var zone: String = GameManager.AREA_NAMES.get(scene, "山中")
	var ridge: bool = world.has_method("survey_routes")
	var here := GameManager.current_room_id if world.scene_file_path == GameManager.current_room_scene else ""
	has_records = records
	heading = ACTS[act] + "   " + zone
	location = GameManager.current_room_name if not here.is_empty() else zone
	if ridge and is_instance_valid(world.active):
		location = world.active.route.name
		here = world.active.route.id
	if location == zone:
		heading = ACTS[act]
	step = Route.current(world, player, here)
	var signs := [] if ridge else Traverse.signs(world)
	_trip_name = "本幕"
	if scene in ["PackTraverse", "NorthTraverse"]:
		_trip_name = "山口"
		heading = zone
		chart.prepare_saddle(world, signs, player + Vector2.DOWN * 24, step)
	else:
		chart.prepare(act, scene, here, ridge, ridge and world.examined.has(here))
	chart.hide()
	plot.show()
	if step.has("flight"): location = "测风气球"
	plot.prepare(survey, player + Vector2.DOWN * 24, facing, here, ridge, step, act, sites)
	if ridge and is_instance_valid(world.active):
		plot.mark_trails(world.active)
	elif not ridge:
		plot.match_door(world)
		if scene == "TestMap" and not here.begins_with("rescue_"):
			plot.mark_foothills(world)
		elif scene == "GlacierMaze" and here in ["melt_camp", "three_ice_tongues", "glacier_weighhouse", "weigh_east_flume", "weigh_west_flume"]:
			plot.mark_moraine(world)
		var trail: Node2D = world.get_node_or_null("EastCirque/PawTrail" if scene == "GlacierMaze" else "PawTrail")
		if trail: plot.mark_paw(trail)
		if world.has_node("RescuePassage"):
			plot.mark_passage(world.get_node("RescuePassage"))
		if world.has_node("ParcelSled") and world.has_node("SurveyStall"):
			plot.mark_village(world)
		plot.mark_signs(signs)
	plot.offer_arrival(Route.arrival(step, act))
	_clear_pointer()
	_down = ""
	_grab = false
	show()
	queue_redraw()


func _overview(active: bool, play := true) -> void:
	if chart.places.is_empty():
		return
	chart.visible = active
	plot.visible = not active
	_grab = false
	_down = ""
	_clear_pointer()
	if active:
		chart.select(chart.course[chart.stage])
	if play: SoundManager.play_page()


func _clear_pointer() -> void:
	_hover = ""
	plot.hover = -1
	plot.queue_redraw()
	chart.hover = -1
	chart.queue_redraw()
	mouse_default_cursor_shape = Control.CURSOR_ARROW
	queue_redraw()


func _bearing() -> String:
	if chart.visible:
		return chart.section
	if plot.selected < 0 and step.is_empty(): return "附近"
	if plot.selected >= 0 and plot.selected == plot.arrival:
		if step.get("symbol") == "savepoint": return "到营地后"
		if step.has("crossing"): return "穿行后"
		if step.get("symbol") == "post_jump": return "起跳后"
		return "落地后" if step.get("symbol") == "balloon" else "进门后"
	if plot.selected < 0 and step.has("flight"): return "飞往"
	if plot.selected >= 0 and plot.reading().kind == "wind_reel": return "这里起跳"
	var aim: Vector2 = plot.reading().pos if plot.selected >= 0 else plot.goal.get("approach", plot.goal.at)
	var gap := aim - plot.boot
	if absf(gap.x) <= 103:
		if absf(gap.y) <= 80:
			return "就在身旁"
		return "上方" if gap.y < 0 else "下方"
	var side := "向左" if gap.x < 0 else "向右"
	if absf(gap.y) > 138 and absf(gap.x) < 1140:
		side += "上" if gap.y < 0 else "下"
	return side


func _action() -> String:
	if chart.visible: return ""
	if plot.selected >= 0:
		var hint: String = plot.reading().action
		if hint == "brake_jump":
			return KeybindManager.get_prompt_text("brake") + " + " + KeybindManager.get_prompt_text("jump")
		return KeybindManager.get_prompt_text(hint) if not hint.is_empty() else ""
	if step.is_empty() or step.key in WALK:
		return ""
	var action: String = step.get("action", KEYS.get(step.symbol, ""))
	if step.key in ["IceLynxBoss", "FrozenGuardBoss"]:
		action = "attack"
	if action.is_empty():
		return ""
	if step.get("boarding") == "矮台下":
		return KeybindManager.get_prompt_text("brake") + " + " + KeybindManager.get_prompt_text("jump")
	return KeybindManager.get_prompt_text(action)


func _type(line: String, p: Vector2, px: int, color: Color, max_width := 1060, title := false) -> float:
	var font := UI.title_face(line) if title else UI.PRINT_FACE
	var width := font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	if width > max_width:
		px = maxi(18, floori(px * max_width / width))
		width = font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	draw_string_outline(font, p, line, HORIZONTAL_ALIGNMENT_LEFT, max_width, px, 6, Color("#081822aa"))
	draw_string(font, p, line, HORIZONTAL_ALIGNMENT_LEFT, max_width, px, color)
	return width


func _button(key: String, label: String, box: Rect2, px := 24) -> void:
	var hot := key == _hover or key == _down or (
			(key == "trip" and chart.visible) or (key == "slope" and not chart.visible))
	var length := UI.PRINT_FACE.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var mid := box.get_center()
	_type(label, (mid + Vector2(-length * 0.5, px * 0.34)).round(), px, GOLD if hot else MIST)
	if hot:
		draw_line(mid + Vector2(-length * 0.43, 22), mid + Vector2(length * 0.43, 22), GOLD, 1.5, true)


func _draw() -> void:
	draw_texture_rect(NIGHT, Rect2(Vector2.ZERO, size), false)
	draw_rect(Rect2(Vector2.ZERO, size), Color("#11263c33"))
	_type(heading, Vector2(93, 62), 22, GOLD)
	_type(location, Vector2(90, 115), 45, UI.IVORY, 665, true)
	if not chart.places.is_empty():
		_button("slope", "附近", SLOPE)
		_button("trip", _trip_name, TRIP)
	if has_records:
		_button("shelf", "探索足迹", SHELF)
		draw_line(Vector2(1105, 63), Vector2(1105, 98), Color("#ffdb9755"), 1.0)
	_button("close", "×", CLOSE, 35)
	var base := Color("#0b1b28be")
	var clear := Color("#0b1b2800")
	draw_polygon(PackedVector2Array([Vector2(0,444), Vector2(size.x,444), size, Vector2(0,size.y)]),
			PackedColorArray([clear, clear, base, base]))
	draw_line(Vector2(91, 523), Vector2(1187, 523), Color("#b7d3dd57"), 1.2)
	if _moved() or plot.visible and plot.selected >= 0:
		_button("reset", "回到身边" if _moved() else "回到目标", RESET, 23)
	var showing := plot.reading() if plot.selected >= 0 else step
	var headline: String = showing.get("title", "沿途的风景")
	if plot.selected < 0 and not chart.visible and step.has("approach"):
		headline = "起跳处" if step.boarding in ["矮台下", "风柱"] else step.boarding
	var bearing := _bearing()
	var width := _type(bearing, Vector2(92, 577), 30, GOLD)
	draw_circle(Vector2(111 + width, 565), 3, GOLD, true, -1, true)
	_type(chart.label if chart.visible else headline, Vector2(132 + width, 577), 34, UI.IVORY, 741, true)
	var key := _action()
	var start := 94.0
	if not key.is_empty():
		var cap := clampf(UI.PRINT_FACE.get_string_size(key, HORIZONTAL_ALIGNMENT_LEFT, -1, 23).x + 24, 42, 204)
		draw_rect(Rect2(start, 598, cap, 36), DEEP)
		draw_rect(Rect2(start, 598, cap, 36), Color("#e0c591cb"), false, 1.3, true)
		_type(key, Vector2(start + 12, 624), 23, GOLD, int(cap - 21))
		start += cap + 18
	_type(chart.tip if chart.visible else showing.get("tip", "沿雪线看附近的地形，在营地可以休息存档。"), Vector2(start, 624), 26,
			UI.IVORY, int(1172 - start))
	var pad := KeybindManager.input_device() == "gamepad"
	var help := "方向键 移动" if pad else "拖动地图     滚轮缩放"
	if not chart.visible and not plot._stops.is_empty():
		if pad:
			if not _moved(): help += "     A 看沿途"
		else:
			help = "点图标看走法     拖动地图     滚轮缩放"
	if chart.visible:
		help = "方向键 看地点" if pad else "点地点看走法"
	if pad:
		if not chart.visible: help += "     LB / RB 缩放"
		if not chart.places.is_empty(): help += "     Y 附近" if chart.visible else "     Y " + _trip_name
		if has_records: help += "     X 足迹"
	elif TrailOptions.values.input_hints and (has_records or not chart.places.is_empty()):
		help += "     PgUp / PgDn 翻页"
	if _moved() and pad:
		help += "     A 回到身边"
	_type(help, Vector2(93, 681), 20, MIST)
	var back := KeybindManager.get_prompt_text("open_map") + "  继续滑行"
	var length := UI.PRINT_FACE.get_string_size(back, HORIZONTAL_ALIGNMENT_LEFT, -1, 21).x
	_type(back, Vector2(1186 - length, 681), 21, MIST)


func _moved() -> bool:
	return plot.visible and (not plot.shift.is_zero_approx() or not is_equal_approx(plot.zoom, 1))


func _hit(at: Vector2) -> String:
	if CLOSE.has_point(at): return "close"
	if has_records and SHELF.has_point(at): return "shelf"
	if not chart.places.is_empty():
		if SLOPE.has_point(at): return "slope"
		if TRIP.has_point(at): return "trip"
	if chart.visible:
		var i := chart.pick(at - chart.position)
		return "stop_" + str(i) if i >= 0 else ""
	if (_moved() or plot.selected >= 0) and RESET.has_point(at): return "reset"
	if plot.get_rect().has_point(at):
		var i := plot.pick(at - plot.position)
		return "mark_" + str(i) if i >= 0 else "plot"
	return ""


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var at: Vector2 = event.position
		if _down == "plot" or _down.begins_with("mark_"):
			if not event.button_mask & MOUSE_BUTTON_MASK_LEFT:
				_down = ""
				_grab = false
			elif _grab or _origin.distance_to(at) >= 4:
				_grab = true
				plot.pan(at - _last)
				_last = at
		_hover = _hit(at)
		if plot.visible:
			plot.hover = plot.pick(at - plot.position) if _hover.begins_with("mark_") and not _grab else -1
			plot.queue_redraw()
		if chart.visible:
			chart.hover = chart.pick(at - chart.position)
			chart.queue_redraw()
		mouse_default_cursor_shape = Control.CURSOR_DRAG if _grab or _hover == "plot" else (
				Control.CURSOR_POINTING_HAND if not _hover.is_empty() else Control.CURSOR_ARROW)
		queue_redraw()
	if not event is InputEventMouseButton:
		return
	var hit := _hit(event.position)
	if event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_down = hit
			_origin = event.position
			_last = _origin
			_grab = false
		else:
			var click := _down == hit and not _grab and _origin.distance_to(event.position) < 8
			_grab = false
			_down = ""
			if click:
				match hit:
					"trip": _overview(true)
					"slope": _overview(false)
					"reset": plot.reset()
					"plot": plot.choose(-1)
					"close": dismissed.emit()
					"shelf": records_requested.emit()
					_:
						if hit.begins_with("mark_"):
							var i := int(hit.trim_prefix("mark_"))
							plot.choose(-1 if i == plot.selected else i)
							SoundManager.play_page()
						elif hit.begins_with("stop_"):
							chart.select(int(hit.trim_prefix("stop_")))
	elif event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		dismissed.emit()
	elif event.pressed and (hit == "plot" or hit.begins_with("mark_")) and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		var factor := 1.21 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1 / 1.21
		plot.scale_at(factor, event.position - plot.position)
	queue_redraw()
	accept_event()


func read_key(event: InputEvent) -> void:
	if event.is_action_pressed("open_map") or KeybindManager.panel_back(event):
		dismissed.emit()
	elif event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_Y:
		_overview(not chart.visible)
	elif has_records and event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_X:
		records_requested.emit()
	elif event.is_action_pressed("ui_page_down"):
		if not chart.visible and not chart.places.is_empty(): _overview(true)
		elif has_records: records_requested.emit()
	elif event.is_action_pressed("ui_page_up"):
		_overview(false)
	elif chart.visible:
		if event.is_action_pressed("ui_left") or event.is_action_pressed("ui_up"):
			chart.browse(-1)
		elif event.is_action_pressed("ui_right") or event.is_action_pressed("ui_down"):
			chart.browse(1)
		elif event.is_action_pressed("ui_accept"):
			_overview(false)
	elif event.is_action_pressed("ui_focus_next") or event.is_action_pressed("ui_focus_prev"):
		plot.browse(-1 if event.is_action_pressed("ui_focus_prev") else 1)
	elif event.is_action_pressed("ui_accept") and not _moved():
		plot.browse(1)
	elif event.is_action_pressed("ui_accept") or event.is_action_pressed("toggle_minimap"):
		plot.reset()
	elif event.is_action_pressed("minimap_zoom_in") or event.is_action_pressed("minimap_zoom_out"):
		plot.scale_at(1.21 if event.is_action_pressed("minimap_zoom_in") else 1 / 1.21, plot.size * 0.5)
	else:
		for key in ["ui_left", "ui_right", "ui_up", "ui_down"]:
			if event.is_action_pressed(key, true) and not event is InputEventJoypadMotion:
				var direction := {"ui_left": Vector2.RIGHT, "ui_right": Vector2.LEFT,
						"ui_up": Vector2.DOWN, "ui_down": Vector2.UP}
				plot.pan(direction[key] * 79)
				break
	queue_redraw()
