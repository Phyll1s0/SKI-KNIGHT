extends CanvasLayer
class_name StoryLog

signal closed

const FOLIO := preload("res://scripts/ui/FieldFolio.gd")
const INK := preload("res://scripts/ui/SummitUI.gd")
const Plates := preload("res://scripts/systems/GlassPlate.gd")
const LETTER := Rect2(75,187,611,206)
const POSTCARD := Rect2(75,177,600,199)
const LEAF := preload("res://assets/generated/foregrounds/mountain_journal.webp")
const TEXT := Color("#233645")
const SEAL := Color("#873e2c")

var _did_pause_tree := false
var _entries: Array[Dictionary] = []
var _choice := ""
var _list: ItemList
var _count_label: Label
var _page: Control
var _detail_title: Label
var _detail_meta: Label
var _detail_body: RichTextLabel
var _print: TextureRect
var _number: Label
var _prev: Button
var _next: Button
var _turn: Tween

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 198
	_build_ui()
	visible = false
	add_to_group("story_log_ui")
	StoryLogManager.log_changed.connect(_on_log_changed)

func open_log() -> bool:
	if visible:
		return true
	_did_pause_tree = not get_tree().paused
	get_tree().paused = true
	show()
	_refresh_entries()
	if _list.item_count > 0:
		_list.grab_focus()
	return true

func close_log() -> void:
	if not visible:
		return
	hide()
	if _did_pause_tree:
		get_tree().paused = false
		_did_pause_tree = false
	closed.emit()

func is_open() -> bool:
	return visible

func get_visible_entry_ids() -> Array[String]:
	var ids: Array[String] = []
	for entry in _entries:
		ids.append(String(entry.get("id", "")))
	return ids

func _input(event: InputEvent) -> void:
	if not visible:
		return
	# D-pad up is also the field shortcut. Inside the book it moves the bookmark.
	if KeybindManager.panel_back(event) or (event.is_action_pressed("open_story_log") and not event.is_action_pressed("ui_up")):
		close_log()
	elif event.is_action_pressed("ui_left") or event.is_action_pressed("ui_right"):
		_move(1 if event.is_action_pressed("ui_right") else -1)
	elif event.is_action_pressed("minimap_zoom_in") or event.is_action_pressed("minimap_zoom_out"):
		var scroll := _detail_body.get_v_scroll_bar()
		scroll.value += 102.0 if event.is_action_pressed("minimap_zoom_out") else -102.0
	else:
		return
	get_viewport().set_input_as_handled()

func _unhandled_input(event: InputEvent) -> void:
	if not visible and event.is_action_pressed("open_story_log") and not InteractionFocus._blocked():
		open_log()
		get_viewport().set_input_as_handled()

func _build_ui() -> void:
	var screen := FOLIO.page(self, "剧情日志", close_log)
	_count_label = FOLIO.label(screen, "", Rect2(277,43,136,38), 17, INK.GOLD, HORIZONTAL_ALIGNMENT_RIGHT)
	screen.draw.connect(func():
		FOLIO.rule(screen, Vector2(76,108), Vector2(410,108))
	)
	_build_index(screen)
	_page = Control.new()
	_page.name = "Page"
	screen.add_child(_page)
	_page.position = Vector2(456,76)
	_page.size = Vector2(750,565)
	var paper := FOLIO.image(_page, LEAF, Rect2(Vector2.ZERO, _page.size))
	paper.stretch_mode = TextureRect.STRETCH_SCALE
	_detail_title = FOLIO.label(_page, "", Rect2(72,49,548,63), 41, TEXT)
	INK.heading(_detail_title, 41)
	_detail_title.add_theme_color_override("font_color", TEXT)
	_detail_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_detail_meta = FOLIO.label(_page, "", Rect2(75,114,602,34), 17, SEAL)
	_detail_meta.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	paper.draw.connect(func():
		FOLIO.rule(paper, Vector2(76,165), Vector2(675,165), Color("#85664b85"))
	)
	_detail_body = RichTextLabel.new()
	_detail_body.name = "Letter"
	_detail_body.position = LETTER.position
	_detail_body.size = LETTER.size
	_detail_body.add_theme_font_override("normal_font", SceneManager.get_ui_font())
	_detail_body.add_theme_font_size_override("normal_font_size", 21)
	_detail_body.add_theme_constant_override("line_separation", 9)
	_detail_body.add_theme_color_override("default_color", TEXT)
	_detail_body.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	_detail_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail_body.selection_enabled = true
	_page.add_child(_detail_body)
	_print = TextureRect.new()
	_print.name = "Photograph"
	_print.position = POSTCARD.position
	_print.size = POSTCARD.size
	_print.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_print.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_print.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_print.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_print.modulate = Color("#fff2d6")
	_print.hide()
	_page.add_child(_print)
	_prev = FOLIO.button(screen, "〈", Rect2(701,644,72,55), _move.bind(-1))
	_next = FOLIO.button(screen, "〉", Rect2(889,644,72,55), _move.bind(1))
	_prev.tooltip_text = "上一页"
	_next.tooltip_text = "下一页"
	_prev.focus_mode = Control.FOCUS_NONE
	_next.focus_mode = Control.FOCUS_NONE
	_number = FOLIO.label(screen, "", Rect2(771,644,120,55), 19, INK.IVORY, HORIZONTAL_ALIGNMENT_CENTER)

