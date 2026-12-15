extends TextureRect

# A conversation can hold the world. A passing voice only borrows its type.
const Ink := preload("res://scripts/ui/SummitUI.gd")
const STARS := preload("res://assets/generated/effects/story_chime_motes_effect.png")
var speaker := Label.new()
var line := Label.new()
var motes := Sprite2D.new()

func _ready() -> void:
	var shade := GradientTexture2D.new()
	shade.width = 1
	shade.height = 512
	shade.fill_to = Vector2.DOWN
	shade.gradient = Gradient.new()
	shade.gradient.offsets = PackedFloat32Array([0, 0.23, 0.5, 0.8])
	shade.gradient.colors = PackedColorArray([Color("#04111de6"), Color("#04111dd8"),
		Color("#04111d44"), Color("#04111d00")])
	texture = shade
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	motes.texture = STARS
	motes.modulate.a = 0.32
	add_child(motes)
	var lines := VBoxContainer.new()
	lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lines.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(lines)
	lines.anchor_left = 0.1
	lines.anchor_right = 0.9
	lines.anchor_top = 0.075
	lines.anchor_bottom = 0.34
	for label in [speaker, line]:
		lines.add_child(label)
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.add_theme_color_override("font_shadow_color", Color("#000811cc"))
		label.add_theme_constant_override("shadow_offset_x", 0)
		label.add_theme_constant_override("shadow_offset_y", 2)
		label.add_theme_constant_override("shadow_outline_size", 1)
	Ink.heading(speaker, 34)
	speaker.add_theme_color_override("font_color", Ink.GOLD)
	line.add_theme_font_override("font", Ink.PRINT_FACE)
	line.add_theme_font_size_override("font_size", 24)
	line.add_theme_color_override("font_color", Ink.IVORY)
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

func write(title: String, words: String, passing := false) -> void:
	speaker.visible = not title.is_empty()
	Ink.set_title(speaker, title)
	line.text = words
	# The skier still needs to see the snow and gauges during a passing line.
	if passing:
		var fade := texture as GradientTexture2D
		fade.gradient.offsets = PackedFloat32Array([0.0, 0.23, 0.38, 0.54])
		fade.gradient.colors = PackedColorArray([Color("#06132196"), Color("#061321db"),
			Color("#06132142"), Color("#06132100")])
		line.add_theme_font_size_override("font_size", 27)
		speaker.add_theme_font_size_override("font_size", 38)

func illuminate(alpha: float, phase: float) -> void:
	modulate.a = alpha
	motes.position = size * Vector2(0.5, 0.07)
	motes.scale = Vector2.ONE * lerpf(0.45, 0.61, phase)
	motes.rotation = lerpf(-0.04, 0.04, phase)
