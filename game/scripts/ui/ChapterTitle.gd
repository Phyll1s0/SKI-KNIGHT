extends Control

signal finished

const LENGTH := 2.85
const OUT := 0.48
const ACTS := ["第一幕","第二幕","第三幕","第四幕","第五幕"]
const INK := preload("res://scripts/ui/SummitUI.gd")
var brush: Font
var elapsed := 0.0
var title := ""
var act := 0
func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hide()
	set_process(false)

func play(number: int, place: String) -> void:
	if brush == null:
		brush = load(INK.BRUSH)
	act = number - 1
	title = place
	elapsed = 0.0
	show()
	set_process(true)
	queue_redraw()
	await finished

func skip() -> void:
	if visible and elapsed >= 0.25:
		elapsed = maxf(elapsed,LENGTH-OUT)

func _process(delta: float) -> void:
	elapsed += delta
	if elapsed >= LENGTH:
		hide()
		set_process(false)
		finished.emit()
	else:
		queue_redraw()

func _draw() -> void:
	if not visible or title.is_empty():
		return
	var alpha := 1.0 - smoothstep(LENGTH - OUT, LENGTH, elapsed)
	var k := minf(1.0, minf(size.x / 920, size.y / 440))
	draw_set_transform(size * 0.5, 0, Vector2.ONE * k)
	var ink := Color("#bac5cf", smoothstep(0, 0.55, elapsed) * alpha)
	_center_text(ACTS[act], Vector2(0, -104), 40, ink)
	for i in title.length():
		var t := smoothstep(0, 0.64, elapsed - 0.15 - i * 0.09)
		var x := (i - (title.length() - 1) * 0.5) * 157
		_center_text(title[i], Vector2(x, 24 + (1 - t) * 10), 148, Color("#f6f5ef", t * alpha))

func _center_text(text: String, point: Vector2, pixels: int, color: Color) -> void:
	var span := brush.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels)
	var baseline := (brush.get_ascent(pixels) - brush.get_descent(pixels)) * 0.5
	draw_string(brush, point + Vector2(-span.x * 0.5, baseline), text, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels, color)
