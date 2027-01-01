extends RefCounted

static var _wash: GradientTexture2D


static func glow(canvas: CanvasItem, at: Vector2, radius: Vector2, tint: Color) -> void:
	if not _wash:
		_wash = GradientTexture2D.new()
		_wash.width = 176
		_wash.height = 176
		_wash.fill = GradientTexture2D.FILL_RADIAL
		_wash.fill_from = Vector2(0.5, 0.5)
		_wash.fill_to = Vector2(1, 0.5)
		_wash.gradient = Gradient.new()
		_wash.gradient.offsets = PackedFloat32Array([0, 0.32, 0.67, 1])
		_wash.gradient.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.64),
				Color(1, 1, 1, 0.12), Color(1, 1, 1, 0)])
		_wash.gradient.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CUBIC
	canvas.draw_texture_rect(_wash, Rect2(at - radius, radius * 2), false, tint)
