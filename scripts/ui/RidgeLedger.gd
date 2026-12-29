extends "res://scripts/ui/FieldFolio.gd"

const BOOK := preload("res://assets/generated/backgrounds/riders_ledger.webp")
const FITTINGS := preload("res://assets/generated/foregrounds/ledger_fittings.webp")
const TEAL := Color("#b2d5d5")
const SOFT := Color("#89a9b1")
const STITCH := Color("#c5a77e80")
const SIZE := Vector2(1280,720)
enum { HEART, COIN, STAR, QUILL, VISTA, PAD, LYRE, POLES, GEM, OPEN, SHUT, ARROW }
const ICONS := [Rect2(28,27,322,322),Rect2(378,15,330,330),Rect2(737,10,342,342),Rect2(1101,22,332,332),
	Rect2(22,365,332,332),Rect2(371,365,346,346),Rect2(728,365,340,340),Rect2(1091,362,343,343),
	Rect2(16,714,348,348),Rect2(363,710,353,353),Rect2(716,714,345,345),Rect2(1052,774,388,226)]

static func emblem(key: int) -> AtlasTexture:
	var pick := AtlasTexture.new()
	pick.atlas = FITTINGS
	pick.region = ICONS[key]
	pick.filter_clip = true
	return pick

static func bind(host: Control, leaf: Control) -> void:
	var shade := ColorRect.new()
	shade.color = Color("#060c10")
	host.add_child(shade)
	host.move_child(shade,0)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	leaf.size = SIZE
	var binding := image(leaf,BOOK,Rect2(Vector2.ZERO,SIZE))
	binding.stretch_mode = TextureRect.STRETCH_SCALE
	# The leaf draws rules and gauges on its own canvas item.
	binding.show_behind_parent = true
	leaf.move_child(binding,0)
	var frame := func():
		leaf.scale = Vector2.ONE * minf(host.size.x / SIZE.x,host.size.y / SIZE.y)
		leaf.position = (host.size - SIZE * leaf.scale) * 0.5
	host.resized.connect(frame)
	frame.call()

static func title(parent: Control, text: String, box: Rect2, font_size := 42) -> Label:
	var header := label(parent,text,box,font_size,INK.IVORY,HORIZONTAL_ALIGNMENT_CENTER)
	INK.heading(header,font_size)
	return header

static func paragraph(parent: Control, box: Rect2, px: int, tint: Color, lines: int) -> Label:
	var body := label(parent,"",box,px,tint)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.max_lines_visible = lines
	body.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	body.add_theme_constant_override("line_spacing",5)
	return body

static func style_input_panel(panel: Panel) -> void:
	var cover := StyleBoxFlat.new()
	cover.bg_color = Color("#0c191cfb")
	cover.border_color = STITCH
	cover.set_border_width_all(1)
	cover.set_corner_radius_all(6)
	panel.add_theme_stylebox_override("panel", cover)
	var header: Label = panel.get_node("VBox/Title")
	INK.heading(header, 38)
	header.draw.connect(func():
		var y := header.size.y * 0.5
		var run := (header.size.x - header.get_minimum_size().x) * 0.5 - 24.0
		if run > 12.0:
			rule(header, Vector2(4, y), Vector2(run, y), STITCH)
			rule(header, Vector2(header.size.x - run, y), Vector2(header.size.x - 4, y), STITCH)
	)
	for button in panel.get_node("VBox/Footer").get_children():
		INK.style_button(button)
		button.add_theme_font_size_override("font_size", 20)

static func style_slider(slider: HSlider, caption: Label) -> void:
	slider.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var gap := GradientTexture2D.new()
	gap.width = 26
	gap.height = 26
	gap.gradient = Gradient.new()
	gap.gradient.colors = PackedColorArray([Color.TRANSPARENT, Color.TRANSPARENT])
	for state in ["grabber", "grabber_highlight", "grabber_disabled"]:
		slider.add_theme_icon_override(state, gap)
	for state in ["slider", "grabber_area", "grabber_area_highlight", "focus"]:
		slider.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	slider.mouse_entered.connect(slider.grab_focus)
	var gem := emblem(GEM)
	slider.draw.connect(func():
		var ink := INK.GOLD if slider.has_focus() else TEAL
		caption.add_theme_color_override("font_color", ink)
		var bar := Rect2(13, slider.size.y * 0.5 - 3, slider.size.x - 26, 5)
		gauge(slider, bar, slider.ratio, ink.darkened(0.2))
		slider.draw_texture_rect(gem, Rect2(slider.ratio * bar.size.x, bar.position.y - 11, 26, 27), false)
	)

static func band(node: Control, y: float, left: float, right: float) -> void:
	node.draw.connect(func(): rule(node,Vector2(left,y),Vector2(right,y),STITCH))

static func gauge(host: Control, box: Rect2, now: float, tint: Color) -> void:
	var ratio := clampf(now,0,1)
	var fill := Rect2(box.position,Vector2(box.size.x*ratio,box.size.y))
	host.draw_rect(box,Color("#ffffff1f"))
	host.draw_rect(fill,tint)
	host.draw_line(fill.position,Vector2(fill.end.x,box.position.y),tint.lightened(0.22),1.0,true)
	lozenge(host,fill.position + Vector2(fill.size.x,fill.size.y*0.5),5,INK.GOLD)
