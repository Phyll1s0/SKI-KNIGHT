extends TextureRect

const Art := preload("res://scripts/ui/ChronicleArt.gd")
const Ink := preload("res://scripts/ui/SummitUI.gd")
const STARS := preload("res://assets/generated/effects/story_chime_motes_effect.png")
var speaker := Label.new()
var line := Label.new()
var motes := Sprite2D.new()
var _lines := VBoxContainer.new()
var _stone := TextureRect.new()
var _passing := false
var _true_name := ""

func _ready() -> void:
	var shade := GradientTexture2D.new()
	shade.width = 1
	shade.height = 512
	shade.fill_to = Vector2.DOWN
	shade.gradient = Gradient.new()
	shade.gradient.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	shade.gradient.colors = PackedColorArray([Color("#061423a0"), Color("#061423a8"), Color("#061423b0")])
	texture = shade
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_stone.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_stone.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_stone.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_stone)
	_stone.set_anchors_preset(PRESET_CENTER)
	_stone.size = Vector2(991, 387)
	_stone.position = (size - _stone.size) * 0.5
	motes.texture = STARS
	motes.modulate.a = 0.32
	add_child(motes)
	_lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lines.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(_lines)
	_lines.anchor_left = 0.19
	_lines.anchor_right = 0.81
	_lines.anchor_top = 0.39
	_lines.anchor_bottom = 0.655
	_lines.add_theme_constant_override("separation", 12)
	for label in [speaker, line]:
		_lines.add_child(label)
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.add_theme_color_override("font_shadow_color", Color("#000811cc"))
		label.add_theme_constant_override("shadow_offset_x", 0)
		label.add_theme_constant_override("shadow_offset_y", 2)
		label.add_theme_constant_override("shadow_outline_size", 1)
	Ink.heading(speaker, 34)
	speaker.add_theme_color_override("font_color", Color("#c4e9ff"))
	line.add_theme_font_override("font", Ink.PRINT_FACE)
	line.add_theme_font_size_override("font_size", 24)
	line.add_theme_color_override("font_color", Ink.IVORY)
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.add_theme_constant_override("line_spacing", 4)

func write(title: String, words: String, passing := false, true_name := "") -> void:
	_passing = passing
	_true_name = true_name
	speaker.modulate.a = 1.0
	_stone.visible = not passing
	if not passing:
		_stone.texture = Art.piece(Art.STONE)
	speaker.visible = not title.is_empty()
	Ink.set_title(speaker, title)
	line.text = words
	# The skier still needs to see the snow and gauges during a passing line.
	if passing:
		var fade := texture as GradientTexture2D
		fade.gradient.offsets = PackedFloat32Array([0.52, 0.70, 0.835, 1.0])
		fade.gradient.colors = PackedColorArray([Color("#06132100"), Color("#06132182"),
			Color("#061321db"), Color("#06132191")])
		_lines.anchor_left = 0.115
		_lines.anchor_right = 0.885
		_lines.anchor_top = 0.722
		_lines.anchor_bottom = 0.89
		_lines.add_theme_constant_override("separation", 2)
		speaker.add_theme_color_override("font_color", Ink.GOLD)
		speaker.add_theme_font_size_override("font_size", 30)

func illuminate(alpha: float, phase: float) -> void:
	modulate.a = alpha
	if not _true_name.is_empty():
		speaker.modulate.a = smoothstep(0.0, 0.055, absf(phase - 0.29))
		if phase >= 0.29 and speaker.text != _true_name:
			Ink.set_title(speaker, _true_name)
	motes.position = size * Vector2(0.5, 0.745 if _passing else 0.347)
	motes.scale = Vector2.ONE * lerpf(0.45, 0.61, phase)
	motes.rotation = lerpf(-0.04, 0.04, phase)
