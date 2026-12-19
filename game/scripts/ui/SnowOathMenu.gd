extends CanvasLayer
class_name SnowOathMenu

signal closed

const FOLIO := preload("res://scripts/ui/FieldFolio.gd")
const INK := preload("res://scripts/ui/SummitUI.gd")
const CHART_INK := preload("res://scripts/ui/TrailChartInk.gd")
const FAMILIES := {
	"控速": [FOLIO.WIND, Color("#94d9f2")],
	"近战": [FOLIO.STEEL, Color("#f0ae91")],
	"探索": [FOLIO.COMPASS, Color("#9fdcc2")],
}
const GOLD := INK.GOLD
const WARNING := Color("#ff957b")

var _pending_equipped: Array[String] = []
var _selected_oath_id := ""
var _did_pause_tree := false
var _screen: Control
var _tiles := {}
var _belt: Control
var _portrait: TextureRect
var _capacity_label: Label
var _status_label: Label
var _detail_name: Label
var _detail_category: Label
var _detail_description: Label
var _confirm_button: Button
var _toggle_button: Button
var _mount: Texture2D
var _lift: Tween

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 195
	hide()
	_build_ui()
	add_to_group("snow_oath_ui")
	SnowOathManager.oath_unlocked.connect(func(_id): _sync())
	SnowOathManager.capacity_changed.connect(func(_points): _sync())

func open_menu() -> bool:
	if visible:
		return true
	SnowOathManager.sync_progress_unlocks(false)
	_pending_equipped = SnowOathManager.equipped_oaths.duplicate()
	_selected_oath_id = _find_initial_selection()
	_did_pause_tree = not get_tree().paused
	get_tree().paused = true
	show()
	_sync()
	_tiles[_selected_oath_id].grab_focus()
	return true

func close_menu() -> void:
	if not visible:
		return
	hide()
	_pending_equipped = SnowOathManager.equipped_oaths.duplicate()
	if _did_pause_tree:
		get_tree().paused = false
		_did_pause_tree = false
	closed.emit()

func is_open() -> bool:
	return visible

func get_pending_loadout() -> Array[String]:
	return _pending_equipped.duplicate()

func get_pending_cost() -> int:
	return SnowOathManager.get_used_capacity(_pending_equipped)

func toggle_pending_oath(oath_id: String, equipped: bool) -> bool:
	if not SnowOathManager.is_unlocked(oath_id):
		return false
	if equipped and oath_id not in _pending_equipped:
		_pending_equipped.append(oath_id)
		SoundManager.play_clasp()
	elif not equipped:
		_pending_equipped.erase(oath_id)
	_selected_oath_id = oath_id
	_sync()
	return true

func confirm_loadout(persist_progress: bool = true) -> bool:
	if get_pending_cost() > SnowOathManager.get_capacity():
		return false
	if not SnowOathManager.set_loadout(_pending_equipped):
		return false
	if persist_progress:
		SaveSystem.save()
	close_menu()
	return true

func _input(event: InputEvent) -> void:
	if visible and KeybindManager.panel_back(event):
		get_viewport().set_input_as_handled()
		close_menu()

func _build_ui() -> void:
	_screen = FOLIO.page(self, "雪誓徽记", close_menu)
	_screen.draw.connect(_draw_rules)
	_mount = FOLIO.icon(FOLIO.MOUNT)
	_capacity_label = FOLIO.label(_screen, "", Rect2(423,34,172,46), 22, GOLD, HORIZONTAL_ALIGNMENT_RIGHT)
	_belt = Control.new()
	_belt.name = "Loadout"
	_belt.position = Vector2(618,14)
	_belt.size = Vector2(495,88)
	_screen.add_child(_belt)
	_belt.draw.connect(_draw_loadout)
	_belt.gui_input.connect(_on_belt_input)
	_confirm_button = FOLIO.button(_screen, "装配", Rect2(810,613,198,64), confirm_loadout)
	_confirm_button.add_theme_color_override("font_color", GOLD)
	var cancel := FOLIO.button(_screen, "取消", Rect2(1026,613,132,64), close_menu)
	_status_label = FOLIO.label(_screen, "", Rect2(78,620,613,49), 20, INK.IVORY, HORIZONTAL_ALIGNMENT_CENTER)
	_build_collection()
	FOLIO.image(_screen, _mount, Rect2(873,131,226,226))
	_portrait = FOLIO.image(_screen, null, Rect2(921,179,130,130))
	_portrait.pivot_offset = _portrait.size * 0.5
	_detail_name = _detail("", 358, 58, 39)
	INK.heading(_detail_name, 39)
	_detail_category = _detail("", 417, 36, 18)
	_detail_description = _detail("", 460, 69, 20)
	_detail_description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_toggle_button = FOLIO.button(_screen, "", Rect2(904,536,164,53), _toggle_selected)
	_toggle_button.add_theme_color_override("font_color", GOLD)
	_toggle_button.focus_neighbor_bottom = _confirm_button.get_path()
	cancel.focus_neighbor_left = _confirm_button.get_path()
	_confirm_button.focus_neighbor_right = cancel.get_path()

