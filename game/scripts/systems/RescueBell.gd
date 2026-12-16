extends Node2D

const WOOD := preload("res://assets/generated/foregrounds/training_bell_foreground.png")
const SCALE := 0.23
const FOOT := Vector2(192, 438)
const HINGE := Vector2(285, 105)
const BELL := Rect2(256, 105, 62, 111)

@export var gallery := false
var _bell: ShaderMaterial
var _ring: Tween
var swing := 0.0:
	set(value):
		if not is_equal_approx(swing, value):
			swing = value
			_apply_swing()
var latched := false:
	set(value):
		latched = value
		queue_redraw()

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	if gallery:
		var frame := preload("res://scripts/systems/SignalArch.gd").bell(self, 117, -2)
		frame.position = Vector2(21, 3)
		_bell = frame.material as ShaderMaterial

func _apply_swing() -> void:
	if _bell:
		_bell.set_shader_parameter("swing", swing * 0.22)
	else:
		queue_redraw()

func strike(impulse: float) -> void:
	if latched: return
	if _ring: _ring.kill()
	_ring = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS).set_trans(Tween.TRANS_SINE)
	_ring.tween_property(self, "swing", impulse, 0.09).set_ease(Tween.EASE_OUT)
	for angle in [-0.57, 0.29, -0.13, 0.0]:
		_ring.tween_property(self, "swing", impulse * angle, 0.16).set_ease(Tween.EASE_IN_OUT)

func _draw() -> void:
	if gallery: return
	# The sign is planted; only the rope and bronze move in the old double-ring cadence.
	draw_set_transform(-FOOT * SCALE, 0.0, Vector2.ONE * SCALE)
	for piece in [Rect2(0, 0, 384, 105), Rect2(0, 105, 256, 111), Rect2(0, 216, 384, 232)]:
		draw_texture_rect_region(WOOD, piece, piece)
	draw_set_transform((HINGE - FOOT) * SCALE, 0.0 if latched else swing, Vector2.ONE * SCALE)
	draw_texture_rect_region(WOOD, Rect2(BELL.position - HINGE, BELL.size), BELL,
			Color("#a0a6a9") if latched else Color.WHITE)
