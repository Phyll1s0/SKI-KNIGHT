extends Control

signal action(verb: String, arg: String)

const Book := preload("res://scripts/ui/RidgeLedger.gd")
const GOLD := Book.INK.GOLD
const IVORY := Book.INK.IVORY
const ACTS := ["全山", "一幕", "二幕", "三幕", "四幕", "五幕"]
const FILTERS := ["全部", "起点", "房间", "地标", "首领", "精英", "收藏", "最近"]
const PAGE := 7
const LANDSCAPES := [
	"snow_mountain_parallax_dawn.png",
	"glacier_maze_painterly_backdrop.png",
	"blizzard_highlands_painterly_backdrop.png",
	"ice_cave_painterly_backdrop.png",
	"crown_daybreak.webp"
]
var page: Control
var search: LineEdit
var _act: Array[Button] = []
var _category: Array[Button] = []
var _rows: Array[Dictionary] = []
var _found: Array[Dictionary] = []
var _cursor := 0
var _count: Label
var _area: Label
var _view: TextureRect
var _location: Label
var _launch: Button
var _star: Button
var _gauge: Label
var _status: Label
var _tools := {}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	page = Control.new()
	add_child(page)
	Book.bind(self, page)
	_build_index()
	_build_tools()
	refresh_actions()
	_search(TrailLab.last_query, true)
	search.grab_focus()
	search.select_all()


func _button(text: String, rect: Rect2, call: Callable, px := 19) -> Button:
	var button := Book.button(page, text, rect, call)
	button.add_theme_font_size_override("font_size", px)
	button.focus_mode = Control.FOCUS_NONE
	return button


func _build_index() -> void:
	Book.image(page, Book.icon(Book.COMPASS), Rect2(82, 58, 57, 57))
	Book.title(page, "山径索引", Rect2(149, 58, 166, 57), 39)
	search = LineEdit.new()
	search.placeholder_text = "搜索地点或编号"
	search.add_theme_font_override("font", SceneManager.get_ui_font())
	search.add_theme_font_size_override("font_size", 18)
	search.add_theme_color_override("font_color", IVORY)
	search.add_theme_color_override("font_placeholder_color", Book.SOFT)
	search.add_theme_color_override("caret_color", GOLD)
	for state in ["normal", "focus"]:
		var field := StyleBoxFlat.new()
		field.bg_color = Color("#10252b")
		field.border_width_bottom = 1
		field.border_color = GOLD if state == "focus" else Book.SOFT
		field.content_margin_left = 12
		field.content_margin_right = 12
		search.add_theme_stylebox_override(state, field)
	search.clear_button_enabled = true
	search.text = TrailLab.last_query
	page.add_child(search)
	search.position = Vector2(346, 67)
	search.size = Vector2(236, 43)
	search.text_changed.connect(_search)
	for i in ACTS.size():
		_act.append(_button(ACTS[i], Rect2(84 + 83 * i, 130, 83, 38), _set_act.bind(i)))
	for i in FILTERS.size():
		_category.append(_button(FILTERS[i], Rect2(84 + 62 * i, 172, 62, 38), _set_filter.bind(FILTERS[i]), 17))
	Book.band(page, 220, 90, 580)
	for i in PAGE:
		var row := _button("", Rect2(84, 228 + i * 49, 500, 48), _select.bind(i))
		row.gui_input.connect(_double_click.bind(i))
		var name_tag := Book.label(row, "", Rect2(18, 0, 285, 48), 20, IVORY)
		name_tag.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		var region := Book.label(row, "", Rect2(306, 0, 115, 48), 16, Book.SOFT, HORIZONTAL_ALIGNMENT_RIGHT)
		var kind := Book.label(row, "", Rect2(425, 0, 62, 48), 16, Book.TEAL, HORIZONTAL_ALIGNMENT_RIGHT)
		_rows.append({"row": row, "title": name_tag, "where": region, "kind": kind})
		row.draw.connect(_ink.bind(i))
	Book.band(page, 582, 90, 580)
	_count = Book.label(page, "", Rect2(208, 596, 252, 48), 18, Book.TEAL, HORIZONTAL_ALIGNMENT_CENTER)
	_button("上一页", Rect2(90, 596, 103, 48), _turn.bind(-1), 17)
	_button("下一页", Rect2(477, 596, 103, 48), _turn.bind(1), 17)