func _draw_rules() -> void:
	FOLIO.rule(_screen, Vector2(76,108), Vector2(1204,108))
	FOLIO.rule(_screen, Vector2(76,604), Vector2(1204,604))
	for y in [275,438]:
		FOLIO.rule(_screen, Vector2(90,y), Vector2(694,y), Color("#8eb2bc65"))
	FOLIO.rule(_screen, Vector2(748,144), Vector2(748,570), Color("#aebfc467"))

func _detail(text: String, y: float, height: float, pixels: int) -> Label:
	return FOLIO.label(_screen, text, Rect2(781,y,410,height), pixels, INK.IVORY, HORIZONTAL_ALIGNMENT_CENTER)

func _build_collection() -> void:
	var order := FAMILIES.keys()
	var columns := {}
	for i in order.size():
		var kind: String = order[i]
		var y := 193.0 + 163.0*i
		columns[kind] = 0
		FOLIO.image(_screen, FOLIO.icon(FAMILIES[kind][0]), Rect2(94,y-58,70,70))
		FOLIO.label(_screen, kind, Rect2(75,y+12,108,38), 21, FAMILIES[kind][1], HORIZONTAL_ALIGNMENT_CENTER)
	for id in SnowOathManager.OATH_ORDER:
		var def := SnowOathManager.get_definition(id)
		var kind: String = def.category
		var row := order.find(kind)
		var column: int = columns[kind]
		columns[kind] += 1
		var tile := Button.new()
		tile.name = id
		tile.position = Vector2(188 + column * 110, 121 + row * 163)
		tile.size = Vector2(110, 141)
		tile.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		var blank := StyleBoxEmpty.new()
		for style in ["normal","hover","focus","pressed"]:
			tile.add_theme_stylebox_override(style, blank)
		tile.draw.connect(_draw_pin.bind(tile, def, FOLIO.pin(id)))
		tile.focus_entered.connect(_select_oath.bind(id))
		tile.mouse_entered.connect(tile.grab_focus)
		tile.pressed.connect(_toggle_selected)
		_tiles[id] = tile
		_screen.add_child(tile)
		if row == order.size() - 1:
			tile.focus_neighbor_bottom = _confirm_button.get_path()

func _draw_pin(tile: Button, def: Dictionary, icon: Texture2D) -> void:
	var center := Vector2(tile.size.x * 0.5,62)
	var equipped: bool = def.id in _pending_equipped
	var unlocked := SnowOathManager.is_unlocked(def.id)
	var hue: Color = FAMILIES[def.category][1]
	var chosen := tile.has_focus()
	if equipped:
		tile.draw_texture_rect(_mount, Rect2(center - Vector2.ONE*51, Vector2.ONE*102), false)
	else:
		tile.draw_circle(center, 43, Color("#0d1c27b0"), true, -1, true)
		tile.draw_arc(center, 43, 0, TAU, 64, Color(hue, 0.64 if unlocked else 0.22), 1.3, true)
	var r := 31 if equipped else 35
	tile.draw_texture_rect(icon, Rect2(center - Vector2.ONE*r, Vector2.ONE*(r*2)), false,
		Color.WHITE if unlocked else Color("#828d9bc6"))
	if not unlocked:
		CHART_INK.glyph(tile, "lock", center + Vector2(34,32))
	for i in def.cost:
		var x: float = center.x + (i - (def.cost-1) * 0.5) * 15
		FOLIO.lozenge(tile, Vector2(x,129), 5.2, GOLD if equipped else Color(hue, 0.92 if unlocked else 0.35))
	if chosen:
		for sign_x in [-1,1]:
			var p := center + Vector2(46*sign_x,0)
			tile.draw_colored_polygon(PackedVector2Array([p, p+Vector2(8*sign_x,-6),p+Vector2(8*sign_x,6)]), INK.IVORY)

func _pitch() -> float:
	var count := maxi(get_pending_cost(), SnowOathManager.get_capacity())
	return minf(82.0, _belt.size.x / count)

