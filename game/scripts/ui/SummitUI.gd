extends RefCounted

const BRUSH := "res://assets/fonts/MaShanZheng-Chapters.ttf"
const IVORY := Color("#fff4dd")
const GOLD := Color("#ffda94")

static func heading(label: Label, pixels: int) -> void:
	var face := FontVariation.new()
	face.base_font = load(BRUSH)
	face.fallbacks = [preload("res://assets/fonts/NotoSansCJKsc-Regular.otf")]
	label.add_theme_font_override("font", face)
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
