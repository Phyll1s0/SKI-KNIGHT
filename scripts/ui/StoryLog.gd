extends CanvasLayer
class_name StoryLog

signal closed

const Book := preload("res://scripts/ui/RidgeLedger.gd")
const Story := preload("res://scripts/systems/BellChronicle.gd")
const Index := preload("res://scripts/ui/ChronicleIndex.gd")
const Spread := preload("res://scripts/ui/BoundStory.gd")
const Snow := preload("res://scripts/ui/SnowSpread.gd")
const Print := preload("res://scripts/ui/Letterpress.gd")
const Paper := preload("res://scripts/ui/TurningLeaf.gd")
const Exposure := preload("res://scripts/ui/JournalExposure.gd")
const Gold := Book.INK.GOLD
const TITLE_SIZE := 43
const Pin := preload("res://scripts/ui/BookPin.gd")
const Chimes := preload("res://scripts/ui/WindowChimes.gd")
var _pin: Pin
var _chimes: Chimes

var _did_pause_tree := false
var _entries: Array[Dictionary] = []
var _loose: Array[String] = []
var _choice := ""
var _position := -1
# The facing letter stays put while the index alone browses the loose leaves.
var _volume := 0
var _ledger: Control
var _index: Index
var _spread: Spread
var _snow: Snow
var _flyleaf: Control
var _entry: Control
var _detail_title: Label
var _detail_meta: Label
var _detail_body: Print
var _print: Exposure
var _keys: Label
var _number: Label
var _prev: Button
var _next: Button
var _turn: Tween
var _paper: Paper
var _opened_at := []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 211
	hide()
	add_to_group("story_log_ui")
	StoryLogManager.log_changed.connect(_on_log_changed)
	StoryLogManager.terrain_changed.connect(_on_terrain_changed)


func open_colophon() -> void:
	if Story.complete() and open_log():
		_read(Spread.COLOPHON, true)


func open_log(target := "") -> bool:
	if visible:
		return true
	_did_pause_tree = not get_tree().paused
	get_tree().paused = true
	if _ledger == null:
		_build_ui()
	show()
	_opened_at = _bookmark()
	if target.begins_with("thread:"):
		StoryLogManager.episode = target.get_slice(":", 1).to_int()
	elif StoryLogManager.read_entries.has(target):
		StoryLogManager.bookmark = target
		StoryLogManager.leaf = 0
		StoryLogManager.episode = -1
	_refresh_entries()
	return true


func _bookmark() -> Array:
	return [StoryLogManager.bookmark, StoryLogManager.leaf, StoryLogManager.episode,
		StoryLogManager.unread.duplicate(), StoryLogManager.snow_notes.bookmark]


func close_log() -> void:
	if not visible:
		return
	_release_paper()
	if _opened_at != _bookmark():
		SaveSystem.save_bookmark()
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
		ids.append(entry.id)
	return ids


func _input(event: InputEvent) -> void:
	if not KeybindManager.fresh_press(event):
		return
	# A remapped field action must not swallow a click before it reaches the page.
	if not visible or (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT):
		return
	# Up is also the field shortcut. In the book it moves the bookmark.
	if KeybindManager.panel_back(event):
		if _spread.visible or _snow.visible:
			_return_to_notes()
		elif _index._volume != _volume:
			_browse(_volume)
		else:
			close_log()
	elif event.is_action_pressed("open_story_log") and not KeybindManager.navigates(event):
		close_log()
	elif event.is_action_pressed("ui_left") or event.is_action_pressed("ui_right"):
		_move(1 if event.is_action_pressed("ui_right") else -1)
	elif event.is_action_pressed("ui_up") or event.is_action_pressed("ui_down"):
		_change_volume(1 if event.is_action_pressed("ui_down") else -1)
	elif event.is_action_pressed("brake") and _chimes.is_visible_in_tree():
		_chimes.listen()
	elif event.is_action_pressed("skill") and _pin.is_visible_in_tree():
		_pin.toggle()
	elif event.is_action_pressed("open_map") and _pin.is_visible_in_tree():
		_show_origin()
	elif event.is_action_pressed("open_pack") and not _spread.visible and not _snow.visible:
		_index.next_page()
	elif event.is_action_pressed("ui_accept") or event.is_action_pressed("interact") \
			or (event.is_action_pressed("attack") and not _spread.visible):
		if _snow.visible or _spread.visible:
			var more := _snow._next.visible if _snow.visible else _spread.available(_spread._episode + 1)
			if more:
				_move(1)
			else:
				_return_to_notes()
		elif _index._volume != _volume and not _index._snow.visible:
			_choose_volume(_index._volume)
		elif event.is_action_pressed("ui_accept") or _index._snow.visible:
			_index.begin_reading()
		else:
			_read(_volume)
	elif KeybindManager.page_step(event) != 0:
		_move(KeybindManager.page_step(event))
	else:
		return
	get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if not visible and event.is_action_pressed("open_story_log") and not InteractionFocus._blocked():
		open_log(NotificationManager.journal.target())
		get_viewport().set_input_as_handled()


