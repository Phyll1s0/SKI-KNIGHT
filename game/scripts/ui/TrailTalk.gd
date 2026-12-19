extends TextureRect

const Art := preload("res://scripts/ui/ChronicleArt.gd")
const Ink := preload("res://scripts/ui/SummitUI.gd")
const Book := preload("res://scripts/ui/RidgeLedger.gd")
const RANGE := 220.0
var actor: Node2D
var speaker := Label.new()
var line := Label.new()
var _pages := PackedStringArray()
var _page := 0
var _leaving := false
var _opacity := 0.0


func _ready() -> void:
	name = "TrailTalk"
	texture = Art.piece(Art.TALK)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mouse_filter = MOUSE_FILTER_IGNORE
	for label in [speaker, line]:
		add_child(label)
		label.mouse_filter = MOUSE_FILTER_IGNORE
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	Ink.heading(speaker, 27)
	speaker.add_theme_color_override("font_color", Ink.GOLD)
	line.add_theme_font_override("font", Ink.PRINT_FACE)
	line.add_theme_font_size_override("font_size", 21)
	line.add_theme_color_override("font_color", Ink.IVORY)
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	modulate.a = 0
	hide()


func turn(source: Node2D, title: String, text: String) -> void:
	if actor == source and not _leaving:
		_page += 1
		if _page >= _pages.size():
			_leaving = true
			return
	else:
		_pages = text.strip_edges().split("\n", false)
		if _pages.is_empty():
			return
		actor = source
		_leaving = false
		_page = 0
		Ink.set_title(speaker, title)
		if not is_in_group("local_dialogue"):
			add_to_group("local_dialogue")
		SoundManager.play_narrative_chime()
	_opacity = 0.0
	modulate.a = 0.0
	# A wrapping Label measured at width zero keeps a full column of minimum
	# height on its first frame. Establish the line measure before setting text.
	line.text = ""
	var span := Ink.PRINT_FACE.get_string_size(_pages[_page], HORIZONTAL_ALIGNMENT_LEFT, -1, 21).x
	var width := clampf(span + 112.0, 364.0, 546.0)
	line.size = Vector2(width - 86, 40)
	line.text = _pages[_page]
	var height := maxf(40, line.get_minimum_size().y)
	size = Vector2(width, height + 84)
	speaker.position = Vector2(42, 14)
	speaker.size = Vector2(size.x - 84, 38)
	line.position = Vector2(43, 50)
	line.size = Vector2(width - 86, height)
	_follow()
	show()
	queue_redraw()


func _draw() -> void:
	if _page + 1 < _pages.size():
		draw_texture_rect_region(Book.FITTINGS, Rect2(size.x - 41, size.y * 0.5, 21, 13), Book.ICONS[Book.ARROW])


func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED:
		hide()


func _process(delta: float) -> void:
	if not is_in_group("local_dialogue"):
		return
	var rider := SceneManager.current_rider()
	if not is_instance_valid(actor) or not actor.is_visible_in_tree() or not is_instance_valid(rider) \
			or rider.global_position.distance_to(actor.global_position) > RANGE \
			or SceneManager.is_transitioning() or rider.is_traversing_depth() or rider._is_dead:
		_leaving = true
	elif not _leaving:
		_follow()
	_opacity = move_toward(_opacity, 0.0 if _leaving else 1.0, delta * 6.5)
	if _leaving and _opacity <= 0.0:
		remove_from_group("local_dialogue")
		actor = null
		hide()
		return
	modulate.a = smoothstep(0, 1, _opacity)
	show()


func _follow() -> void:
	var head := actor.get_global_transform_with_canvas() * Vector2(0, -126)
	var screen := get_viewport_rect().size
	position.x = clampf(head.x - size.x * 0.5, 16, screen.x - size.x - 16)
	position.y = clampf(head.y - size.y + (1.0 - _opacity) * 9.0, 94, screen.y - size.y - 78)
	position = position.round()
