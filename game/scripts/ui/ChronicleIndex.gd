extends Control

signal select_page(id: String)
signal select_volume(volume: int)
signal read_volume(volume: int)
signal read_terrain

const Story := preload("res://scripts/systems/BellChronicle.gd")
const Book := preload("res://scripts/ui/RidgeLedger.gd")
const Plates := preload("res://scripts/systems/GlassPlate.gd")
const Gold := Book.INK.GOLD
const Exposure := preload("res://scripts/ui/JournalExposure.gd")
const CAPACITY := 18
const PERSONAL := 6

var _volume := -1
var _choice := ""
var _slots: Array = []
var _count: Label
var _chapter: Label
var _tabs: Array[Button] = []
var _marks: Array[Button] = []
var _stitched := {}
var _prints: Dictionary[String, AtlasTexture] = {}
var _story: Button
var _chapter_only: Button
var _snow: Button
var _thread: Control
var _ribbon := preload("res://scripts/ui/PlateRibbon.gd").new()
var _mode: Button
var _jump: Button
var _titles := true
const SEAL := Color("#ec8868")


func _ready() -> void:
	size = Vector2(635, 678)
	mouse_filter = MOUSE_FILTER_IGNORE
	Book.image(self, Book.emblem(Book.QUILL), Rect2(96, 63, 66, 66))
	Book.title(self, "回铃手记", Rect2(167, 56, 175, 79), 42)
	_count = Book.label(self, "", Rect2(366, 78, 195, 41), 18, Book.TEAL, HORIZONTAL_ALIGNMENT_RIGHT)
	Book.band(self, 144, 110, 559)
	for i in 7:
		var tag: String = "散" if i == PERSONAL else Story.NUMERALS[i]
		var tab := Book.button(self, tag, Rect2(104 + 68 * i, 156, 63, 44), select_volume.emit.bind(i))
		tab.focus_mode = FOCUS_NONE
		_tabs.append(tab)
		tab.draw.connect(_underline.bind(tab, i))
	_mode = Book.button(self, "图录", Rect2(103, 207, 85, 42), toggle_index)
	_jump = Book.button(self, "最新", Rect2(466, 207, 103, 42), next_page)
	for action in [_mode, _jump]:
		action.focus_mode = FOCUS_NONE
		action.add_theme_font_size_override("font_size", 18)
	_chapter = Book.label(self, "", Rect2(192, 207, 268, 42), 22, Book.INK.IVORY, HORIZONTAL_ALIGNMENT_CENTER)
	for i in CAPACITY:
		var slot := Button.new()
		slot.focus_mode = FOCUS_NONE
		slot.mouse_default_cursor_shape = CURSOR_POINTING_HAND
		slot.flat = true
		slot.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		for state in ["normal", "pressed", "hover", "focus", "disabled"]:
			slot.add_theme_stylebox_override(state, StyleBoxEmpty.new())
		add_child(slot)
		slot.draw.connect(_stamp.bind(slot, i))
		slot.pressed.connect(_choose.bind(i))
		_marks.append(slot)
	_thread = Control.new()
	_thread.position = Vector2(135, 548)
	_thread.size = Vector2(402, 31)
	_thread.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_thread)
	_thread.draw.connect(_draw_thread)
	add_child(_ribbon)
	_story = Book.button(self, "", Rect2(150, 583, 370, 55), begin_reading)
	_story.focus_mode = FOCUS_NONE
	_story.add_theme_color_override("font_color", Gold)
	_story.add_theme_color_override("font_disabled_color", Book.TEAL)
	_chapter_only = Book.button(self, "", Rect2(300, 583, 273, 55), func(): read_volume.emit(_volume))
	_chapter_only.focus_mode = FOCUS_NONE
	_snow = Book.button(self, "雪路", Rect2(235, 542, 200, 96), read_terrain.emit)
	_snow.focus_mode = FOCUS_NONE
	_snow.icon = Book.emblem(Book.VISTA)
	_snow.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_snow.expand_icon = true
	_snow.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	_snow.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_snow.add_theme_constant_override("icon_max_width", 54)
	_snow.add_theme_color_override("font_color", Book.INK.IVORY)
	Book.band(_snow, 28, 4, 54)
	Book.band(_snow, 28, 146, 196)
	_snow.hide()


func toggle_index() -> void:
	_titles = not _titles
	_mode.text = "图录" if _titles else "目录"
	_layout_marks()


func _layout_marks() -> void:
	var rows := ceili(_slots.size() * 0.5)
	for i in _slots.size():
		var mark := _marks[i]
		if _titles:
			var height := minf(39, floorf(279.0 / rows))
			mark.position = Vector2(100 + 244 * floori(float(i) / rows), 259 + height * (i % rows))
			mark.size = Vector2(230, height)
		else:
			var offset := (6 - _slots.size()) * 39 if _volume == 5 else 0
			mark.position = Vector2(104 + 78 * (i % 6) + offset, 266 + 89 * floori(i / 6.0))
			mark.size = Vector2(72, 80)
		mark.queue_redraw()


