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
	backdrop.visible = center.y > -200
	if not backdrop.visible: return
	var span := get_viewport_rect().size / cam.zoom
	var size := Vector2(maxf(span.x+840,1900),maxf(span.y+185,798))
	backdrop.scale = size / DAWN.get_size()
	backdrop.position = center+Vector2((2700-center.x)*0.075,74+(620-center.y)*0.06)
