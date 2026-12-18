extends Control

signal back

const Book := preload("res://scripts/ui/RidgeLedger.gd")
const INK := preload("res://scripts/ui/SummitUI.gd")
const Art := preload("res://scripts/ui/MedalInk.gd")
const Survey := preload("res://scripts/systems/AchievementSurvey.gd")
const CENTER := HORIZONTAL_ALIGNMENT_CENTER
const RIGHT_PAGE := 944.0
const ROW_STEP := 119.0

var buttons: Array[Button] = []
var selected := 0
var _leaf: Control
var _silver := ShaderMaterial.new()
var _count: Label
var _portrait: TextureRect
var _heading: Label
var _detail: Label
var _state: Label
var _meter: Label
var _checklist: Control
var _checks := {}
var _marks := {}
var _leave: Button
var _appear: Tween
var _groups: Array[Control] = []
var _last: Array[int] = []
var _folio := 0
var _number: Label
var _previous: Button
var _next: Button


func open(in_game: bool) -> void:
	show()
	if _leaf == null:
		_build()
	_marks = Achievements.progress(in_game)
	_count.text = "%d  /  %d" % [Achievements.earned.size(), buttons.size()]
	for i in buttons.size():
		var id: String = Achievements.MEDALS[i][0]
		var stamp: TextureRect = buttons[i].get_child(0)
		var secret := Achievements.concealed(id)
		stamp.texture = Book.emblem(Book.SHUT) if secret else Art.icon(i)
		stamp.material = null if Achievements.earned.has(id) else _silver
		stamp.scale = Vector2.ONE * (0.63 if secret else 1.0)
		buttons[i].queue_redraw()
	if buttons[selected].has_focus():
		_inspect(selected)
	else:
		buttons[selected].grab_focus()


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	var step := KeybindManager.page_step(event)
	if step != 0:
		_turn(step)
	elif KeybindManager.panel_back(event):
		back.emit()
	else:
		return
	get_viewport().set_input_as_handled()


func _build() -> void:
	_silver.shader = preload("res://scripts/effects/Unstruck.gdshader")
	var binding := Control.new()
	binding.name = "Folio"
	add_child(binding)
	Book.bind(self, binding)
	_leaf = Control.new()
	binding.add_child(_leaf)
	_leaf.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	Book.title(_leaf, "雪山成就", Rect2(88, 52, 248, 68), 46)
	_count = Book.label(_leaf, "", Rect2(392, 64, 161, 52), 24, INK.GOLD, HORIZONTAL_ALIGNMENT_RIGHT)
	_leave = Book.button(_leaf, "返回", Rect2(869, 586, 150, 50), back.emit)
	_number = Book.label(_leaf, "", Rect2(264,610,144,49), 20, Book.TEAL, CENTER)
	_previous = _page_arrow(179, -1)
	_next = _page_arrow(409, 1)
	for arrow in [_previous, _next]:
		arrow.focus_neighbor_bottom = arrow.get_path_to(_leave)
	for sheet in Art.PAGES:
		_make_page(sheet)
	_show_folio()
	_state = Book.label(_leaf, "", Rect2(701, 71, 486, 38), 19, INK.GOLD, CENTER)
	_leaf.draw.connect(_engraving)
	_portrait = Book.image(_leaf, null, Rect2(842, 141, 204, 204))
	_portrait.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_portrait.pivot_offset = _portrait.size * 0.5
	_heading = Book.title(_leaf, "", Rect2(701, 379, 486, 68), 46)
	_detail = Book.paragraph(_leaf, Rect2(710, 447, 468, 64), 20, Book.TEAL, 2)
	_detail.horizontal_alignment = CENTER
	_meter = Book.label(_leaf, "", Rect2(702, 518, 484, 38), 18, INK.GOLD, CENTER)
	_make_checklist()


func _page_arrow(x: float, direction: int) -> Button:
	var button := Book.button(_leaf,"",Rect2(x,607,84,55),_turn.bind(direction))
	Book.image(button,Book.emblem(Book.ARROW),Rect2(24,17,36,21)).flip_h = direction < 0
	return button


