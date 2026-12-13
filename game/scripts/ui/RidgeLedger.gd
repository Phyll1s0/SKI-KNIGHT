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

static func band(node: Control, y: float, left: float, right: float) -> void:
	node.draw.connect(func(): rule(node,Vector2(left,y),Vector2(right,y),STITCH))

static func gauge(host: Control, box: Rect2, now: float, tint: Color) -> void:
	var ratio := clampf(now,0,1)
	var fill := Rect2(box.position,Vector2(box.size.x*ratio,box.size.y))
	host.draw_rect(box,Color("#ffffff1f"))
	host.draw_rect(fill,tint)
	host.draw_line(fill.position,Vector2(fill.end.x,box.position.y),tint.lightened(0.22),1.0,true)
	lozenge(host,fill.position + Vector2(fill.size.x,fill.size.y*0.5),5,INK.GOLD)