func _build_tools() -> void:
	_view = Book.image(page, null, Rect2(701, 68, 479, 138))
	_view.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_area = Book.label(page, "", Rect2(706, 215, 467, 34), 17, Book.TEAL)
	_location = Book.title(page, "", Rect2(705, 249, 476, 60), 35)
	_location.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_location.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_launch = _button("前往", Rect2(700, 311, 132, 46), _go, 23)
	_launch.add_theme_color_override("font_color", GOLD)
	_star = _button("收藏", Rect2(841, 311, 148, 46), _favorite)
	_tool("again", "重战", "F10", Rect2(1010, 311, 156, 46))
	Book.band(page, 369, 706, 1178)
	_tool("mark", "记点", "F7", Rect2(695, 381, 150, 44))
	_tool("recall", "读点", "F8", Rect2(859, 381, 150, 44))
	_tool("back", "返回上处", "", Rect2(1023, 381, 150, 44))
	_tool("gold", "金币", "F2", Rect2(695, 426, 150, 44))
	_tool("rank", "升级", "F3", Rect2(859, 426, 150, 44))
	_tool("kit", "满装", "F4", Rect2(1023, 426, 150, 44))
	_tool("undo", "撤销", "F5", Rect2(695, 471, 150, 44))
	_tool("bounds", "边界", "F6", Rect2(859, 471, 150, 44))
	_tool("immune", "免伤", "F11", Rect2(1023, 471, 150, 44))
	_tool("heal", "回满体力", "", Rect2(695, 516, 150, 44))
	_tool("skills", "全技能", "", Rect2(859, 516, 150, 44))
	_gauge = Book.label(page, "", Rect2(1020, 516, 164, 44), 17, Book.TEAL, HORIZONTAL_ALIGNMENT_CENTER)
	Book.band(page, 568, 706, 1178)
	_status = Book.label(page, "", Rect2(706, 571, 472, 35), 16, Book.TEAL, HORIZONTAL_ALIGNMENT_CENTER)
	_status.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_tool("leave", "结束试滑", "", Rect2(707, 605, 184, 46))
	_tool("close", "继续", "F9", Rect2(988, 605, 184, 46))
	_tools.leave.tooltip_text = "恢复开启试滑前的进度与位置"
	_tools.mark.tooltip_text = "记录当前地点、装备和机关进度"
	_tools.recall.tooltip_text = "恢复测试书签"
	_tools.back.tooltip_text = "保留装备，返回上一个位置"
	_tools.again.tooltip_text = "重新挑战最近一次选择的首领或精英"


func _tool(verb: String, label: String, key: String, rect: Rect2) -> void:
	var title := label + ("  " + key if not key.is_empty() else "")
	_tools[verb] = _button(title, rect, action.emit.bind(verb, ""), 18)


func refresh_actions() -> void:
	_tools.again.disabled = TrailLab.trial.is_empty()
	_tools.recall.disabled = TrailLab.bookmark.is_empty()
	_tools.back.disabled = TrailLab.history.is_empty()
	_tools.undo.disabled = not TrailLab.can_undo()
	_tools.bounds.add_theme_color_override(
		"font_color", GOLD if GameManager.developer_room_debug_visible else IVORY
	)
	_tools.immune.add_theme_color_override("font_color", GOLD if GameManager.developer_invulnerable else IVORY)
	_gauge.text = (
		"Lv. %d    %d / %d" % [GameManager.player_level, GameManager.player_hp, GameManager.player_max_hp]
	)
	_status.text = "独立试滑    ·    存档 %d 暂停写入" % SaveSystem.active_slot
	if not GameManager.developer_status_message.is_empty():
		_status.text = GameManager.developer_status_message


func _set_act(act: int) -> void:
	TrailLab.last_act = act
	_search(search.text)


func _set_filter(value: String) -> void:
	TrailLab.last_filter = value
	_search(search.text)


