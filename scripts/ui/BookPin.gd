extends Button

# The same clasp signs a page, a surveyed room and one actual lintel.
const CLASP := preload("res://assets/generated/foregrounds/north_bookmark.webp")

signal switched

var zone := ""
var room := ""
var marked := false


func _ready() -> void:
	name = "BookPin"
	focus_mode = FOCUS_NONE
	mouse_default_cursor_shape = CURSOR_POINTING_HAND
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	for style in ["normal", "pressed", "hover", "hover_pressed", "disabled"]:
		add_theme_stylebox_override(style, StyleBoxEmpty.new())
	pressed.connect(toggle)
	KeybindManager.prompt_changed.connect(_caption)
	GameManager.destination_changed.connect(_caption)
	hide()


func offer(area: String, target: String, clear_only := false) -> void:
	zone = area
	room = target
	var here := GameManager.current_room_scene.get_file().get_basename()
	var at_home := here == zone and room == GameManager.current_room_id
	if clear_only:
		zone = GameManager.atlas_goal
		room = GameManager.atlas_room
	visible = (clear_only or (not at_home and not room.is_empty())) and GameManager.can_mark(zone, room)
	_caption()


func _caption() -> void:
	marked = zone == GameManager.atlas_goal and room == GameManager.atlas_room
	var key := KeybindManager.get_prompt_text("skill")
	tooltip_text = "[%s] %s" % [key, "取下路签" if marked else "别上路签"]
	queue_redraw()


func toggle() -> void:
	if not is_visible_in_tree():
		return
	if GameManager.mark_destination("" if marked else zone, "" if marked else room):
		SaveSystem.save_room_progress_only()
		SoundManager.play_home_bell(marked)
		switched.emit()


static func paint(canvas: CanvasItem, at: Vector2, height: float, tint := Color.WHITE) -> void:
	var size := Vector2.ONE * height
	canvas.draw_texture_rect(CLASP, Rect2(at - size * 0.5, size), false, tint)


func _draw() -> void:
	var tint := Color("#bfcde5cd") if is_hovered() else Color("#b5c5dd91")
	paint(self, size * 0.5, minf(size.y, 56) - 3 if marked else 43, Color.WHITE if marked else tint)