func _make_page(sheet: Dictionary) -> void:
	var group := Control.new()
	group.mouse_filter = MOUSE_FILTER_IGNORE
	_leaf.add_child(group)
	group.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_groups.append(group)
	var cols: int = sheet.x.size()
	var step := 95.0 if cols >= 5 else 142.0
	var first := buttons.size()
	_last.append(first)
	for row in sheet.rows.size():
		var y: float = 124.0 + (4 - sheet.rows.size()) * ROW_STEP * 0.47 + row * ROW_STEP
		Book.label(group,sheet.rows[row],Rect2(251,y,170,32),18,Book.TEAL,CENTER)
		Book.band(group, y+16, 115, 262)
		Book.band(group, y+16, 410, 557)
		for col in cols:
			var x := 290.0 + (col - (cols-1)*0.5)*step
			_make_slot(group,Vector2(x,y+(58 if sheet.rows.size()==1 else 33)))
	if sheet.rows.size() == 1:
		Book.band(group,445,115,557)
	_connect_grid(first,cols)


func _show_folio() -> void:
	for i in _groups.size():
		_groups[i].visible = i == _folio
	_previous.visible = _folio > 0
	_next.visible = _folio+1 < _groups.size()
	_number.text = "%d  /  %d" % [_folio+1,_groups.size()]


func _turn(direction: int) -> void:
	var dest := _folio + direction
	if dest < 0 or dest >= _groups.size(): return
	_last[_folio] = selected
	_folio = dest
	_show_folio()
	buttons[_last[_folio]].grab_focus()


func _make_slot(group: Control, at: Vector2) -> void:
	var i := buttons.size()
	var btn := Button.new()
	btn.name = "Medal%02d" % i
	btn.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	var empty := StyleBoxEmpty.new()
	for style in ["normal", "pressed", "hover", "focus"]:
		btn.add_theme_stylebox_override(style, empty)
	group.add_child(btn)
	buttons.append(btn)
	btn.position = at
	btn.size = Vector2(92, 90)
	var icon := Book.image(btn, null, Rect2(10, 9, 72, 72))
	icon.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	icon.pivot_offset = icon.size * 0.5
	btn.draw.connect(_rim.bind(i))
	btn.focus_entered.connect(_inspect.bind(i))
	btn.mouse_entered.connect(btn.grab_focus)
	btn.focus_exited.connect(btn.queue_redraw)
	btn.pressed.connect(btn.grab_focus)


func _connect_grid(start: int, n: int) -> void:
	var arrow := _next if start == 0 else _previous
	for i in range(start,buttons.size()):
		var btn := buttons[i]
		var col := (i-start) % n
		var row := i - col
		btn.focus_neighbor_left = btn.get_path_to(buttons[row + posmod(col-1,n)])
		btn.focus_neighbor_right = btn.get_path_to(buttons[row + (col+1)%n])
		btn.focus_neighbor_top = btn.get_path_to(buttons[maxi(i-n,start+col)])
		btn.focus_neighbor_bottom = btn.get_path_to(buttons[i+n] if i+n < buttons.size() else arrow)


func _rim(i: int) -> void:
	var btn := buttons[i]
	var center := btn.size * 0.5
	var chosen := i == selected
	if Achievements.concealed(Achievements.MEDALS[i][0]):
		btn.draw_arc(center, 32, 0, TAU, 64, Book.STITCH, 1.0, true)
	if chosen:
		var color := INK.GOLD if btn.has_focus() else Book.STITCH
		btn.draw_arc(center, 40, 0, TAU, 72, color, 1.7, true)
		for side in [-1, 1]:
			Book.lozenge(btn, center + Vector2(40 * side, 0), 5, color)


