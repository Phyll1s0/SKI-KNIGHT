extends "res://scripts/systems/RescueBell.gd"

# Origin at the hook: the frame stays planted as the bell swings.
const COURSE := preload("res://assets/generated/foregrounds/training_bronze.webp")
const FRAME := Rect2(0, 0, 982, 1024)
const PENDULUM := Rect2(990, 0, 546, 1024)
const EYE := Vector2(874, 247)
const LOOP := Vector2(1252, 39)
const MOUTH := Rect2(1055, 360, 394, 444)
const ROPE_SCALE := 0.074
var bronze := Area2D.new()


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	bronze.name = "Bronze"
	bronze.collision_layer = 4
	bronze.collision_mask = 0
	bronze.monitoring = false
	var face := CollisionShape2D.new()
	face.name = "CollisionShape2D"
	var bounds := RectangleShape2D.new()
	bounds.size = MOUTH.size * ROPE_SCALE
	face.shape = bounds
	face.position = (MOUTH.get_center() - LOOP) * ROPE_SCALE
	bronze.add_child(face)
	bronze.draw.connect(_draw_bronze)
	add_child(bronze)


func _apply_swing() -> void:
	bronze.rotation = -swing


func strike(impulse: float) -> void:
	if latched: return
	super.strike(impulse)
	# Only the practice target moves a hit shape; the village bell follows its song.
	_ring.set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)


func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * 0.10)
	draw_texture_rect_region(COURSE, Rect2(-EYE, FRAME.size), FRAME)


func _draw_bronze() -> void:
	bronze.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * ROPE_SCALE)
	bronze.draw_texture_rect_region(COURSE, Rect2(PENDULUM.position - LOOP, PENDULUM.size), PENDULUM)