func _build_ui() -> void:
	var host := Control.new()
	add_child(host)
	host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ledger = Control.new()
	host.add_child(_ledger)
	Book.bind(host, _ledger)
	_flyleaf = _make_flyleaf()
	_index = Index.new()
	_ledger.add_child(_index)
	_chimes = Chimes.new()
	_index.add_child(_chimes)
	_index.select_page.connect(_by_id)
	_index.select_volume.connect(_choose_volume)
	_index.read_volume.connect(_read)
	_index.read_terrain.connect(_open_snow)
	_entry = Control.new()
	_ledger.add_child(_entry)
	_entry.position = Vector2(640, 0)
	_entry.size = Vector2(640, 680)
	_detail_title = Book.title(_entry, "", Rect2(60, 55, 479, 64), TITLE_SIZE)
	_detail_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_detail_meta = Book.label(_entry, "", Rect2(60, 122, 479, 40), 20, Book.TEAL, HORIZONTAL_ALIGNMENT_CENTER)
	_detail_meta.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_detail_meta.gui_input.connect(_source_input)
	_pin = Pin.new()
	_pin.position = Vector2(464, 111)
	_pin.size = Vector2(58, 62)
	_entry.add_child(_pin)
	Book.band(_entry, 176, 91, 510)
	_detail_body = Print.new()
	_detail_body.name = "Letter"
	_entry.add_child(_detail_body)
	_print = Exposure.new()
	_entry.add_child(_print)
	_prev = Book.button(_entry, "〈", Rect2(62, 586, 80, 56), _move.bind(-1))
	_next = Book.button(_entry, "〉", Rect2(459, 586, 80, 56), _move.bind(1))
	_prev.tooltip_text = "上一页"
	_next.tooltip_text = "下一页"
	_prev.focus_mode = Control.FOCUS_NONE
	_next.focus_mode = Control.FOCUS_NONE
	_number = Book.label(_entry, "", Rect2(154, 586, 293, 56), 20, Gold, HORIZONTAL_ALIGNMENT_CENTER)
	_spread = Spread.new()
	_ledger.add_child(_spread)
	_spread.return_to_notes.connect(_return_to_notes)
	_spread.turn.connect(_move)
	_spread.hide()
	_snow = Snow.new()
	_ledger.add_child(_snow)
	_snow.return_to_notes.connect(_return_to_notes)
	_snow.turn.connect(_move)
	var close := Book.button(_ledger, "×", Rect2(1148, 45, 56, 53), close_log)
	close.focus_mode = Control.FOCUS_NONE
	close.add_theme_font_size_override("font_size", 29)
	close.tooltip_text = "合上"
	_keys = Book.label(_ledger,"",Rect2(90,646,1100,30),18,Color("#a8bdbc"),HORIZONTAL_ALIGNMENT_CENTER)
	_keys.mouse_filter = Control.MOUSE_FILTER_IGNORE
	KeybindManager.prompt_changed.connect(_key_guide)