func _draw_loadout() -> void:
	var capacity := SnowOathManager.get_capacity()
	var used := get_pending_cost()
	var step := _pitch()
	var start := Vector2(step*0.5, _belt.size.y*0.5)
	var radius := minf(29.0,step*0.38)
	var clasps := SnowOathManager.earned_clasps()
	var first_clasp := capacity - clasps.size()
	for i in maxi(capacity,used):
		var p := start + Vector2.RIGHT*i*step
		var hue := WARNING if i >= capacity else (GOLD if i < used else Color("#718791"))
		if i > 0:
			_belt.draw_line(p - Vector2.RIGHT*step, p, Color(hue,0.48), 1.5, true)
		_belt.draw_circle(p,radius,Color("#0a1822"),true,-1,true)
		_belt.draw_arc(p,radius,0,TAU,56,hue,1.4,true)
		FOLIO.lozenge(_belt,p,4.0,hue)
		if i >= first_clasp and i < capacity:
			var rim: Color = clasps[i - first_clasp].rim
			for angle in [-PI / 2, PI / 2]:
				_belt.draw_arc(p,radius+3,angle-0.93,angle+0.93,24,rim,2.0,true)
				FOLIO.lozenge(_belt,p+Vector2.from_angle(angle)*(radius+3),3.5,rim)
	var slot := 0
	for id in _pending_equipped:
		var cost: int = SnowOathManager.get_definition(id).cost
		var center := start + Vector2.RIGHT * step * (slot + (cost - 1) * 0.5)
		if cost > 1:
			# One wide brooch spans two eyes. Its end stones remain visible.
			var half := Vector2.RIGHT * (step * 0.5 - radius*0.4)
			_belt.draw_line(center-half, center+half, Color("#192c36"),radius*1.67,true)
			for side in [-1,1]:
				var dy: Vector2 = Vector2.DOWN * side * radius * 0.84
				_belt.draw_line(center-half+dy,center+half+dy,GOLD,1.2,true)
		var size := Vector2.ONE * radius * 1.68
		_belt.draw_texture_rect(FOLIO.pin(id), Rect2(center-size*0.5,size), false)
		slot += cost

func _on_belt_input(event: InputEvent) -> void:
	if not event is InputEventMouse:
		return
	var slot := floori(event.position.x / _pitch())
	for id in _pending_equipped:
		slot -= int(SnowOathManager.get_definition(id).cost)
		if slot >= 0:
			continue
		_belt.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			_tiles[id].grab_focus()
			toggle_pending_oath(id,false)
			_belt.accept_event()
		return
	_belt.mouse_default_cursor_shape = Control.CURSOR_ARROW

func _sync() -> void:
	if not visible:
		return
	var used := get_pending_cost()
	var capacity := SnowOathManager.get_capacity()
	_capacity_label.text = "誓位   %d / %d" % [used, capacity]
	_capacity_label.add_theme_color_override("font_color", WARNING if used > capacity else GOLD)
	_confirm_button.disabled = used > capacity
	_status_label.text = "还差 %d 格" % (used - capacity) if used > capacity else ""
	_status_label.add_theme_color_override("font_color", WARNING)
	_belt.queue_redraw()
	for id in _tiles:
		var tile: Button = _tiles[id]
		tile.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if SnowOathManager.is_unlocked(id) else Control.CURSOR_ARROW
		tile.queue_redraw()
	_refresh_detail()

func _select_oath(id: String) -> void:
	if id == _selected_oath_id:
		return
	_selected_oath_id = id
	_refresh_detail()
	if _lift:
		_lift.kill()
	_lift = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_lift.tween_property(_portrait, "scale", Vector2.ONE, 0.14).from(Vector2.ONE * 0.87)

func _toggle_selected() -> void:
	toggle_pending_oath(_selected_oath_id, _selected_oath_id not in _pending_equipped)

func _refresh_detail() -> void:
	var def := SnowOathManager.get_definition(_selected_oath_id)
	var unlocked := SnowOathManager.is_unlocked(_selected_oath_id)
	var pinned := _selected_oath_id in _pending_equipped
	var status := "已装配" if pinned else "可装配"
	if not unlocked:
		status = "未获得"
	elif SnowOathManager.is_equipped(_selected_oath_id) != pinned:
		status = "待装配" if pinned else "待取下"
	_portrait.texture = FOLIO.pin(_selected_oath_id)
	_portrait.modulate = Color.WHITE if unlocked else Color("#a5afbb")
	INK.set_title(_detail_name, def.name)
	_detail_category.text = "%s   ·   %d 格   ·   %s" % [def.category, def.cost, status]
	_detail_category.add_theme_color_override("font_color", FAMILIES[def.category][1])
	_detail_description.text = String(def.description).replace("；", "\n")
	_toggle_button.visible = unlocked
	_toggle_button.text = "取下" if pinned else "装上"
	var tile: Button = _tiles[_selected_oath_id]
	_toggle_button.focus_neighbor_left = tile.get_path()
	_confirm_button.focus_neighbor_top = _toggle_button.get_path() if unlocked else tile.get_path()

func _find_initial_selection() -> String:
	if not _pending_equipped.is_empty():
		return _pending_equipped[0]
	for id in SnowOathManager.OATH_ORDER:
		if SnowOathManager.is_unlocked(id):
			return id
	return SnowOathManager.OATH_ORDER[0]
