extends StaticBody2D

const DAWN := preload("res://assets/generated/backgrounds/snow_mountain_parallax_dawn.png")

var backdrop: Sprite2D

func _ready() -> void:
	texture_repeat = CanvasItem.TEXTURE_REPEAT_MIRROR
	backdrop = Sprite2D.new()
	backdrop.texture = DAWN
	backdrop.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	backdrop.modulate = Color("#cacfe3")
	backdrop.z_index = -20
	add_child(backdrop)

func _process(_dt: float) -> void:
	var cam := get_viewport().get_camera_2d()
	if not cam:
		return
	var center := cam.get_screen_center_position()
	backdrop.modulate.a = smoothstep(-440.0, 40.0, center.y)
	var span := get_viewport_rect().size / cam.zoom
	var drift := Vector2((2700-center.x)*0.075,74+(620-center.y)*0.06)
	var size := Vector2(maxf(span.x+840,1900),maxf(span.y+300,900))
	drift = drift.clamp((span-size)*0.5, (size-span)*0.5)
	backdrop.scale = size / DAWN.get_size()
	backdrop.position = center + drift