func _make_flyleaf() -> Control:
	var cover := Control.new()
	cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cover.size = Book.SIZE
	_ledger.add_child(cover)
	Book.title(cover, "回铃手记", Rect2(90, 134, 492, 88), 60)
	var view := AtlasTexture.new()
	view.atlas = preload("res://assets/generated/backgrounds/mail_sleigh.webp")
	view.region = Rect2(1, 1, 765, 337)
	view.filter_clip = true
	var printout := Book.image(cover, view, Rect2(77, 259, 519, 227))
	printout.stretch_mode = TextureRect.STRETCH_SCALE
	var wash := ShaderMaterial.new()
	wash.shader = preload("res://scripts/effects/AlbumWash.gdshader")
	printout.material = wash
	Book.band(cover, 548, 253, 419)
	Book.image(cover, Book.icon(Book.LETTER), Rect2(871, 156, 136, 136))
	Book.title(cover, "等一封信", Rect2(709, 302, 460, 66), 40)
	var note := Book.label(cover, "拆开沿途的信封，\n这里就会多一页。", Rect2(709, 392, 460, 105),
		25, Book.TEAL, HORIZONTAL_ALIGNMENT_CENTER)
	note.add_theme_constant_override("line_spacing", 9)
	return cover


func _source_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		_detail_meta.accept_event()
		_show_origin()


func _show_origin() -> void:
	if not _pin.is_visible_in_tree():
		return
	var chart := get_tree().get_first_node_in_group("full_map_ui") as FullMap
	if not chart or chart.is_open():
		return
	# The book retains pause ownership, even when opened from a rest stop.
	chart.open_map()
	if not chart.is_open():
		return
	hide()
	chart.map_closed.connect(show, CONNECT_ONE_SHOT)
	chart.preview_page(_pin.zone, _pin.room)


func _on_log_changed() -> void:
	if visible:
		_refresh_entries()


func _on_terrain_changed() -> void:
	if not visible:
		return
	if _snow.visible:
		_snow.present()
	elif _entries.is_empty():
		_refresh_entries()
	else:
		_index.bind(_index._volume, _choice, _loose, _chimes.visible)
		_key_guide()


func _refresh_entries() -> void:
	_release_paper()
	_entries = Story.sorted_entries()
	_loose.clear()
	for entry in _entries:
		if Story.index_of(entry.id) == Index.PERSONAL:
			_loose.append(entry.id)
	_choice = ""
	_position = -1
	_volume = 0
	_spread.hide()
	_snow.hide()
	_flyleaf.hide()
	_entry.show()
	_index.show()
	if _entries.is_empty():
		_volume = 0 if StoryLogManager.snow_notes.pages.is_empty() else Index.PERSONAL
		_index.bind(_volume, "", _loose)
		_chimes.hide()
		_set_heading("空白页")
		_detail_meta.text = ""
		_pin.hide()
		_detail_meta.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_detail_meta.tooltip_text = ""
		_detail_body.typeset("", Rect2())
		_print.hide()
		_number.text = ""
		_prev.hide()
		_next.hide()
		_keys.hide()
		if _volume == Index.PERSONAL:
			_open_snow()
		else:
			_index.hide()
			_entry.hide()
			_flyleaf.show()
		return
	var episode := StoryLogManager.episode
	var leaf := StoryLogManager.leaf
	var pick := get_visible_entry_ids().find(StoryLogManager.bookmark)
	_select(pick if pick >= 0 else _entries.size() - 1, false, not _spread.available(episode))
	if leaf > 0:
		_show_sheet(mini(leaf, _detail_body.pages.size() - 1))
	if episode >= 0:
		_read(episode, true)


func _by_id(key: String) -> void:
	_select(get_visible_entry_ids().find(key))


func _move(step: int) -> void:
	if _snow.visible:
		if _snow.present(step):
			_animate(_snow, step)
	elif _spread.visible:
		_read(_spread._episode + step)
	elif not _entries.is_empty():
		var next := _detail_body.sheet + step
		if next >= 0 and next < _detail_body.pages.size():
			_show_sheet(next)
			_animate(_entry, step)
		else:
			_select(_position + step, step < 0)


