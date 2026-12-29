extends CanvasLayer

const Story := preload("res://scripts/systems/BellChronicle.gd")
const Photo := preload("res://scripts/ui/JournalExposure.gd")
const Book := preload("res://scripts/ui/RidgeLedger.gd")
const Art := preload("res://scripts/ui/ChronicleArt.gd")
var _queue: Array[String] = []
var _key := ""
var _age := 0.0
var _duration := 0.0
var _panel: Control
var _badge: TextureRect
var _photo: Photo
var _heading: Label
var _caption: Label
var _credit: Label
var _corner := false


func _ready() -> void:
	name = "JournalImprint"
	layer = 86
	StoryLogManager.imprint.connect(_receive)
	StoryLogManager.clear_imprints.connect(clear)
	clear()


func _build() -> void:
	_panel = Control.new()
	add_child(_panel)
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ink := GradientTexture2D.new()
	ink.gradient = Gradient.new()
	ink.gradient.offsets = PackedFloat32Array([0.0, 0.25, 1.0])
	ink.gradient.colors = PackedColorArray([Color("#08161b00"), Color("#08161be6"), Color("#08161bf8")])
	var backing := Book.image(_panel, ink, Rect2())
	backing.stretch_mode = TextureRect.STRETCH_SCALE
	backing.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_photo = Photo.new()
	_panel.add_child(_photo)
	_photo.scale = Vector2.ONE * 0.655
	_badge = Book.image(_panel, Art.piece(Art.BOOK), Rect2())
	_heading = Book.label(_panel, "", Rect2(), 25, Book.INK.GOLD)
	_caption = Book.label(_panel, "", Rect2(), 17, Book.INK.IVORY)
	_credit = Book.label(_panel, "", Rect2(), 16, Book.TEAL, HORIZONTAL_ALIGNMENT_RIGHT)
	_caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_caption.max_lines_visible = 2
	for label in [_heading, _caption]:
		label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS


func _receive(key: String, kind: String) -> void:
	var scene := get_tree().current_scene
	if not scene or not scene.has_node("HUD"):
		return
	if kind == "page" and not Story.number(key):
		return
	if key != _key and key not in _queue:
		_queue.append(key)
	set_process(true)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED:
		hide()


func clear() -> void:
	_queue.clear()
	_finish()
	set_process(false)


func _finish() -> void:
	_key = ""
	if is_in_group("journal_imprint"):
		remove_from_group("journal_imprint")
	if _photo:
		_photo.hide()
		_photo.texture = null
	hide()


func target() -> String:
	return _key if visible and _panel and _panel.modulate.a > 0.2 else ""


func _process(delta: float) -> void:
	var scene := get_tree().current_scene
	if not scene or not scene.has_node("HUD") or SceneManager.is_world_input_blocked() \
			or NotificationManager.is_busy() or GameManager.player_hp <= 0 \
			or get_tree().has_group("local_dialogue") or get_tree().has_group("victory_sequence") \
			or get_tree().has_group("pocket_chart"):
		hide()
		return
	if NotificationManager.trail_covered() or get_tree().get_node_count_in_group("story_echo") > int(scene.has_node("HUD/Echo")):
		hide()
		return
	if _key != "" and not StoryLogManager.unread.has(_key):
		_finish()
	while _key == "" and not _queue.is_empty():
		var next: String = _queue.pop_front()
		if StoryLogManager.unread.has(next):
			_begin(next, StoryLogManager.unread[next])
	if _key.is_empty():
		set_process(false)
		return
	_age += delta
	if _age >= _duration:
		_finish()
		set_process(not _queue.is_empty())
		return
	show()
	var reveal := smoothstep(0, 0.23, _age)
	_panel.modulate.a = reveal * smoothstep(0, 0.36, _duration - _age)
	var screen := get_viewport().get_visible_rect().size
	_panel.position = Vector2(screen.x - _panel.size.x + 14 * (1.0 - reveal),
		screen.y - 51.0 if _corner else 37.0).round()
	if _photo.visible:
		var amount := smoothstep(0.0, 0.83, _age)
		_photo.modulate = Color(0.36, 0.44, 0.57, 0.14).lerp(Color.WHITE, amount)


func _begin(key: String, kind: String) -> void:
	if not _panel:
		_build()
	_key = key
	_age = 0
	add_to_group("journal_imprint")
	var entry := StoryLogManager.get_entry(key)
	var plate: bool = entry.get("type", "") == "底片"
	_corner = kind == "page" and not plate
	_duration = 1.7 if _corner else 2.5
	_heading.visible = not _corner
	_caption.visible = not _corner
	_badge.visible = not plate
	var page := Story.number(key)
	var number := "第%d页" % page if page > 0 else ""
	_credit.text = "回铃手记"
	if TrailOptions.values.input_hints:
		# Keep the whole binding, especially the direction at the end of a pad name.
		if page > 0:
			_credit.text = number
		_credit.text += "   " + KeybindManager.get_prompt_text("open_story_log")
	elif page > 0:
		_credit.text += "  ·  " + number
	var credit_width := _credit.get_minimum_size().x
	if plate:
		_panel.size = Vector2(442, 273)
		_photo.bind(key)
		_photo.scale = Vector2.ONE * 0.655
		_photo.position = Vector2(83, 12)
		_heading.text = Story.display_title(entry)
		_heading.position = Vector2(96, 162)
		_heading.size = Vector2(154, 36)
		# An authored line can contain a whole quotation. Older single-paragraph
		# plates have no line break, so show just their opening sentence.
		var body: String = entry.body
		_caption.text = body.get_slice("\n", 0)
		if not body.contains("\n") and body.contains("。"):
			_caption.text = body.left(body.find("。") + 1)
		_caption.position = Vector2(96, 203)
		_caption.size = Vector2(321, 53)
	elif _corner:
		_panel.size = Vector2(maxf(286, 89 + credit_width + 26), 43)
		_badge.texture = Art.piece(Art.BOOK)
		_badge.position = Vector2(50, 5)
		_badge.size = Vector2(31, 32)
	else:
		var bound := kind == "thread"
		_panel.size = Vector2(maxf(395, 142 + credit_width + 26), 115)
		_badge.texture = Art.piece(Art.THREAD if bound else Art.LETTER)
		_badge.position = Vector2(45, 15)
		_badge.size = Vector2(88, 83)
		if bound:
			var volume := key.get_slice(":", 1).to_int()
			_heading.text = Story.VOLUMES[volume].title
			_caption.text = "卷%s  ·  已缝合" % Story.NUMERALS[volume]
		else:
			_heading.text = Story.display_title(entry)
			_caption.text = "新显影"
		_heading.position = Vector2(142, 12)
		_heading.size = Vector2(230, 35)
		_caption.position = Vector2(143, 47)
		_caption.size = Vector2(221, 28)
		SoundManager.play_page()
	var left := _panel.size.x - 26 - credit_width
	var row := 167.0 if plate else _panel.size.y - 36
	if plate and left < _heading.get_rect().end.x + 8:
		# Long system key names get a separate baseline below the caption.
		_panel.size.y += 26
		row = _panel.size.y - 36
	_credit.position = Vector2(left, row)
	_credit.size = Vector2(credit_width, 29)
