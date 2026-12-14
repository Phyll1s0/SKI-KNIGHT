extends Control

const Ink := preload("res://scripts/ui/SummitUI.gd")
const SHADOW := Color("#071319")
const KEY_SIZE := 18
const VERB_SIZE := 26
var text := ""
var binding := ""
var _ring := StyleBoxFlat.new()
var _wash := GradientTexture2D.new()


func _ready() -> void:
	name = "InteractionCaption"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
	offset_top = -72
	offset_bottom = -8
	_ring.set_corner_radius_all(18)
	_ring.set_border_width_all(1)
	_ring.bg_color = Color("#10222af5")
	_ring.border_color = Ink.GOLD
	_ring.shadow_color = Color("#041215aa")
	_ring.shadow_size = 4
	_wash.width = 192
	_wash.height = 48
	_wash.fill = GradientTexture2D.FILL_RADIAL
	_wash.fill_from = Vector2(0.5,0.5)
	_wash.fill_to = Vector2(1,0.5)
	_wash.gradient = Gradient.new()
	_wash.gradient.offsets = PackedFloat32Array([0.0,0.4,1.0])
	_wash.gradient.colors = PackedColorArray([Color("#04151cdb"),Color("#04151ca8"),Color("#04151c00")])
	hide()


func present(action: String, key: String, delta: float) -> void:
	if action != text or key != binding:
		text = action
		binding = key
		queue_redraw()
	if action.is_empty() and key.is_empty():
		hide()
		return
	if not visible:
		modulate.a = 0
		show()
	modulate.a = move_toward(modulate.a, 1.0, delta * 9.0)


func _letter(face: Font, word: String, pixels: int, x: float, y: float, tint: Color) -> void:
	var pen := Vector2(x, y + (face.get_ascent(pixels) - face.get_descent(pixels)) * 0.5).round()
	draw_string_outline(face, pen, word, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels, 4, SHADOW)
	draw_string(face, pen, word, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels, tint)


func _draw() -> void:
	var font := Ink.title_face(text)
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT,-1,VERB_SIZE).x
	var key_width := Ink.PRINT_FACE.get_string_size(binding,HORIZONTAL_ALIGNMENT_LEFT,-1,KEY_SIZE).x
	var key_box := maxf(key_width+21,36) if not binding.is_empty() else 0.0
	var total := width+key_box + (11.0 if width>0 and key_box>0 else 0.0)
	var c := size*0.5
	var edge := total*0.5
	draw_texture_rect(_wash,Rect2(c-Vector2(edge+69,33),Vector2(total+138,66)),false)
	if key_box>0:
		var key_rect := Rect2(c-Vector2(edge,18),Vector2(key_box,36))
		draw_style_box(_ring,key_rect)
		_letter(Ink.PRINT_FACE,binding,KEY_SIZE,key_rect.get_center().x-key_width*0.5,c.y,Ink.GOLD)
	if width>0:
		_letter(font,text,VERB_SIZE,c.x+edge-width,c.y,Ink.IVORY)
	for side in [-1,1]:
		var root := c + Vector2(side*(edge+12.0),0)
		var end := root + Vector2(side*34,0)
		draw_line(root,end,Color("#0d1e2499"),2.0,true)
		draw_polyline_colors(PackedVector2Array([root,end]),PackedColorArray([Ink.GOLD,Color("#ffda9400")]),1.0,true)
		draw_colored_polygon(PackedVector2Array([root+Vector2.UP*2.5,root+Vector2.RIGHT*3.5,root+Vector2.DOWN*2.5,root+Vector2.LEFT*3.5]),Ink.GOLD)