func _build_index(screen: Control) -> void:
	_list = ItemList.new()
	_list.name = "Entries"
	_list.position = Vector2(67,136)
	_list.size = Vector2(362,446)
	_list.fixed_icon_size = Vector2i(43,43)
	_list.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_list.add_theme_font_override("font", SceneManager.get_ui_font())
	_list.add_theme_font_size_override("font_size", 20)
	_list.add_theme_constant_override("v_separation", 21)
	_list.add_theme_constant_override("icon_margin", 16)
	_list.add_theme_constant_override("h_separation", 14)
	_list.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	_list.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	_list.add_theme_color_override("font_color", Color("#c3d2dc"))
	_list.add_theme_color_override("font_selected_color", INK.GOLD)
	_list.add_theme_color_override("font_hovered_color", INK.IVORY)
	for variant in ["selected", "selected_focus", "hovered", "hovered_selected", "hovered_selected_focus"]:
		var bar := StyleBoxFlat.new()
		bar.bg_color = Color("#83aec516") if variant == "hovered" else Color("#dfb86b20")
		bar.border_width_left = 2
		bar.border_color = Color("#95aeb9") if variant == "hovered" else INK.GOLD
		bar.expand_margin_top = 5
		bar.expand_margin_bottom = 5
		_list.add_theme_stylebox_override(variant, bar)
	_list.item_selected.connect(_show_entry)
	screen.add_child(_list)

func _on_log_changed() -> void:
	if visible:
		_refresh_entries()
	else:
		# The next opening after a new discovery goes straight to the new page.
		_choice = ""

func _entry_icon(kind: String) -> Texture2D:
	match kind:
		"碑文": return FOLIO.icon(FOLIO.STONE)
		"底片": return Plates.icon()
		"守锁者身份", "最终真相": return FOLIO.icon(FOLIO.STEEL)
		"尾签", "测绘": return FOLIO.icon(FOLIO.COMPASS)
	return FOLIO.icon(FOLIO.LETTER)

func _refresh_entries() -> void:
	_entries = StoryLogManager.get_entries()
	_list.clear()
	var index := _entries.size() - 1
	for entry in _entries:
		var row := _list.add_item(entry.title, _entry_icon(entry.type))
		_list.set_item_tooltip_enabled(row, false)
		if entry.id == _choice:
			index = row
	_count_label.text = "收录 %d 则" % _entries.size()
	if _entries.is_empty():
		_choice = ""
		_detail_title.text = "空白页"
		_detail_meta.text = ""
		_detail_body.text = ""
		_print.hide()
		_number.text = ""
		_prev.hide()
		_next.hide()
		return
	_select(index)

func _move(step: int) -> void:
	var selected := _list.get_selected_items()
	if not selected.is_empty():
		_select(selected[0] + step)

func _select(index: int) -> void:
	if index < 0 or index >= _entries.size():
		return
	_list.select(index)
	_list.ensure_current_is_visible()
	_show_entry(index)

func _show_entry(index: int) -> void:
	if index < 0 or index >= _entries.size():
		return
	var entry: Dictionary = _entries[index]
	_choice = entry.id
	_detail_title.text = entry.title
	_detail_meta.text = entry.type if entry.source.is_empty() else "%s   ·   %s" % [entry.type, entry.source]
	_print.texture = Plates.view_for(_choice)
	_print.visible = _print.texture != null
	_detail_body.position = Vector2(75,389) if _print.visible else LETTER.position
	_detail_body.size = Vector2(600,74) if _print.visible else LETTER.size
	_detail_body.text = entry.body
	_detail_body.get_v_scroll_bar().value = 0
	_prev.visible = _entries.size() > 1
	_next.visible = _prev.visible
	_prev.disabled = index == 0
	_next.disabled = index == _entries.size() - 1
	_number.text = "%d  /  %d" % [index + 1, _entries.size()]
	if _turn:
		_turn.kill()
	_turn = create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_turn.tween_property(_page, "position:y", 76.0, 0.18).from(84.0)
	_turn.tween_property(_page, "modulate:a", 1.0, 0.16).from(0.68)
