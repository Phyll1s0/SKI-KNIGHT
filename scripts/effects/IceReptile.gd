extends Sprite2D

# Frames are registered at the saddle of the back, not the head or tail.
const Snow := preload("res://scripts/effects/PowderFoot.gdshader")
const ART := preload("res://assets/generated/animation/blue_ichthyosaur.png")
const CELLS := [
	Rect2(10, 30, 746, 265), Rect2(780, 91, 749, 212), Rect2(8, 405, 749, 236),
	Rect2(783, 408, 746, 238), Rect2(28, 729, 729, 222), Rect2(775, 757, 754, 203),
]
const BACK := [
	Vector2(449, 137), Vector2(1224, 127), Vector2(445, 444),
	Vector2(1218, 438), Vector2(448, 790), Vector2(1225, 792),
]
const BEAT := [0, 1, 2, 3, 4, 5, 2, 1]


func _init() -> void:
	var wash := ShaderMaterial.new()
	wash.shader = Snow
	material = wash
	texture = ART
	centered = false
	region_enabled = true
	region_filter_clip_enabled = true
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	hide()


func swim(at: Vector2, clock: float, pitch: float, size: float, strength: float) -> void:
	if strength <= 0.0:
		hide()
		return
	var cel: int = BEAT[int(clock * 10) % BEAT.size()]
	position = at
	rotation = pitch
	scale = Vector2.ONE * size / 721.0
	region_rect = CELLS[cel]
	offset = region_rect.position - BACK[cel]
	modulate = Color(0.88, 1.13, 1.18, strength)
	show()


func waterline(left: Vector2, right: Vector2) -> void:
	material.set_shader_parameter("left_foot", to_local(left))
	material.set_shader_parameter("right_foot", to_local(right))