func _make_checklist() -> void:
	_checklist = Control.new()
	_checklist.mouse_filter = MOUSE_FILTER_IGNORE
	_leaf.add_child(_checklist)
	_checklist.position = Vector2(730, 409)
	_checklist.size = Vector2(428, 160)
	for i in Survey.CHECKLIST.size():
		var key: String = Survey.CHECKLIST.keys()[i]
		var x := (i % 2) * 228
		var y := floori(i / 2.0) * 38
		Book.label(_checklist, Survey.CHECKLIST[key], Rect2(x, y, 104, 36), 18, Book.TEAL)
		_checks[key] = Book.label(_checklist, "", Rect2(x + 103, y, 97, 36), 18, INK.IVORY, HORIZONTAL_ALIGNMENT_RIGHT)


func _engraving() -> void:
	var center := _portrait.position + _portrait.pivot_offset
	var radius := 80.0 if _checklist.visible else 114.0
	for quarter in 4:
		var angle := quarter * PI * 0.5
		var ray := Vector2.RIGHT.rotated(angle)
		_leaf.draw_arc(center, radius, angle + 0.07, angle + PI * 0.5 - 0.07, 48, Book.STITCH, 1.2, true)
		Book.lozenge(_leaf, center + ray * radius, 4.0, INK.GOLD)
		if quarter % 2 == 0:
			Book.rule(_leaf, center + ray * (radius + 15.0), center + ray * 176.0, Book.STITCH)


func _inspect(i: int) -> void:
	buttons[selected].queue_redraw()
	selected = i
	var btn := buttons[i]
	btn.queue_redraw()
	var arrow := _next if _next.visible else _previous
	arrow.focus_neighbor_top = arrow.get_path_to(btn)
	_leave.focus_neighbor_top = _leave.get_path_to(arrow)
	var medal: Array = Achievements.MEDALS[i]
	var id: String = medal[0]
	var secret := Achievements.concealed(id)
	var owned := Achievements.earned.has(id)
	var full := id == "summit"
	_checklist.visible = full
	_state.text = "已获得" if owned else ("尚未发现" if secret else "未获得")
	if owned and Achievements.earned[id] != SaveSystem.active_slot:
		_state.text = "已获得   ·   首获于存档 %02d" % Achievements.earned[id]
	_state.add_theme_color_override("font_color", INK.GOLD if owned else Book.SOFT)
	_portrait.texture = btn.get_child(0).texture
	_portrait.material = btn.get_child(0).material
	_portrait.position.y = 101 if full else 141
	_heading.position.y = 291 if full else 379
	INK.set_title(_heading, "隐藏成就" if secret else medal[1])
	_detail.position.y = 340 if full else 447
	_detail.text = "" if secret else medal[2]
	if secret and Achievements.earned.has("home"):
		var traces := {
			"ending_lamps": ["灯影", "五站亮灯，双铃回声。合起信册，山顶的断冠仍在等。"],
			"white_night_echo": ["裂纹", "守锁人的旧册、师父的足迹、路边的旧匣，都在底片里。"],
			"ending_aurora": ["空格", "极光落在窗台时，相机里还剩一格。"],
		}
		if traces.has(id):
			INK.set_title(_heading, traces[id][0])
			_detail.text = traces[id][1]
	_meter.hide()
	var tally: Vector2i = _marks.get(id, Vector2i.ZERO)
	if full:
		_detail.text = "存档 %02d   ·   100%% 收集与通关" % SaveSystem.active_slot
		for key in _checks:
			var pair: Vector2i = _marks[key]
			_checks[key].text = "%d / %d" % [pair.x, pair.y]
			_checks[key].add_theme_color_override("font_color", INK.GOLD if pair.x == pair.y else INK.IVORY)
	elif not secret and tally.y > 1:
		_meter.text = "存档 %02d     %d / %d" % [SaveSystem.active_slot, tally.x, tally.y]
		_meter.show()
	_leaf.queue_redraw()
	if _appear:
		_appear.kill()
	var factor := 0.64 if secret else (0.68 if full else 1.0)
	_portrait.scale = Vector2.ONE * factor * 0.92
	_appear = create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	_appear.tween_property(_portrait, "scale", Vector2.ONE * factor, 0.18)