func _search(query: String, restore := false) -> void:
	TrailLab.last_query = query
	_cursor = 0
	_found.clear()
	var source := TrailLab.index.destinations
	var category := TrailLab.last_filter
	var keys := source.keys()
	if category == "最近":
		keys = TrailLab.recent
	var terms := query.to_lower().strip_edges().split(" ", false)
	for key in keys:
		var dest: Dictionary = source[key]
		if TrailLab.last_act > 0 and dest.act != TrailLab.last_act:
			continue
		if category == "收藏" and not TrailLab.favorites.has(key):
			continue
		if not category in ["全部", "收藏", "最近"] and category != dest.kind:
			continue
		var words: String = (
			(key + " " + dest.title + " " + dest.area + " " + dest.room + " " + ACTS[dest.act]).to_lower()
		)
		var matched := true
		for word in terms:
			if not words.contains(word):
				matched = false
				break
		if not matched:
			continue
		if restore and key == TrailLab.last_selection:
			_cursor = _found.size()
		_found.append(dest)
	for i in _category.size():
		_category[i].add_theme_color_override("font_color", GOLD if FILTERS[i] == category else Book.SOFT)
	for i in _act.size():
		_act[i].add_theme_color_override("font_color", GOLD if i == TrailLab.last_act else Book.TEAL)
	_refresh()


func _refresh() -> void:
	var start := _cursor - _cursor % PAGE
	for i in PAGE:
		var row := _rows[i]
		row.row.visible = start + i < _found.size()
		if not row.row.visible:
			continue
		var dest := _found[start + i]
		row.title.text = dest.title
		row.where.text = dest.area if dest.kind != "起点" else ACTS[dest.act]
		row.kind.text = dest.kind
		row.row.tooltip_text = dest.id
		row.title.add_theme_color_override("font_color", GOLD if start + i == _cursor else IVORY)
		row.row.queue_redraw()
	_count.text = "%d   /   %d" % [_cursor + 1, _found.size()] if _found else "没有匹配的地点"
	_launch.disabled = _found.is_empty()
	_star.disabled = _found.is_empty()
	if _found.is_empty():
		_area.text = ""
		Book.INK.set_title(_location, "山径索引")
		_view.texture = Book.NIGHT
		_star.text = "收藏"
		return
	var item := _found[_cursor]
	TrailLab.last_selection = item.key
	_area.text = "%s    /    %s    /    %s" % [ACTS[item.act], item.area, item.kind]
	Book.INK.set_title(_location, item.title)
	_location.add_theme_font_size_override("font_size", 35 if item.title.length() <= 13 else 28)
	_view.texture = load("res://assets/generated/backgrounds/" + LANDSCAPES[item.act - 1])
	_star.text = "取消收藏" if TrailLab.favorites.has(item.key) else "收藏"
	_launch.text = "挑战" if item.kind in ["首领", "精英"] else "前往"


func _ink(i: int) -> void:
	var row: Button = _rows[i].row
	if _cursor % PAGE == i:
		row.draw_rect(Rect2(Vector2.ZERO, row.size), Color("#87c4d71c"))
		Book.lozenge(row, Vector2(4, 24), 4, GOLD)
	elif row.is_hovered():
		row.draw_rect(Rect2(Vector2.ZERO, row.size), Color("#ffffff0d"))


func _favorite() -> void:
	if not _found:
		return
	var key: String = _found[_cursor].key
	if not TrailLab.favorites.erase(key):
		TrailLab.favorites[key] = true
	if TrailLab.last_filter == "收藏":
		_search(search.text)
	else:
		_refresh()


func _turn(delta: int) -> void:
	_step(delta * PAGE)


func _step(delta: int) -> void:
	if not _found:
		return
	_cursor = clampi(_cursor + delta, 0, _found.size() - 1)
	_refresh()


func _select(index: int) -> void:
	_step(index - _cursor % PAGE)


func _double_click(event: InputEvent, index: int) -> void:
	if (
		event is InputEventMouseButton
		and event.double_click
		and event.pressed
		and event.button_index == MOUSE_BUTTON_LEFT
	):
		_select(index)
		_go()


func _go() -> void:
	if _found:
		action.emit("travel", _found[_cursor].key)


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if (
		event is InputEventMouseButton
		and event.pressed
		and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]
	):
		_turn(-1 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1)
		get_viewport().set_input_as_handled()


func handle_key(e: InputEventKey) -> bool:
	match e.keycode:
		KEY_DOWN:
			_step(1)
		KEY_UP:
			_step(-1)
		KEY_PAGEDOWN:
			_turn(1)
		KEY_PAGEUP:
			_turn(-1)
		KEY_ENTER, KEY_KP_ENTER:
			if not e.echo:
				_go()
		KEY_TAB:
			_set_filter(
				FILTERS[posmod(
					FILTERS.find(TrailLab.last_filter) + (-1 if e.shift_pressed else 1), FILTERS.size()
				)]
			)
		_:
			if e.unicode > 0 and not search.has_focus():
				search.grab_focus()
			return false
	return true
