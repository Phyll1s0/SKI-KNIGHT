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
const TITLES := 3
const PICTURES := 6
const PERSONAL := 6

var _volume := -1
var _choice := ""
var _slots: Array = []
# Keep canonical slot numbers independent of the subset visible on this page.
var _collected: Array[int] = []
var _sheet := 0
var _with_chimes := false
var _back: Button
var _forward: Button
var _folio: Label
var _count: Label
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


static func heading(parent: Control, title: String, box: Rect2, px: int) -> Label:
	var face := FontVariation.new()
	face.base_font = Book.INK.PRINT_FACE
	face.spacing_glyph = 3
	face.variation_embolden = 0.25
	var caption := Book.label(parent, title, box, px, Book.INK.IVORY, HORIZONTAL_ALIGNMENT_CENTER)
	caption.add_theme_font_override("font", face)
	return caption


func _ready() -> void:
	size = Vector2(635, 678)
	mouse_filter = MOUSE_FILTER_IGNORE
	Book.image(self, Book.emblem(Book.QUILL), Rect2(96, 63, 66, 66))
	heading(self, "回铃手记", Rect2(164, 56, 186, 79), 39)
	_count = Book.label(self, "", Rect2(354, 76, 207, 41), 20, Book.TEAL, HORIZONTAL_ALIGNMENT_RIGHT)
	Book.band(self, 144, 110, 559)
	for i in 7:
		var tab := Book.button(self, "", Rect2(), select_volume.emit.bind(i))
		tab.focus_mode = FOCUS_NONE
		_tabs.append(tab)
		tab.draw.connect(_seal.bind(tab, i))
	_mode = Book.button(self, "图录", Rect2(84, 156, 98, 64), toggle_index)
	_jump = Book.button(self, "最新", Rect2(489, 156, 103, 64), next_page)
	for action in [_mode, _jump]:
		action.focus_mode = FOCUS_NONE
		action.add_theme_font_size_override("font_size", 21)
	_back = Book.button(self, "〈", Rect2(194, 492, 68, 48), _turn_index.bind(-1))
	_forward = Book.button(self, "〉", Rect2(410, 492, 68, 48), _turn_index.bind(1))
	_back.focus_mode = FOCUS_NONE
	_forward.focus_mode = FOCUS_NONE
	_folio = Book.label(self, "", Rect2(262, 492, 148, 48), 20, Book.TEAL, HORIZONTAL_ALIGNMENT_CENTER)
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


func _add_mark(i: int) -> void:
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


func toggle_index() -> void:
	var anchor := _sheet * _per_sheet()
	var selected := _collected.find(_slots.find(_choice))
	if selected >= anchor and selected < anchor + _per_sheet():
		anchor = selected
	_titles = not _titles
	_mode.text = "图录" if _titles else "目录"
	_sheet = floori(float(anchor) / _per_sheet())
	_layout_marks()


func _per_sheet() -> int:
	return TITLES if _titles else PICTURES


# An index turn never opens the facing letter or removes its unread seal.
func _turn_index(step: int) -> void:
	var target := _sheet + step
	if target >= 0 and target * _per_sheet() < _collected.size():
		_sheet = target
		_layout_marks()


func _layout_marks() -> void:
	var pages := ceili(float(_collected.size()) / _per_sheet())
	_folio.visible = pages > 1
	_folio.text = "%d  /  %d" % [_sheet + 1, pages]
	_back.visible = _sheet > 0
	_forward.visible = _sheet + 1 < pages
	for mark in _marks:
		mark.hide()
		mark.position = Vector2.ZERO
		mark.size = Vector2.ZERO if _titles else Vector2(72, 80)
	var start := _sheet * _per_sheet()
	var count := mini(_per_sheet(), _collected.size() - start)
	var bottom := 358 if _with_chimes else (490 if pages > 1 else 540)
	var center := (236 + bottom) * 0.5
	for i in count:
		var mark := _marks[_collected[start + i]]
		if _titles:
			var height := 40 if _with_chimes else (178 if count == 1 else 83)
			mark.position = Vector2(114, roundf(center + (i - count * 0.5) * height))
			mark.size = Vector2(444, height)
		else:
			var columns := mini(count, 3) if i < 3 else count - 3
			var y := 0 if count <= 3 else (-55 if i < 3 else 55)
			mark.position = Vector2(300 + (i % 3 - (columns - 1) * 0.5) * 128, center + y - 40)
		mark.show()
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


# Only the current title and its two neighbouring volumes are on the paper.
# Keep the other buttons enabled for keyboard and controller traversal.
func _chapters(has_personal: bool) -> void:
	var active: Array[int] = []
	for i in _tabs.size():
		var tab := _tabs[i]
		tab.hide()
		if i == PERSONAL:
			tab.disabled = not has_personal
		else:
			tab.disabled = not Story.VOLUMES[i].slots.any(func(mark): return StoryLogManager.read_entries.has(mark))
		if not tab.disabled:
			active.append(i)
	var current := active.find(_volume)
	if current < 0:
		return
	for at in range(maxi(current - 1, 0), mini(current + 2, active.size())):
		var i := active[at]
		var tab := _tabs[i]
		var area: String = "散页" if i == PERSONAL else Story.VOLUMES[i].area
		var step := at - current
		tab.text = area if step == 0 else ("〈" if step < 0 else "〉")
		tab.tooltip_text = area
		if i != PERSONAL:
			var chapter := "归卷" if i == 5 else "第%s卷" % Story.NUMERALS[i]
			tab.tooltip_text = "%s   %s" % [chapter, area]
		tab.add_theme_color_override("font_color", Book.INK.IVORY if step == 0 else Book.TEAL)
		tab.add_theme_font_size_override("font_size", 28 if step == 0 else 26)
		tab.size = Vector2(190 if step == 0 else 56, 64)
		tab.position = Vector2(336 + step * 124 - tab.size.x * 0.5, 156)
		tab.show()