func _change_volume(step: int) -> void:
	if _spread.visible or _snow.visible or _volume == Index.PERSONAL:
		_move(step)
		return
	if not StoryLogManager.snow_notes.pages.is_empty():
		# Travel through the directory, not through each volume's first letter.
		var tab := _index._volume + step
		while tab >= 0 and tab <= Index.PERSONAL:
			if not _index._tabs[tab].disabled:
				_browse(tab)
				return
			tab += step
		if step > 0 and _index._volume == Index.PERSONAL:
			if _loose.is_empty():
				_open_snow()
			else:
				_by_id(_loose[0])
		return
	var candidate := _position + step
	while candidate >= 0 and candidate < _entries.size():
		if Story.index_of(_entries[candidate].id) != _volume:
			_select(candidate)
			return
		candidate += step


# Browsing the insert must not open an unrelated loose letter, clear its
# unread seal, or lose the continuation sheet on the facing page.
func _browse(volume: int) -> void:
	_chimes.offer(volume)
	_index.bind(volume, _choice, _loose, _chimes.visible)
	_key_guide()


func _choose_volume(volume: int) -> void:
	if volume == Index.PERSONAL and not StoryLogManager.snow_notes.pages.is_empty():
		_browse(volume)
		return
	if _index._volume != _volume and volume == _volume:
		_browse(_volume)
		return
	for i in _entries.size():
		if Story.index_of(_entries[i].id) == volume:
			_select(i)
			return


func _select(i: int, from_end := false, viewing := true) -> void:
	if i < 0 or i >= _entries.size():
		return
	var step := signi(i - _position)
	_position = i
	var entry := _entries[i]
	_choice = entry.id
	StoryLogManager.bookmark = _choice
	StoryLogManager.episode = -1
	_volume = Story.index_of(_choice)
	if viewing:
		StoryLogManager.unread.erase(_choice)
	_chimes.offer(_volume)
	_index.bind(_volume, _choice, _loose, _chimes.visible)
	_set_heading(Story.display_title(entry))
	_detail_meta.text = Story.byline(entry)
	var origin: Array = entry.get("origin", [])
	if origin.size() == 2:
		_pin.offer(origin[0], origin[1])
	else:
		_pin.hide()
	_detail_meta.position.x = 137 if _pin.visible else 60
	_detail_meta.size.x = 325 if _pin.visible else 479
	_detail_meta.mouse_filter = Control.MOUSE_FILTER_STOP if _pin.visible else Control.MOUSE_FILTER_IGNORE
	_detail_meta.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_detail_meta.tooltip_text = "[%s] 查看来处" % KeybindManager.get_prompt_text("open_map") if _pin.visible else ""
	_print.bind(_choice)
	_fit_letter(Story.letter_text(entry))
	_show_sheet(_detail_body.pages.size() - 1 if from_end else 0)
	_animate(_entry, step)


func _set_heading(words: String) -> void:
	# Old personal notes can be much longer than the bound chapter titles.
	# Keep a small heading entirely in print and reset the face on each turn.
	var face := Book.INK.title_face(words)
	var px := TITLE_SIZE
	var width := _detail_title.size.x - 2
	while px > 24 and face.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > width:
		px -= 1
		if px < 36:
			face = Book.INK.PRINT_FACE
	_detail_title.add_theme_font_override("font", face)
	_detail_title.add_theme_font_size_override("font_size", px)
	_detail_title.text = words


func _fit_letter(words: String) -> void:
	# Use the largest type that keeps the whole letter together. The last
	# pass preserves the old pagination of long letters and their bookmarks.
	const FOOT := 580.0
	const GUTTER := 12.0
	var top := 344.0 if _print.visible else 192.0
	var area := Rect2(43, top, 514, FOOT - top)
	for px in [24, 23, 22]:
		_detail_body.typeset(words, area, px)
		if _detail_body.pages.size() == 1:
			break
	if _print.visible and _detail_body.pages.size() > 1:
		# A developed plate can bring a postscript. Tighten its paragraph
		# spacing before shrinking the image or separating the last line.
		for px in [24, 23, 22]:
			_detail_body.typeset(words, area, px, 2.0, 7.0)
			if _detail_body.pages.size() == 1:
				break
		if _detail_body.pages.size() > 1:
			_detail_body.typeset(words, area, 22)
	elif _detail_body.pages.size() > 1:
		_detail_body.typeset(words, area, 22, 1.0, 5.0)
	if _detail_body.pages.size() == 1:
		var limit := _print.position.y + _print.size.y + GUTTER if _print.visible else 228.0
		top = minf(limit, FOOT - _detail_body.get_content_height())
		_detail_body.position.y = top
		_detail_body.size.y = FOOT - top
	if _print.visible:
		_print.fit((top - _print.position.y - GUTTER) / _print.size.y)


