extends Control

signal finished

const LENGTH := 1.75
const FADE_IN := 0.25
const OUT := 0.55
const ACTS := ["第一幕","第二幕","第三幕","第四幕","第五幕"]
const INK := preload("res://scripts/ui/SummitUI.gd")
var brush: Font
var elapsed := 0.0
var title := ""
var act := 0
var _held_at := 0
func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hide()
	set_process(false)

func raise_title(number: int, place: String) -> void:
	act = number - 1
	title = place
	brush = INK.title_face(title)
	elapsed = 0.0
	show()
	set_process(true)
	queue_redraw()
	while visible and elapsed < FADE_IN:
		await get_tree().process_frame
	set_process(false)
	_held_at = Time.get_ticks_msec()

func finish_title() -> void:
	var loading_time := (Time.get_ticks_msec() - _held_at) / 1000.0
	elapsed = minf(LENGTH - OUT, elapsed + loading_time)
	set_process(true)
	await finished

func skip() -> void:
	if visible and elapsed >= FADE_IN:
		elapsed = maxf(elapsed,LENGTH-OUT)

func _process(delta: float) -> void:
	elapsed += delta
	if elapsed >= LENGTH:
		dismiss()
	else:
		queue_redraw()

func dismiss() -> void:
	if not visible:
		return
	hide()
	set_process(false)
	finished.emit()

func _draw() -> void:
	if not visible or title.is_empty():
		return
	var alpha := 1.0 - smoothstep(LENGTH - OUT, LENGTH, elapsed)
	var k := minf(1.0, minf(size.x / 920, size.y / 440))
	draw_set_transform(size * 0.5, 0, Vector2.ONE * k)
	var opacity := smoothstep(0,FADE_IN,elapsed)*alpha
	_center_text(INK.PRINT_FACE, ACTS[act], Vector2(0,-44), 29, Color("#bac5cf",opacity))
	_center_text(brush, title, Vector2(0,20), 66, Color("#f6f5ef",opacity))

func _center_text(face: Font, text: String, point: Vector2, pixels: int, color: Color) -> void:
	var span := face.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels)
	var baseline := (face.get_ascent(pixels) - face.get_descent(pixels)) * 0.5
	draw_string(face, point + Vector2(-span.x * 0.5, baseline), text, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels, color)
