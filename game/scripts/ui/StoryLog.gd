extends CanvasLayer
class_name StoryLog

var _did_pause_tree := false
var _entries: Array[Dictionary] = []
var _screen: Control = null
var _list: ItemList = null
var _count_label: Label = null
var _detail_title: Label = null
var _detail_meta: Label = null
var _detail_body: RichTextLabel = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 198
	_build_ui()
	visible = false
	add_to_group("story_log_ui")
	StoryLogManager.log_changed.connect(_refresh_entries)


func open_log() -> bool:
	_refresh_entries()
	visible = true
	if not get_tree().paused:
		get_tree().paused = true
		_did_pause_tree = true
	else:
		_did_pause_tree = false
	if _list.item_count > 0:
		_list.select(0)
		_show_entry(0)
		_list.grab_focus()
	return true


func close_log() -> void:
	if not visible:
		return
	visible = false
	if _did_pause_tree:
		get_tree().paused = false
		_did_pause_tree = false


func is_open() -> bool:
	return visible


func get_visible_entry_ids() -> Array[String]:
	var ids: Array[String] = []
	for entry in _entries:
		ids.append(String(entry.get("id", "")))
	return ids


func _unhandled_input(event: InputEvent) -> void:
	if visible:
		if event.is_action_pressed("ui_cancel"):
			close_log()
			get_viewport().set_input_as_handled()
		return
	if not get_tree().paused and not InteractionFocus.has_open_panel() and event.is_action_pressed("open_story_log"):
		open_log()
		get_viewport().set_input_as_handled()


func _build_ui() -> void:
	var font := SceneManager.get_ui_font()
	_screen = Control.new()
	_screen.name = "Screen"
	_screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_screen)

	var background := ColorRect.new()
	background.name = "Background"
	background.color = Color(0.018, 0.032, 0.052, 0.988)
	background.mouse_filter = Control.MOUSE_FILTER_STOP
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_screen.add_child(background)

	var title := Label.new()
	title.name = "Title"
	title.text = "剧情日志"
	title.position = Vector2(30.0, 18.0)
	title.size = Vector2(360.0, 42.0)
	title.add_theme_font_size_override("font_size", 28)
	title.add_theme_color_override("font_color", Color(0.90, 0.97, 1.0, 1.0))
	if font != null:
		title.add_theme_font_override("font", font)
	_screen.add_child(title)

	_count_label = Label.new()
	_count_label.name = "Count"
	_count_label.position = Vector2(30.0, 64.0)
	_count_label.size = Vector2(430.0, 30.0)
	_count_label.add_theme_font_size_override("font_size", 15)
	_count_label.add_theme_color_override("font_color", Color(0.62, 0.84, 0.94, 1.0))
	if font != null:
		_count_label.add_theme_font_override("font", font)
	_screen.add_child(_count_label)

	var close_button := Button.new()
	close_button.name = "Close"
	close_button.text = "×"
	close_button.tooltip_text = "关闭剧情日志"
	close_button.anchor_left = 1.0
	close_button.anchor_right = 1.0
	close_button.offset_left = -66.0
	close_button.offset_top = 18.0
	close_button.offset_right = -24.0
	close_button.offset_bottom = 60.0
	close_button.add_theme_font_size_override("font_size", 24)
	if font != null:
		close_button.add_theme_font_override("font", font)
	close_button.pressed.connect(close_log)
	_screen.add_child(close_button)

	_list = ItemList.new()
	_list.name = "Entries"
	_list.anchor_right = 0.37
	_list.anchor_bottom = 1.0
	_list.offset_left = 30.0
	_list.offset_top = 108.0
	_list.offset_right = -16.0
	_list.offset_bottom = -30.0
	_list.select_mode = ItemList.SELECT_SINGLE
	_list.allow_reselect = true
	_list.add_theme_font_size_override("font_size", 16)
	if font != null:
		_list.add_theme_font_override("font", font)
	_list.item_selected.connect(_show_entry)
	_screen.add_child(_list)

	var divider := ColorRect.new()
	divider.name = "Divider"
	divider.color = Color(0.32, 0.62, 0.76, 0.46)
	divider.anchor_left = 0.37
	divider.anchor_right = 0.37
	divider.anchor_bottom = 1.0
	divider.offset_left = 8.0
	divider.offset_top = 108.0
	divider.offset_right = 10.0
	divider.offset_bottom = -30.0
	_screen.add_child(divider)

	_detail_title = Label.new()
	_detail_title.name = "EntryTitle"
	_detail_title.anchor_left = 0.37
	_detail_title.anchor_right = 1.0
	_detail_title.offset_left = 38.0
	_detail_title.offset_top = 112.0
	_detail_title.offset_right = -36.0
	_detail_title.offset_bottom = 158.0
	_detail_title.add_theme_font_size_override("font_size", 25)
	_detail_title.add_theme_color_override("font_color", Color(0.92, 0.98, 1.0, 1.0))
	if font != null:
		_detail_title.add_theme_font_override("font", font)
	_screen.add_child(_detail_title)

	_detail_meta = Label.new()
	_detail_meta.name = "EntryMeta"
	_detail_meta.anchor_left = 0.37
	_detail_meta.anchor_right = 1.0
	_detail_meta.offset_left = 38.0
	_detail_meta.offset_top = 164.0
	_detail_meta.offset_right = -36.0
	_detail_meta.offset_bottom = 198.0
	_detail_meta.add_theme_font_size_override("font_size", 14)
	_detail_meta.add_theme_color_override("font_color", Color(0.58, 0.82, 0.92, 1.0))
	if font != null:
		_detail_meta.add_theme_font_override("font", font)
	_screen.add_child(_detail_meta)

	_detail_body = RichTextLabel.new()
	_detail_body.name = "EntryBody"
	_detail_body.anchor_left = 0.37
	_detail_body.anchor_right = 1.0
	_detail_body.anchor_bottom = 1.0
	_detail_body.offset_left = 38.0
	_detail_body.offset_top = 214.0
	_detail_body.offset_right = -36.0
	_detail_body.offset_bottom = -36.0
	_detail_body.bbcode_enabled = false
	_detail_body.fit_content = false
	_detail_body.scroll_active = true
	_detail_body.add_theme_font_size_override("normal_font_size", 18)
	_detail_body.add_theme_color_override("default_color", Color(0.82, 0.92, 0.96, 1.0))
	if font != null:
		_detail_body.add_theme_font_override("normal_font", font)
	_screen.add_child(_detail_body)


func _refresh_entries() -> void:
	if _list == null:
		return
	_entries = StoryLogManager.get_entries()
	_list.clear()
	for entry in _entries:
		var source := String(entry.get("source", ""))
		var row_text := String(entry.get("title", "无题记录"))
		if not source.is_empty():
			row_text += "  ·  %s" % source
		_list.add_item(row_text)
	_count_label.text = "已读 %d 条" % _entries.size()
	if _entries.is_empty():
		_detail_title.text = "尚未读到任何记录"
		_detail_meta.text = ""
		_detail_body.text = ""
	elif visible:
		var selected := _list.get_selected_items()
		var index := selected[0] if not selected.is_empty() else 0
		_list.select(index)
		_show_entry(index)


func _show_entry(index: int) -> void:
	if index < 0 or index >= _entries.size():
		return
	var entry: Dictionary = _entries[index]
	_detail_title.text = String(entry.get("title", "无题记录"))
	var source := String(entry.get("source", ""))
	var entry_type := String(entry.get("type", "记录"))
	_detail_meta.text = entry_type if source.is_empty() else "%s  ·  %s" % [entry_type, source]
	_detail_body.text = String(entry.get("body", ""))