func _show_sheet(index: int) -> void:
	_detail_body.display(index)
	StoryLogManager.leaf = _detail_body.sheet
	var sheets := _detail_body.pages.size()
	_prev.visible = _entries.size() > 1 or sheets > 1
	_next.visible = _prev.visible
	_prev.disabled = _position == 0 and index == 0
	_next.disabled = _position == _entries.size() - 1 and index == sheets - 1
	_number.text = "第 %02d 页" % Story.number(_choice) if _volume != Index.PERSONAL else "散页"
	if sheets > 1:
		_number.text += "    ·    %d / %d" % [index + 1, sheets]


func _open_snow() -> void:
	if _spread.visible or not _snow.present():
		return
	_index.hide()
	_entry.hide()
	_animate(_snow, 1)


func _return_to_notes() -> void:
	_release_paper()
	if _snow.visible:
		_snow.hide()
		_index.show()
		_entry.show()
		_browse(_volume)
		_animate(_entry, -1)
		return
	var current := _spread._episode
	_spread.hide()
	_index.show()
	_entry.show()
	StoryLogManager.episode = -1
	if current != _volume and current < Story.VOLUMES.size():
		_choose_volume(current)
	else:
		StoryLogManager.unread.erase(_choice)
		_index.bind(_volume, _choice, _loose, _chimes.visible)
		_animate(_entry, -1)


func _read(volume: int, restoring := false) -> void:
	if not _spread.available(volume):
		return
	if volume == Spread.COLOPHON and not restoring and not _spread.visible:
		return
	var previous := _spread._episode if _spread.visible else -1
	_snow.hide()
	_index.hide()
	_entry.hide()
	_spread.present(volume)
	StoryLogManager.unread.erase(StoryLogManager.thread_key(volume))
	StoryLogManager.episode = volume
	if previous < 0 or restoring:
		_animate(_spread, 1)
	elif previous != volume:
		if _turn:
			_turn.kill()
		_spread.scale = Vector2.ONE
		_spread.modulate = Color.WHITE
		if not _paper:
			_paper = Paper.new()
			_ledger.add_child(_paper)
			_ledger.move_child(_paper, _spread.get_index() + 1)
		_paper.flip(previous, volume)


func _release_paper() -> void:
	if _paper:
		_paper.finish()
		_paper.queue_free()
		_paper = null


func _key_guide() -> void:
	_keys.visible = TrailOptions.values.input_hints and not _spread.visible and not _snow.visible \
		and (_index._snow.visible or not _entries.is_empty())
	if not _keys.visible: return
	var action := tr("雪路") if _index._snow.visible else tr("连读")
	if _index._volume != _volume and not _index._snow.visible:
		action = tr("翻阅")
	var hints := []
	if _index._snow.visible or _index._volume != _volume or not _index._story.disabled:
		hints.append("%s %s" % [KeybindManager.get_prompt_text("attack"), action])
	if _pin.visible:
		hints.append("%s 钉图" % KeybindManager.get_prompt_text("skill"))
		hints.append("%s 查看来处" % KeybindManager.get_prompt_text("open_map"))
	if _chimes.visible: hints.append("%s 听铃" % KeybindManager.get_prompt_text("brake"))
	_keys.text = "      ".join(hints)
	_keys.visible = not hints.is_empty()

func _animate(leaf: Control, step: int) -> void:
	_key_guide()
	if step != 0: SoundManager.play_page()
	if _turn:
		_turn.kill()
	for node in [_spread, _entry, _snow]:
		node.modulate = Color.WHITE
		node.scale = Vector2.ONE
	leaf.pivot_offset = Vector2(0, 340) if step >= 0 else Vector2(leaf.size.x, 340)
	_turn = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_turn.tween_property(leaf, "scale:x", 1.0, 0.23).from(0.89)
	_turn.tween_property(leaf, "modulate", Color.WHITE, 0.20).from(Color(0.72, 0.62, 0.54, 0.20))