func next_page() -> void:
	if StoryLogManager.unread.is_empty():
		if not StoryLogManager.read_order.is_empty():
			select_page.emit(StoryLogManager.read_order.back())
		return
	var key: String = StoryLogManager.unread.keys().back()
	if key.begins_with("thread:"):
		read_volume.emit(key.get_slice(":", 1).to_int())
	else:
		select_page.emit(key)


func begin_reading() -> void:
	if _snow.visible:
		read_terrain.emit()
	elif _story.visible and not _story.disabled:
		read_volume.emit(0 if _chapter_only.visible else _volume)


func _choose(i: int) -> void:
	if i < _slots.size() and StoryLogManager.read_entries.has(_slots[i]):
		select_page.emit(_slots[i])


func _underline(tab: Button, group: int) -> void:
	if StoryLogManager.unread_volume(group):
		Book.lozenge(tab, Vector2(49, 10), 4, SEAL)
	if group == _volume:
		Book.rule(tab, Vector2(13, 42), Vector2(50, 42), Gold)
	elif Story.ready(group):
		Book.lozenge(tab, Vector2(31, 42), 3.5, Book.TEAL)


func _icon(entry: Dictionary) -> Texture2D:
	if Story.postscribed(entry.id) or entry.id in Plates.VIEWS or entry.type in ["底片", "山景"]:
		return Plates.icon()
	match entry.type:
		"碑文":
			return Book.icon(Book.STONE)
		"守锁者身份", "最终真相":
			return Book.icon(Book.STEEL)
		"尾签", "测绘":
			return Book.icon(Book.COMPASS)
	return Book.icon(Book.LETTER)


