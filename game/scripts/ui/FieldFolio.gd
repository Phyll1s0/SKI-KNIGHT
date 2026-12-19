extends RefCounted

# Both field journals share a 1280 x 720 drafting surface, just like the game.
const INK := preload("res://scripts/ui/SummitUI.gd")
const NIGHT := preload("res://assets/generated/backgrounds/survey_night.webp")
const PLATE := preload("res://assets/generated/foregrounds/field_insignia.webp")
const PINS := preload("res://assets/generated/foregrounds/oath_brooches.webp")
enum { MOUNT, WIND, STEEL, COMPASS, LETTER, STONE }
const CUTS := [Rect2(24,0,496,501),Rect2(534,16,476,476),Rect2(1023,32,472,472),
	Rect2(16,504,502,502),Rect2(527,517,482,482),Rect2(1018,503,497,497)]

static func icon(index: int) -> AtlasTexture:
	var region := AtlasTexture.new()
	region.atlas = PLATE
	region.region = CUTS[index]
	region.filter_clip = true
	return region

static func pin(id: String) -> AtlasTexture:
	var index := SnowOathManager.OATH_ORDER.find(id)
	var region := AtlasTexture.new()
	const Goods := preload("res://scripts/patrol/SideGoods.gd")
	const CUT := {
		"pine_spur": Goods.PENNANT, "sail_edge": Goods.KITE, "dusk_spring": Goods.MOON,
		"swallow_tail": Goods.FLIER, "ember_knot": Goods.SPOOL, "echo_lens": Goods.LENS,
	}
	if CUT.has(id):
		var item: int = CUT[id]
		region.atlas = Goods.WIND if item >= Goods.FAN else Goods.IMAGE
		region.region = Goods.DETAIL[item]
		var padding := Vector2.ONE * region.region.size[region.region.size.max_axis_index()] - region.region.size
		region.margin = Rect2(padding * 0.5, padding)
	else:
		region.atlas = PINS
		region.region = Rect2(index % 3 * 192, floori(index / 3.0) * 192, 192, 192)
	region.filter_clip = true
	return region

static func page(layer: CanvasLayer, title: String, close: Callable) -> Control:
	var screen := Control.new()
	screen.name = "Screen"
	layer.add_child(screen)
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var texture := image(screen, NIGHT, Rect2())
	texture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	texture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	texture.modulate = Color("#849799")
	var sheet := Control.new()
	sheet.name = "Folio"
	screen.add_child(sheet)
	sheet.size = Vector2(1280,720)
	var fit := func():
		var factor := minf(screen.size.x / sheet.size.x, screen.size.y / sheet.size.y)
		sheet.scale = Vector2.ONE * factor
		sheet.position = (screen.size - sheet.size * factor) * 0.5
	screen.resized.connect(fit)
	fit.call()
	var heading := label(sheet, title, Rect2(72,21,336,76), 48, INK.IVORY)
	INK.heading(heading, 48)
	var dismiss := button(sheet, "×", Rect2(1157,24,54,54), close)
	dismiss.name = "Close"
	dismiss.focus_mode = Control.FOCUS_NONE
	dismiss.tooltip_text = "关闭"
	dismiss.add_theme_font_size_override("font_size", 32)
	return sheet

static func image(parent: Control, source: Texture2D, box: Rect2) -> TextureRect:
	var art := TextureRect.new()
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.texture = source
	parent.add_child(art)
	art.position = box.position
	art.size = box.size
	return art

static func label(parent: Control, text: String, box: Rect2, px: int, tint: Color,
		align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var caption := Label.new()
	caption.text = text
	caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	caption.horizontal_alignment = align
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caption.add_theme_font_override("font", SceneManager.get_ui_font())
	caption.add_theme_font_size_override("font_size", px)
	caption.add_theme_color_override("font_color", tint)
	parent.add_child(caption)
	caption.position = box.position
	caption.size = box.size
	return caption

static func button(parent: Control, text: String, box: Rect2, action: Callable) -> Button:
	var control := Button.new()
	control.text = text
	control.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	control.add_theme_font_override("font", SceneManager.get_ui_font())
	control.add_theme_font_size_override("font_size", 21)
	control.add_theme_color_override("font_disabled_color", Color("#738388"))
	INK.style_button(control)
	control.pressed.connect(action)
	parent.add_child(control)
	control.position = box.position
	control.size = box.size
	return control

static func rule(canvas: Control, a: Vector2, b: Vector2, color := Color("#c8b08b85")) -> void:
	canvas.draw_line(a,b,color,1.0,true)
	for tip in [a,b]:
		lozenge(canvas, tip, 3.0, color)

static func lozenge(canvas: Control, p: Vector2, r: float, pigment: Color) -> void:
	canvas.draw_colored_polygon(PackedVector2Array([p + Vector2.UP*r, p + Vector2.RIGHT*r,
		p + Vector2.DOWN*r, p + Vector2.LEFT*r]), pigment)
