extends RefCounted

const BRUSH := "res://assets/fonts/MaShanZheng-Chapters.ttf"
const IVORY := Color("#fff4dd")
const GOLD := Color("#ffda94")

const BRUSH_FACE := preload(BRUSH)
const PRINT_FACE := preload("res://assets/fonts/NotoSansCJKsc-Regular.otf")

# Choose one face for the whole title, including titles read from old saves.
static func title_face(text: String) -> Font:
	for i in text.length():
		var code := text.unicode_at(i)
		if code > 32 and not BRUSH_FACE.has_char(code):
			return PRINT_FACE
	return BRUSH_FACE

static func set_title(label: Label, text: String) -> void:
	var face := title_face(text)
	if not label.has_theme_font_override("font") or label.get_theme_font("font") != face:
		label.add_theme_font_override("font", face)
	label.text = text

static func heading(label: Label, pixels: int) -> void:
	set_title(label, label.text)
	label.add_theme_font_size_override("font_size", pixels)
	label.add_theme_color_override("font_color", IVORY)

static func style_button(button: Button) -> void:
	var blank := StyleBoxEmpty.new()
	for state in ["normal", "pressed", "hover", "focus", "disabled"]:
		button.add_theme_stylebox_override(state, blank)
	button.add_theme_color_override("font_color", Color("#d3e2ef"))
	for state in ["font_hover_color", "font_focus_color", "font_pressed_color"]:
		button.add_theme_color_override(state, GOLD)
	button.mouse_entered.connect(func():
		if button.focus_mode != Control.FOCUS_NONE and not button.disabled and button.is_visible_in_tree():
			button.grab_focus()
	)
	button.draw.connect(_draw_cursor.bind(button))

static func _draw_cursor(button: Button) -> void:
	if button.has_focus() and not button.disabled:
		for side in [-1, 1]:
			var p := button.size * 0.5 + Vector2(side * (button.size.x * 0.5 - 14), 0)
			button.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -4),
				p + Vector2(-side * 10, 0), p + Vector2(0, 4), p + Vector2(side * 10, 0)]), GOLD)