func _stamp(button: Button, slot: int) -> void:
	if slot >= _slots.size():
		return
	var id: String = _slots[slot]
	var focus := _choice == id
	var available := StoryLogManager.read_entries.has(id)
	var shade := Gold if focus else Book.TEAL
	var fresh: String = StoryLogManager.unread.get(id, "")
	if _titles:
		var ink := SceneManager.get_ui_font()
		var y := button.size.y * 0.5
		var number := "%02d" % (slot + 1 if _volume == PERSONAL else Story.number(id))
		if focus or (available and button.is_hovered()):
			Book.rule(button, Vector2(4, button.size.y - 2), Vector2(215, button.size.y - 2), Book.STITCH)
		button.draw_string(ink, Vector2(6, y + 6), number, HORIZONTAL_ALIGNMENT_LEFT, 24, 15, shade if available else Book.STITCH)
		if available:
			var heading := button.tooltip_text
			var px := 18 if heading.length() <= 9 else 16
			while ink.get_string_size(heading, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > 172:
				heading = heading.left(-2) + "…"
			button.draw_string(ink, Vector2(35, y + 6), heading, HORIZONTAL_ALIGNMENT_LEFT, 175, px,
				Gold if focus else Book.INK.IVORY)
		else:
			Book.rule(button, Vector2(37, y), Vector2(77, y), Color("#886e5566"))
		if not fresh.is_empty():
			Book.lozenge(button, Vector2(219, y), 5, Gold if fresh == "print" else SEAL)
		elif _stitched.has(id):
			Book.lozenge(button, Vector2(219, y), 3.5, Book.TEAL if Story.stitched(id) else Book.STITCH)
		return
	var c := Vector2(36, 30)
	if not fresh.is_empty():
		Book.lozenge(button, Vector2(9, 8), 5, Gold if fresh == "print" else SEAL)
	if focus or (available and button.is_hovered()):
		button.draw_arc(c, 30.0, -PI * 0.94, PI * 0.94, 52, shade, 1.5, true)
	if available:
		var tint := Color.WHITE if focus else Color("#dbc9b5")
		if _prints.has(id):
			# The index hints at a changed page without revealing its answer.
			button.draw_set_transform(c, -0.085)
			button.draw_rect(Rect2(-22, -14, 46, 33), Color("#0a101aab"))
			button.draw_rect(Rect2(-23, -16, 46, 32), tint * Color("#d4ba8d"))
			button.draw_texture_rect_region(_prints[id], Rect2(-21, -14, 42, 26),
				Rect2(111, 0, 538, 333), tint)
			button.draw_set_transform(Vector2.ZERO)
		else:
			button.draw_texture_rect(
				_icon(StoryLogManager.read_entries[id]), Rect2(12, 6, 48, 48), false, tint
			)
	else:
		button.draw_arc(c, 15.0, PI * 1.13, PI * 1.87, 24, Book.STITCH, 1.0, true)
		button.draw_arc(c, 15.0, PI * 0.13, PI * 0.87, 24, Book.STITCH, 1.0, true)
	if _stitched.has(id):
		var dot := c + Vector2(19, -17) if available else c
		Book.lozenge(button, dot, 6.0 if available else 4.0, Color("#dd7654") if Story.stitched(id) else Book.STITCH)
	if available and _volume != PERSONAL:
		button.draw_string(
			SceneManager.get_ui_font(),
			Vector2(0, 78),
			"%02d" % Story.number(id),
			HORIZONTAL_ALIGNMENT_CENTER,
			72,
			16,
			shade
		)


func _draw_thread() -> void:
	var thread := Color("#d87351")
	var line := Color("#a37b597d")
	var pitch := 36.0 if _ribbon.visible else 52.0
	var x := (_thread.size.x - (_stitched.size() - 1) * pitch) * 0.5
	Book.rule(_thread, Vector2(14, 16), Vector2(_thread.size.x - 14, 16), line)
	for id in _stitched:
		var p := Vector2(x, 16)
		_thread.draw_circle(p, 10, Color("#101b21"), true, -1, true)
		var joined := Story.stitched(id)
		_thread.draw_circle(p, 7, thread if joined else Book.STITCH, false, 1.5, true)
		if joined:
			Book.lozenge(_thread, p, 4, Gold)
		x += pitch


func bind(volume: int, id: String, loose: Array[String]) -> void:
	_volume = volume
	_choice = id
	var personal := volume == PERSONAL
	_stitched.clear()
	# Drawing retains a texture RID, not its atlas. Keep this volume's prints
	# alive even when the facing page changes to an unrelated illustration.
	_prints.clear()
	var has_snow := not StoryLogManager.snow_notes.pages.is_empty()
	_tabs[PERSONAL].visible = not loose.is_empty() or has_snow
	_snow.visible = personal and has_snow
	_snow.position.y = 318 if loose.is_empty() else 542
	_count.visible = not _snow.visible
	_mode.visible = not _snow.visible or not loose.is_empty()
	_jump.visible = not _snow.visible or not StoryLogManager.read_order.is_empty()
	for i in _tabs.size():
		var tab := _tabs[i]
		var available: bool
		if i == PERSONAL:
			available = _tabs[PERSONAL].visible
		else:
			available = Story.VOLUMES[i].slots.any(func(mark): return StoryLogManager.read_entries.has(mark))
		tab.disabled = not available
		tab.position.x = 101 + (68 if _tabs[PERSONAL].visible else 81) * i
		tab.add_theme_color_override("font_color", Gold if i == volume else Book.TEAL)
		tab.queue_redraw()
	if personal:
		var from := maxi(loose.find(id), 0)
		from -= from % CAPACITY
		_slots = loose.slice(from, from + CAPACITY)
		_chapter.text = "散页"
	else:
		var record: Dictionary = Story.VOLUMES[volume]
		_slots = record.slots
		for mark in record.stitch:
			_stitched[mark] = true
		var arrived := _slots.any(func(mark): return StoryLogManager.read_entries.has(mark))
		_chapter.text = record.area if arrived else ""
	var total := 0
	var bound := 0
	for chapter in Story.VOLUMES:
		total += chapter.slots.size()
		for leaf_id in chapter.slots:
			if StoryLogManager.read_entries.has(leaf_id): bound += 1
	_count.text = "收录   %d / %d" % [bound, total]
	_jump.disabled = StoryLogManager.read_order.is_empty()
	_jump.text = "最新" if StoryLogManager.unread.is_empty() else "未读 %d" % StoryLogManager.unread.size()
	_jump.tooltip_text = KeybindManager.get_prompt_text("open_pack")
	_jump.add_theme_color_override("font_color", Book.TEAL if StoryLogManager.unread.is_empty() else SEAL)
	for i in CAPACITY:
		var mark := _marks[i]
		mark.visible = i < _slots.size()
		if not mark.visible:
			continue
		var entry := StoryLogManager.get_entry(_slots[i])
		mark.disabled = entry.is_empty()
		if not mark.disabled and Exposure.developed(_slots[i]):
			_prints[_slots[i]] = Exposure.first_print(_slots[i])
		mark.mouse_default_cursor_shape = CURSOR_ARROW if mark.disabled else CURSOR_POINTING_HAND
		mark.tooltip_text = Story.display_title(entry) if not entry.is_empty() else ""
		mark.queue_redraw()
	_layout_marks()
	_ribbon.offer(id if id in _slots else "")
	_thread.position.x = 100 if _ribbon.visible else 135
	_thread.size.x = 110 if _ribbon.visible else 402
	_thread.visible = not personal
	_thread.queue_redraw()
	_story.visible = not personal and not id.is_empty()
	_story.disabled = not Story.ready(volume)
	_chapter_only.visible = not personal and volume > 0 and Story.ready(5)
	_story.position.x = 101 if _chapter_only.visible else 150
	_story.size.x = 188 if _chapter_only.visible else 370
	if _chapter_only.visible:
		_story.text = "从头连读"
		_chapter_only.text = "本卷  ·  " + Story.VOLUMES[volume].title
	elif not _story.disabled:
		_story.text = "连读    ·    " + Story.VOLUMES[volume].title
	elif volume == 5:
		_story.text = "回铃    ·    未完"
	else:
		_story.text = "回铃    ·    残篇"
