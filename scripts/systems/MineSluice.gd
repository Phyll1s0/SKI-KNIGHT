extends StaticBody2D

const ART := preload("res://assets/generated/foregrounds/mine_sluice.webp")
const MOUNT := Rect2(486, 115, 767, 383)
const RAIL := Rect2(144, 0, 248, 1249)
const GLASS := preload("res://assets/generated/foregrounds/mine_beacons.webp")
const LAMP := Rect2(796, 172, 292, 448)
const HEIGHT := 251.0
const TRAVEL := HEIGHT + 4.0

var remaining := 0
var lowered := 0.0
var _blade := CollisionShape2D.new()
var _motion: Tween

func _init() -> void:
	var bounds := RectangleShape2D.new()
	bounds.size = Vector2(38, HEIGHT)
	_blade.shape = bounds
	_blade.name = "Col"
	_blade.position.y = -HEIGHT / 2
	_blade.disabled = true
	add_child(_blade)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	z_index = 1

func set_lamps(count: int) -> void:
	var was_closed := remaining > 0
	remaining = count
	queue_redraw()
	if was_closed == (count > 0): return
	if _motion != null: _motion.kill()
	_motion = create_tween().set_trans(Tween.TRANS_CUBIC)
	if count > 0:
		_blade.set_deferred("disabled", false)
		_lower(maxf(0.70, lowered))
		_motion.set_ease(Tween.EASE_IN)
		_motion.tween_method(_lower, lowered, 1.0, 0.14)
	else:
		_blade.set_deferred("disabled", true)
		_motion.set_ease(Tween.EASE_OUT)
		_motion.tween_method(_lower, lowered, 0.0, 0.46)

func _lower(amount: float) -> void:
	lowered = amount
	queue_redraw()

func light() -> Vector2:
	return get_global_transform_with_canvas() * Vector2(0, -HEIGHT + TRAVEL * lowered - 102.0)

func _draw() -> void:
	# The rail rolls into its own lintel; nothing projects through the upper road.
	if lowered > 0.001:
		var end := -HEIGHT + TRAVEL * lowered
		var source := Rect2(RAIL.position + Vector2.DOWN * RAIL.size.y * (1.0 - lowered),
			RAIL.size * Vector2(1, lowered))
		draw_texture_rect_region(ART, Rect2(-33, -HEIGHT, 66, end + HEIGHT), source, Color("#cadff5"))
		for i in 2:
			var hook := end - 148.0 + i * 53.0
			if hook < -HEIGHT: continue
			var glow := Color(1.38, 1.26, 1.06) if i < remaining else Color(0.24, 0.36, 0.46)
			draw_texture_rect_region(GLASS, Rect2(-14, hook, 28, 44), LAMP, glow)
	draw_texture_rect_region(ART, Rect2(-74, -HEIGHT - 16, 148, 74), MOUNT, Color("#bdcee6"))