func _seal(tab: Button, group: int) -> void:
	# An arrow carries a seal if any chapter in that direction is unread.
	for i in _tabs.size():
		if signi(i - _volume) == signi(group - _volume) and StoryLogManager.unread_volume(i):
			Book.lozenge(tab, Vector2(tab.size.x - 14, 15), 4, SEAL)
			break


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
	if slot >= _slots.size() or button.disabled:
		return
	var id: String = _slots[slot]
	var focus := _choice == id
	var shade := Gold if focus else Book.TEAL
	var fresh: String = StoryLogManager.unread.get(id, "")
	var ink := SceneManager.get_ui_font()
	var solo := _titles and button.size.y > 100
	var c := Vector2(36, 29)
	var zoom := 1.0
	if _titles:
		c = Vector2(222, 56) if solo else Vector2(38, button.size.y * 0.5)
		zoom = 1.78 if solo else (0.62 if _with_chimes else 1.05)
		var heading := button.tooltip_text
		var px := 29 if solo else (23 if _with_chimes else 26)
		var left := 0 if solo else 86
		var width := button.size.x - left
		while ink.get_string_size(heading, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > width:
			heading = heading.left(-2) + "…"
		button.draw_string(ink, Vector2(left, 156 if solo else c.y + 8), heading,
			HORIZONTAL_ALIGNMENT_CENTER if solo else HORIZONTAL_ALIGNMENT_LEFT, width, px,
			Gold if focus else Book.INK.IVORY)
	elif _volume != PERSONAL:
		button.draw_string(ink, Vector2(0, 79), "%02d" % Story.number(id),
			HORIZONTAL_ALIGNMENT_CENTER, 72, 18, shade)
	if focus or button.is_hovered():
		button.draw_arc(c, 29 * zoom, -PI * 0.94, PI * 0.94, 64, shade, 1.5, true)
	var tint := Color.WHITE if focus else Color("#dbc9b5")
	button.draw_set_transform(c, -0.085 if _prints.has(id) else 0.0, Vector2.ONE * zoom)
	if _prints.has(id):
		# The index hints at a changed page without revealing its answer.
		button.draw_rect(Rect2(-22, -14, 46, 33), Color("#0a101aab"))
		button.draw_rect(Rect2(-23, -16, 46, 32), tint * Color("#d4ba8d"))
		button.draw_texture_rect_region(_prints[id], Rect2(-21, -14, 42, 26),
			Rect2(111, 0, 538, 333), tint)
	else:
		button.draw_texture_rect(_icon(StoryLogManager.read_entries[id]), Rect2(-24, -24, 48, 48), false, tint)
	button.draw_set_transform(Vector2.ZERO)
	if not fresh.is_empty():
		Book.lozenge(button, c + Vector2(-22, -21) * zoom, 5, Gold if fresh == "print" else SEAL)
	if _stitched.has(id):
		Book.lozenge(button, c + Vector2(22, -19) * zoom, 5, SEAL if Story.stitched(id) else Book.STITCH)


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


func bind(volume: int, id: String, loose: Array[String], with_chimes := false) -> void:
	_with_chimes = with_chimes
	_volume = volume
	_choice = id
	var personal := volume == PERSONAL
	_stitched.clear()
	# Drawing retains a texture RID, not its atlas. Keep this volume's prints
	# alive even when the facing page changes to an unrelated illustration.
	_prints.clear()
	var has_snow := not StoryLogManager.snow_notes.pages.is_empty()
	_snow.visible = personal and has_snow
	_snow.position.y = 318 if loose.is_empty() else 542
	_count.visible = not _snow.visible
	_jump.visible = StoryLogManager.read_order.size() > 1 or not StoryLogManager.unread.is_empty()
	_chapters(not loose.is_empty() or has_snow)
	if personal:
		_slots = loose
	else:
		var record: Dictionary = Story.VOLUMES[volume]
		_slots = record.slots
		for mark in record.stitch:
			_stitched[mark] = true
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
	while _marks.size() < maxi(CAPACITY, _slots.size()):
		_add_mark(_marks.size())
	_collected.clear()
	for i in _marks.size():
		var mark := _marks[i]
		var entry := StoryLogManager.get_entry(_slots[i]) if i < _slots.size() else {}
		mark.disabled = entry.is_empty()
		mark.tooltip_text = "" if mark.disabled else Story.display_title(entry)
		if not mark.disabled:
			_collected.append(i)
			if Exposure.developed(_slots[i]):
				_prints[_slots[i]] = Exposure.first_print(_slots[i])
	_mode.visible = not _collected.is_empty()
	var selected := maxi(_collected.find(_slots.find(id)), 0)
	_sheet = floori(float(selected) / _per_sheet())
	_layout_marks()
	_ribbon.offer(id if id in _slots else "")
	_thread.position.x = 100 if _ribbon.visible else 135
	_thread.size.x = 110 if _ribbon.visible else 402
	_thread.visible = not personal and _collected.size() > 1
	_thread.queue_redraw()
	_story.disabled = not Story.ready(volume)
	_story.visible = not personal and not _story.disabled
	_chapter_only.visible = not personal and volume > 0 and Story.ready(5)
	_story.position.x = 101 if _chapter_only.visible else 150
	_story.size.x = 188 if _chapter_only.visible else 370
	if _chapter_only.visible:
		_story.text = "从头连读"
		_chapter_only.text = "本卷  ·  " + Story.VOLUMES[volume].title
	elif not _story.disabled:
		_story.text = "连读    ·    " + Story.VOLUMES[volume].title
