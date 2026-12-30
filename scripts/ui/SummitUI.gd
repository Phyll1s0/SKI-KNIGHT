extends RefCounted

const BRUSH := "res://assets/fonts/MaShanZheng-Chapters.ttf"
const IVORY := Color("#fff4dd")
const GOLD := Color("#ffda94")

const BRUSH_FACE := preload(BRUSH)
const ROMAN_FACE := preload("res://assets/fonts/SkiKnight-Menu.otf")
const PRINT_FACE := preload("res://assets/fonts/TrailText.tres")
const LEGACY_FACE := preload("res://assets/fonts/NotoSansSC-Trail.otf")

# Preserve the brush and its metrics on existing headings. Mixed lines
# use the Roman subset first. Unavailable titles from old saves still
# fall back as a whole, independent of fonts installed on the device.
static func title_face(text: String) -> Font:
	var server := TextServerManager.get_primary_interface()
	var brush := BRUSH_FACE.get_rids()[0]
	var mixed := false
	for i in text.length():
		var code := text.unicode_at(i)
		if code <= 32:
			continue
		var in_brush := server.font_has_char(brush, code)
		if ROMAN_FACE.has_char(code) and (code < 128 or not in_brush):
			mixed = true
		elif not in_brush:
			return LEGACY_FACE
	return PRINT_FACE if mixed else BRUSH_FACE

static func set_title(label: Label, text: String) -> void:
	var face := title_face(text)
	if not label.has_theme_font_override("font") or label.get_theme_font("font") != face:
		label.add_theme_font_override("font", face)
	label.text = text

static func caption(label: Label, pixels: int) -> void:
	label.add_theme_font_override("font", PRINT_FACE)
	label.add_theme_font_size_override("font_size", pixels)
	label.add_theme_color_override("font_color", IVORY)

static func heading(label: Label, pixels: int) -> void:
	set_title(label, label.text)
	label.add_theme_font_size_override("font_size", pixels)
	label.add_theme_color_override("font_color", IVORY)

# Only lighten Chinese strokes on the cover and in the journey book.
# Set tracking on each face, as Godot lays out fallback runs separately.
static func menu_face(weight: float, tracking := 0, lighter := false) -> FontVariation:
	var face := FontVariation.new()
	face.base_font = ROMAN_FACE
	face.variation_embolden = weight
	face.spacing_glyph = tracking
	if lighter:
		var brush := FontVariation.new()
		brush.base_font = BRUSH_FACE
		brush.variation_embolden = -0.20
		brush.spacing_glyph = tracking
		face.fallbacks = [brush, LEGACY_FACE]
	else:
		face.fallbacks = [BRUSH_FACE, LEGACY_FACE]
	return face

static func menu_caption(label: Label, pixels: int) -> void:
	label.add_theme_font_override("font", menu_face(0.20, 2, true))
	label.add_theme_font_size_override("font_size", pixels)
	label.add_theme_color_override("font_color", IVORY)

static func _button_ink(button: Button, leading: bool) -> void:
	var blank := StyleBoxEmpty.new()
	if leading:
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		blank.content_margin_left = 52
	for state in ["normal", "pressed", "hover", "focus", "disabled"]:
		button.add_theme_stylebox_override(state, blank)
	button.add_theme_color_override("font_color", Color("#d3e2ef"))
	for state in ["font_hover_color", "font_focus_color", "font_pressed_color"]:
		button.add_theme_color_override(state, GOLD)

static func style_button(button: Button, leading := false) -> void:
	_button_ink(button, leading)
	button.mouse_entered.connect(func():
		if button.focus_mode != Control.FOCUS_NONE and not button.disabled and button.is_visible_in_tree():
			button.grab_focus()
	)
	button.draw.connect(_draw_cursor.bind(button, leading))

# Revealing a new page under an idle pointer also emits mouse_entered.
# Keep keyboard and controller focus until the pointer actually travels.
static func style_page_button(button: Button, cursor := true, text_color := Color("#d3e2ef")) -> void:
	_button_ink(button, false)
	button.add_theme_color_override("font_color", text_color)
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseMotion and not event.relative.is_zero_approx() \
				and not button.disabled and button.focus_mode != Control.FOCUS_NONE:
			button.grab_focus()
	)
	var tint := func():
		var key := "font_focus_color" if button.has_focus() else "font_color"
		button.add_theme_color_override("font_hover_color", button.get_theme_color(key))
	button.focus_entered.connect(tint)
	button.focus_exited.connect(tint)
	tint.call()
	if cursor:
		button.draw.connect(_draw_cursor.bind(button, false))

static func _draw_cursor(button: Button, leading: bool) -> void:
	if button.has_focus() and not button.disabled:
		if leading:
			var center := Vector2(17, button.size.y * 0.5)
			var points := PackedVector2Array()
			for i in 8:
				points.append(center + Vector2.RIGHT.rotated(i * PI / 4) * (14 if i % 2 == 0 else 5))
			button.draw_colored_polygon(points, GOLD)
			button.draw_circle(center, 2.5, Color("#193045"), true, -1, true)
			return
		for side in [-1, 1]:
			var p := button.size * 0.5 + Vector2(side * (button.size.x * 0.5 - 14), 0)
			button.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -4),
				p + Vector2(-side * 10, 0), p + Vector2(0, 4), p + Vector2(side * 10, 0)]), GOLD)
