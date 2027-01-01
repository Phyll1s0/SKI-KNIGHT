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
var _cue := TextureRect.new()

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

	# A short trail cue floats over the sky. Leave the entire
	# approach, both banks and the interaction key unobstructed.
	var glow := GradientTexture2D.new()
	glow.width = 192
	glow.height = 48
	glow.fill = GradientTexture2D.FILL_RADIAL
	glow.fill_from = Vector2(0.5, 0.5)
	glow.fill_to = Vector2(1, 0.5)
	glow.gradient = Gradient.new()
	glow.gradient.offsets = PackedFloat32Array([0.0, 0.57, 1.0])
	glow.gradient.colors = PackedColorArray([Color("#04152cbd"), Color("#04152c89"), Color("#04152c00")])
	_cue.texture = glow
	_cue.mouse_filter = MOUSE_FILTER_IGNORE
	_cue.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	add_child(_cue)
	_cue.set_anchors_preset(PRESET_CENTER_TOP)
	_cue.hide()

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
	Ink.caption(speaker, 30)
	speaker.add_theme_color_override("font_color", Color("#c4e9ff"))
	Ink.caption(line, 24)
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
	speaker.text = title
	line.text = words
	# Check the rendered width. A named voice, a long thought or a
	# two-line instruction keeps its space below the horizon.
	var width := Ink.PRINT_FACE.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
	var compact := passing and title.is_empty() and true_name.is_empty() and not "\n" in words \
			and width < minf(552.0, size.x * 0.46)
	_cue.visible = compact
	motes.visible = not compact
	self_modulate.a = 0.0 if compact else 1.0
	line.add_theme_color_override("font_outline_color", Color("#091527c4"))
	line.add_theme_constant_override("outline_size", 4 if compact else 0)
	if compact:
		_cue.size = Vector2(width + 163, 82)
		_cue.position = Vector2(size.x * 0.5, 62) - _cue.size * 0.5
		_lines.set_anchors_and_offsets_preset(PRESET_TOP_WIDE)
		_lines.offset_top = 27
		_lines.offset_bottom = 97
		return
	# The skier still needs to see the snow and gauges during a passing line.
	if passing:
		_lines.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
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
		speaker.add_theme_font_size_override("font_size", 27)

func illuminate(alpha: float, phase: float) -> void:
	modulate.a = alpha
	if not _true_name.is_empty():
		speaker.modulate.a = smoothstep(0.0, 0.055, absf(phase - 0.29))
		if phase >= 0.29 and speaker.text != _true_name:
			speaker.text = _true_name
	motes.position = size * Vector2(0.5, 0.745 if _passing else 0.347)
	motes.scale = Vector2.ONE * lerpf(0.45, 0.61, phase)
	motes.rotation = lerpf(-0.04, 0.04, phase)
